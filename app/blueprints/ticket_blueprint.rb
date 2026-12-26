# frozen_string_literal: true

# Use the full view only if the viewer passes Ticket#can_view?
# The default view isn't public either: qtype and disp_id identify what (or who) was reported
class TicketBlueprint < Blueprinter::Base
  identifier :id

  field :disp_id, schema: { description: "The ID of what was reported. `qtype` says what it is." }
  fields :qtype, :status
  field :handler_id, schema: { description: "0 if nobody has handled it yet" }
  fields :created_at, :updated_at

  field :claimant_id, if: ->(_field, _ticket, _options) { CurrentUser.is_staff? }

  view :full do
    fields :creator_id, :accused_id, :reason, :report_reason, :response
  end
end
