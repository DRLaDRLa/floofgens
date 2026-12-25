# frozen_string_literal: true

class StaffFileBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :storage_id, :md5, :file_ext, :file_size, :original_filename,
         :title, :description, :created_at, :updated_at
end
