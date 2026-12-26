# frozen_string_literal: true

# Rubocop does not understand the Blueprinter block syntax
# rubocop:disable Style/SymbolProc

class PostLegacyBlueprint < Blueprinter::Base
  identifier :id

  # TODO: For compatibility reasons, the following fields are in the same order as in the old API.
  # When we update the API to not include the object wrapper, we can reorder these fields more logically.

  fields :created_at, :updated_at

  field :file, schema: OpenapiSchema.object(
    width: "integer", height: "integer", ext: "string", size: "integer", md5: "string", url: %w[string null],
  ) do |post|
    file_attributes = {
      width: post.image_width,
      height: post.image_height,
      ext: post.file_ext,
      size: post.file_size,
      md5: post.md5,
      url: nil,
    }
    if post.visible?
      file_attributes[:url] = post.file_url
    end
    file_attributes
  end

  field :preview, schema: OpenapiSchema.object(width: "integer", height: "integer", url: %w[string null], alt: %w[string null]) do |post|
    preview_attributes = {
      width: post.preview_width,
      height: post.preview_height,
      url: nil,
      alt: nil,
    }
    if post.visible?
      preview_attributes[:url] = post.preview_file_url
      preview_attributes[:alt] = post.preview_file_url(:preview_webp)
    end
    preview_attributes
  end

  field :sample, schema: OpenapiSchema.object(
    has: "boolean", width: "integer", height: "integer", url: %w[string null], alt: %w[string null],
    alternates: PostBlueprint::VIDEO.except(:required).merge(description: "Empty unless the post is a video")
  ) do |post|
    sample_attributes = {
      has: post.has_sample?,
      width: post.sample_width,
      height: post.sample_height,
      url: nil,
      alt: nil,
      alternates: post.video_sample_list,
    }
    if post.visible? && post.has_sample?
      sample_attributes[:url] = post.sample_url
      sample_attributes[:alt] = post.sample_url(:sample_webp)
    end
    sample_attributes
  end

  field :score, schema: OpenapiSchema.object(up: "integer", down: "integer", total: "integer") do |post|
    {
      up: post.up_score,
      down: post.down_score,
      total: post.score,
    }
  end

  field :tags, schema: PostBlueprint::TAGS_BY_CATEGORY do |post|
    tags = {}
    TagCategory::REVERSE_MAPPING.each do |category_id, category_name|
      tags[category_name] = post.typed_tags(category_id)
    end
    tags
  end

  field :locked_tags, schema: OpenapiSchema.array("string") do |post|
    post.locked_tags&.split || []
  end

  field :change_seq, schema: PostBlueprint::CHANGE_SEQ

  field :flags, schema: PostBlueprint::FLAGS do |post|
    {
      pending: post.is_pending,
      flagged: post.is_flagged,
      note_locked: post.is_note_locked,
      status_locked: post.is_status_locked,
      rating_locked: post.is_rating_locked,
      deleted: post.is_deleted,
    }
  end

  field :rating, schema: PostBlueprint::RATING
  field :fav_count

  field :sources, schema: OpenapiSchema.array("string") do |post|
    post.source.split("\n")
  end

  field :pools, schema: OpenapiSchema.array("integer") do |post|
    post.pool_ids
  end

  field :relationships, schema: OpenapiSchema.object(
    parent_id: %w[integer null], has_children: "boolean", has_active_children: "boolean", children: OpenapiSchema.array("integer"),
  ) do |post|
    {
      parent_id: post.parent_id,
      has_children: post.has_children,
      has_active_children: post.has_active_children,
      children: post.children_ids&.split&.map(&:to_i) || [],
    }
  end

  fields :approver_id, :uploader_id
  field :uploader_name, schema: { type: "string" }
  field :description

  field :comment_count, schema: { type: "integer" } do |post|
    post.visible_comment_count(CurrentUser.user)
  end

  field :is_favorited, schema: { type: "boolean" } do |post|
    post.is_favorited?
  end

  field :vote, schema: PostBlueprint::VOTE do |post|
    post.vote_by
  end

  field :has_notes, schema: { type: "boolean" } do |post|
    post.has_notes?
  end

  field :duration, schema: { type: %w[number null] } do |post|
    post.duration&.to_f
  end
end

# rubocop:enable Style/SymbolProc
