# frozen_string_literal: true

class PostReplacementBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :post_id, :creator_id, :approver_id, :file_ext, :file_size,
         :image_height, :image_width, :md5, :source, :file_name
  field :status, schema: { enum: %w[pending approved rejected promoted original] }
  fields :reason, :sequence_number
end
