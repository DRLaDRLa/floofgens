# frozen_string_literal: true

require "rails_helper"

RSpec.describe CommentVoteBlueprint do
  include_context "as admin"

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields" do
    expect(create(:comment_vote).as_json.keys).to match_array(
      %w[id comment_id user_id score created_at updated_at],
    )
  end
end
