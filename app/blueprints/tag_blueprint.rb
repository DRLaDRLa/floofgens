# frozen_string_literal: true

class TagBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :post_count
  field :category, schema: { enum: TagCategory::REVERSE_MAPPING.keys, description: TagCategory::REVERSE_MAPPING.map { |id, name| "#{id}: #{name}" }.join(", ") }
  fields :related_tags, :related_tags_updated_at,
         :created_at, :updated_at, :is_locked
end
