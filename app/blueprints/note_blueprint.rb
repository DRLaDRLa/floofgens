# frozen_string_literal: true

class NoteBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :post_id, :x, :y, :width, :height, :is_active, :body,
         :created_at, :updated_at, :version
  field :creator_name, schema: { type: "string" }
end
