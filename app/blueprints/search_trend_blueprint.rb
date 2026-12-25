# frozen_string_literal: true

class SearchTrendBlueprint < Blueprinter::Base
  fields :tag, :count, :day

  # Rows are already grouped by tag
  view :graph do
    exclude :tag
  end
end
