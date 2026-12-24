# frozen_string_literal: true

require "rails_helper"

RSpec.describe TagAliasBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:tag_alias).as_json.keys).to match_array(
      %w[
        id antecedent_name consequent_name creator_id forum_topic_id status created_at
        updated_at post_count approver_id forum_post_id reason
      ],
    )
  end
end
