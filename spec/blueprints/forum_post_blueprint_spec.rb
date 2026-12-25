# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForumPostBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    json = create(:forum_post).as_json
    expect(json.keys).to match_array(
      %w[
        id topic_id creator_id updater_id body is_hidden created_at updated_at warning_type
        warning_user_id vote_score creator_name updater_name
      ],
    )
    expect(json["creator_name"]).to eq(CurrentUser.name)
    expect(json["updater_name"]).to eq(CurrentUser.name)
  end
end
