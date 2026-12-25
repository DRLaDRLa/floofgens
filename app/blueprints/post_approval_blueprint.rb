# frozen_string_literal: true

class PostApprovalBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :post_id, :created_at, :updated_at
end
