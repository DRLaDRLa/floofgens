# frozen_string_literal: true

require "rails_helper"

RSpec.describe UploadUrlRuleBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:upload_url_rule).as_json.keys).to match_array(
      %w[
        id label pattern replacement message handling enabled creator_id updater_id
        created_at updated_at
      ],
    )
  end
end
