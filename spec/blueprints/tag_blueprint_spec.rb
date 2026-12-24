# frozen_string_literal: true

require "rails_helper"

RSpec.describe TagBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:tag).as_json.keys).to match_array(
      %w[
        id name post_count category related_tags related_tags_updated_at created_at updated_at
        is_locked
      ],
    )
  end
end
