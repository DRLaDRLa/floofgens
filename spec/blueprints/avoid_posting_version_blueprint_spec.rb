# frozen_string_literal: true

require "rails_helper"

RSpec.describe AvoidPostingVersionBlueprint do
  let(:record) { CurrentUser.scoped(create(:user)) { create(:avoid_posting_version, staff_notes: "secret") } }
  let(:public_keys) { %w[id updater_id avoid_posting_id details is_active updated_at] }

  # Goes through the model, since that is how controllers serialize it
  def json_for(viewer)
    CurrentUser.scoped(viewer) { record.as_json }
  end

  it "hides staff_notes from anonymous users and members" do
    [User.anonymous, create(:user), create(:privileged_user)].each do |viewer|
      expect(json_for(viewer).keys).to match_array(public_keys)
    end
  end

  it "shows staff_notes to staff" do
    %i[staff_user janitor_user moderator_user admin_user].each do |factory|
      json = json_for(create(factory))
      expect(json.keys).to match_array(public_keys + %w[staff_notes])
      expect(json["staff_notes"]).to eq("secret")
    end
  end
end
