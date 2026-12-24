# frozen_string_literal: true

require "rails_helper"

RSpec.describe BulkUpdateRequestBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:bulk_update_request).as_json.keys).to match_array(
      %w[
        id user_id forum_topic_id script status created_at updated_at approver_id forum_post_id
        title
      ],
    )
  end
end
