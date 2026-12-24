# frozen_string_literal: true

# Use the full view only if the viewer passes Ticket#can_view?
# The default view isn't public either: qtype and disp_id identify what (or who) was reported
class TicketBlueprint < Blueprinter::Base
  identifier :id

  fields :disp_id, :qtype, :status, :handler_id, :created_at, :updated_at

  field :claimant_id, if: ->(_field, _ticket, _options) { CurrentUser.is_staff? }

  view :full do
    fields :creator_id, :accused_id, :reason, :report_reason, :response
  end
end
