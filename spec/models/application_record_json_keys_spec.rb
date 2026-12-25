# frozen_string_literal: true

require "rails_helper"

# Models without a blueprint serialize every column that isn't explicitly hidden, so a new
# column is public by default. These pins make that a decision: update them only if the
# change to the JSON output is intended.
RSpec.describe ApplicationRecord do
  let(:pinned_keys) do
    {
      "ApiKey" => %w[
        id user_id key created_at updated_at name last_used_at last_ip_address last_user_agent
        expires_at notified_at
      ],
      "AsnRange" => %w[id first_ip last_ip asn name country],
      "AutomodRule" => %w[id name description regex enabled creator_id created_at updated_at apply_to],
      "Ban" => %w[id user_id reason banner_id expires_at created_at updated_at ban_flags],
      "Comment" => %w[
        id post_id creator_id body score created_at updated_at updater_id do_not_bump_post is_hidden
        is_sticky warning_type warning_user_id creator_name updater_name
      ],
      "DbExport" => %w[id name file_size created_at updated_at checksum],
      "DestroyedPost" => %w[
        id post_id md5 destroyer_id destroyer_ip_addr uploader_id upload_date post_data created_at
        updated_at reason notify
      ],
      "DmailFilter" => %w[id user_id words created_at updated_at],
      "Favorite" => %w[id user_id post_id created_at],
      "ForumCategory" => %w[
        id name description cat_order can_view can_create can_reply color landing_topic_count
      ],
      "ForumSubscription" => %w[id user_id forum_topic_id last_read_at delete_key],
      "ForumTopicVisit" => %w[id user_id forum_topic_id last_read_at created_at updated_at],
      "PostEvent" => %w[id creator_id post_id action extra_data created_at],
      "PostFlagReason" => %w[
        id name reason text needs_explanation needs_parent_id needs_staff_reason index target_date
        target_date_kind target_tag created_at updated_at
      ],
      "PostReportReason" => %w[id created_at updated_at reason creator_id description],
      "PostSetMaintainer" => %w[id post_set_id user_id status created_at updated_at],
      "SavedSearch" => %w[
        id user_id query name is_tracked last_seen_post_id created_at updated_at is_subscription
        site_watermarks
      ],
      "StaffAuditLog" => %w[id created_at updated_at user_id action values],
      "StaffWikiRef" => %w[id staff_wiki_id related_id related_type created_at updated_at],
      "TagRelUndo" => %w[id tag_rel_type tag_rel_id undo_data applied created_at updated_at],
      "TagSubscription" => %w[id user_id tag_id created_at],
      "UploadKarmaEvent" => %w[id user_id creator_id post_id reason delta balance extra_data created_at],
      "UserIpAddress" => %w[id user_id first_seen_at last_seen_at hit_count],
      "UserPasswordResetNonce" => %w[id key created_at updated_at user_id],
      "UserSession" => %w[
        id user_id site remember user_agent created_ip last_ip last_seen_at expires_at revoked_at
        revoked_reason created_at updated_at
      ],
      "UserStatus" => %w[
        id created_at updated_at user_id post_count post_deleted_count post_update_count post_flag_count
        favorite_count wiki_edit_count note_count forum_post_count comment_count pool_edit_count
        blip_count set_count artist_edit_count own_post_replaced_count own_post_replaced_penalize_count
        post_replacement_rejected_count ticket_count appeal_count upload_karma
      ],
      "UserTotp" => %w[
        id user_id secret_ciphertext backup_code_digests last_used_step created_at updated_at
      ],
      "WrappedReport" => %w[
        id user_id year status data schema_version final generated_at created_at updated_at
      ],
    }
  end

  # Converted models override serializable_hash, which drops them from this list
  let(:unconverted_models) do
    Rails.autoloaders.main.eager_load_dir(Rails.root.join("app/models").to_s)
    described_class.descendants.reject(&:abstract_class?).select do |model|
      model.instance_method(:serializable_hash).owner == ApplicationRecord::ApiMethods
    end
  end

  def json_keys_for(user)
    CurrentUser.scoped(user) do
      unconverted_models.to_h { |model| [model.name, model.new.as_json.keys.sort] }
    end
  end

  it "serializes only the pinned keys for members" do
    expect(json_keys_for(create(:user))).to eq(pinned_keys.transform_values(&:sort))
  end

  it "serializes only the pinned keys for admins" do
    expect(json_keys_for(create(:admin_user))).to eq(pinned_keys.transform_values(&:sort))
  end
end
