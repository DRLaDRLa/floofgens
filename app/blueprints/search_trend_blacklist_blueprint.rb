# frozen_string_literal: true

class SearchTrendBlacklistBlueprint < Blueprinter::Base
  identifier :id

  fields :tag, :reason, :creator_id, :created_at, :updated_at
end
