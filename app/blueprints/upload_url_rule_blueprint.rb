# frozen_string_literal: true

class UploadUrlRuleBlueprint < Blueprinter::Base
  identifier :id

  fields :label, :pattern, :replacement, :message, :handling, :enabled,
         :creator_id, :updater_id, :created_at, :updated_at
end
