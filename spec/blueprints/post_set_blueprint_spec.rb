# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostSetBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:post_set).as_json.keys).to match_array(
      %w[
        id name shortname description is_public transfer_on_delete creator_id post_ids
        post_count created_at updated_at
      ],
    )
  end
end
