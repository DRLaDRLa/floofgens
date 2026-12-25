# frozen_string_literal: true

class PostReplacementBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :post_id, :creator_id, :approver_id, :file_ext, :file_size,
         :image_height, :image_width, :md5, :source, :file_name, :status, :reason, :sequence_number
end
