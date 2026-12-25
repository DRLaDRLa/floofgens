# frozen_string_literal: true

require "rails_helper"

RSpec.describe StaffNoteBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:staff_note).as_json.keys).to match_array(
      %w[id created_at updated_at user_id creator_id body is_deleted updater_id],
    )
  end
end
