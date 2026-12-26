# frozen_string_literal: true

class UploadBlueprint < Blueprinter::Base
  STAFF = ->(_field, _upload, _options) { CurrentUser.is_staff? }

  identifier :id

  field :uploader_id
  field :uploader_name, schema: { type: "string" }
  field :post_id, schema: { description: "The new post, once the upload is `completed`" }
  field :duplicate_post_id, schema: { type: %w[integer null], description: "The post that already has this file" }
  fields :parent_id,
         :source, :rating, :description, :tag_string, :submitted_tag_string,
         :locked_tags, :locked_rating, :as_pending,
         :md5, :file_ext, :file_size, :image_width, :image_height,
         :is_animated, :has_sound
  field :duration, schema: { type: %w[string null], description: "Seconds" }
  field :status, schema: { description: "`pending`, `queued`, `processing`, `completed`, `failed`, or `duplicate: ` with the ID of the other post" }
  fields :processing_step, :error_message
  field :warning_messages, schema: OpenapiSchema.array("string")
  fields :created_at, :updated_at, :processing_started_at, :processed_at, :requeued_at

  field :backtrace, if: STAFF
  field :md5_confirmation, if: STAFF
end
