# frozen_string_literal: true

class ForumPostVoteBlueprint < Blueprinter::Base
  identifier :id

  fields :forum_post_id, :creator_id, :score, :created_at, :updated_at, :creator_name
end
