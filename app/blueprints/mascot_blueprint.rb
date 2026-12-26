# frozen_string_literal: true

class MascotBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :display_name, :md5, :file_ext, :background_color, :artist_url, :artist_name,
         :active, :created_at, :updated_at, :foreground_color, :is_layered,
         :front_md5, :front_file_ext
  field :available_on, schema: { type: "array", items: { type: "string" }, description: "The names of the sites that show it" }
  field :url_path, schema: { type: "string" }
  field :front_url_path, schema: { type: %w[string null] }
end
