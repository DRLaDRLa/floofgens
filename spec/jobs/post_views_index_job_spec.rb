# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewsIndexJob do
  it "runs on the low priority queue and never overlaps itself" do
    expect(described_class.get_sidekiq_options).to include("queue" => "low_prio", "lock" => :until_executed)
  end

  it "enqueues reindexing of changed posts, even when counting is disabled" do
    allow(PostViews).to receive(:enabled?).and_return(false)
    PostViewStat.create!(post_id: 10, total_views: 1, daily_views: 1, daily_on: PostViews.today, index_dirty: true)

    allow(BulkIndexUpdateJob).to receive(:perform_async)

    described_class.new.perform

    expect(BulkIndexUpdateJob).to have_received(:perform_async).with("Post", [10])
    expect(PostViewStat.find(10).index_dirty).to be(false)
  end

  context "when indexing is disabled" do
    before { allow(PostViews).to receive(:index_enabled?).and_return(false) }

    it "enqueues nothing and leaves the rows marked for when it is turned back on" do
      PostViewStat.create!(post_id: 10, total_views: 1, daily_views: 1, daily_on: PostViews.today, index_dirty: true)
      allow(BulkIndexUpdateJob).to receive(:perform_async)

      described_class.new.perform

      expect(BulkIndexUpdateJob).not_to have_received(:perform_async)
      expect(PostViewStat.find(10).index_dirty).to be(true)
    end
  end
end
