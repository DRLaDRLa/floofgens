# frozen_string_literal: true

require "rails_helper"

RSpec.describe HelpPageBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:help_page).as_json.keys).to match_array(
      %w[id created_at updated_at name wiki_page related title],
    )
  end
end
