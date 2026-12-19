# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                  PostDailyView when its post is deleted                     #
# --------------------------------------------------------------------------- #
#
# The post_daily_views.post_id foreign key is ON DELETE CASCADE, so expunging a
# post removes its rows. Soft-deleting a post (Post#delete!) keeps them.

RSpec.describe PostDailyView do
  include_context "as admin"

  let(:day) { Date.new(2026, 3, 1) }

  let!(:top)    { create(:post_daily_view, viewed_on: day, view_count: 100) }
  let!(:middle) { create(:post_daily_view, viewed_on: day, view_count: 50) }
  let!(:bottom) { create(:post_daily_view, viewed_on: day, view_count: 10) }

  describe "when the post is expunged" do
    it "removes the row" do
      expect { top.post.expunge! }.to change { described_class.exists?(top.id) }.from(true).to(false)
    end

    it "removes the rows of every day, and only those of that post" do
      other_day = create(:post_daily_view, post: top.post, viewed_on: day + 1, view_count: 7)

      top.post.expunge!

      expect(described_class.where(post_id: top.post_id)).to be_empty
      expect(described_class.exists?(other_day.id)).to be(false)
      expect(described_class.pluck(:id)).to contain_exactly(middle.id, bottom.id)
    end

    it "leaves nothing to rank for the post" do
      top.post.expunge!
      expect(described_class.for_day_and_post_ranked(day, top.post_id)).to be_empty
    end

    it "moves the posts below it up a rank" do
      before_ranks = [middle, bottom].map { |view| described_class.for_day_and_post_ranked(day, view.post_id).sole.rank }
      expect(before_ranks).to eq([2, 3])

      top.post.expunge!

      after_ranks = [middle, bottom].map { |view| described_class.for_day_and_post_ranked(day, view.post_id).sole.rank }
      expect(after_ranks).to eq([1, 2])
    end

    it "does not change the rank of the posts above it" do
      bottom.post.expunge!
      expect(described_class.for_day_and_post_ranked(day, top.post_id).sole.rank).to eq(1)
      expect(described_class.for_day_and_post_ranked(day, middle.post_id).sole.rank).to eq(2)
    end

    it "no longer matches a search for the post" do
      top.post.expunge!
      expect(described_class.search(post_id: top.post_id.to_s)).to be_empty
    end
  end

  describe "when the post is soft-deleted" do
    it "keeps the rows and their ranks" do
      top.post.delete!("Test deletion reason")

      expect(described_class.exists?(top.id)).to be(true)
      expect(described_class.for_day_and_post_ranked(day, top.post_id).sole.rank).to eq(1)
      expect(described_class.for_day_and_post_ranked(day, middle.post_id).sole.rank).to eq(2)
    end
  end
end
