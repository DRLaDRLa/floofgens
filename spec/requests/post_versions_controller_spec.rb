# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostVersionsController do
  include_context "as admin"

  let(:member) { create(:user) }
  let(:privileged) { create(:privileged_user) }
  let(:bd_staff) { create(:user, is_bd_staff: true) }

  let(:post_record) { create(:post, tag_string: "tagme edited_tag") }
  # base_version: tags stripped back to "tagme" — version=2 (post creation auto-creates v1)
  let(:base_version) { CurrentUser.scoped(member) { create(:post_version, post: post_record, tags: "tagme") } }
  # edited_version: tags restored to "tagme edited_tag" — version=3
  let(:edited_version) do
    base_version
    CurrentUser.scoped(member) { create(:post_version, post: post_record, tags: "tagme edited_tag") }
  end

  # ---------------------------------------------------------------------------
  # GET /post_versions — index
  # ---------------------------------------------------------------------------

  describe "GET /post_versions" do
    it "returns 200 for anonymous" do
      get post_versions_path
      expect(response).to have_http_status(:ok)
    end

    it "returns a JSON array" do
      base_version
      get post_versions_path(format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to be_an(Array)
    end

    context "with search params" do
      let(:other_member) { create(:user) }
      let!(:own_version) { base_version }
      let!(:other_version) { CurrentUser.scoped(other_member) { create(:post_version, post: create(:post)) } }

      it "filters by updater_id" do
        get post_versions_path(format: :json, params: { search: { updater_id: other_member.id } })
        ids = response.parsed_body.pluck("id")
        expect(ids).to include(other_version.id)
        expect(ids).not_to include(own_version.id)
      end

      it "returns nothing for an unknown updater_name" do
        get post_versions_path(format: :json, params: { search: { updater_name: "no_such_user" } })
        expect(response.parsed_body).to eq([])
      end

      it "finds versions with any of the comma-separated ratings" do
        versions = %w[s q e].index_with { |rating| create(:post_version, post: post_record, rating: rating) }
        get post_versions_path(format: :json, params: { search: { rating: "s,q", id: versions.values.map(&:id).join(",") } })
        expect(response.parsed_body.pluck("id")).to contain_exactly(versions["s"].id, versions["q"].id)
      end

      it "filters by post_id" do
        get post_versions_path(format: :json, params: { search: { post_id: post_record.id } })
        ids = response.parsed_body.pluck("id")
        expect(ids).to include(own_version.id)
        expect(ids).not_to include(other_version.id)
      end
    end

    context "with original tags" do
      before { create(:artist_tag, name: "some_artist") }

      let!(:version) { CurrentUser.scoped(member) { create(:post_version, post: post_record, original_tags: %w[Some_Artist -edited_tag rating:e]) } }

      it "renders them from the preloaded tag categories" do
        allow(TagSetPresenter).to receive(:new).and_call_original
        get post_versions_path(params: { search: { post_id: post_record.id } })
        expect(response).to have_http_status(:ok)
        expect(TagSetPresenter).not_to have_received(:new)
        row = Nokogiri::HTML(response.body).at_css("#post-version-#{version.id} .pv-original-tag-string")
        expect(row.at_css("a.tag-type-#{Tag.categories.artist}").text).to eq("Some_Artist")
        expect(row.at_css("a[href*='title=edited_tag']").text).to eq("-edited_tag")
        expect(row.text).to include("rating:e")
        expect(row.at_css("a[href*='title=rating']")).to be_nil
      end
    end

    context "as staff" do
      before { sign_in_as create(:janitor_user) }

      it "returns 200" do
        base_version
        get post_versions_path
        expect(response).to have_http_status(:ok)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /post_versions/:id/undo — undo
  # ---------------------------------------------------------------------------

  describe "PUT /post_versions/:id/undo" do
    it "redirects anonymous to login" do
      put undo_post_version_path(edited_version)
      expect(response).to redirect_to(new_session_path)
    end

    context "as a privileged user" do
      before { sign_in_as privileged }

      it "redirects to the post's history" do
        put undo_post_version_path(edited_version)
        expect(response).to redirect_to(post_versions_path(search: { post_id: post_record.id }))
      end

      it "returns 204 for JSON" do
        put undo_post_version_path(edited_version, format: :json)
        expect(response).to have_http_status(:no_content)
      end

      it "reverts the post to the previous version's tag state" do
        ev = edited_version
        put undo_post_version_path(ev)
        expect(post_record.reload.tag_string).not_to include("edited_tag")
      end

      it "enqueues a tag vandalism check" do
        ev = edited_version
        expect { put undo_post_version_path(ev) }.to enqueue_sidekiq_job(PostTagVandalismCheckJob)
      end
    end

    context "with the auto-created version 1 (not undoable)" do
      before { sign_in_as privileged }

      # post_record creation triggers PostVersion.queue, producing version=1.
      # That version is not undoable (version > 1 is false).
      it "returns 400" do
        v1 = post_record.versions.first
        put undo_post_version_path(v1)
        expect(response).to have_http_status(:bad_request)
      end
    end

    context "as a member younger than 7 days (newbie throttle)" do
      # The :user factory defaults created_at to 2 weeks ago; override to within 7 days.
      let(:newbie_member) { create(:user, created_at: 3.days.ago) }

      before { sign_in_as newbie_member }

      it "returns 403" do
        ev = edited_version
        put undo_post_version_path(ev)
        expect(response).to have_http_status(:forbidden)
      end
    end
  end

  describe "with a hidden version followed by a visible one" do
    let(:secret) { "https://secret.example.com" }
    let(:hidden) { post_record.versions.find_by(version: 2) }
    let(:cleanup) { post_record.versions.find_by(version: 3) }

    before do
      post_record.update!(source: secret, tag_string: "tagme secret_tag", locked_tags: "-secret_lock")
      post_record.update!(source: "https://clean.example.com", tag_string: "tagme", locked_tags: "")
      hidden.update_columns(is_hidden: true)
      allow(PostVersion).to receive(:search).and_return(PostVersion.includes(:updater).where(post_id: post_record.id).order(id: :desc))
    end

    def listing_row(version)
      get post_versions_path(search: { post_id: post_record.id })
      Nokogiri::HTML(response.body).at_css("#post-version-#{version.id}").to_s
    end

    context "as a member" do
      before { sign_in_as member }

      it "refuses to undo either version" do
        [hidden, cleanup].each do |version|
          put undo_post_version_path(version, format: :json)
          expect(response).to have_http_status(:forbidden)
        end
        expect(post_record.reload.source).to eq("https://clean.example.com")
      end

      it "does not show the hidden values or the refused actions in the listing" do
        expect(listing_row(hidden)).not_to include("Revert to")
        row = listing_row(cleanup)
        expect(row).to include("Revert to")
        expect(row).not_to match(/secret|>Undo</)
      end

      it "omits the removed tags from the JSON listing" do
        get post_versions_path(format: :json, search: { post_id: post_record.id })
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.pluck("id")).to include(hidden.id, cleanup.id)
        expect(response.body).not_to include("secret")
      end
    end

    context "as staff" do
      before { sign_in_as create(:janitor_user) }

      it "shows the removed values" do
        expect(listing_row(cleanup)).to include(secret, "secret_tag", "secret_lock", ">Undo<")
      end

      it "undoes the visible version" do
        put undo_post_version_path(cleanup, format: :json)
        expect(post_record.reload.source).to eq(secret)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /post_versions/:id/hide — hide
  # ---------------------------------------------------------------------------

  describe "PUT /post_versions/:id/hide" do
    it "redirects anonymous to login" do
      put hide_post_version_path(base_version)
      expect(response).to redirect_to(new_session_path)
    end

    it "returns 403 for a regular member" do
      sign_in_as member
      put hide_post_version_path(base_version)
      expect(response).to have_http_status(:forbidden)
    end

    context "as bd_staff" do
      before { sign_in_as bd_staff }

      it "sets is_hidden to true" do
        bv = base_version
        put hide_post_version_path(bv)
        expect(bv.reload.is_hidden).to be true
      end

      it "does not change updater_id or updated_at" do
        bv = base_version
        old_updater_id = bv.updater_id
        old_updater_ip = bv.updater_ip_addr
        old_updated_at = bv.updated_at
        put hide_post_version_path(bv)
        bv.reload
        expect(bv.updater_id).to eq(old_updater_id)
        expect(bv.updater_ip_addr).to eq(old_updater_ip)
        expect(bv.updated_at).to be_within(1.second).of(old_updated_at)
      end

      it "returns a flash notice if the post version is already hidden" do
        bv = base_version
        bv.update_columns(is_hidden: true)
        expect { put hide_post_version_path(bv) }.not_to change(ModAction, :count)
        expect(bv.reload.is_hidden).to be true
        expect(flash[:notice]).to eq("Post version #{bv.id} is already hidden.")
        expect(response).to redirect_to(post_versions_path(search: { post_id: bv.post_id }))
      end

      it "logs a post_version_hide ModAction" do
        bv = base_version
        expect { put hide_post_version_path(bv) }.to change(ModAction, :count).by(1)
        expect(ModAction.last.action).to eq("post_version_hide")
      end

      it "returns 204 for JSON, and an error the second time" do
        put hide_post_version_path(base_version, format: :json)
        expect(response).to have_http_status(:no_content)
        expect(base_version.reload.is_hidden).to be(true)

        put hide_post_version_path(base_version, format: :json)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["message"]).to eq("Post version #{base_version.id} is already hidden.")
      end

      it "redirects to post versions for the post" do
        bv = base_version
        put hide_post_version_path(bv)
        expect(response).to redirect_to(post_versions_path(search: { post_id: bv.post_id }))
      end
    end
  end

  # ---------------------------------------------------------------------------
  # PUT /post_versions/:id/unhide — unhide
  # ---------------------------------------------------------------------------

  describe "PUT /post_versions/:id/unhide" do
    before { base_version.update_columns(is_hidden: true) }

    it "redirects anonymous to login" do
      put unhide_post_version_path(base_version)
      expect(response).to redirect_to(new_session_path)
    end

    it "returns 403 for a regular member" do
      sign_in_as member
      put unhide_post_version_path(base_version)
      expect(response).to have_http_status(:forbidden)
    end

    context "as bd_staff" do
      before { sign_in_as bd_staff }

      it "sets is_hidden to false" do
        bv = base_version
        put unhide_post_version_path(bv)
        expect(bv.reload.is_hidden).to be false
      end

      it "does not change updater_id or updated_at" do
        bv = base_version
        old_updater_id = bv.updater_id
        old_updater_ip = bv.updater_ip_addr
        old_updated_at = bv.updated_at
        put unhide_post_version_path(bv)
        bv.reload
        expect(bv.updater_id).to eq(old_updater_id)
        expect(bv.updater_ip_addr).to eq(old_updater_ip)
        expect(bv.updated_at).to be_within(1.second).of(old_updated_at)
      end

      it "returns a flash notice if the post version is not hidden" do
        bv = base_version
        bv.update_columns(is_hidden: false)
        expect { put unhide_post_version_path(bv) }.not_to change(ModAction, :count)
        expect(flash[:notice]).to eq("Post version #{bv.id} is not hidden.")
        expect(bv.reload.is_hidden).to be false
        expect(response).to redirect_to(post_versions_path(search: { post_id: bv.post_id }))
      end

      it "logs a post_version_unhide ModAction" do
        bv = base_version
        expect { put unhide_post_version_path(bv) }.to change(ModAction, :count).by(1)
        expect(ModAction.last.action).to eq("post_version_unhide")
      end

      it "returns 204 for JSON, and an error the second time" do
        put unhide_post_version_path(base_version, format: :json)
        expect(response).to have_http_status(:no_content)
        expect(base_version.reload.is_hidden).to be(false)

        put unhide_post_version_path(base_version, format: :json)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["message"]).to eq("Post version #{base_version.id} is not hidden.")
      end

      it "redirects to post versions for the post" do
        bv = base_version
        put unhide_post_version_path(bv)
        expect(response).to redirect_to(post_versions_path(search: { post_id: bv.post_id }))
      end
    end
  end
end
