# frozen_string_literal: true

class DmailBlueprint < Blueprinter::Base
  identifier :id

  field :owner_id, schema: { description: "Whose copy this is. The sender and the recipient each have one." }
  fields :from_id, :to_id, :title, :body, :is_read, :is_deleted,
         :created_at, :updated_at
  field :to_name, schema: { type: %w[string null], description: "With spaces instead of underscores" }
  field :from_name, schema: { type: %w[string null], description: "With spaces instead of underscores" }
end
