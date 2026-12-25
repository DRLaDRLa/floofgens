# frozen_string_literal: true

# rubocop:disable Lint/RedundantCopDisableDirective, Style/SymbolProc, Metrics/BlockLength

class PostThumbnailBlueprint < Blueprinter::Base
  identifier :id

  field :created_at

  ### File Information ###
  field :md5
  field :file_ext
  field :image_width, name: :width
  field :image_height, name: :height
  field :file_size, name: :size
  field :duration, schema: { type: %w[number null] } do |post|
    post.duration&.to_f
  end

  field :preview_url, schema: { type: %w[string null] } do |post|
    post.visible? ? post.preview_file_url : nil
  end
  field :preview_webp, schema: { type: %w[string null] } do |post|
    post.visible? ? post.preview_file_url(:preview_webp) : nil
  end
  field :sample_url, schema: { type: %w[string null] } do |post|
    post.visible? ? post.sample_url : nil
  end
  field :file_url, schema: { type: %w[string null] } do |post|
    post.visible? ? post.file_url : nil
  end
  field :preview_width, schema: { type: "integer" }
  field :preview_height, schema: { type: "integer" }

  ### Post Metadata ###

  field :uploader_id
  field :uploader_name, name: :uploader, schema: { type: "string" }

  field :score
  field :fav_count
  field :is_favorited?, name: :is_favorited, schema: { type: "boolean" }
  field :vote_by, name: :vote, schema: PostBlueprint::VOTE
  field :comment_count, schema: { type: "integer" } do |post|
    post.visible_comment_count(CurrentUser.user)
  end

  field :flags, schema: { type: "string", description: "Space-separated: pending, flagged, deleted" } do |post|
    flags = []
    flags << "pending" if post.is_pending?
    flags << "flagged" if post.is_flagged?
    flags << "deleted" if post.is_deleted?
    flags.join(" ")
  end

  field :pools, schema: { type: "string", description: "Space-separated pool IDs" } do |post|
    post.pool_ids.join(" ")
  end

  ### Tags, Rating, etc ###

  field :rating, schema: PostBlueprint::RATING
  field :tag_string, name: :tags
end

# rubocop:enable Lint/RedundantCopDisableDirective, Style/SymbolProc, Metrics/BlockLength
