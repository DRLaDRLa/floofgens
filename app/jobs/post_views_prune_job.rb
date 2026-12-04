# frozen_string_literal: true

# Delete old daily view records
class PostViewsPruneJob < ApplicationJob
  sidekiq_options queue: "low_prio", retry: 0, lock: :until_executed, lock_ttl: 1.hour.to_i

  def perform
    ApplicationRecord.without_timeout do
      PostDailyView.prune!
    end
  end
end
