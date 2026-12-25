# frozen_string_literal: true

require "rails_helper"

RSpec.describe SearchTrendBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:search_trend).as_json.keys).to match_array(%w[tag day count])
  end
end
