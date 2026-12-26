# frozen_string_literal: true

class DbExportBlueprint < Blueprinter::Base
  field :name
  field :file_name, schema: { type: "string" }
  field :file_size
  field :checksum, schema: { description: "The SHA-256 hash of the file" }
  field :updated_at
  field :url, schema: { type: "string" }
end
