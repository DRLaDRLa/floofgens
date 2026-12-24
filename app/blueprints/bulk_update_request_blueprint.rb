# frozen_string_literal: true

class BulkUpdateRequestBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :forum_topic_id, :script, :status, :created_at, :updated_at,
         :approver_id, :forum_post_id, :title
end
