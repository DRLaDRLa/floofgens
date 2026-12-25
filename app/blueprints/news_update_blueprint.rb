# frozen_string_literal: true

class NewsUpdateBlueprint < Blueprinter::Base
  identifier :id

  fields :message, :creator_id, :updater_id, :created_at, :updated_at
end
