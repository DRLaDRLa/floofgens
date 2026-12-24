# frozen_string_literal: true

require "rails_helper"

# Models without a blueprint serialize every column that isn't explicitly hidden, so a new
# column is public by default. These pins make that a decision: update them only if the
# change to the JSON output is intended.
RSpec.describe ApplicationRecord do
  # Attributes needed to serialize an unsaved record without errors
  let(:record_attributes) do
    {
      "ExceptionLog" => { message: "" },
      "ModAction"    => { action: "other" },
      "Post"         => { md5: "0" * 32, file_ext: "png" },
      "PostVersion"  => { updater: nil },
    }
  end

  let(:member_keys) do
    {
      "ApiKey" => %w[
        id user_id key created_at updated_at name last_used_at last_ip_address last_user_agent
        expires_at notified_at
      ],
      "Appeal" => %w[id disp_id qtype status claimant_id handler_id created_at updated_at],
      "Artist" => %w[
        id name creator_id is_active group_name created_at updated_at other_names linked_user_id
        is_locked notes
      ],
      "ArtistUrl" => %w[id artist_id url normalized_url created_at updated_at is_active],
      "ArtistVersion" => %w[
        id artist_id name updater_id is_active group_name created_at updated_at other_names urls
        notes_changed
      ],
      "AsnRange" => %w[id first_ip last_ip asn name country],
      "AutomodRule" => %w[id name description regex enabled creator_id created_at updated_at apply_to],
      "AvoidPosting" => %w[id creator_id updater_id artist_id details is_active created_at updated_at],
      "AvoidPostingVersion" => %w[id updater_id avoid_posting_id details is_active updated_at],
      "Ban" => %w[id user_id reason banner_id expires_at created_at updated_at ban_flags],
      "Blip" => %w[
        id creator_id body response_to is_deleted created_at updated_at warning_type warning_user_id
        updater_id creator_name
      ],
      "BulkUpdateRequest" => %w[
        id user_id forum_topic_id script status created_at updated_at approver_id forum_post_id title
      ],
      "Comment" => %w[
        id post_id creator_id body score created_at updated_at updater_id do_not_bump_post is_hidden
        is_sticky warning_type warning_user_id creator_name updater_name
      ],
      "CommentVote" => %w[id comment_id user_id score created_at updated_at],
      "DbExport" => %w[id name file_size created_at updated_at checksum],
      "DestroyedPost" => %w[
        id post_id md5 destroyer_id destroyer_ip_addr uploader_id upload_date post_data created_at
        updated_at reason notify
      ],
      "Dmail" => %w[
        id owner_id from_id to_id title body is_read is_deleted created_at updated_at to_name from_name
      ],
      "DmailFilter" => %w[id user_id words created_at updated_at],
      "EditHistory" => %w[
        id created_at updated_at body subject versionable_type versionable_id version user_id
      ],
      "EmailBlacklist" => %w[id created_at updated_at domain creator_id reason],
      "ExceptionLog" => %w[
        id created_at updated_at class_name version extra_params message trace code user_id
      ],
      "Favorite" => %w[id user_id post_id created_at],
      "ForumCategory" => %w[
        id name description cat_order can_view can_create can_reply color landing_topic_count
      ],
      "ForumPost" => %w[
        id topic_id creator_id updater_id body is_hidden created_at updated_at warning_type
        warning_user_id vote_score creator_name updater_name
      ],
      "ForumPostVote" => %w[id forum_post_id creator_id score created_at updated_at creator_name],
      "ForumSubscription" => %w[id user_id forum_topic_id last_read_at delete_key],
      "ForumTopic" => %w[
        id creator_id updater_id title response_count is_sticky is_locked is_hidden created_at
        updated_at category_id last_bumped_at creator_name updater_name
      ],
      "ForumTopicVisit" => %w[id user_id forum_topic_id last_read_at created_at updated_at],
      "HelpPage" => %w[id created_at updated_at name wiki_page related title],
      "IpBan" => %w[id creator_id reason created_at updated_at],
      "Mascot" => %w[
        id creator_id display_name md5 file_ext background_color artist_url artist_name active
        created_at updated_at available_on foreground_color is_layered front_md5 front_file_ext url_path
        front_url_path
      ],
      "ModAction" => %w[id creator_id created_at updated_at action values],
      "NewsUpdate" => %w[id message creator_id updater_id created_at updated_at],
      "Note" => %w[
        id creator_id post_id x y width height is_active body created_at updated_at version creator_name
      ],
      "NoteVersion" => %w[
        id note_id post_id updater_id x y width height is_active body created_at updated_at version
      ],
      "Pool" => %w[
        id name creator_id description is_active post_ids created_at updated_at category creator_name
        post_count
      ],
      "PoolVersion" => %w[
        id pool_id post_ids added_post_ids removed_post_ids updater_id description description_changed
        name name_changed created_at updated_at is_active category version
      ],
      "Post" => %w[
        id created_at updated_at up_score down_score score source md5 rating is_note_locked
        is_rating_locked is_status_locked is_pending is_flagged is_deleted uploader_id
        approver_id last_noted_at last_comment_bumped_at fav_count tag_string tag_count file_ext
        file_size image_width image_height parent_id has_children last_commented_at
        has_active_children bit_flags locked_tags description comment_count change_seq bg_color
        duration is_comment_disabled is_comment_locked video_samples hotness public_comment_count
        has_sample has_visible_children children_ids pool_ids is_favorited vote_by file_url
        sample_url preview_file_url
      ] + TagCategory::REVERSE_MAPPING.values.map { |category| "tag_count_#{category}" },
      "PostApproval" => %w[id user_id post_id created_at updated_at],
      "PostDeletion" => %w[
        id post_id deleter_id undeleter_id reason is_undeleted source_post_flag_id created_at
        undeleted_at
      ],
      "PostDisapproval" => %w[id user_id post_id reason message created_at updated_at],
      "PostEvent" => %w[id creator_id post_id action extra_data created_at],
      "PostFlag" => %w[
        id post_id reason is_resolved created_at updated_at is_deletion reason_name needs_parent_id
        needs_staff_reason
      ],
      "PostFlagReason" => %w[
        id name reason text needs_explanation needs_parent_id needs_staff_reason index target_date
        target_date_kind target_tag created_at updated_at
      ],
      "PostReplacement" => %w[
        id created_at updated_at post_id creator_id approver_id file_ext file_size image_height
        image_width md5 source file_name status reason sequence_number
      ],
      "PostReportReason" => %w[id created_at updated_at reason creator_id description],
      "PostSet" => %w[
        id name shortname description is_public transfer_on_delete creator_id post_ids post_count
        created_at updated_at
      ],
      "PostSetMaintainer" => %w[id post_set_id user_id status created_at updated_at],
      "PostVersion" => %w[
        id post_id version updated_at is_hidden tags added_tags removed_tags original_tags locked_tags
        added_locked_tags removed_locked_tags rating rating_changed parent_id parent_changed source
        source_changed description description_changed reason updater_id updater_name
      ],
      "PostVote" => %w[id post_id user_id score created_at updated_at],
      "SavedSearch" => %w[
        id user_id query name is_tracked last_seen_post_id created_at updated_at is_subscription
        site_watermarks
      ],
      "SearchTrend" => %w[id tag day count created_at updated_at],
      "SearchTrendBlacklist" => %w[id tag reason creator_id created_at updated_at],
      "SearchTrendHourly" => %w[id tag hour count processed created_at updated_at],
      "StaffAuditLog" => %w[id created_at updated_at user_id action values],
      "StaffFile" => %w[
        id creator_id storage_id md5 file_ext file_size original_filename title description created_at
        updated_at
      ],
      "StaffNote" => %w[id created_at updated_at user_id creator_id body is_deleted updater_id],
      "StaffWiki" => %w[id creator_id updater_id claimant_id title body created_at updated_at],
      "StaffWikiRef" => %w[id staff_wiki_id related_id related_type created_at updated_at],
      "StaffWikiVersion" => %w[id staff_wiki_id updater_id claimant_id title body created_at updated_at],
      "Tag" => %w[
        id name post_count category related_tags related_tags_updated_at created_at updated_at is_locked
      ],
      "TagAlias" => %w[
        id antecedent_name consequent_name creator_id forum_topic_id status created_at updated_at
        post_count approver_id forum_post_id reason
      ],
      "TagImplication" => %w[
        id antecedent_name consequent_name creator_id forum_topic_id status created_at updated_at
        approver_id forum_post_id descendant_names reason
      ],
      "TagRelUndo" => %w[id tag_rel_type tag_rel_id undo_data applied created_at updated_at],
      "TagSubscription" => %w[id user_id tag_id created_at],
      "TagTypeVersion" => %w[id created_at updated_at old_type new_type is_locked tag_id creator_id],
      "Takedown" => %w[id created_at updated_at approver_id status reason_hidden post_count],
      "Ticket" => %w[id disp_id qtype status handler_id claimant_id created_at updated_at],
      "Upload" => %w[
        id source rating uploader_id tag_string status post_id created_at updated_at parent_id md5
        file_ext file_size image_width image_height description processing_step error_message
        warning_messages is_animated duration has_sound locked_tags locked_rating as_pending
        submitted_tag_string processing_started_at processed_at requeued_at uploader_name
        duplicate_post_id
      ],
      "UploadKarmaEvent" => %w[id user_id creator_id post_id reason delta balance extra_data created_at],
      "UploadUrlRule" => %w[
        id label pattern replacement message handling enabled creator_id updater_id created_at
        updated_at
      ],
      "UploadWhitelist" => %w[id note reason allowed hidden created_at updated_at domain path],
      "UserFeedback" => %w[id user_id creator_id category body created_at updated_at updater_id is_deleted],
      "UserIpAddress" => %w[id user_id first_seen_at last_seen_at hit_count],
      "UserNameChangeRequest" => %w[
        id status user_id approver_id original_name desired_name change_reason rejection_reason
        created_at updated_at
      ],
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
      "WikiPage" => %w[
        id creator_id title body is_locked created_at updated_at updater_id other_names is_deleted
        parent featured_posts creator_name category_id
      ],
      "WikiPageVersion" => %w[
        id wiki_page_id updater_id title body is_locked created_at updated_at other_names is_deleted
        reason parent featured_posts
      ],
      "WrappedReport" => %w[
        id user_id year status data schema_version final generated_at created_at updated_at
      ],
    }
  end

  # Added on top of member_keys when the viewer is an admin
  let(:admin_only_keys) do
    {
      "Appeal" => %w[creator_id reason response accused_id],
      "AvoidPosting" => %w[staff_notes],
      "AvoidPostingVersion" => %w[staff_notes],
      "PostFlag" => %w[creator_id note],
      "Ticket" => %w[creator_id reason report_reason response accused_id],
      "Upload" => %w[backtrace md5_confirmation],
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
      unconverted_models.to_h { |model| [model.name, model.new(record_attributes.fetch(model.name, {})).as_json.keys.sort] }
    end
  end

  it "serializes only the pinned keys for members" do
    expect(json_keys_for(create(:user))).to eq(member_keys.transform_values(&:sort))
  end

  it "serializes only the pinned keys for admins" do
    expected = member_keys.merge(admin_only_keys) { |_name, member, admin| member + admin }
    expect(json_keys_for(create(:admin_user))).to eq(expected.transform_values(&:sort))
  end
end
