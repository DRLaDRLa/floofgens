# frozen_string_literal: true

class NoteVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :note_id, :post_id, :updater_id, :x, :y, :width, :height, :is_active, :body,
         :created_at, :updated_at, :version
end
