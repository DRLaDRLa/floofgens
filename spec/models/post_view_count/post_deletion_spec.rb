# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                  PostViewCount when its post is deleted                     #
# --------------------------------------------------------------------------- #
#
# The post_view_counts.post_id foreign key is ON DELETE CASCADE, so expunging a
# post removes its row. Soft-deleting a post (Post#delete!) keeps it.

RSpec.describe PostViewCount do
  include_context "as admin"

  let!(:top)    { create(:post_view_count, total_views: 100, daily_views: 4, daily_on: PostView.today) }
  let!(:middle) { create(:post_view_count, total_views: 50) }
  let!(:bottom) { create(:post_view_count, total_views: 10) }

  describe "when the post is expunged" do
    it "removes the row, and only that one" do
      expect { top.post.expunge! }.to change { described_class.exists?(top.id) }.from(true).to(false)
      expect(described_class.pluck(:id)).to contain_exactly(middle.id, bottom.id)
    end

    it "leaves nothing to rank for the post" do
      top.post.expunge!
      expect(described_class.for_post_ranked(top.post_id)).to be_empty
    end

    it "moves the posts below it up a rank" do
      before_ranks = [middle, bottom].map { |count| described_class.for_post_ranked(count.post_id).sole.rank }
      expect(before_ranks).to eq([2, 3])

      top.post.expunge!

      after_ranks = [middle, bottom].map { |count| described_class.for_post_ranked(count.post_id).sole.rank }
      expect(after_ranks).to eq([1, 2])
    end

    it "does not change the rank of the posts above it" do
      bottom.post.expunge!
      expect(described_class.for_post_ranked(top.post_id).sole.rank).to eq(1)
      expect(described_class.for_post_ranked(middle.post_id).sole.rank).to eq(2)
    end

    it "no longer matches a search for the post" do
      top.post.expunge!
      expect(described_class.search(post_id: top.post_id.to_s)).to be_empty
    end

    it "reports no views for the post anymore" do
      post_id = top.post_id
      top.post.expunge!

      expect(described_class.total_for(post_id)).to eq(0)
      expect(described_class.value_for(post_id)).to eq([0, 0])
      expect(described_class.totals_for([post_id, middle.post_id])).to eq({ middle.post_id => 50 })
    end

    it "is no longer claimed for reindexing" do
      top.update!(index_dirty: true)
      post_id = top.post_id
      top.post.expunge!

      expect(described_class.claim_dirty!(10)).not_to include(post_id)
    end
  end

  describe "when the post is soft-deleted" do
    it "keeps the row, its views and its rank" do
      top.post.delete!("Test deletion reason")

      expect(described_class.exists?(top.id)).to be(true)
      expect(described_class.total_for(top.post_id)).to eq(100)
      expect(described_class.for_post_ranked(top.post_id).sole.rank).to eq(1)
    end
  end
end
