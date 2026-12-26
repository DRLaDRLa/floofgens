# frozen_string_literal: true

class ArtistVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :artist_id, :name, :updater_id, :is_active, :group_name, :created_at, :updated_at
  field :other_names, schema: OpenapiSchema.array("string")
  field :urls, schema: OpenapiSchema.array("string")
  field :notes_changed
end
