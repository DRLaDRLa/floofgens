# frozen_string_literal: true

require "rails_helper"

# --------------------------------------------------------------------------- #
#                        PostViewStat Class Methods                           #
# --------------------------------------------------------------------------- #

RSpec.describe PostViewStat do
  let(:today) { Date.new(2026, 12, 2) }

  describe ".value_for" do
    context "when the stored day is today" do
      before { described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: today) }

      it { expect(described_class.value_for(1, today: today)).to eq([10, 4]) }
    end

    context "when the stored day has passed" do
      before { described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: today - 1) }

      it "reports 0 views today" do
        expect(described_class.value_for(1, today: today)).to eq([10, 0])
      end
    end

    it "is all zeros for a post that was never viewed" do
      expect(described_class.value_for(999, today: today)).to eq([0, 0])
    end
  end

  describe ".total_for / .totals_for" do
    before { described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: today) }

    it "return totals only" do
      expect(described_class.total_for(1)).to eq(10)
      expect(described_class.total_for(999)).to eq(0)
      expect(described_class.totals_for([1, 999])).to eq({ 1 => 10 })
    end
  end
end
