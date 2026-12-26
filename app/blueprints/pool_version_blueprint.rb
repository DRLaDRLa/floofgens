# frozen_string_literal: true

class PoolVersionBlueprint < Blueprinter::Base
  identifier :id

  field :pool_id
  field :post_ids, schema: OpenapiSchema.array("integer")
  field :added_post_ids, schema: OpenapiSchema.array("integer")
  field :removed_post_ids, schema: OpenapiSchema.array("integer")
  fields :updater_id, :description, :description_changed, :name, :name_changed,
         :created_at, :updated_at, :is_active, :category, :version
end
