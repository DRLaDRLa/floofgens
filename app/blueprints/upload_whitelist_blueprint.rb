# frozen_string_literal: true

class UploadWhitelistBlueprint < Blueprinter::Base
  identifier :id

  fields :note, :reason, :allowed, :hidden, :created_at, :updated_at, :domain, :path
end
