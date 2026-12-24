# frozen_string_literal: true

class ArtistVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :artist_id, :name, :updater_id, :is_active, :group_name, :created_at, :updated_at,
         :other_names, :urls, :notes_changed
end
