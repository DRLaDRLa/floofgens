# frozen_string_literal: true

class ArtistUrlBlueprint < Blueprinter::Base
  identifier :id

  fields :artist_id, :url, :normalized_url, :created_at, :updated_at, :is_active

  view :with_artist do
    # The lambda avoids a circular load, since ArtistBlueprint uses this class
    association :artist, blueprint: ->(_artist) { ArtistBlueprint }, view: :nested, schema: { "$ref": "#/components/schemas/ArtistNested" },
                         if: ->(_field, artist_url, _options) { artist_url.artist }
  end
end
