# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchTrendHourlyBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:search_trend_hourly).as_json.keys).to match_array(%w[tag hour count processed])
  end
end
