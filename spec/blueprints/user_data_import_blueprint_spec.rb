# frozen_string_literal: true

require "rails_helper"

RSpec.describe UserDataImportBlueprint do
  include_context "as admin"

  it "includes only the listed fields" do
    expect(create(:user_data_import).as_json.keys).to match_array(
      %w[id user_id status created_at updated_at error_message favorites_total favorites_imported sets_total sets_imported],
    )
  end
end
