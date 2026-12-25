# frozen_string_literal: true

class EmailBlacklistBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :domain, :creator_id, :reason
end
