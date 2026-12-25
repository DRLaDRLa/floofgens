# frozen_string_literal: true

namespace :openapi do
  desc "Regenerate openapi/openapi.yaml from openapi/source.yaml and the blueprints"
  task generate: :environment do
    File.write(OpenapiSchema::OUTPUT_PATH, OpenapiSchema.render)
  end
end
