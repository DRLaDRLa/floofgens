# frozen_string_literal: true

class CommentVoteBlueprint < Blueprinter::Base
  identifier :id

  fields :comment_id, :user_id, :score, :created_at, :updated_at
end
