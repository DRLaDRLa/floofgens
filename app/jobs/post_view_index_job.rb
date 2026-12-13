# frozen_string_literal: true

# Queue a reindex through the normal BulkIndexUpdateJob for posts which have dirty view counts.
# Low priority since it's just for search.
class PostViewIndexJob < ApplicationJob
  sidekiq_options queue: "low_prio", retry: 0, lock: :until_executed, lock_ttl: 10.minutes.to_i

  def perform
    return unless PostView.index_enabled?

    ApplicationRecord.without_timeout do
      PostView::Flusher.enqueue_index_updates!
    end
  end
end
