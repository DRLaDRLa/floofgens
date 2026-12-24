# frozen_string_literal: true

require "rails_helper"

RSpec.describe PoolBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:pool).as_json.keys).to match_array(
      %w[
        id name creator_id description is_active post_ids created_at updated_at category
        creator_name post_count
      ],
    )
  end

  it "includes the creator's name and the number of posts" do
    creator = create(:user)
    pool = CurrentUser.scoped(creator) { create(:pool, post_ids: [create(:post).id]) }
    expect(pool.reload.as_json).to include("creator_name" => creator.name, "post_count" => 1)
  end
end
