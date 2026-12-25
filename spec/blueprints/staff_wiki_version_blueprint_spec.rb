# frozen_string_literal: true

require "rails_helper"

RSpec.describe StaffWikiVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:staff_wiki_version).as_json.keys).to match_array(
      %w[id staff_wiki_id updater_id claimant_id title body created_at updated_at],
    )
  end
end
