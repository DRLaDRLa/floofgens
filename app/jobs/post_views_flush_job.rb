# frozen_string_literal: true

# Move the view counters from Redis into PostgreSQL.
# Priority can't be too low because Redis keys eventually expire at the end of the day.
class PostViewsFlushJob < ApplicationJob
  sidekiq_options queue: "default", retry: 0, lock: :until_executed, lock_ttl: 10.minutes.to_i

  def perform
    return unless PostViews.enabled?

    now = Time.now.utc
    today = now.to_date
    yesterday = today - 1

    ApplicationRecord.without_timeout do
      # Make sure yesterday's keys are flushed while they're still live
      PostViews::Flusher.run(yesterday) if now.to_i < PostViews.day_expiry(yesterday)
      PostViews::Flusher.run(today)
    end
  end
end
