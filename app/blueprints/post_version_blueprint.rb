# frozen_string_literal: true

# The default view is all that non-staff may see of a hidden version
class PostVersionBlueprint < Blueprinter::Base
  # original_tags records removals as "-tag"
  PREVIOUS_VISIBLE = ->(_field, version, _options) { version.previous_details_visible? }

  identifier :id

  fields :post_id, :version, :updated_at, :is_hidden

  view :details do
    field :tags
    field :added_tags, schema: OpenapiSchema.array("string")
    field :removed_tags, if: PREVIOUS_VISIBLE, schema: OpenapiSchema.array("string")
    field :original_tags, if: PREVIOUS_VISIBLE, schema: { **OpenapiSchema.array("string"), description: "The changes as the user typed them" }

    field :locked_tags
    field :added_locked_tags, schema: OpenapiSchema.array("string")
    field :removed_locked_tags, if: PREVIOUS_VISIBLE, schema: OpenapiSchema.array("string")

    fields :rating, :rating_changed, :parent_id, :parent_changed, :source, :source_changed,
           :description, :description_changed, :reason, :updater_id
    field :updater_name, schema: { type: "string" }
  end
end
