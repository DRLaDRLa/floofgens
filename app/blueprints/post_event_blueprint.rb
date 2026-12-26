# frozen_string_literal: true

class PostEventBlueprint < Blueprinter::Base
  identifier :id

  field :post_id
  field :action, schema: { type: "string", enum: PostEvent.actions.keys }
  field :created_at

  field :creator_id, schema: { type: %w[integer null], description: "`null` if you can't see who flagged the post" } do |post_event|
    post_event.is_creator_visible?(CurrentUser.user) ? post_event.creator_id : nil
  end
end
