# frozen_string_literal: true

require "rails_helper"

RSpec.describe ForumTopicBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    json = create(:forum_topic).as_json
    expect(json.keys).to match_array(
      %w[
        id creator_id updater_id title response_count is_sticky is_locked is_hidden
        created_at updated_at category_id last_bumped_at creator_name updater_name
      ],
    )
    expect(json["creator_name"]).to eq(CurrentUser.name)
    expect(json["updater_name"]).to eq(CurrentUser.name)
  end
end
