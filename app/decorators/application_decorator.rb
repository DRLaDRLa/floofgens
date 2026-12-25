# frozen_string_literal: true

class ApplicationDecorator < Draper::Decorator
  # NOTE: Without this, decorated records are not serialized with their model's blueprint
  delegate :as_json, :serializable_hash
end
