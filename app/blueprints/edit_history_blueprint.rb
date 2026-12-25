# frozen_string_literal: true

class EditHistoryBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :body, :subject, :versionable_type, :versionable_id,
         :version, :user_id
end
