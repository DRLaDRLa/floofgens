# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostViewCountBlueprint do
  include_context "as admin"

  it "includes only the listed fields" do
    expect(create(:post_view_count).as_json.keys).to match_array(%w[post_id total_views index_dirty])
  end
end
