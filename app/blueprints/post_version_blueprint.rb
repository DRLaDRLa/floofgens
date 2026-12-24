# frozen_string_literal: true

# The default view is all that non-staff may see of a hidden version
class PostVersionBlueprint < Blueprinter::Base
  # original_tags records removals as "-tag"
  PREVIOUS_VISIBLE = ->(_field, version, _options) { version.previous_details_visible? }

  identifier :id

  fields :post_id, :version, :updated_at, :is_hidden

  view :details do
    fields :tags, :added_tags
    field :removed_tags, if: PREVIOUS_VISIBLE
    field :original_tags, if: PREVIOUS_VISIBLE

    fields :locked_tags, :added_locked_tags
    field :removed_locked_tags, if: PREVIOUS_VISIBLE

    fields :rating, :rating_changed, :parent_id, :parent_changed, :source, :source_changed,
           :description, :description_changed, :reason, :updater_id, :updater_name
  end
end
