# frozen_string_literal: true

class HelpPageBlueprint < Blueprinter::Base
  identifier :id

  fields :created_at, :updated_at, :name, :wiki_page, :related, :title
end
