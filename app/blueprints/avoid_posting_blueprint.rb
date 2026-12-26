# frozen_string_literal: true

class AvoidPostingBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :updater_id, :artist_id, :details, :is_active, :created_at, :updated_at

  field :staff_notes, schema: { description: "Only for staff" }, if: ->(_field, _avoid_posting, _options) { CurrentUser.is_staff? }
end
