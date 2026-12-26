# frozen_string_literal: true

class UserMinimalBlueprint < Blueprinter::Base
  identifier :id

  field :name
  field :level_string, schema: { type: "string" }
  field :favorite_count, schema: { type: "integer" }
end
