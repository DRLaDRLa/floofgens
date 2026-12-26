# frozen_string_literal: true

class UploadKarmaEventBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :creator_id, :post_id
  field :reason, schema: { type: "string", enum: UploadKarmaEvent.reasons.keys }
  fields :delta, :balance
  field :extra_data, schema: { type: "object" }
  field :created_at
end
