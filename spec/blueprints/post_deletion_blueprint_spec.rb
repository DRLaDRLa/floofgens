# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostDeletionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:post_deletion).as_json.keys).to match_array(
      %w[id post_id deleter_id undeleter_id reason is_undeleted source_post_flag_id created_at undeleted_at],
    )
  end
end
