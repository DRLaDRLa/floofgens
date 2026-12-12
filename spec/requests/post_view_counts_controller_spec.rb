# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewCountsController do
  let(:staff) { create(:staff_user) }
  let(:user)  { create(:member_user) }

  describe "GET /post_view_counts" do
    context "as anonymous" do
      it "redirects to the login page" do
        get post_view_counts_path
        expect(response).to redirect_to(new_session_path(url: post_view_counts_path))
      end
    end

    context "as a member" do
      it "is forbidden" do
        sign_in_as user
        get post_view_counts_path
        expect(response).to have_http_status(:forbidden)
      end
    end

    context "as staff" do
      before { sign_in_as staff }

      it "renders successfully when nothing has been viewed" do
        get post_view_counts_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("No views have been counted yet.")
      end

      it "lists posts with their rank and view count" do
        stat = create(:post_view_count, total_views: 1234)
        get post_view_counts_path
        expect(response).to have_http_status(:ok)
        expect(response.body).to include("post ##{stat.post_id}", "1,234")
      end

      it "links to the daily listing" do
        get post_view_counts_path
        expect(response.body).to include(post_daily_views_path)
      end

      it "lists the most viewed posts first, newest post first on ties" do
        low = create(:post_view_count, total_views: 5)
        high = create(:post_view_count, total_views: 50)
        tied = create(:post_view_count, total_views: 5)

        get post_view_counts_path(format: :json)

        expect(response.parsed_body.pluck("post_id")).to eq([high.post_id, tied.post_id, low.post_id])
      end

      it "returns only the expected JSON fields" do
        create(:post_view_count)
        get post_view_counts_path(format: :json)
        expect(response.parsed_body.first.keys).to contain_exactly("post_id", "total_views", "index_dirty")
      end

      it "paginates" do
        create_list(:post_view_count, 3)
        get post_view_counts_path(format: :json, limit: 2, page: 2)
        expect(response.parsed_body.size).to eq(1)
      end
    end
  end
end
