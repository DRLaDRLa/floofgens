# frozen_string_literal: true

class TagTypeVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at
  field :old_type, schema: { description: "A category, as in `Tag`" }
  field :new_type, schema: { description: "A category, as in `Tag`" }
  fields :is_locked, :tag_id, :creator_id
end
