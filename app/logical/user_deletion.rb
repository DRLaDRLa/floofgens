# frozen_string_literal: true

class UserDeletion
  class ValidationError < StandardError
  end

  # Self-service deletions wait this long, so the owner or an admin can cancel them.
  GRACE_PERIOD = 24.hours

  DELETION_RETAINED_FLAGS = %w[no_flagging no_uploading no_karma_free].freeze
  # Hides favorites while FlushFavoritesJob works through them.
  DELETION_FORCED_FLAGS = %w[enable_privacy_mode].freeze

  attr_reader :user, :password, :admin_deletion

  def initialize(user, password = nil, admin_deletion: false)
    @user = user
    @password = password
    @admin_deletion = admin_deletion
  end

  # Schedules a self-service deletion; UserDeletionSweepJob carries it out after GRACE_PERIOD.
  def request!
    validate
    raise ValidationError, "Password is incorrect" unless User.authenticate(user.name, password)

    User.transaction do
      scheduled = User.where(id: user.id, deletion_requested_at: nil).update_all(deletion_requested_at: Time.now)
      raise ValidationError, "Account is already scheduled for deactivation" if scheduled == 0
      ModAction.log(:user_delete_request, { user_id: user.id })
    end
    user.reload # written around the in-memory copy

    Maintenance::User::DeletionMailer.deletion_scheduled(user).deliver_now
  end

  # Returns false if there was nothing to cancel.
  def cancel!
    User.transaction do
      cancelled = User.where(id: user.id).where.not(deletion_requested_at: nil).update_all(deletion_requested_at: nil)
      ModAction.log(:user_delete_cancel, { user_id: user.id }) if cancelled > 0
      cancelled > 0
    end
  end

  def due?
    user.deletion_requested_at.present? && user.deletion_requested_at <= GRACE_PERIOD.ago
  end

  # Deletes the account now. Without admin_deletion, only if a request is past its grace period.
  def delete!
    original_name = user.name
    final_name = nil

    # A partial run would leave the account renamed and locked, so neither path could retry.
    begin
      User.transaction do
        # Refreshes the user and makes a concurrent cancel! wait, so it either wins or finds nothing.
        user.lock!
        raise ValidationError, "Account is not due for deactivation" unless admin_deletion || due?
        validate

        original_name = user.name
        final_name = calculate_final_name

        # Create name change history if the name will actually change
        if final_name != original_name
          create_name_history(original_name, final_name)
        end

        clear_private_sets
        clear_saved_searches
        clear_data_imports
        clear_user_settings
        reset_password
        revoke_credentials
        clear_bit_prefs
        create_mod_action
      end
    rescue StandardError
      # The rename's after_save cache write isn't rolled back with the transaction.
      expire_name_cache(final_name) if final_name && final_name != original_name
      raise
    end
    user.reload # bit_prefs was written around the in-memory copy

    # Enqueued after commit so workers never see the pre-deletion state.
    AvatarCleanupJob.perform_async(user.id, true)
    FlushFavoritesJob.perform_async(user.id)
  end

  private

  def create_name_history(original_name, final_name)
    UserNameChangeRequest.create!(
      user_id: user.id,
      original_name: original_name,
      desired_name: final_name,
      change_reason: admin_deletion ? "Administrative deactivation" : "User deactivation",
      skip_limited_validation: true,
      skip_user_name_validation: true,
    )
  end

  # Keys written by User#update_cache; they refill from the database on next read.
  def expire_name_cache(final_name)
    Cache.delete("uin:#{user.id}")
    Cache.delete("uni:#{User.normalize_name(final_name)}")
  end

  def create_mod_action
    ModAction.log(@admin_deletion ? :admin_user_delete : :user_delete, { user_id: user.id })
  end

  def clear_private_sets
    user.post_sets.where(is_public: false).destroy_all
  end

  def clear_saved_searches
    user.saved_searches.destroy_all
  end

  # Uploaded backups (private favorites, profile text) and their results. An import job still
  # running for this user fails its next ownership check and stops without writing.
  def clear_data_imports
    UserDataImport.where(user_id: user.id).delete_all
  end

  def clear_user_settings
    user.update_columns(
      recent_tags: "",
      favorite_tags: "",
      blacklisted_tags: "",
      time_zone: "Eastern Time (US & Canada)",
      email: "",
      email_verification_key: User.generate_email_verification_key,
      avatar_id: nil,
      profile_about: "",
      profile_artinfo: "",
      custom_style: "",
      level: [user.level, UserLevel::MEMBER].min, # Keep banned users banned
      deletion_requested_at: nil,
    )
  end

  def reset_password
    user.update_columns(password_hash: "", bcrypt_password_hash: "*LK*")
    # update_columns skips the after_update hooks; a pre-requested link must not revive the account.
    user.invalidate_password_reset_nonces
    UserSession.revoke_all!(user, reason: admin_deletion ? "staff" : "deletion")
  end

  # The password reset only ends web sessions; these authenticate independently of it.
  def revoke_credentials
    user.revoke_api_credentials!
    user.totp&.destroy!
  end

  # Restrictions survive, like the level cap keeping banned users banned.
  def clear_bit_prefs
    retained = DELETION_RETAINED_FLAGS.sum { |flag| User.flag_value_for(flag) }
    forced = DELETION_FORCED_FLAGS.sum { |flag| User.flag_value_for(flag) }
    User.where(id: user.id).update_all(["bit_prefs = (bit_prefs & ?) | ?", retained, forced])
  end

  def calculate_final_name
    base_name = "user_#{user.id}"

    # If the user already has the target name, no change needed
    return user.name if user.name == base_name

    name = base_name
    n = 0

    while User.where(name: name).where.not(id: user.id).exists? && n < 1000
      n += 1
      name = "#{base_name}_#{n}"
    end

    if n >= 1000
      raise ValidationError, "New name could not be found"
    end

    name
  end

  def validate
    if user.is_restricted? && user.recent_ban&.prevent_login? && !admin_deletion
      raise ValidationError, "Banned users cannot deactivate their own accounts (request deactivation at #{Danbooru.config.contact_email})"
    end

    if user.younger_than(1.week) && !admin_deletion
      raise ValidationError, "Account must be one week old to be deactivated"
    end

    # Set when staff invalidate the password of a compromised account.
    if user.password_invalidated? && !admin_deletion
      raise ValidationError, "Account is locked"
    end

    if user.level >= UserLevel::ADMIN
      raise ValidationError, "Admins cannot deactivate their account"
    end

    # Prevent deletion of staff accounts via admin deletion
    if admin_deletion && user.level >= UserLevel::JANITOR
      raise ValidationError, "Staff accounts cannot be deactivated via admin deactivation"
    end
  end
end
