# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                           PostViewCount Scopes                              #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewCount do
  include_context "as member"

  # -------------------------------------------------------------------------
  # .for_post_ranked
  # -------------------------------------------------------------------------
  describe ".for_post_ranked" do
    let!(:top)      { create(:post_view_count, total_views: 100) }
    let!(:tied_a)   { create(:post_view_count, total_views: 50) }
    let!(:tied_b)   { create(:post_view_count, total_views: 50) }
    let!(:last_one) { create(:post_view_count, total_views: 10) }

    it "returns only the row of the given post" do
      result = PostViewCount.for_post_ranked(tied_a.post_id)
      expect(result.map(&:post_id)).to eq([tied_a.post_id])
    end

    it "returns nothing for a post that was never viewed" do
      expect(PostViewCount.for_post_ranked(0)).to be_empty
    end

    it "ranks every post the same way as the full listing" do
      listing = PostViewCount.order(total_views: :desc, post_id: :desc).pluck(:post_id)
      expected = listing.each_with_index.to_h { |post_id, index| [post_id, index + 1] }
      actual = expected.keys.index_with { |post_id| PostViewCount.for_post_ranked(post_id).sole.rank }

      expect(actual).to eq(expected)
    end

    it "ranks highest total first, newest post first on ties" do
      ranks = [top, tied_b, tied_a, last_one].map { |count| PostViewCount.for_post_ranked(count.post_id).sole.rank }
      expect(ranks).to eq([1, 2, 3, 4])
    end

    it "keeps the columns of the view count" do
      result = PostViewCount.for_post_ranked(tied_a.post_id).sole
      expect(result).to have_attributes(id: tied_a.id, post_id: tied_a.post_id, total_views: 50)
    end

    it "accepts the post id as it comes from the request" do
      expect(PostViewCount.for_post_ranked(tied_a.post_id.to_s).sole.rank).to eq(3)
    end

    it "stops counting once the maximum rank is reached" do
      allow(PostView).to receive(:max_rank).and_return(2)

      # 3 posts rank higher than last_one, but counting stops at 2 so its rank is capped at max_rank + 1.
      expect(PostViewCount.for_post_ranked(last_one.post_id).sole.rank).to eq(3)
      # Posts that are within the maximum rank still get their exact rank.
      expect(PostViewCount.for_post_ranked(top.post_id).sole.rank).to eq(1)
    end

    it "can be searched further" do
      expect(PostViewCount.for_post_ranked(top.post_id).search(post_id: top.post_id.to_s).sole.rank).to eq(1)
      expect(PostViewCount.for_post_ranked(top.post_id).search(post_id: tied_a.post_id.to_s)).to be_empty
    end
  end
end
