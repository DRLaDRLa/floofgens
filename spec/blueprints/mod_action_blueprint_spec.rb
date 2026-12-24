# frozen_string_literal: true

require "rails_helper"

RSpec.describe ModActionBlueprint do
  let(:ticket_values) do
    { "ticket_id" => 5, "status" => "approved", "response" => "done", "status_was" => "pending", "response_was" => "" }
  end
  let(:mod_action) { log_action(:ticket_update, ticket_values.merge("unlisted" => "secret")) }

  def log_action(action, values)
    CurrentUser.scoped(create(:admin_user)) { ModAction.log(action, values) }
  end

  # Goes through the model, since that is how the controller serializes it
  def json_for(viewer, record = mod_action)
    CurrentUser.scoped(viewer) { record.as_json }
  end

  it "includes the same fields for everyone" do
    [User.anonymous, create(:user), create(:janitor_user), create(:moderator_user), create(:admin_user)].each do |viewer|
      expect(json_for(viewer).keys).to match_array(%w[id creator_id created_at updated_at action values])
    end
  end

  it "includes only the values that non-moderators may see" do
    [User.anonymous, create(:user), create(:privileged_user), create(:staff_user), create(:janitor_user)].each do |viewer|
      expect(json_for(viewer)["values"]).to eq("ticket_id" => 5)
    end
  end

  it "includes the known values for moderators" do
    expect(json_for(create(:moderator_user))["values"]).to eq(ticket_values)
  end

  it "includes all values for admins" do
    expect(json_for(create(:admin_user))["values"]).to eq(ticket_values.merge("unlisted" => "secret"))
  end

  it "hides the values of IP bans from everyone but admins" do
    ip_ban = log_action(:ip_ban_create, { "ip_addr" => "1.2.3.4", "reason" => "spam" })
    expect(json_for(create(:moderator_user), ip_ban)["values"]).to eq({})
    expect(json_for(create(:admin_user), ip_ban)["values"]).to eq("ip_addr" => "1.2.3.4", "reason" => "spam")
  end
end
