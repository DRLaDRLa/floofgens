# frozen_string_literal: true

Blueprinter.configure do |config|
  config.sort_fields_by = :definition
  # JSON.generate, the default, formats dates differently than the rest of the API
  config.generator = ActiveSupport::JSON
  config.method = :encode
end
