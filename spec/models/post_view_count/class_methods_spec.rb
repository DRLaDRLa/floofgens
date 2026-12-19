# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                        PostViewCount Class Methods                           #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewCount do
  include_context "as member"

  let(:today) { Date.new(2026, 12, 2) }

  describe ".value_for" do
    before do
      create(:post, id: 1)
      described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: today)
    end

    context "when the stored day is today" do
      it do
        travel_to(today) { expect(described_class.value_for(1)).to eq([10, 4]) }
      end
    end

    context "when the stored day has passed" do
      it "now reports 0 views" do
        travel_to(today + 1) { expect(described_class.value_for(1)).to eq([10, 0]) }
      end
    end

    it "is all zeros for a post that was never viewed" do
      travel_to(today) { expect(described_class.value_for(999)).to eq([0, 0]) }
    end
  end

  describe ".total_for / .totals_for" do
    before do
      create(:post, id: 1)
      described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: today)
    end

    it "return totals only" do
      expect(described_class.total_for(1)).to eq(10)
      expect(described_class.total_for(999)).to eq(0)
      expect(described_class.totals_for([1, 999])).to eq({ 1 => 10 })
    end
  end

  describe ".totals_for" do
    it "is empty for no posts, without querying" do
      expect(described_class.totals_for([])).to eq({})
    end

    it "only includes the posts that have a row" do
      a = create(:post_view_count, total_views: 3)
      b = create(:post_view_count, total_views: 8)
      create(:post_view_count, total_views: 99)

      expect(described_class.totals_for([a.post_id, b.post_id, 0])).to eq({ a.post_id => 3, b.post_id => 8 })
    end
  end

  describe ".claim_dirty!" do
    # Created in this order, so the post ids ascend: dirty_early < clean < dirty_late.
    let!(:dirty_early) { create(:post_view_count, index_dirty: true) }
    let!(:clean)       { create(:post_view_count, index_dirty: false) }
    let!(:dirty_late)  { create(:post_view_count, index_dirty: true) }

    it "returns the ids of the dirty rows" do
      expect(described_class.claim_dirty!(10)).to contain_exactly(dirty_early.post_id, dirty_late.post_id)
    end

    it "clears the flag of the rows it claims, and only theirs" do
      described_class.claim_dirty!(10)

      expect(described_class.where(index_dirty: true)).to be_empty
      expect(described_class.find(clean.id).index_dirty).to be(false)
    end

    it "claims the lowest post ids first when limited" do
      expect(described_class.claim_dirty!(1)).to eq([dirty_early.post_id])
      expect(described_class.where(index_dirty: true).pluck(:post_id)).to eq([dirty_late.post_id])
    end

    it "returns nothing once everything has been claimed" do
      described_class.claim_dirty!(10)
      expect(described_class.claim_dirty!(10)).to eq([])
    end

    it "rejects a limit that isn't a number" do
      expect { described_class.claim_dirty!("1; DROP TABLE posts") }.to raise_error(ArgumentError)
    end
  end
end
