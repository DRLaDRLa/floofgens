# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostDisapprovalBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:post_disapproval).as_json.keys).to match_array(
      %w[id user_id post_id reason message created_at updated_at],
    )
  end
end
