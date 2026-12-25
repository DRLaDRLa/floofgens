# frozen_string_literal: true

require "rails_helper"

RSpec.describe TakedownBlueprint do
  let(:creator) { create(:user) }
  let(:takedown) { CurrentUser.scoped(creator) { create(:takedown) } }

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields, for admins and the creator too" do
    [User.anonymous, create(:user), creator, create(:admin_user)].each do |viewer|
      CurrentUser.scoped(viewer) do
        expect(takedown.as_json.keys).to match_array(
          %w[id created_at updated_at approver_id status reason_hidden post_count],
        )
      end
    end
  end
end
