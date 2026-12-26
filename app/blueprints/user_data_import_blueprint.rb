# frozen_string_literal: true

class UserDataImportBlueprint < Blueprinter::Base
  identifier :id

  fields :user_id, :status, :created_at, :updated_at, :error_message,
         :favorites_total, :favorites_imported, :sets_total, :sets_imported
end
