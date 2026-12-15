# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostView::Flusher do
  include_context "as member"

  let(:counter) { class_double(PostView::Counter).as_stubbed_const }
  let(:day) { Date.new(2026, 12, 1) }
  let(:next_day) { day + 1 }

  def flush(estimates, date: day)
    (estimates.keys - Post.where(id: estimates.keys).pluck(:id)).each do |post_id|
      create(:post, id: post_id)
    end

    allow(counter).to receive(:drain_dirty).and_return(estimates.keys, [])
    allow(counter).to receive(:estimates).and_return(estimates.values) # parallel to the drained ids
    PostView::Flusher.run(date)
  end

  def count(id)
    PostViewCount.find_by!(post_id: id)
  end

  it "creates the ledger row and stats on the first flush" do
    flush({ 10 => 3 })
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).view_count).to eq(3)
    expect(count(10)).to have_attributes(total_views: 3, daily_views: 3, daily_on: day, index_dirty: true)
  end

  it "only adds the difference when re-flushed" do
    flush({ 10 => 3 })
    flush({ 10 => 3 })
    flush({ 10 => 5 })
    expect(count(10)).to have_attributes(total_views: 5, daily_views: 5)
  end

  it "never decreases counts when an HLL was evicted and restarted" do
    flush({ 10 => 5 })
    flush({ 10 => 1 })
    expect(count(10)).to have_attributes(total_views: 5, daily_views: 5)
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).view_count).to eq(5)
  end

  it "ignores missing/empty HLLs" do
    flush({ 10 => 0 })
    expect(PostViewCount.where(post_id: 10)).to be_empty
  end

  it "accumulates the total across days and replaces the daily value" do
    flush({ 10 => 4 })
    flush({ 10 => 2 }, date: next_day)
    expect(count(10)).to have_attributes(total_views: 6, daily_views: 2, daily_on: next_day)
  end

  it "adds a late flush of yesterday to the total without touching today's daily count" do
    flush({ 10 => 5 })
    flush({ 10 => 2 }, date: next_day)
    flush({ 10 => 7 }) # late flush of `day`: +2 on top of the 5 already counted
    expect(count(10)).to have_attributes(total_views: 9, daily_views: 2, daily_on: next_day)
  end

  describe "#index_view_counts!" do
    before do
      allow(Post.document_store).to receive(:import)
    end

    it "claims dirty rows, clears the flag and enqueues a reindex through the normal job" do
      flush({ 10 => 1, 11 => 1 })

      PostView::Flusher.index_view_counts!

      expect(Post.document_store).to have_received(:import).with(query: { id: [10, 11] })
      expect(PostViewCount.where(index_dirty: true)).to be_empty
    end
  end

  describe "#prune!" do
    it "removes ledger rows past the retention window only" do
      PostDailyView.create!(post_id: 1, viewed_on: day - PostView.ledger_retention_days - 1, view_count: 1)
      PostDailyView.create!(post_id: 2, viewed_on: day, view_count: 1)
      PostDailyView.prune!(day)
      expect(PostDailyView.pluck(:post_id)).to eq([2])
    end
  end
end
