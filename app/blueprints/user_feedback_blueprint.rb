# frozen_string_literal: true

class UserFeedbackBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :creator_id, :category, :body, :created_at, :updated_at, :updater_id, :is_deleted
end
