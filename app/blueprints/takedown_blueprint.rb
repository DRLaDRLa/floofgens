# frozen_string_literal: true

class TakedownBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :approver_id, :status, :reason_hidden, :post_count
end
