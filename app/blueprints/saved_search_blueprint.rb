# frozen_string_literal: true

class SavedSearchBlueprint < Blueprinter::Base
  identifier :id

  fields :query, :name, :is_tracked, :is_subscription, :created_at, :updated_at

  # The watermark in force on the site serving the request
  field :last_seen_post_id, schema: { type: %w[integer null], description: "Newer posts count as new" } do |saved_search, _options|
    saved_search.watermark
  end

  field :tag_count, schema: { type: "integer", description: "Only for the saved search of your tag subscriptions" }, if: ->(_field, saved_search, _options) { saved_search.is_subscription? } do |saved_search, _options|
    TagSubscription.where(user_id: saved_search.user_id).count
  end

  field :new_count, schema: { type: %w[integer null], description: "The number of new posts, up to 100. `null` if it isn't tracked or known." } do |saved_search, options|
    options[:counts].is_a?(Hash) ? options[:counts][saved_search.id] : nil
  end
end
