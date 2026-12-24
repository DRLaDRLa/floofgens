# frozen_string_literal: true

class TagAliasBlueprint < Blueprinter::Base
  identifier :id

  fields :antecedent_name, :consequent_name, :creator_id, :forum_topic_id, :status,
         :created_at, :updated_at, :post_count, :approver_id, :forum_post_id, :reason
end
