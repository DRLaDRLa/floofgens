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

  describe "member submissions" do
    let!(:target_post) { create(:post) }
    let!(:note)        { create(:note) }
    let!(:wiki_page)   { create(:wiki_page) }
    let!(:artist)      { create(:artist) }
    let!(:tag)         { create(:tag) }
    let!(:old_member)  { create(:user, created_at: 1.month.ago) }
    let!(:deletion) do
      deleted_post = create(:post, uploader: old_member)
      deleted_post.delete!("Test deletion reason")
      deleted_post.reload.current_deletion
    end

    let(:requests) do
      {
        dmails: [
          -> { post dmails_path, params: { dmail: { to_id: janitor.id, title: "Hello", body: "Hello there" } } },
        ],
        tickets: [
          -> { post tickets_path, params: { ticket: { qtype: "user", disp_id: janitor.id, reason: "A reason" } } },
          -> { post appeals_path, params: { appeal: { qtype: "post_deletion", disp_id: deletion.id, reason: "A reason" } } },
        ],
        flags: [
          -> { post post_flags_path, params: { post_flag: { post_id: target_post.id, reason_name: "test" } } },
        ],
        notes: [
          -> { post notes_path, params: { note: { post_id: target_post.id, x: 1, y: 1, width: 50, height: 50, body: "Hi" } } },
          -> { patch note_path(note), params: { note: { body: "Changed" } } },
          -> { delete note_path(note) },
          -> { put revert_note_path(note), params: { version_id: note.versions.first.id } },
          -> { put copy_notes_post_path(note.post), params: { other_post_id: target_post.id } },
        ],
        wiki_pages: [
          -> { post wiki_pages_path, params: { wiki_page: { title: "new_page", body: "Hi" } } },
          -> { patch wiki_page_path(wiki_page), params: { wiki_page: { body: "Changed" } } },
          -> { put revert_wiki_page_path(wiki_page), params: { version_id: wiki_page.versions.first.id } },
          -> { post artists_path, params: { artist: { name: "new_artist" } } },
          -> { patch artist_path(artist), params: { artist: { group_name: "changed" } } },
          -> { put revert_artist_path(artist), params: { version_id: artist.versions.first.id } },
          -> { patch tag_path(tag), params: { tag: { category: "3" } } },
        ],
      }
    end

    %i[dmails tickets flags notes wiki_pages].each do |feature|
      it "blocks #{feature} requests from members" do
        lock_down(feature)
        requests.fetch(feature).each do |request|
          sign_in_as old_member
          instance_exec(&request)
          expect(response).to have_http_status(:forbidden)
          expect(response.body).to include("#{described_class::FEATURE_NAMES[feature]} temporarily disabled site-wide")
        end
      end
    end

    it "does not forbid any of them without a lockdown" do
      requests.values.flatten.each do |request|
        sign_in_as old_member
        instance_exec(&request)
        expect(response).not_to have_http_status(:forbidden), "forbidden: #{request.source_location}"
      end
    end

    it "keeps wiki pages, artists and tags readable" do
      lock_down(:wiki_pages)
      sign_in_as member
      [wiki_page_path(wiki_page, format: :json), wiki_pages_path(format: :json), artists_path, tags_path].each do |path|
        get path
        expect(response).to have_http_status(:ok), path
      end
    end

    it "lets staff edit wiki pages" do
      lock_down(:wiki_pages)
      sign_in_as janitor
      patch wiki_page_path(wiki_page), params: { wiki_page: { body: "Changed" } }
      expect(wiki_page.reload.body).to eq("Changed")
    end
  end

  describe "DMails" do
    let(:recipient) { create(:user) }

    before { lock_down(:dmails) }

    it "blocks staff too" do
      sign_in_as janitor
      expect { post dmails_path, params: { dmail: { to_id: recipient.id, title: "Hello", body: "Hello there" } } }
        .not_to change(Dmail, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "keeps the inbox readable" do
      sign_in_as member
      get dmails_path
      expect(response).to have_http_status(:ok)
    end

    it "still sends system messages" do
      expect { Dmail.create_automated(to_id: recipient.id, title: "Notice", body: "Hello") }.to change(Dmail, :count).by(1)
    end
  end

  describe "tickets" do
    let(:admin) { create(:admin_user) }

    it "lets staff respond to existing ones, and notifies the reporter" do
      ticket = CurrentUser.scoped(member) { create(:ticket) }
      lock_down(:tickets)
      lock_down(:dmails)
      sign_in_as admin
      expect { patch ticket_path(ticket), params: { ticket: { response: "Handled it.", status: "approved" } } }
        .to(change { Dmail.where(to_id: member.id).count })
      expect(ticket.reload.status).to eq("approved")
    end
  end

  describe "signups" do
    let(:params) do
      { user: { name: "raider", email: "raider@example.com", password: "hexerade", password_confirmation: "hexerade" } }
    end

    before { lock_down(:signups) }

    it "blocks the form and the submission" do
      get new_user_path
      expect(response).to have_http_status(:forbidden)
      expect { post users_path, params: params }.not_to change(User, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Creating new accounts is temporarily disabled")
    end
  end

  describe "account changes" do
    before { lock_down(:accounts) }

    # Staff accounts can be compromised as well
    %i[user janitor_user].each do |factory|
      context "with a #{factory}" do
        let(:account) { create(factory, created_at: 1.month.ago) }

        before { sign_in_as account, reauthenticated: true }

        it "blocks renaming" do
          expect { post user_name_change_requests_path, params: { user_name_change_request: { desired_name: "raided" } } }
            .not_to(change { account.reload.name })
          expect(response).to have_http_status(:forbidden)
        end

        it "blocks deletion" do
          expect { delete maintenance_user_deletion_path, params: { password: "hexerade" } }
            .not_to(change { account.reload.attributes.slice("name", "email", "bcrypt_password_hash", "deletion_requested_at") })
          expect(response).to have_http_status(:forbidden)
        end

        it "still allows cancelling a deletion" do
          account.update_columns(deletion_requested_at: 1.hour.ago)
          post cancel_maintenance_user_deletion_path
          expect(account.reload.deletion_requested_at).to be_nil
        end

        it "blocks changing the email" do
          expect { post maintenance_user_email_change_path, params: { email_change: { email: "raider@example.com", password: "hexerade" } } }
            .not_to(change { account.reload.email })
          expect(response).to have_http_status(:forbidden)
        end
      end
    end

    context "with the settings form" do
      before do
        member.update!(profile_about: "Line one\nLine two")
        sign_in_as member
      end

      { profile_about: "Raided", profile_artinfo: "Raided" }.each do |field, value|
        it "blocks changing #{field}" do
          expect { patch user_path(member, format: :json), params: { user: { field => value } } }
            .not_to(change { member.reload[field] })
          expect(response).to have_http_status(:forbidden)
        end
      end

      it "blocks changing the avatar" do
        patch user_path(member, format: :json), params: { user: { avatar_id: create(:post).id } }
        expect(response).to have_http_status(:forbidden)
        expect(member.reload.avatar_id).to be_nil
      end

      it "saves private settings submitted along with an unchanged profile" do
        params = { profile_about: "Line one\r\nLine two", profile_artinfo: "", avatar_id: "", blacklisted_tags: "raid" }
        patch user_path(member, format: :json), params: { user: params }
        expect(response).to have_http_status(:success)
        expect(member.reload.blacklisted_tags).to eq("raid")
      end

      it "still allows changing the password" do
        patch user_path(member), params: { user: { old_password: "hexerade", password: "hexerade1234", password_confirmation: "hexerade1234" } }
        expect(member.reload.bcrypt_password == "hexerade1234").to be true
      end
    end

    it "blocks cropping the avatar" do
      sign_in_as member
      patch maintenance_user_avatar_path, params: { avatar_crop_x: 0, avatar_crop_y: 0, avatar_crop_w: 200 }
      expect(response).to have_http_status(:forbidden)
    end

    it "lets admins rename users" do
      sign_in_as create(:admin_user)
      patch staff_user_path(member), params: { user: { name: "restored_name" } }
      expect(member.reload.name).to eq("restored_name")
    end
  end
end
