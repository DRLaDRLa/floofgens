# frozen_string_literal: true

require "rails_helper"

RSpec.describe WikiPageBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:wiki_page).as_json.keys).to match_array(
      %w[
        id creator_id title body is_locked created_at updated_at updater_id other_names
        is_deleted parent featured_posts creator_name category_id
      ],
    )
  end

  it "includes the creator's name and the tag's category" do
    creator = create(:user)
    wiki_page = CurrentUser.scoped(creator) { create(:wiki_page) }
    create(:tag, name: wiki_page.title, category: 1)
    expect(wiki_page.reload.as_json).to include("creator_name" => creator.name, "category_id" => 1)
  end
end
