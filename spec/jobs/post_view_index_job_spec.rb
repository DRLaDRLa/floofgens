# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewIndexJob do
  before do
    allow(Post.document_store).to receive(:import)
  end

  it "runs on the low priority queue and never overlaps itself" do
    expect(described_class.get_sidekiq_options).to include("queue" => "low_prio", "lock" => :until_executed)
  end

  it "enqueues reindexing of changed posts, even when counting is disabled" do
    allow(PostView).to receive(:enabled?).and_return(false)
    PostViewCount.create!(post_id: 10, total_views: 1, daily_views: 1, daily_on: PostView.today, index_dirty: true)

    described_class.new.perform

    expect(Post.document_store).to have_received(:import).with(query: { id: [10] })
    expect(PostViewCount.find_by!(post_id: 10).index_dirty).to be(false)
  end

  context "when indexing is disabled" do
    before { allow(PostView).to receive(:index_enabled?).and_return(false) }

    it "enqueues nothing and leaves the rows marked for when it is turned back on" do
      PostViewCount.create!(post_id: 10, total_views: 1, daily_views: 1, daily_on: PostView.today, index_dirty: true)
      allow(BulkIndexUpdateJob).to receive(:perform_async)

      described_class.new.perform

      expect(Post.document_store).not_to have_received(:import)
      expect(PostViewCount.find_by!(post_id: 10).index_dirty).to be(true)
    end
  end
end
