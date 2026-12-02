# frozen_string_literal: true

# Daily prune of user_ip_addresses rows unseen for the retention period. This is
# the sole expiry mechanism for the table; account deletion deliberately leaves
# rows behind (the delete-and-re-register evasion pattern depends on them), so
# the prune applies uniformly to active and deleted accounts.
class UserIpAddressPruneJob < ApplicationJob
  sidekiq_options queue: "low_prio"

  SCRUBBED_IP = "192.0.2.1"

  def perform
    cutoff = Danbooru.config.user_ip_retention_period.ago

    UserIpAddress.without_timeout do # rubocop:disable Metrics/BlockLength
      UserIpAddress
        .where(last_seen_at: ...cutoff)
        .in_batches(load: false)
        .delete_all

      clear_nullable_ip(ApiKey, :last_ip_address, timestamp_col: :last_used_at, cutoff: cutoff)

      # UserSessions have their own 30 day retention so we can ignore them.

      scrub_ip(CommentVote, :user_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(Comment, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(DestroyedPost, :uploader_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(ForumPost, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostReportReason, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostSet, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostVote, :user_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(UserDataImport, :creator_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(UserFeedback, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(User, :last_ip_addr, timestamp_col: :last_logged_in_at, cutoff: cutoff)
      scrub_ip(Appeal, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(ArtistVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(AvoidPostingVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(AvoidPosting, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(AvoidPosting, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(Blip, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(BulkUpdateRequest, :user_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(Comment, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(DestroyedPost, :destroyer_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(Dmail, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(EditHistory, :ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(ExceptionLog, :ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(ForumTopic, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(NoteVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(Note, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PoolVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(PostFlag, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostDeletion, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostReplacement, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(PostVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(Post, :uploader_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(StaffWikiVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
      scrub_ip(TagAlias, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(TagImplication, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(Takedown, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(Ticket, :creator_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(Upload, :uploader_ip_addr, timestamp_col: :created_at, cutoff: cutoff)
      scrub_ip(WikiPageVersion, :updater_ip_addr, timestamp_col: :updated_at, cutoff: cutoff)
    end
  end

  private

  def clear_nullable_ip(model, ip_col, timestamp_col:, cutoff:)
    model
      .where.not(ip_col => nil)
      .where(timestamp_col => ...cutoff)
      .in_batches(load: false)
      .update_all(ip_col => nil)
  end

  def scrub_ip(model, ip_col, timestamp_col:, cutoff:)
    model
      .where.not(ip_col => SCRUBBED_IP)
      .where(timestamp_col => ...cutoff)
      .in_batches(load: false)
      .update_all(ip_col => SCRUBBED_IP)
  end
end
