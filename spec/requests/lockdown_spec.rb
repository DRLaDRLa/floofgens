# frozen_string_literal: true

require "rails_helper"

# ApplicationController#check_lockdown: what users are told, and the endpoints
# outside a feature's main controller that its toggle has to cover.
RSpec.describe Security::Lockdown do
  include_context "as admin"

  let(:member)  { create(:user) }
  let(:janitor) { create(:janitor_user) }

  def lock_down(feature)
    allow(described_class).to receive(:"#{feature}_disabled?").and_return(true)
  end

  it "names every feature that can be locked down" do
    toggles = described_class.methods(false).grep(/_disabled\?\z/).map { |name| name.to_s.delete_suffix("_disabled?").to_sym }
    expect(described_class::FEATURE_NAMES.keys).to match_array(toggles)
  end

  describe "the message" do
    before { sign_in_as member }

    it "explains the lockdown on an HTML page" do
      lock_down(:blips)
      get new_blip_path
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Posting blips is temporarily disabled site-wide. This is not a problem with your account.")
      expect(response.body).not_to include("You do not have permission")
    end

    it "is in both the message and reason keys for JSON" do
      lock_down(:votes)
      post post_votes_path(post_id: create(:post).id, format: :json), params: { score: 1 }
      message = "Voting is temporarily disabled site-wide. This is not a problem with your account."
      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to include("success" => false, "message" => message, "reason" => message)
    end

    it "states the required level when uploads are limited by level" do
      allow(described_class).to receive(:uploads_min_level).and_return(UserLevel::PRIVILEGED)
      get new_upload_path
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("currently limited to Privileged users and above")
    end
  end

  describe "pool elements" do
    let(:post_record) { create(:post) }
    let(:pool)        { create(:pool) }
    let(:params)      { { pool_id: pool.id, post_id: post_record.id } }

    before { lock_down(:pools) }

    it "blocks a member from adding a post" do
      sign_in_as member
      post pool_element_path(format: :json), params: params
      expect(response).to have_http_status(:forbidden)
      expect(pool.reload.post_ids).to be_empty
    end

    it "blocks a member from removing a post" do
      pool.add!(post_record)
      sign_in_as member
      delete pool_element_path(format: :json), params: params
      expect(response).to have_http_status(:forbidden)
      expect(pool.reload.post_ids).to eq([post_record.id])
    end

    it "allows staff" do
      sign_in_as janitor
      post pool_element_path(format: :json), params: params
      expect(response).to have_http_status(:created)
    end
  end

  describe "post version undo" do
    let(:post_record) { create(:post, tag_string: "tagme edited_tag") }
    let(:version) do
      create(:post_version, post: post_record, tags: "tagme")
      create(:post_version, post: post_record, tags: "tagme edited_tag")
    end

    before do
      version
      lock_down(:uploads)
    end

    it "blocks a member" do
      sign_in_as member
      put undo_post_version_path(version, format: :json)
      expect(response).to have_http_status(:forbidden)
      expect(post_record.reload.tag_string).to include("edited_tag")
    end

    it "allows staff" do
      sign_in_as janitor
      put undo_post_version_path(version, format: :json)
      expect(response).to have_http_status(:no_content)
    end
  end

  describe "post set maintainers" do
    let(:post_set) { create(:public_post_set, creator: member) }
    let(:invitee)  { create(:user) }

    before { lock_down(:post_sets) }

    it "blocks invites and the DMails they send" do
      sign_in_as member
      expect { post post_set_maintainers_path, params: { post_set_id: post_set.id, username: invitee.name } }
        .not_to(change { [PostSetMaintainer.count, Dmail.count] })
      expect(response).to have_http_status(:forbidden)
    end

    context "with a pending invite" do
      let!(:invite) { create(:post_set_maintainer, post_set: post_set, user: invitee) }

      before { sign_in_as invitee }

      it "blocks accepting it" do
        get approve_post_set_maintainer_path(invite)
        expect(response).to have_http_status(:forbidden)
        expect(invite.reload.status).to eq("pending")
      end

      it "still allows declining it" do
        get deny_post_set_maintainer_path(invite)
        expect(response).to redirect_to(post_set_maintainers_path)
      end
    end
  end
end
