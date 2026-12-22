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

  # -------------------------------------------------------------------------
  # post_tags_match param
  # -------------------------------------------------------------------------
  describe "post_tags_match param" do
    def view_for(tags, count)
      create(:post_daily_view, post: create(:post, tag_string: tags), viewed_on: day, view_count: count)
    end

    let!(:red)   { view_for("viewtag_red viewtag_round", 5) }
    let!(:blue)  { view_for("viewtag_blue viewtag_round", 20) }
    let!(:green) { view_for("viewtag_green", 10) }

    it "returns the views of every post having the tag, most viewed first" do
      expect(PostDailyView.search(post_tags_match: "viewtag_round").to_a).to eq([blue, red])
    end

    it "requires all the tags" do
      expect(PostDailyView.search(post_tags_match: "viewtag_round viewtag_red")).to contain_exactly(red)
    end

    it "supports excluding tags" do
      result = PostDailyView.search(post_tags_match: "viewtag_round -viewtag_red")
      expect(result).to contain_exactly(blue)
    end

    it "supports alternatives" do
      result = PostDailyView.search(post_tags_match: "~viewtag_red ~viewtag_green")
      expect(result.to_a).to eq([green, red])
    end

    it "returns nothing when no post has the tag" do
      expect(PostDailyView.search(post_tags_match: "viewtag_missing")).to be_empty
    end

    it "returns all views when blank" do
      expect(PostDailyView.search(post_tags_match: "").size).to eq(PostDailyView.count)
    end

    it "only returns the views of the posts matching" do
      expect(PostDailyView.search(post_tags_match: "viewtag_green")).to contain_exactly(green)
      expect(PostDailyView.search(post_tags_match: "viewtag_green")).not_to include(low, high, tied)
    end

    it "can be combined with a post id" do
      expect(PostDailyView.search(post_tags_match: "viewtag_round", post_id: red.post_id.to_s)).to contain_exactly(red)
      expect(PostDailyView.search(post_tags_match: "viewtag_green", post_id: red.post_id.to_s)).to be_empty
    end

    it "keeps matching a soft-deleted post" do
      green.post.update_columns(is_deleted: true)
      expect(PostDailyView.search(post_tags_match: "viewtag_green")).to contain_exactly(green)
    end
  end
end
