# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostEventsController do
  include_context "as admin"

  let(:post_record) { create(:post) }
  let(:member) { create(:user) }
  let(:moderator) { create(:moderator_user) }

  describe "thumb_settings_changed events" do
    let!(:event) { create(:post_event, post_id: post_record.id, action: :thumb_settings_changed, extra_data: { "settings" => { "still_timestamp" => 5 } }) }

    # The response is also checked against openapi/openapi.yaml
    it "can be listed and filtered" do
      get post_events_path(format: :json), params: { search: { action: "thumb_settings_changed" } }
      expect(response.parsed_body.pluck("id")).to eq([event.id])
    end

    it "is a documented action filter" do
      parameters = YAML.load_file(OpenapiSchema::OUTPUT_PATH).dig("paths", "/post_events.json", "get", "parameters")
      search = parameters.find { |parameter| parameter["name"] == "search" }
      expect(search.dig("schema", "properties", "action", "enum")).to include("thumb_settings_changed")
    end

    it "is described on the HTML page" do
      get post_events_path
      expect(response.body).to include("Still timestamp: 00:05")
    end
  end

  describe "GET /post_events" do
    it "returns 200 for anonymous" do
      get post_events_path
      expect(response).to have_http_status(:ok)
    end

    it "returns 200 for a member" do
      sign_in_as member
      get post_events_path
      expect(response).to have_http_status(:ok)
    end

    it "returns a JSON array" do
      create(:post_event, post_id: post_record.id)
      get post_events_path(format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to be_an(Array)
    end

    it "returns a JSON body with a post_events key when v1 is requested" do
      create(:post_event, post_id: post_record.id)
      get post_events_path(format: :json), params: { v1: "true" }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["post_events"]).to be_an(Array)
    end

    it "serializes expected fields" do
      event = create(:post_event, post_id: post_record.id, action: :deleted)
      get post_events_path(format: :json)
      entry = response.parsed_body.find { |e| e["id"] == event.id }
      expect(entry).to include("id", "post_id", "action", "created_at", "creator_id")
    end

    context "when the event is a flag_created" do
      it "hides creator_id from anonymous users" do
        event = create(:post_event, post_id: post_record.id, action: :flag_created)
        get post_events_path(format: :json)
        entry = response.parsed_body.find { |e| e["id"] == event.id }
        expect(entry["creator_id"]).to be_nil
      end

      it "shows creator_id to moderators" do
        sign_in_as moderator
        event = create(:post_event, post_id: post_record.id, action: :flag_created)
        get post_events_path(format: :json)
        entry = response.parsed_body.find { |e| e["id"] == event.id }
        expect(entry["creator_id"]).to eq(event.creator_id)
      end
    end

    context "with search params" do
      let(:other_post) { create(:post) }
      let!(:event_a) { create(:post_event, post_id: post_record.id, action: :deleted) }
      let!(:event_b) { create(:post_event, post_id: other_post.id, action: :approved) }

      it "filters by post_id" do
        get post_events_path(format: :json, params: { search: { post_id: post_record.id } })
        ids = response.parsed_body.pluck("id")
        expect(ids).to include(event_a.id)
        expect(ids).not_to include(event_b.id)
      end

      it "filters by action" do
        get post_events_path(format: :json, params: { search: { action: "deleted" } })
        ids = response.parsed_body.pluck("id")
        expect(ids).to include(event_a.id)
        expect(ids).not_to include(event_b.id)
      end

      it "filters by creator_id" do
        get post_events_path(format: :json, params: { search: { creator_id: event_a.creator_id } })
        ids = response.parsed_body.pluck("id")
        expect(ids).to include(event_a.id)
        expect(ids).not_to include(event_b.id)
      end
    end

    context "when searching by a mod-only action" do
      let!(:event) { create(:post_event, post_id: post_record.id, action: :comment_locked) }

      it "returns 403 for a member" do
        sign_in_as member
        get post_events_path(format: :json, params: { search: { action: "comment_locked" } })
        expect(response).to have_http_status(:forbidden)
      end

      it "returns 403 for anonymous" do
        get post_events_path(format: :json, params: { search: { action: "comment_locked" } })
        expect(response).to have_http_status(:forbidden)
      end

      it "returns 200 for a moderator" do
        sign_in_as moderator
        get post_events_path(format: :json, params: { search: { action: "comment_locked" } })
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body.pluck("id")).to include(event.id)
      end
    end
  end
end
