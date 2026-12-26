# frozen_string_literal: true

class AvoidPostingVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :updater_id, :avoid_posting_id, :details, :is_active, :updated_at

  field :staff_notes, schema: { description: "Only for staff" }, if: ->(_field, _version, _options) { CurrentUser.is_staff? }
end
