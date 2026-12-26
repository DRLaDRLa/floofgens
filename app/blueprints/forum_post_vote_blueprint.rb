# frozen_string_literal: true

class ForumPostVoteBlueprint < Blueprinter::Base
  identifier :id

  fields :forum_post_id, :creator_id
  field :score, schema: { description: "1: for it, 0: neutral, -1: against it, 2: the change should go the other way" }
  fields :created_at, :updated_at
  field :creator_name, schema: { type: "string" }
end
