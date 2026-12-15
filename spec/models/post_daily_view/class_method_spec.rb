# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                         PostDailyView Class Methods                         #
# --------------------------------------------------------------------------- #

RSpec.describe PostDailyView do
  include_context "as member"

  describe "#prune!" do
    let(:day) { Date.new(2026, 12, 1) }

    it "removes daily views with less than the minimum count older than the current day" do
      (1..8).each do |post_id|
        create(:post, id: post_id)
      end
      create(:post_daily_view, post_id: 1, viewed_on: day - 2, view_count: 2)
      create(:post_daily_view, post_id: 2, viewed_on: day - 2, view_count: 10)
      create(:post_daily_view, post_id: 3, viewed_on: day - 1, view_count: 12)
      create(:post_daily_view, post_id: 4, viewed_on: day - 1, view_count: 5)
      create(:post_daily_view, post_id: 5, viewed_on: day, view_count: 1)
      create(:post_daily_view, post_id: 6, viewed_on: day, view_count: 32)
      create(:post_daily_view, post_id: 7, viewed_on: day + 1, view_count: 3)
      create(:post_daily_view, post_id: 8, viewed_on: day + 1, view_count: 43)
      travel_to(day) do
        PostDailyView.prune!(min_count: 10)
      end
      expect(PostDailyView.pluck(:post_id)).to eq([2, 3, 5, 6, 7, 8])
    end
  end
end
