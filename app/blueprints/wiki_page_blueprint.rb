# frozen_string_literal: true

class WikiPageBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :title, :body, :is_locked, :created_at, :updated_at, :updater_id
  field :other_names, schema: OpenapiSchema.array("string")
  fields :is_deleted, :parent
  field :featured_posts, schema: OpenapiSchema.array("integer")
  field :creator_name, schema: { type: "string" }
  field :category_id, schema: { type: %w[integer null], description: "The category of the tag with the same name, as listed in `Tag`" }
end
