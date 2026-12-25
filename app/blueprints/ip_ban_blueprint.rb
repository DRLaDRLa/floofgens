# frozen_string_literal: true

class IpBanBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :reason, :created_at, :updated_at
end
