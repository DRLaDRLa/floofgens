# frozen_string_literal: true

class StaffWikiBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :updater_id, :claimant_id, :title, :body, :created_at, :updated_at
end
