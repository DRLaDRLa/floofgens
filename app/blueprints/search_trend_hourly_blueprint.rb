# frozen_string_literal: true

class SearchTrendHourlyBlueprint < Blueprinter::Base
  fields :tag, :count, :hour, :processed
end
