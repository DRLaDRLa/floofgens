# frozen_string_literal: true

require "rails_helper"

RSpec.describe TicketBlueprint do
  let(:creator) { create(:user) }
  let(:claimant) { create(:moderator_user) }
  # Post tickets are visible to all staff, user tickets to moderators and above
  let(:post_ticket) { create_ticket(:post_type) }
  let(:user_ticket) { create_ticket }

  let(:restricted_keys) { %w[id disp_id qtype status handler_id created_at updated_at] }
  let(:full_keys) { restricted_keys + %w[creator_id accused_id reason report_reason response] }

  def create_ticket(*traits)
    CurrentUser.scoped(creator) { create(:ticket, *traits) }.tap { |ticket| ticket.update_columns(claimant_id: claimant.id) }
  end

  # Goes through the model, since that is where the view is chosen
  def json_for(ticket, viewer)
    CurrentUser.scoped(viewer) { ticket.as_json }
  end

  it "uses the restricted view by default" do
    keys = CurrentUser.scoped(creator) { described_class.render_as_hash(post_ticket).keys }
    expect(keys.map(&:to_s)).to match_array(restricted_keys)
  end

  it "shows only the restricted fields to unrelated users" do
    [User.anonymous, create(:user), create(:privileged_user)].each do |viewer|
      expect(json_for(post_ticket, viewer).keys).to match_array(restricted_keys)
      expect(json_for(user_ticket, viewer).keys).to match_array(restricted_keys)
    end
  end

  it "shows the creator everything except the claimant" do
    json = json_for(post_ticket, creator)
    expect(json.keys).to match_array(full_keys)
    expect(json).to include("creator_id" => creator.id, "reason" => post_ticket.reason, "report_reason" => post_ticket.report_reason)
  end

  it "shows staff who can view the ticket everything" do
    %i[staff_user janitor_user moderator_user admin_user].each do |factory|
      json = json_for(post_ticket, create(factory))
      expect(json.keys).to match_array(full_keys + %w[claimant_id])
      expect(json["claimant_id"]).to eq(claimant.id)
    end
  end

  it "hides the contents from staff who cannot access the reported content" do
    # The set is private, so janitors cannot see it
    set_ticket = create_ticket(:set_type)
    expect(json_for(set_ticket, create(:janitor_user)).keys).to match_array(restricted_keys + %w[claimant_id])
    expect(json_for(set_ticket, create(:moderator_user)).keys).to match_array(full_keys + %w[claimant_id])
  end

  it "hides the contents of user tickets from staff below moderator" do
    expect(json_for(user_ticket, create(:janitor_user)).keys).to match_array(restricted_keys + %w[claimant_id])
    expect(json_for(user_ticket, create(:moderator_user)).keys).to match_array(full_keys + %w[claimant_id])
  end
end
