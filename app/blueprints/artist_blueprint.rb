# frozen_string_literal: true

class ArtistBlueprint < Blueprinter::Base
  identifier :id

  fields :name, :creator_id, :is_active, :group_name, :created_at, :updated_at
  field :other_names, schema: OpenapiSchema.array("string")
  fields :linked_user_id, :is_locked
  field :notes, schema: { type: %w[string null], description: "The text of the wiki page with the same name" }

  association :urls, blueprint: ArtistUrlBlueprint, schema: OpenapiSchema.array_of("ArtistUrl")

  view :with_domains do
    field :domains, schema: {
      type: "array",
      description: "The sites that the artist's posts come from, each as a domain and how many of up to 100 posts link to it",
      items: { type: "array", prefixItems: [{ type: "string" }, { type: "integer" }], minItems: 2, maxItems: 2 },
    }
  end

  # Used inside ArtistUrlBlueprint
  view :nested do
    excludes :urls, :notes
  end
end
