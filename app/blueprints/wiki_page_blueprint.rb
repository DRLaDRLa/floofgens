# frozen_string_literal: true

class WikiPageBlueprint < Blueprinter::Base
  identifier :id

  fields :creator_id, :title, :body, :is_locked, :created_at, :updated_at, :updater_id,
         :other_names, :is_deleted, :parent, :featured_posts, :creator_name, :category_id
end
