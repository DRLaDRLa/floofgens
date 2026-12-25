# frozen_string_literal: true

require "rails_helper"

RSpec.describe EditHistoryBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:edit_history).as_json.keys).to match_array(
      %w[id created_at updated_at body subject versionable_type versionable_id version user_id],
    )
  end
end
