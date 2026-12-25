# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchTrendBlacklistBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:search_trend_blacklist).as_json.keys).to match_array(
      %w[id tag reason creator_id created_at updated_at],
    )
  end
end
