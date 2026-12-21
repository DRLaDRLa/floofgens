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

  # -------------------------------------------------------------------------
  # .ranked
  # -------------------------------------------------------------------------
  describe ".ranked" do
    let!(:top)      { create(:post_view_count, total_views: 100) }
    let!(:tied_a)   { create(:post_view_count, total_views: 50) }
    let!(:tied_b)   { create(:post_view_count, total_views: 50) }
    let!(:last_one) { create(:post_view_count, total_views: 10) }

    def ranks(relation)
      relation.to_h { |count| [count.post_id, count.rank] }
    end

    it "returns every row" do
      expect(PostViewCount.ranked.map(&:id)).to contain_exactly(top.id, tied_a.id, tied_b.id, last_one.id)
    end

    it "returns nothing without any views" do
      PostViewCount.delete_all
      expect(PostViewCount.ranked).to be_empty
    end

    it "ranks highest total first, newest post first on ties" do
      expect(ranks(PostViewCount.ranked)).to eq(
        top.post_id => 1, tied_b.post_id => 2, tied_a.post_id => 3, last_one.post_id => 4,
      )
    end

    it "ranks every post the same way as the full listing" do
      listing = PostViewCount.order(total_views: :desc, post_id: :desc).pluck(:post_id)
      expected = listing.each_with_index.to_h { |post_id, index| [post_id, index + 1] }

      expect(ranks(PostViewCount.ranked)).to eq(expected)
    end

    it "agrees with the rank of a single post" do
      all_ranks = ranks(PostViewCount.ranked)
      by_post = all_ranks.keys.index_with { |post_id| PostViewCount.for_post_ranked(post_id).sole.rank }

      expect(all_ranks).to eq(by_post)
    end

    it "keeps the columns of the view count" do
      result = PostViewCount.ranked.find { |count| count.id == tied_a.id }
      expect(result).to have_attributes(post_id: tied_a.post_id, total_views: 50)
    end

    it "gives every row beyond the maximum rank the same rank, one past it" do
      allow(PostView).to receive(:max_rank).and_return(2)

      expect(ranks(PostViewCount.ranked)).to eq(
        top.post_id => 1, tied_b.post_id => 2, tied_a.post_id => 3, last_one.post_id => 3,
      )
    end

    it "is ordered by rank once searched" do
      expect(PostViewCount.ranked.search({}).map(&:rank)).to eq([1, 2, 3, 4])
    end

    it "keeps the overall rank when searched for a post" do
      expect(PostViewCount.ranked.search(post_id: last_one.post_id.to_s).sole.rank).to eq(4)
    end

    it "keeps the overall ranks when paginated" do
      result = PostViewCount.ranked.search({}).offset(2).limit(2)
      expect(result.map(&:post_id)).to eq([tied_a.post_id, last_one.post_id])
      expect(result.map(&:rank)).to eq([3, 4])
    end
  end
end
