# frozen_string_literal: true

# Use the full view only if the viewer passes Appeal#can_view?
class AppealBlueprint < Blueprinter::Base
  identifier :id

  fields :disp_id, :qtype, :status, :handler_id, :created_at, :updated_at

  field :claimant_id, if: ->(_field, _appeal, _options) { CurrentUser.is_staff? }

  view :full do
    fields :creator_id, :accused_id, :reason, :response
  end
end
