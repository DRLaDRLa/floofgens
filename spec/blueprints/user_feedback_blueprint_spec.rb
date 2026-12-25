# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserFeedbackBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:user_feedback).as_json.keys).to match_array(
      %w[id user_id creator_id category body created_at updated_at updater_id is_deleted],
    )
  end
end
