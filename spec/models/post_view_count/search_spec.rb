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

  # -------------------------------------------------------------------------
  # post_tags_match param
  # -------------------------------------------------------------------------
  describe "post_tags_match param" do
    def count_for(tags, total)
      create(:post_view_count, post: create(:post, tag_string: tags), total_views: total)
    end

    let!(:red)   { count_for("viewtag_red viewtag_round", 5) }
    let!(:blue)  { count_for("viewtag_blue viewtag_round", 20) }
    let!(:green) { count_for("viewtag_green", 10) }

    it "returns the view counts of every post having the tag, most viewed first" do
      expect(PostViewCount.search(post_tags_match: "viewtag_round").to_a).to eq([blue, red])
    end

    it "requires all the tags" do
      expect(PostViewCount.search(post_tags_match: "viewtag_round viewtag_red")).to contain_exactly(red)
    end

    it "supports excluding tags" do
      expect(PostViewCount.search(post_tags_match: "viewtag_round -viewtag_red")).to contain_exactly(blue)
    end

    it "supports alternatives" do
      expect(PostViewCount.search(post_tags_match: "~viewtag_red ~viewtag_green").to_a).to eq([green, red])
    end

    it "returns nothing when no post has the tag" do
      expect(PostViewCount.search(post_tags_match: "viewtag_missing")).to be_empty
    end

    it "returns all view counts when blank" do
      expect(PostViewCount.search(post_tags_match: "").size).to eq(PostViewCount.count)
    end

    it "only returns the view counts of the posts matching" do
      result = PostViewCount.search(post_tags_match: "viewtag_green")
      expect(result).to contain_exactly(green)
      expect(result).not_to include(low, high, tied)
    end

    it "can be combined with a post id" do
      expect(PostViewCount.search(post_tags_match: "viewtag_round", post_id: red.post_id.to_s)).to contain_exactly(red)
      expect(PostViewCount.search(post_tags_match: "viewtag_green", post_id: red.post_id.to_s)).to be_empty
    end

    it "keeps matching a soft-deleted post" do
      green.post.update_columns(is_deleted: true)
      expect(PostViewCount.search(post_tags_match: "viewtag_green")).to contain_exactly(green)
    end
  end
end
