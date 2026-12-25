# frozen_string_literal: true

class PostDisapprovalBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :post_id, :reason, :message, :created_at, :updated_at
end
