# frozen_string_literal: true

class PoolBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :creator_id, :description, :is_active
  field :post_ids, schema: OpenapiSchema.array("integer")
  fields :created_at, :updated_at
  field :category, schema: { enum: %w[series collection] }
  field :creator_name, schema: { type: "string" }
  field :post_count, schema: { type: "integer" }
end
