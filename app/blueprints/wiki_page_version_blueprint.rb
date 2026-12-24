# frozen_string_literal: true

class WikiPageVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :wiki_page_id, :updater_id, :title, :body, :is_locked, :created_at, :updated_at,
         :other_names, :is_deleted, :reason, :parent, :featured_posts
end
