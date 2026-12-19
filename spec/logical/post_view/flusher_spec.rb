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

  def count_for(id)
    PostViewCount.find_by!(post_id: id)
  end

  it "creates the ledger row and stats on the first flush" do
    flush({ 10 => 3 })
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).view_count).to eq(3)
    expect(count_for(10)).to have_attributes(total_views: 3, daily_views: 3, daily_on: day, index_dirty: true)
  end

  it "only adds the difference when re-flushed" do
    flush({ 10 => 3 })
    flush({ 10 => 3 })
    flush({ 10 => 5 })
    expect(count_for(10)).to have_attributes(total_views: 5, daily_views: 5)
  end

  it "never decreases counts when an HLL was evicted and restarted" do
    flush({ 10 => 5 })
    flush({ 10 => 1 })
    expect(count_for(10)).to have_attributes(total_views: 5, daily_views: 5)
    expect(PostDailyView.find_by(post_id: 10, viewed_on: day).view_count).to eq(5)
  end

  it "ignores missing/empty HLLs" do
    flush({ 10 => 0 })
    expect(PostViewCount.where(post_id: 10)).to be_empty
  end

  it "accumulates the total across days and replaces the daily value" do
    flush({ 10 => 4 })
    flush({ 10 => 2 }, date: next_day)
    expect(count_for(10)).to have_attributes(total_views: 6, daily_views: 2, daily_on: next_day)
  end

  it "adds a late flush of yesterday to the total without touching today's daily count_for" do
    flush({ 10 => 5 })
    flush({ 10 => 2 }, date: next_day)
    flush({ 10 => 7 }) # late flush of `day`: +2 on top of the 5 already counted
    expect(count_for(10)).to have_attributes(total_views: 9, daily_views: 2, daily_on: next_day)
  end

  it "flushes every batch until nothing is left dirty" do
    create(:post, id: 10)
    create(:post, id: 11)
    allow(counter).to receive(:drain_dirty).and_return([10], [11], [])
    allow(counter).to receive(:estimates).and_return([3], [4])

    PostView::Flusher.run(day)

    expect(count_for(10).total_views).to eq(3)
    expect(count_for(11).total_views).to eq(4)
  end

  it "puts the batch back and re-raises when it can't be flushed" do
    create(:post, id: 10)
    allow(counter).to receive(:drain_dirty).and_return([10], [])
    allow(counter).to receive(:estimates).and_raise(StandardError, "boom")
    allow(counter).to receive(:requeue_dirty)

    expect { PostView::Flusher.run(day) }.to raise_error(StandardError, "boom")

    expect(counter).to have_received(:requeue_dirty).with(day, [10])
    expect(PostViewCount.where(post_id: 10)).to be_empty
  end

  context "when posts have been expunged" do
    include_context "as admin"

    # Like `flush`, but never creates the posts.
    def flush_existing_only(estimates, date: day)
      allow(counter).to receive(:drain_dirty).and_return(estimates.keys, [])
      allow(counter).to receive(:estimates).and_return(estimates.values)
      PostView::Flusher.run(date)
    end

    it "removes the view rows together with the post" do
      flush({ 10 => 3 })

      expect { Post.find(10).expunge! }.to change { [PostDailyView.count, PostViewCount.count] }.from([1, 1]).to([0, 0])
    end

    it "ignores the views of a post that doesn't exist" do
      flush_existing_only({ 10 => 3 })

      expect(PostDailyView.where(post_id: 10)).to be_empty
      expect(PostViewCount.where(post_id: 10)).to be_empty
    end

    it "does not bring the rows back when a late flush arrives for the expunged post" do
      flush({ 10 => 3 })
      Post.find(10).expunge!

      flush_existing_only({ 10 => 5 })

      expect(PostDailyView.where(post_id: 10)).to be_empty
      expect(PostViewCount.where(post_id: 10)).to be_empty
    end

    it "still records the other posts in the same batch" do
      create(:post, id: 11)

      flush_existing_only({ 10 => 3, 11 => 4 })

      expect(PostDailyView.pluck(:post_id)).to eq([11])
      expect(count_for(11)).to have_attributes(total_views: 4, daily_views: 4, daily_on: day)
    end

    it "does not reindex a post that was expunged after being flushed" do
      allow(Post.document_store).to receive(:import)
      flush({ 10 => 3 })
      Post.find(10).expunge!

      PostView::Flusher.index_view_counts!

      expect(Post.document_store).not_to have_received(:import)
    end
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

    it "claims at most the given number of rows" do
      flush({ 10 => 1, 11 => 1, 12 => 1 })

      PostView::Flusher.index_view_counts!(limit: 2)

      expect(Post.document_store).to have_received(:import).with(query: { id: [10, 11] })
      expect(PostViewCount.where(index_dirty: true).pluck(:post_id)).to eq([12])
    end

    it "doesn't import anything when no row is dirty" do
      flush({ 10 => 1 })
      PostView::Flusher.index_view_counts!
      PostView::Flusher.index_view_counts!

      expect(Post.document_store).to have_received(:import).once
    end

    it "marks the rows dirty again and re-raises when the import fails" do
      flush({ 10 => 1 })
      allow(Post.document_store).to receive(:import).and_raise(StandardError, "search is down")

      expect { PostView::Flusher.index_view_counts! }.to raise_error(StandardError, "search is down")

      expect(count_for(10).index_dirty).to be(true)
    end
  end
end
