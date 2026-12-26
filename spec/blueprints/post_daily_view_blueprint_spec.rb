# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostDailyViewBlueprint do
  include_context "as admin"

  it "includes only the listed fields" do
    expect(create(:post_daily_view).as_json.keys).to match_array(%w[post_id viewed_on view_count])
  end
end
