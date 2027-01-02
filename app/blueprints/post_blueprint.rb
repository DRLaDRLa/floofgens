# frozen_string_literal: true

# Rubocop does not understand the Blueprinter block syntax
# rubocop:disable Lint/RedundantCopDisableDirective, Style/SymbolProc, Metrics/BlockLength

class PostBlueprint < Blueprinter::Base
  # Matches Post#video_sample_list
  VIDEO_FILE = OpenapiSchema.object(
    codec: %w[string null], fps: "number", size: "integer",
    width: "integer", height: "integer", url: %w[string null]
  )
  VIDEO = OpenapiSchema.object(
    has: "boolean",
    original: VIDEO_FILE,
    variants: { type: "object", description: "Keyed by file extension", additionalProperties: VIDEO_FILE },
    samples: { type: "object", description: "Keyed by sample size, such as 720p", additionalProperties: VIDEO_FILE },
  )
  # Only videos have the `video` key
  FILES = OpenapiSchema.object(
    meta: OpenapiSchema.object(
      md5: "string", ext: "string", size: "integer", duration: %w[number null], has_sample: "boolean",
    ),
    original: OpenapiSchema.object(width: "integer", height: "integer", url: %w[string null]),
    preview: OpenapiSchema.object(width: "integer", height: "integer", jpg: %w[string null], webp: %w[string null]),
    sample: OpenapiSchema.object(width: "integer", height: "integer", jpg: %w[string null], webp: %w[string null]),
  ).deep_merge(
    description: "URLs are null if the current user can't see the file",
    properties: { video: VIDEO },
  )
  FLAGS = OpenapiSchema.object(
    pending: "boolean", flagged: "boolean", note_locked: "boolean",
    status_locked: "boolean", rating_locked: "boolean", deleted: "boolean"
  )
  TAGS_BY_CATEGORY = OpenapiSchema.object(**TagCategory::REVERSE_MAPPING.values.to_h { |name| [name.to_sym, OpenapiSchema.array("string")] })
  RATING = { enum: %w[s q e], description: "s: safe, q: questionable, e: explicit" }.freeze
  VOTE = { type: "integer", enum: [-1, 0, 1], description: "The current user's vote" }.freeze
  CHANGE_SEQ = { description: "Goes up whenever the post is edited" }.freeze

  identifier :id
  # Fields are displayed in the same order that they are defined

  field :created_at
  field :updated_at
  field :change_seq, schema: CHANGE_SEQ

  ### File Information ###

  field :files, schema: FILES do |post|
    output = {}

    output[:meta] = {
      md5: post.md5,
      ext: post.file_ext,
      size: post.file_size,
      duration: post.duration&.to_f,

      has_sample: post.has_sample?,
    }

    output[:original] = {
      width: post.image_width,
      height: post.image_height,
      url: nil,
    }

    output[:preview] = {
      width: post.preview_width,
      height: post.preview_height,
      jpg: nil,
      webp: nil,
    }

    output[:sample] = {
      width: post.sample_width,
      height: post.sample_height,
      jpg: nil,
      webp: nil,
    }

    if post.visible?
      output[:original][:url] = post.file_url

      preview = post.preview_file_url_pair
      output[:preview][:webp] = preview[0]
      output[:preview][:jpg] = preview[1]

      sample = post.sample_url_pair # falls back to original file if no sample is available
      output[:sample][:webp] = sample[0]
      output[:sample][:jpg] = sample[1]
    end

    if post.is_video?
      output[:video] = post.video_sample_list
    end

    output
  end

  ### Post Metadata ###

  field :uploader_id
  field :uploader_name, schema: { type: "string" }
  field :approver_id

  field :stats, schema: OpenapiSchema.object(
    score: OpenapiSchema.object(up: "integer", down: "integer", total: "integer"),
    fav_count: "integer", is_favorited: "boolean", vote: VOTE, comment_count: "integer", hotness: "number"
  ) do |post|
    {
      score: {
        up: post.up_score,
        down: post.down_score,
        total: post.score,
      },
      fav_count: post.fav_count,
      is_favorited: post.is_favorited?,
      vote: post.vote_by,
      comment_count: post.visible_comment_count(CurrentUser.user),
      hotness: post.hotness,
    }
  end

  field :flags, schema: FLAGS do |post|
    {
      pending: post.is_pending,
      flagged: post.is_flagged,
      note_locked: post.is_note_locked,
      status_locked: post.is_status_locked,
      rating_locked: post.is_rating_locked,
      deleted: post.is_deleted,
    }
  end

  field :has, schema: OpenapiSchema.object(
    parent: "boolean", children: "boolean", active_children: "boolean", notes: "boolean", sample: "boolean",
  ) do |post|
    {
      parent: post.parent_id.present?,
      children: post.has_children,
      active_children: post.has_active_children,
      notes: post.has_notes?,
      sample: post.has_sample?,
    }
  end

  field :relationships, schema: OpenapiSchema.object(parent_id: %w[integer null], children: OpenapiSchema.array("integer")) do |post|
    {
      parent_id: post.parent_id,
      children: post.children_ids&.split&.map(&:to_i) || [],
    }
  end

  field :pools, schema: OpenapiSchema.array("integer") do |post|
    post.pool_ids
  end

  field :thumb_settings, schema: { type: "object", properties: { still_timestamp: { type: %w[number null] } } } do |post|
    output = {}
    if post.is_video?
      output[:still_timestamp] = post.still_timestamp
    end
    output
  end

  ### Tags, Rating, Sources, and Description ###

  field :rating, schema: RATING
  field :locked_tags, schema: OpenapiSchema.array("string") do |post|
    post.locked_tags&.split || []
  end

  field :sources, schema: OpenapiSchema.array("string") do |post|
    post.source.split("\n")
  end

  field :description

  ### Views ###

  # Basic API Output: no categories, better performance
  view :basic do
    field :tags, schema: OpenapiSchema.array("string") do |post|
      post.tag_string.split
    end
  end

  # Extended API Output: includes tag categories
  view :extended do
    field :tags, schema: TAGS_BY_CATEGORY do |post|
      tags = {}
      TagCategory::REVERSE_MAPPING.each do |category_id, category_name|
        tags[category_name] = post.typed_tags(category_id)
      end
      tags
    end
  end
end

# rubocop:enable Lint/RedundantCopDisableDirective, Style/SymbolProc, Metrics/BlockLength
