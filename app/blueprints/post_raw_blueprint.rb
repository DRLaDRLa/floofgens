# frozen_string_literal: true

# What Post#as_json returns. Used by staff actions on posts, replacement promotion, comments
# grouped by post and the legacy (v1=true) IQDB response. The posts API uses the other blueprints.
class PostRawBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :up_score, :down_score, :score, :source, :rating,
         :is_note_locked, :is_rating_locked, :is_status_locked, :is_pending, :is_flagged, :is_deleted,
         :uploader_id, :approver_id, :last_noted_at, :last_comment_bumped_at, :fav_count,
         :tag_string, :tag_count

  # The categories differ between e621 and e6AI
  fields(*TagCategory::REVERSE_MAPPING.values.map { |category| :"tag_count_#{category}" })

  fields :file_size, :image_width, :image_height, :parent_id, :has_children, :last_commented_at,
         :has_active_children, :bit_flags, :locked_tags, :description, :comment_count, :change_seq,
         :bg_color, :duration, :is_comment_disabled, :is_comment_locked, :video_samples, :hotness,
         :public_comment_count, :has_sample, :has_visible_children, :children_ids, :pool_ids

  field :is_favorited?, name: :is_favorited
  field :vote_by

  # Only for posts the viewer may see
  view :with_file do
    fields :md5, :file_ext, :file_url, :sample_url, :preview_file_url
  end
end
