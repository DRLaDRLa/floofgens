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
      tickets: "Submitting tickets and appeals is",
      flags: "Flagging posts is",
      notes: "Creating and editing notes is",
      wiki_pages: "Editing wiki pages, artists and tags is",
      dmails: "Sending DMails is",
      accounts: "Changing or deleting accounts is",
      signups: "Creating new accounts is",
    }.freeze

    # Defines `uploads_disabled?`, `uploads_disabled=` and so on, backed by the `Setting` fields of the same name.
    FEATURE_NAMES.each_key do |feature|
      define_singleton_method(:"#{feature}_disabled?") { Setting.public_send(:"#{feature}_disabled?") }
      define_singleton_method(:"#{feature}_disabled=") { |state| Setting.public_send(:"#{feature}_disabled=", state == "1") }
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
