# frozen_string_literal: true

class PoolBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :creator_id, :description, :is_active, :post_ids, :created_at, :updated_at,
         :category, :creator_name, :post_count
end
