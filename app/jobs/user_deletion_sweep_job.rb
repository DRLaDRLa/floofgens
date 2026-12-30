# frozen_string_literal: true

# Carries out self-service account deletions whose grace period has passed.
class UserDeletionSweepJob < ApplicationJob
  sidekiq_options queue: "low_prio", lock: :until_executed, lock_ttl: 1.hour.to_i

  def perform
    # Requests made just before a lockdown are likely part of the raid; they wait until it is lifted.
    return if Security::Lockdown.accounts_disabled?

    User.where(deletion_requested_at: ..UserDeletion::GRACE_PERIOD.ago).find_each { |user| process(user) }
  end

  private

  def process(user)
    deletion = UserDeletion.new(user)
    CurrentUser.scoped(user) { deletion.delete! }
  rescue UserDeletion::ValidationError
    # Banned or locked since the request: drop it, or it would fire as soon as access is restored.
    # delete! refreshed the user, so a request withdrawn in the meantime is not due here.
    CurrentUser.as_system { deletion.cancel! } if deletion.due?
  rescue StandardError => e
    DanbooruLogger.log(e)
  end
end
