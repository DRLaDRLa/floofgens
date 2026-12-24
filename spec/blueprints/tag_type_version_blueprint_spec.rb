# frozen_string_literal: true

require "rails_helper"

RSpec.describe TagTypeVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:tag_type_version).as_json.keys).to match_array(
      %w[
        id created_at updated_at old_type new_type is_locked tag_id creator_id
      ],
    )
  end
end
