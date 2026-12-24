# frozen_string_literal: true

require "rails_helper"

RSpec.describe NoteBlueprint do
  let(:creator) { create(:user) }
  let(:note) { CurrentUser.scoped(creator) { create(:note) } }

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    json = note.as_json
    expect(json.keys).to match_array(
      %w[id creator_id post_id x y width height is_active body created_at updated_at version creator_name],
    )
    expect(json["creator_name"]).to eq(creator.name)
  end
end
