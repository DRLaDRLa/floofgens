# frozen_string_literal: true

class ExceptionLogBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :class_name, :version

  # Scrubbed of IPs and emails for non-admins, same as the HTML views
  field :viewable_extra_params, name: :extra_params
  field :viewable_message, name: :message

  fields :trace, :code, :user_id
end
