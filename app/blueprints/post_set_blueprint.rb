# frozen_string_literal: true

class PostSetBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :shortname, :description, :is_public, :transfer_on_delete, :creator_id
  field :post_ids, schema: OpenapiSchema.array("integer")
  fields :post_count, :created_at, :updated_at
end
