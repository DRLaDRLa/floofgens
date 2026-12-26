# frozen_string_literal: true

class ForumPostBlueprint < Blueprinter::Base
  identifier :id

  fields :topic_id, :creator_id, :updater_id, :body, :is_hidden, :created_at, :updated_at
  field :warning_type, schema: { type: %w[string null], enum: ["warning", "record", "ban", nil] }
  field :warning_user_id
  field :vote_score, schema: { type: %w[string null], description: "For tag change requests: the average vote, from \"-1.0\" to \"1.0\". Votes of 2 count as 0." }
  field :creator_name, schema: { type: "string" }
  field :updater_name, schema: { type: "string" }
end
