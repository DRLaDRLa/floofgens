# frozen_string_literal: true

class ArtistBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :creator_id, :is_active, :group_name, :created_at, :updated_at,
         :other_names, :linked_user_id, :is_locked, :notes

  association :urls, blueprint: ArtistUrlBlueprint

  view :with_domains do
    field :domains
  end

  # Used by the model, for actions that return the artist directly
  view :without_urls do
    exclude :urls
  end

  # Used inside ArtistUrlBlueprint
  view :nested do
    excludes :urls, :notes
  end
end
