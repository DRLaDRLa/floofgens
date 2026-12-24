# frozen_string_literal: true

class TagImplicationBlueprint < Blueprinter::Base
  identifier :id

  fields :antecedent_name, :consequent_name, :creator_id, :forum_topic_id, :status,
         :created_at, :updated_at, :approver_id, :forum_post_id, :descendant_names, :reason
end
