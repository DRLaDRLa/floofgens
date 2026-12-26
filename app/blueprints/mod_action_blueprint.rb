# frozen_string_literal: true

class ModActionBlueprint < Blueprinter::Base
  identifier :id

  # ModAction#values only returns what the current user may see
  fields :creator_id, :created_at, :updated_at, :action
  field :values, schema: { type: "object", description: "Depends on `action`" }
end
