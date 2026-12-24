# frozen_string_literal: true

require "rails_helper"

RSpec.describe AppealBlueprint do
  let(:creator) { create(:user) }
  let(:claimant) { create(:janitor_user) }
  let(:appeal) do
    CurrentUser.scoped(creator) { create(:appeal) }.tap { |appeal| appeal.update_columns(claimant_id: claimant.id) }
  end

  let(:restricted_keys) { %w[id disp_id qtype status handler_id created_at updated_at] }
  let(:full_keys) { restricted_keys + %w[creator_id accused_id reason response] }

  # Goes through the model, since that is where the view is chosen
  def json_for(viewer)
    CurrentUser.scoped(viewer) { appeal.as_json }
  end

  it "uses the restricted view by default" do
    keys = CurrentUser.scoped(creator) { described_class.render_as_hash(appeal).keys }
    expect(keys.map(&:to_s)).to match_array(restricted_keys)
  end

  it "shows only the restricted fields to unrelated users" do
    [User.anonymous, create(:user), create(:privileged_user)].each do |viewer|
      expect(json_for(viewer).keys).to match_array(restricted_keys)
    end
  end

  it "shows the creator everything except the claimant" do
    json = json_for(creator)
    expect(json.keys).to match_array(full_keys)
    expect(json).to include("creator_id" => creator.id, "accused_id" => appeal.accused_id, "reason" => appeal.reason)
  end

  it "shows staff everything" do
    %i[staff_user janitor_user moderator_user admin_user].each do |factory|
      json = json_for(create(factory))
      expect(json.keys).to match_array(full_keys + %w[claimant_id])
      expect(json["claimant_id"]).to eq(claimant.id)
    end
  end
end
