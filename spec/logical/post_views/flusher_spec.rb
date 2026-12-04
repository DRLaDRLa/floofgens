# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViews::Flusher do
  subject(:flusher) { described_class.new(counter: counter) }

  let(:counter) { instance_double(PostViews::Counter) }
  let(:day) { Date.new(2026, 12, 1) }
  let(:next_day) { day + 1 }

  def flush(estimates, date: day)
    allow(counter).to receive(:drain_dirty).and_return(estimates.keys, [])
    allow(counter).to receive(:estimates).and_return(estimates)
    flusher.run(date)
  end

  def stat(id) = PostViewStat.find(id)

  it "creates the ledger row and stats on the first flush" do
    flush({ 10 => 3 })
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).views_count).to eq(3)
    expect(stat(10)).to have_attributes(total_views: 3, daily_views: 3, daily_on: day, index_dirty: true)
  end

  it "only adds the difference when re-flushed" do
    flush({ 10 => 3 })
    flush({ 10 => 3 })
    flush({ 10 => 5 })
    expect(stat(10)).to have_attributes(total_views: 5, daily_views: 5)
  end

  it "never decreases counts when an HLL was evicted and restarted" do
    flush({ 10 => 5 })
    flush({ 10 => 1 })
    expect(stat(10)).to have_attributes(total_views: 5, daily_views: 5)
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).views_count).to eq(5)
  end

  it "ignores missing/empty HLLs" do
    flush({ 10 => 0 })
    expect(PostViewStat.where(post_id: 10)).to be_empty
  end

  it "accumulates the total across days and replaces the daily value" do
    flush({ 10 => 4 })
    flush({ 10 => 2 }, date: next_day)
    expect(stat(10)).to have_attributes(total_views: 6, daily_views: 2, daily_on: next_day)
  end

  it "adds a late flush of yesterday to the total without touching today's daily count" do
    flush({ 10 => 5 })
    flush({ 10 => 2 }, date: next_day)
    flush({ 10 => 7 }) # late flush of `day`: +2 on top of the 5 already counted
    expect(stat(10)).to have_attributes(total_views: 9, daily_views: 2, daily_on: next_day)
  end

  describe "#enqueue_index_updates!" do
    it "claims dirty rows, clears the flag and enqueues a reindex through the normal job" do
      flush({ 10 => 1, 11 => 1 })
      expect(BulkIndexUpdateJob).to receive(:perform_async).with("Post", contain_exactly(10, 11))

      flusher.enqueue_index_updates!

      expect(PostViewStat.where(index_dirty: true)).to be_empty
    end
  end

  describe "#prune!" do
    it "removes ledger rows past the retention window only" do
      PostDailyView.create!(post_id: 1, viewed_on: day - PostViews::LEDGER_RETENTION_DAYS - 1, views_count: 1)
      PostDailyView.create!(post_id: 2, viewed_on: day, views_count: 1)
      flusher.prune!(day)
      expect(PostDailyView.pluck(:post_id)).to eq([2])
    end
  end
end

RSpec.describe PostViewStat do
  let(:today) { Date.new(2026, 12, 2) }

  before { described_class.create!(post_id: 1, total_views: 10, daily_views: 4, daily_on: daily_on) }

  describe ".value_for" do
    context "when the stored day is today" do
      let(:daily_on) { today }

      it { expect(described_class.value_for(1, today: today)).to eq([10, 4]) }
    end

    context "when the stored day has passed" do
      let(:daily_on) { today - 1 }

      it "reports 0 views today" do
        expect(described_class.value_for(1, today: today)).to eq([10, 0])
      end
    end

    it "is all zeros for a post that was never viewed" do
      expect(described_class.value_for(999, today: today)).to eq([0, 0])
    end
  end

  describe ".total_for / .totals_for" do
    let(:daily_on) { today }

    it "return totals only" do
      expect(described_class.total_for(1)).to eq(10)
      expect(described_class.total_for(999)).to eq(0)
      expect(described_class.totals_for([1, 999])).to eq({ 1 => 10 })
    end
  end
end
