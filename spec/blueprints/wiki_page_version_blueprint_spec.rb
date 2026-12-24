# frozen_string_literal: true

require "rails_helper"

RSpec.describe WikiPageVersionBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:wiki_page_version).as_json.keys).to match_array(
      %w[
        id wiki_page_id updater_id title body is_locked created_at updated_at other_names
        is_deleted reason parent featured_posts
      ],
    )
  end
end
