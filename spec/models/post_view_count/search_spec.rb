# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                           PostViewCount .search                             #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewCount do
  include_context "as member"

  let!(:low)  { create(:post_view_count, total_views: 5) }
  let!(:high) { create(:post_view_count, total_views: 50) }
  let!(:tied) { create(:post_view_count, total_views: 5) }

  # -------------------------------------------------------------------------
  # post_id param
  # -------------------------------------------------------------------------
  describe "post_id param" do
    it "returns only the view count of that post" do
      expect(PostViewCount.search(post_id: high.post_id.to_s)).to contain_exactly(high)
    end

    it "accepts an integer" do
      expect(PostViewCount.search(post_id: high.post_id)).to contain_exactly(high)
    end

    it "returns nothing for a post without views" do
      expect(PostViewCount.search(post_id: "0")).to be_empty
    end

    it "does not support lists of ids" do
      result = PostViewCount.search(post_id: "#{high.post_id},#{low.post_id}")
      expect(result).to contain_exactly(high)
    end

    it "returns all view counts when blank" do
      expect(PostViewCount.search(post_id: "")).to contain_exactly(low, high, tied)
      expect(PostViewCount.search({})).to contain_exactly(low, high, tied)
    end
  end

  # -------------------------------------------------------------------------
  # ordering
  # -------------------------------------------------------------------------
  describe "ordering" do
    it "orders by total views descending, newest post first on ties" do
      expect(PostViewCount.search({}).to_a).to eq([high, tied, low])
    end
  end
end
