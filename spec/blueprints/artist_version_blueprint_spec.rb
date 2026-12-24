# frozen_string_literal: true

require "rails_helper"

RSpec.describe ArtistVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:artist_version).as_json.keys).to match_array(
      %w[
        id artist_id name updater_id is_active group_name created_at updated_at other_names urls
        notes_changed
      ],
    )
  end
end
