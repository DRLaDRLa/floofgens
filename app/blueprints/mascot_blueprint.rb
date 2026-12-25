# frozen_string_literal: true

class MascotBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :display_name, :md5, :file_ext, :background_color, :artist_url, :artist_name,
         :active, :created_at, :updated_at, :available_on, :foreground_color, :is_layered,
         :front_md5, :front_file_ext, :url_path, :front_url_path
end
