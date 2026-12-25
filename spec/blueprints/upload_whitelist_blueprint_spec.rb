# frozen_string_literal: true

require "rails_helper"

RSpec.describe UploadWhitelistBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:upload_whitelist).as_json.keys).to match_array(
      %w[id note reason allowed hidden created_at updated_at domain path],
    )
  end
end
