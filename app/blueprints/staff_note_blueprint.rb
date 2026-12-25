# frozen_string_literal: true

class StaffNoteBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :user_id, :creator_id, :body, :is_deleted, :updater_id
end
