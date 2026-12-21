# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                           PostDailyView Scopes                              #
# --------------------------------------------------------------------------- #
#
# All fixtures use fixed dates so the ranking is deterministic regardless of
# when the test suite runs.

RSpec.describe PostDailyView do
  include_context "as member"

  # -------------------------------------------------------------------------
  # .for_day_and_post_ranked
  # -------------------------------------------------------------------------
  describe ".for_day_and_post_ranked" do
    let(:target_day) { Date.new(2026, 3, 1) }

    let!(:top)      { create(:post_daily_view, viewed_on: target_day, view_count: 100) }
    let!(:tied_a)   { create(:post_daily_view, viewed_on: target_day, view_count: 50) }
    let!(:tied_b)   { create(:post_daily_view, viewed_on: target_day, view_count: 50) }
    let!(:last_one) { create(:post_daily_view, viewed_on: target_day, view_count: 10) }
    # Other days must never count towards the rank, however popular they are.
    let!(:other_day) { create(:post_daily_view, viewed_on: target_day + 1, view_count: 999) }

    it "returns only the row of the given post on the given day" do
      result = PostDailyView.for_day_and_post_ranked(target_day, top.post_id)
      expect(result.map(&:post_id)).to eq([top.post_id])
    end

    it "returns nothing when the post has no views on that day" do
      expect(PostDailyView.for_day_and_post_ranked(target_day, other_day.post_id)).to be_empty
      expect(PostDailyView.for_day_and_post_ranked(target_day + 2, top.post_id)).to be_empty
    end

    it "returns nothing for an unknown post" do
      expect(PostDailyView.for_day_and_post_ranked(target_day, 0)).to be_empty
    end

    it "ranks every post the same way as the full daily listing" do
      listing = PostDailyView.where(viewed_on: target_day).order(view_count: :desc, post_id: :desc).pluck(:post_id)
      expected = listing.each_with_index.to_h { |post_id, index| [post_id, index + 1] }
      actual = expected.keys.index_with { |post_id| PostDailyView.for_day_and_post_ranked(target_day, post_id).sole.rank }

      expect(actual).to eq(expected)
    end

    it "ranks highest view count first, newest post first on ties" do
      ranks = [top, tied_b, tied_a, last_one].map { |view| PostDailyView.for_day_and_post_ranked(target_day, view.post_id).sole.rank }
      expect(ranks).to eq([1, 2, 3, 4])
    end

    it "ignores views from other days" do
      expect(PostDailyView.for_day_and_post_ranked(target_day, top.post_id).sole.rank).to eq(1)
      expect(PostDailyView.for_day_and_post_ranked(target_day + 1, other_day.post_id).sole.rank).to eq(1)
    end

    it "keeps the columns of the daily view" do
      result = PostDailyView.for_day_and_post_ranked(target_day, tied_a.post_id).sole
      expect(result).to have_attributes(id: tied_a.id, post_id: tied_a.post_id, viewed_on: target_day, view_count: 50)
    end

    it "accepts the post id and the day as they come from the request" do
      result = PostDailyView.for_day_and_post_ranked(Time.zone.parse("2026-03-01 12:00"), tied_a.post_id.to_s)
      expect(result.sole.rank).to eq(3)
    end

    it "stops counting once the maximum rank is reached" do
      allow(PostView).to receive(:max_rank).and_return(2)

      # 3 posts rank higher than last_one, but counting stops at 2 so its rank is capped at max_rank + 1.
      expect(PostDailyView.for_day_and_post_ranked(target_day, last_one.post_id).sole.rank).to eq(3)
      # Posts that are within the maximum rank still get their exact rank.
      expect(PostDailyView.for_day_and_post_ranked(target_day, top.post_id).sole.rank).to eq(1)
    end

    it "can be searched and paginated further" do
      result = PostDailyView.for_day_and_post_ranked(target_day, top.post_id).search(post_id: top.post_id.to_s)
      expect(result.sole.rank).to eq(1)

      result = PostDailyView.for_day_and_post_ranked(target_day, top.post_id).search(post_id: tied_a.post_id.to_s)
      expect(result).to be_empty
    end
  end

  # -------------------------------------------------------------------------
  # .for_day_ranked
  # -------------------------------------------------------------------------
  describe ".for_day_ranked" do
    let(:target_day) { Date.new(2026, 3, 1) }

    let!(:top)      { create(:post_daily_view, viewed_on: target_day, view_count: 100) }
    let!(:tied_a)   { create(:post_daily_view, viewed_on: target_day, view_count: 50) }
    let!(:tied_b)   { create(:post_daily_view, viewed_on: target_day, view_count: 50) }
    let!(:last_one) { create(:post_daily_view, viewed_on: target_day, view_count: 10) }
    # Other days must never show up, nor count towards the rank.
    let!(:other_day) { create(:post_daily_view, viewed_on: target_day + 1, view_count: 999) }

    def ranks(relation)
      relation.to_h { |view| [view.post_id, view.rank] }
    end

    it "returns every row of the day, and nothing from other days" do
      result = PostDailyView.for_day_ranked(target_day)
      expect(result.map(&:id)).to contain_exactly(top.id, tied_a.id, tied_b.id, last_one.id)
    end

    it "returns nothing for a day without views" do
      expect(PostDailyView.for_day_ranked(target_day - 1)).to be_empty
    end

    it "ranks highest view count first, newest post first on ties" do
      expect(ranks(PostDailyView.for_day_ranked(target_day))).to eq(
        top.post_id => 1, tied_b.post_id => 2, tied_a.post_id => 3, last_one.post_id => 4,
      )
    end

    it "ranks every post the same way as the full daily listing" do
      listing = PostDailyView.where(viewed_on: target_day).order(view_count: :desc, post_id: :desc).pluck(:post_id)
      expected = listing.each_with_index.to_h { |post_id, index| [post_id, index + 1] }

      expect(ranks(PostDailyView.for_day_ranked(target_day))).to eq(expected)
    end

    it "agrees with the rank of a single post" do
      by_day = ranks(PostDailyView.for_day_ranked(target_day))
      by_post = by_day.keys.index_with { |post_id| PostDailyView.for_day_and_post_ranked(target_day, post_id).sole.rank }

      expect(by_day).to eq(by_post)
    end

    it "ranks each day on its own" do
      expect(ranks(PostDailyView.for_day_ranked(target_day + 1))).to eq(other_day.post_id => 1)
    end

    it "keeps the columns of the daily view" do
      result = PostDailyView.for_day_ranked(target_day).find { |view| view.id == tied_a.id }
      expect(result).to have_attributes(post_id: tied_a.post_id, viewed_on: target_day, view_count: 50)
    end

    it "accepts the day as it comes from the request" do
      result = PostDailyView.for_day_ranked(Time.zone.parse("2026-03-01 12:00"))
      expect(result.size).to eq(4)
    end

    it "gives every row beyond the maximum rank the same rank, one past it" do
      allow(PostView).to receive(:max_rank).and_return(2)

      expect(ranks(PostDailyView.for_day_ranked(target_day))).to eq(
        top.post_id => 1, tied_b.post_id => 2, tied_a.post_id => 3, last_one.post_id => 3,
      )
    end

    it "is ordered by rank once searched" do
      expect(PostDailyView.for_day_ranked(target_day).search({}).map(&:rank)).to eq([1, 2, 3, 4])
    end

    it "keeps the overall rank when searched for a post" do
      result = PostDailyView.for_day_ranked(target_day).search(post_id: last_one.post_id.to_s)
      expect(result.sole.rank).to eq(4)
    end

    it "keeps the overall ranks when paginated" do
      result = PostDailyView.for_day_ranked(target_day).search({}).offset(2).limit(2)
      expect(result.map(&:post_id)).to eq([tied_a.post_id, last_one.post_id])
      expect(result.map(&:rank)).to eq([3, 4])
    end
  end
end
