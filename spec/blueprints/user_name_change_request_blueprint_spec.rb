# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserNameChangeRequestBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:user_name_change_request).as_json.keys).to match_array(
      %w[
        id status user_id approver_id original_name desired_name change_reason
        rejection_reason created_at updated_at
      ],
    )
  end
end
