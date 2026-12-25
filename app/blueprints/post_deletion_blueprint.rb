# frozen_string_literal: true

class PostDeletionBlueprint < Blueprinter::Base
  identifier :id

  fields :post_id, :deleter_id, :undeleter_id, :reason, :is_undeleted, :source_post_flag_id,
         :created_at, :undeleted_at
end
