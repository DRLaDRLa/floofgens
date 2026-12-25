# frozen_string_literal: true

require "rails_helper"

RSpec.describe BlipBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    json = create(:blip).as_json
    expect(json.keys).to match_array(
      %w[
        id creator_id body response_to is_deleted created_at updated_at warning_type
        warning_user_id updater_id creator_name
      ],
    )
    expect(json["creator_name"]).to eq(CurrentUser.name)
  end
end
