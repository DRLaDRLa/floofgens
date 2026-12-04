# frozen_string_literal: true

# Runs every minute (see config/initializers/sidekiq.rb): flush Redis view counters to PostgreSQL, roll the
# and every 5 minutes reindex posts whose total changed.
class PostViewsMaintenanceJob < ApplicationJob
  sidekiq_options queue: "default", retry: 0, lock: :until_executed, lock_ttl: 10.minutes.to_i # next minute is the retry

  INDEX_EVERY_MINUTES = 5

  def perform
    return unless PostViews.enabled?

    now = Time.now.utc
    today = now.to_date

    ApplicationRecord.without_timeout do
      flusher = PostViews::Flusher.new
      flusher.run(today - 1) if now.hour * 3600 < PostViews::DAY_GRACE_SECONDS # final flush of yesterday
      flusher.run(today)
      flusher.prune!(today) if now.hour == 3 && now.min.zero?
      flusher.enqueue_index_updates! if (now.min % INDEX_EVERY_MINUTES).zero?
    end
  end
end
