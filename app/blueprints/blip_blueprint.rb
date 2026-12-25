# frozen_string_literal: true

class BlipBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :body, :response_to, :is_deleted, :created_at, :updated_at,
         :warning_type, :warning_user_id, :updater_id, :creator_name
end
