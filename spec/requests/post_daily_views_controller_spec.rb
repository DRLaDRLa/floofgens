# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostDailyViewsController do
  let(:staff)  { create(:staff_user) }
  let(:user)   { create(:member_user) }
  let(:today)  { PostViews.today }
  let(:oldest) { today - PostViews.ledger_retention_days }

  describe "GET /post_daily_views" do
    context "as anonymous" do
      it "redirects to the login page" do
        get post_daily_views_path
        expect(response).to redirect_to(new_session_path(url: post_daily_views_path))
      end
    end

    context "as a member" do
      it "is forbidden" do
        sign_in_as user
        get post_daily_views_path
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "as staff" do
      before { sign_in_as staff }

      it "renders successfully when nothing has been viewed" do
        get post_daily_views_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No views counted for this day.")
      end

      it "shows today by default, with a link to the all time listing" do
        view = create(:post_daily_view, viewed_on: today, view_count: 1234)
        get post_daily_views_path
        expect(response.body).to include(today.to_s, "post ##{view.post_id}", "1,234", post_view_stats_path)
      end

      it "lists the most viewed posts of the day first, newest post first on ties" do
        low = create(:post_daily_view, viewed_on: today, view_count: 5)
        high = create(:post_daily_view, viewed_on: today, view_count: 50)
        tied = create(:post_daily_view, viewed_on: today, view_count: 5)

        get post_daily_views_path(format: :json)

        expect(response.parsed_body.pluck("post_id")).to eq([high.post_id, tied.post_id, low.post_id])
      end

      it "returns only the expected JSON fields" do
        create(:post_daily_view, viewed_on: today)
        get post_daily_views_path(format: :json)
        expect(response.parsed_body.first.keys).to contain_exactly("post_id", "viewed_on", "view_count")
      end

      it "returns only the requested day" do
        wanted = create(:post_daily_view, viewed_on: today - 1)
        create(:post_daily_view, viewed_on: today)

        get post_daily_views_path(format: :json, day: (today - 1).to_s)

        expect(response.parsed_body.pluck("post_id")).to eq([wanted.post_id])
      end

      it "falls back to today for an invalid day" do
        current = create(:post_daily_view, viewed_on: today)
        create(:post_daily_view, viewed_on: today - 1)

        get post_daily_views_path(format: :json, day: "not-a-day")

        expect(response.parsed_body.pluck("post_id")).to eq([current.post_id])
      end

      it "shows the nearest day we keep for days outside that range" do
        kept = create(:post_daily_view, viewed_on: oldest)

        get post_daily_views_path(format: :json, day: (oldest - 30).to_s)
        expect(response.parsed_body.pluck("post_id")).to eq([kept.post_id])

        get post_daily_views_path(format: :json, day: (today + 30).to_s)
        expect(response.parsed_body).to eq([])
      end

      it "only links to days that exist" do
        get post_daily_views_path
        expect(response.body).not_to include("day=#{today + 1}")

        get post_daily_views_path(day: oldest.to_s)
        expect(response.body).not_to include("day=#{oldest - 1}")
        expect(response.body).to include("day=#{oldest + 1}")
      end

      it "paginates" do
        create_list(:post_daily_view, 3, viewed_on: today)
        get post_daily_views_path(format: :json, limit: 2, page: 2)
        expect(response.parsed_body.size).to eq(1)
      end
    end
  end
end
