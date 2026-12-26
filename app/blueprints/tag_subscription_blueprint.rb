# frozen_string_literal: true

class TagSubscriptionBlueprint < Blueprinter::Base
  identifier :id

  fields :tag_id, :created_at

  field(:tag_name, schema: { type: "string" }) { |sub, _options| sub.tag.name }
  field(:category, schema: { type: "integer" }) { |sub, _options| sub.tag.category }
end
