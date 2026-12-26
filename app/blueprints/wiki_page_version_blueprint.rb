# frozen_string_literal: true

class WikiPageVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :wiki_page_id, :updater_id, :title, :body, :is_locked, :created_at, :updated_at
  field :other_names, schema: OpenapiSchema.array("string")
  fields :is_deleted, :reason, :parent
  field :featured_posts, schema: OpenapiSchema.array("integer")
end
