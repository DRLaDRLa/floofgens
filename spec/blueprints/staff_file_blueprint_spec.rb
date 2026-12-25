# frozen_string_literal: true

require "rails_helper"

RSpec.describe StaffFileBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:staff_file).as_json.keys).to match_array(
      %w[
        id creator_id storage_id md5 file_ext file_size original_filename title description
        created_at updated_at
      ],
    )
  end
end
