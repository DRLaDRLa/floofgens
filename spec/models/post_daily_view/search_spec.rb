# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                           PostDailyView .search                             #
# --------------------------------------------------------------------------- #

RSpec.describe PostDailyView do
  include_context "as member"

  let(:day) { Date.new(2026, 1, 15) }

  let!(:low)  { create(:post_daily_view, viewed_on: day, view_count: 5) }
  let!(:high) { create(:post_daily_view, viewed_on: day, view_count: 50) }
  let!(:tied) { create(:post_daily_view, viewed_on: day, view_count: 5) }

  # -------------------------------------------------------------------------
  # post_id param
  # -------------------------------------------------------------------------
  describe "post_id param" do
    it "returns only the views of that post" do
      result = PostDailyView.search(post_id: high.post_id.to_s)
      expect(result).to contain_exactly(high)
    end

    it "accepts an integer" do
      expect(PostDailyView.search(post_id: high.post_id)).to contain_exactly(high)
    end

    it "returns nothing for a post without views" do
      expect(PostDailyView.search(post_id: "0")).to be_empty
    end

    it "does not support lists of ids" do
      result = PostDailyView.search(post_id: "#{high.post_id},#{low.post_id}")
      expect(result).to contain_exactly(high)
    end

    it "returns all views when blank" do
      expect(PostDailyView.search(post_id: "")).to contain_exactly(low, high, tied)
      expect(PostDailyView.search({})).to contain_exactly(low, high, tied)
    end
  end

  # -------------------------------------------------------------------------
  # ordering
  # -------------------------------------------------------------------------
  describe "ordering" do
    it "orders by view count descending, newest post first on ties" do
      expect(PostDailyView.search({}).to_a).to eq([high, tied, low])
    end
  end
end
