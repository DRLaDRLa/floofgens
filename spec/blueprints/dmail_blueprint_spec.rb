# frozen_string_literal: true

require "rails_helper"

RSpec.describe DmailBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    dmail = create(:dmail)
    json = dmail.as_json
    expect(json.keys).to match_array(
      %w[
        id owner_id from_id to_id title body is_read is_deleted created_at updated_at to_name
        from_name
      ],
    )
    expect(json["to_name"]).to eq(dmail.to.pretty_name)
    expect(json["from_name"]).to eq(dmail.from.pretty_name)
  end
end
