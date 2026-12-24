# frozen_string_literal: true

class UploadBlueprint < Blueprinter::Base
  STAFF = ->(_field, _upload, _options) { CurrentUser.is_staff? }

  identifier :id

  fields :uploader_id, :uploader_name, :post_id, :duplicate_post_id, :parent_id,
         :source, :rating, :description, :tag_string, :submitted_tag_string,
         :locked_tags, :locked_rating, :as_pending,
         :md5, :file_ext, :file_size, :image_width, :image_height,
         :is_animated, :has_sound, :duration,
         :status, :processing_step, :error_message, :warning_messages,
         :created_at, :updated_at, :processing_started_at, :processed_at, :requeued_at

  field :backtrace, if: STAFF
  field :md5_confirmation, if: STAFF
end
