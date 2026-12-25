# frozen_string_literal: true

class ForumPostBlueprint < Blueprinter::Base
  identifier :id

  fields :topic_id, :creator_id, :updater_id, :body, :is_hidden, :created_at, :updated_at,
         :warning_type, :warning_user_id, :vote_score, :creator_name, :updater_name
end
