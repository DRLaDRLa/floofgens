# frozen_string_literal: true

class ForumTopicBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :updater_id, :title, :response_count, :is_sticky, :is_locked, :is_hidden,
         :created_at, :updated_at, :category_id, :last_bumped_at
  field :creator_name, schema: { type: "string" }
  field :updater_name, schema: { type: "string" }
end
