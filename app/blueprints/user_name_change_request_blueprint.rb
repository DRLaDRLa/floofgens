# frozen_string_literal: true

class UserNameChangeRequestBlueprint < Blueprinter::Base
  identifier :id

  fields :status, :user_id, :approver_id, :original_name, :desired_name, :change_reason,
         :rejection_reason, :created_at, :updated_at
end
