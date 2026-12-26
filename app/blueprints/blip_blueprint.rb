# frozen_string_literal: true

class BlipBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :body, :response_to, :is_deleted, :created_at, :updated_at
  field :warning_type, schema: { type: %w[string null], enum: ["warning", "record", "ban", nil] }
  fields :warning_user_id, :updater_id
  field :creator_name, schema: { type: "string" }
end
