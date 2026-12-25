# frozen_string_literal: true

class StaffWikiVersionBlueprint < Blueprinter::Base
  identifier :id

  fields :staff_wiki_id, :updater_id, :claimant_id, :title, :body, :created_at, :updated_at
end
