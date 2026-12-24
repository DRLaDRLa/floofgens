# frozen_string_literal: true

class TagTypeVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :old_type, :new_type, :is_locked, :tag_id, :creator_id
end
