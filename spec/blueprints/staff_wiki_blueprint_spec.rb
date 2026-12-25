# frozen_string_literal: true

require "rails_helper"

RSpec.describe StaffWikiBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:staff_wiki).as_json.keys).to match_array(
      %w[id creator_id updater_id claimant_id title body created_at updated_at],
    )
  end
end
