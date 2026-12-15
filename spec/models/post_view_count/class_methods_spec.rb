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
end
