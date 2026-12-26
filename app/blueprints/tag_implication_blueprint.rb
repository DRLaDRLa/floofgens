# frozen_string_literal: true

class TagImplicationBlueprint < Blueprinter::Base
  identifier :id

  fields :antecedent_name, :consequent_name, :creator_id, :forum_topic_id
  field :status, schema: { description: "active, processing, queued, pending, retired, deleted, or `error: ` with a message" }
  fields :created_at, :updated_at, :approver_id, :forum_post_id
  field :descendant_names, schema: { type: %w[array null], items: { type: "string" }, description: "All tags that this adds, directly or through other implications" }
  field :reason
end
