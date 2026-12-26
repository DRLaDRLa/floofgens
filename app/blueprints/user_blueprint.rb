# frozen_string_literal: true

# JSON for /users.json (default view) and /users/:id.json, /users/me.json,
# /users/:id/upload_limit.json (full view). Viewer-dependent fields must match
# what the HTML profile shows to the same viewer.
class UserBlueprint < Blueprinter::Base
  # Unsaved users (anonymous, User.new) all have a nil id, so they must never match
  def self.current_user?(user)
    user.persisted? && user.id == CurrentUser.user.id
  end

  SELF = ->(_field, user, _options) { current_user?(user) }
  SELF_OR_ADMIN = ->(_field, user, _options) { current_user?(user) || CurrentUser.is_admin? }
  SELF_OR_STAFF = ->(_field, user, _options) { current_user?(user) || CurrentUser.is_staff? }

  identifier :id

  fields :created_at, :name, :avatar_id, :base_upload_limit
  field :level, schema: { enum: UserLevel::REVERSE_MAPPING.keys, description: UserLevel::REVERSE_MAPPING.map { |level, name| "#{level}: #{name}" }.join(", ") }
  field :level_string, schema: { type: "string", description: "The name of the level" }

  %i[upload_karma post_upload_count post_update_count note_update_count].each { |name| field name, schema: { type: "integer" } }
  %i[is_banned can_approve_posts can_upload_free].each { |name| field name, schema: { type: "boolean" } }

  field :upload_karma_free?, name: :upload_karma_free, schema: { type: "boolean", description: "Has enough upload karma to skip the upload limit. `can_upload_free` does the same." }
  field :is_verified?, name: :is_verified, schema: { type: "boolean", description: "Whether the email address is confirmed" }
  field :has_cropped_avatar?, name: :has_cropped_avatar, schema: { type: "boolean" }

  field :last_logged_in_at, if: SELF_OR_ADMIN, schema: { description: "Only for yourself" }

  # Account settings, only for the user themselves
  SELF_ONLY = { description: "Only for yourself" }.freeze

  %i[
    blacklist_users description_collapsed_initially
    hide_comments show_hidden_comments show_post_statistics
    receive_email_notifications enable_keyboard_navigation enable_privacy_mode
    enable_auto_complete enable_safe_mode
    disable_responsive_mode no_flagging disable_user_dmails
    enable_compact_uploader replacements_beta forum_notification_dot
    oauth_applications_beta
  ].each { |name| field name, if: SELF, schema: { type: "boolean", **SELF_ONLY } }
  %i[
    updated_at email last_forum_read_at
    recent_tags comment_threshold default_image_size
    favorite_tags blacklisted_tags time_zone per_page
    custom_style unread_dmail_count
  ].each { |name| field name, if: SELF, schema: SELF_ONLY }
  %i[
    favorite_count
    api_regen_multiplier api_burst_limit remaining_api_limit
    statement_timeout favorite_limit tag_query_limit
  ].each { |name| field name, if: SELF, schema: { type: "integer", **SELF_ONLY } }
  field :has_mail?, name: :has_mail, if: SELF, schema: { type: "boolean", **SELF_ONLY }

  view :full do
    %i[
      wiki_page_version_count artist_version_count pool_version_count
      forum_post_count comment_count
      positive_feedback_count neutral_feedback_count negative_feedback_count
      upload_slots
    ].each { |name| field name, schema: { type: "integer" } }
    fields :profile_about, :profile_artinfo

    field :flag_count, if: SELF_OR_STAFF, schema: { type: "integer", **SELF_ONLY }
    # Overrides the self-only default-view field. Hidden by the target's privacy
    # setting rather than the viewer's role, so null instead of omitted.
    field(:favorite_count, schema: { type: %w[integer null], description: "`null` if the user hides their favorites or is banned" }) { |user| user.favorite_count unless user.hide_favorites? }
  end
end
