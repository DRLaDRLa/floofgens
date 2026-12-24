# frozen_string_literal: true

require "rails_helper"

RSpec.describe NoteVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:note_version).as_json.keys).to match_array(
      %w[id note_id post_id updater_id x y width height is_active body created_at updated_at version],
    )
  end
end
