# frozen_string_literal: true

class PostVoteBlueprint < Blueprinter::Base
  identifier :id

  fields :post_id, :user_id, :score, :created_at, :updated_at
end
