# frozen_string_literal: true

class PostFlagBlueprint < Blueprinter::Base
  identifier :id

  fields :post_id, :reason, :reason_name, :is_resolved, :is_deletion,
         :needs_parent_id, :needs_staff_reason, :created_at, :updated_at

  field :creator_id, if: ->(_field, flag, _options) { CurrentUser.can_view_flagger_on_post?(flag) }
  field :note, if: ->(_field, flag, _options) { flag.can_see_note? }
end
