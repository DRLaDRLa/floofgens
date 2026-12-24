# frozen_string_literal: true

class TagBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :post_count, :category, :related_tags, :related_tags_updated_at,
         :created_at, :updated_at, :is_locked
end
