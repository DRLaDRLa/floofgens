# frozen_string_literal: true

require "rails_helper"

RSpec.describe PoolVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:pool_version).as_json.keys).to match_array(
      %w[
        id pool_id post_ids added_post_ids removed_post_ids updater_id description
        description_changed name name_changed created_at updated_at is_active category version
      ],
    )
  end
end
