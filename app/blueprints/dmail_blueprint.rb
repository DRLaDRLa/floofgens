# frozen_string_literal: true

class DmailBlueprint < Blueprinter::Base
  identifier :id

  fields :owner_id, :from_id, :to_id, :title, :body, :is_read, :is_deleted,
         :created_at, :updated_at, :to_name, :from_name
end
