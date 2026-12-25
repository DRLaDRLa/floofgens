# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForumPostVoteBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    json = create(:forum_post_vote).as_json
    expect(json.keys).to match_array(
      %w[id forum_post_id creator_id score created_at updated_at creator_name],
    )
    expect(json["creator_name"]).to eq(CurrentUser.name)
  end
end
