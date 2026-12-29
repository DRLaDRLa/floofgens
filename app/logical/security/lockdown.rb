# frozen_string_literal: true

module Security
  module Lockdown
    # Start of the sentence shown to users when the feature is locked down.
    FEATURE_NAMES = {
      uploads: "Uploading and editing posts is",
      post_replacements: "Submitting post replacements is",
      pools: "Creating and editing pools is",
      post_sets: "Creating and editing post sets is",
      comments: "Commenting is",
      forums: "Posting on the forum is",
      blips: "Posting blips is",
      aiburs: "Requesting tag changes is",
      favorites: "Changing favorites is",
      votes: "Voting is",
      takedowns: "Submitting takedown requests is",
    }.freeze

    # Panic
    def self.uploads_disabled?
      Setting.uploads_disabled?
    end

    def self.uploads_disabled=(state)
      Setting.uploads_disabled = state == "1"
    end

    def self.post_replacements_disabled?
      Setting.post_replacements_disabled?
    end

    def self.post_replacements_disabled=(state)
      Setting.post_replacements_disabled = state == "1"
    end

    def self.pools_disabled?
      Setting.pools_disabled?
    end

    def self.pools_disabled=(state)
      Setting.pools_disabled = state == "1"
    end

    def self.post_sets_disabled?
      Setting.post_sets_disabled?
    end

    def self.post_sets_disabled=(state)
      Setting.post_sets_disabled = state == "1"
    end

    def self.comments_disabled?
      Setting.comments_disabled?
    end

    def self.comments_disabled=(state)
      Setting.comments_disabled = state == "1"
    end

    def self.forums_disabled?
      Setting.forums_disabled?
    end

    def self.forums_disabled=(state)
      Setting.forums_disabled = state == "1"
    end

    def self.blips_disabled?
      Setting.blips_disabled?
    end

    def self.blips_disabled=(state)
      Setting.blips_disabled = state == "1"
    end

    def self.aiburs_disabled?
      Setting.aiburs_disabled?
    end

    def self.aiburs_disabled=(state)
      Setting.aiburs_disabled = state == "1"
    end

    def self.favorites_disabled?
      Setting.favorites_disabled?
    end

    def self.favorites_disabled=(state)
      Setting.favorites_disabled = state == "1"
    end

    def self.votes_disabled?
      Setting.votes_disabled?
    end

    def self.votes_disabled=(state)
      Setting.votes_disabled = state == "1"
    end

    def self.takedowns_disabled?
      Setting.takedowns_disabled?
    end

    def self.takedowns_disabled=(state)
      Setting.takedowns_disabled = state == "1"
    end

    # Uploader level override
    def self.uploads_min_level
      Setting.uploads_min_level
    end

    def self.uploads_min_level=(min_upload_level)
      Setting.uploads_min_level = min_upload_level
    end

    # `Integer`:&nbsp; The number of hours pending posts should be hidden for.
    def self.hide_pending_posts_for
      Setting.hide_pending_posts_for
    end

    def self.hide_pending_posts_for=(duration)
      Setting.hide_pending_posts_for = duration
    end

    def self.post_visible?(post, user)
      if hide_pending_posts_for <= 0
        return true
      end

      post.uploader_id == user.id || user.is_staff? || !post.is_pending? || post.created_at.before?(hide_pending_posts_for.hours.ago)
    end
  end
end
