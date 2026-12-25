# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostReplacementBlueprint do
  let(:creator) { create(:user) }
  let(:replacement) { create(:post_replacement, creator: creator) }

  # Goes through the model, since that is how the controller serializes it
  it "includes only the listed fields, for admins and the creator too" do
    [User.anonymous, create(:user), creator, create(:admin_user)].each do |viewer|
      CurrentUser.scoped(viewer) do
        expect(replacement.as_json.keys).to match_array(
          %w[
            id created_at updated_at post_id creator_id approver_id file_ext file_size image_height
            image_width md5 source file_name status reason sequence_number
          ],
        )
      end
    end
  end
end
