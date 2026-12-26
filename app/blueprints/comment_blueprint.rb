# frozen_string_literal: true

# Rubocop does not understand the Blueprinter block syntax
# rubocop:disable Style/SymbolProc

class CommentBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :post_id, :creator_id, :body, :score,
         :updater_id, :do_not_bump_post, :is_hidden, :is_sticky
  field :warning_type, schema: { type: %w[string null], enum: ["warning", "record", "ban", nil] }
  field :warning_user_id

  field :creator_name, schema: { type: "string" } do |comment|
    comment.creator_name
  end

  field :updater_name, schema: { type: "string" } do |comment|
    comment.updater_name
  end

  field :vote, schema: { type: "integer", enum: [-1, 0, 1], description: "Your vote" } do |comment|
    comment.vote_by
  end
end

# rubocop:enable Style/SymbolProc
