# frozen_string_literal: true

require "rails_helper"

RSpec.describe "API errors" do
  include_context "as member"

  let(:member) { create(:user, created_at: 1.year.ago) }

  before { sign_in_as member }

  describe "refused input" do
    it "refuses reverts to an invalid version" do
      wiki_page = create(:wiki_page)
      post = create(:post)
      version = post.versions.first
      version.update_columns(description: "a" * (Danbooru.config.post_descr_max_size + 1))
      put revert_post_path(post, format: :json), params: { version_id: version.id }
      expect(response).to have_http_status(:unprocessable_content)

      version = wiki_page.versions.first
      version.update_columns(body: "a" * (Danbooru.config.wiki_page_max_size + 1))
      put revert_wiki_page_path(wiki_page, format: :json), params: { version_id: version.id }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses to undo a change if the result is invalid" do
      post = create(:post)
      CurrentUser.scoped(member) { post.update!(description: "new") }
      post.versions.first.update_columns(description: "a" * (Danbooru.config.post_descr_max_size + 1))
      put undo_post_version_path(post.versions.last, format: :json)
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses null as the body of a wiki page" do
      wiki_page = create(:wiki_page)
      patch wiki_page_path(wiki_page, format: :json), params: { wiki_page: { body: nil } }, as: :json
      expect(response).to have_http_status(:unprocessable_content)
      expect(wiki_page.reload.body).to be_present
    end

    it "requires a name for pools" do
      post pools_path(format: :json), params: { pool: { description: "text" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("name")
    end

    it "requires a script for bulk update requests" do
      post bulk_update_requests_path(format: :json), params: { bulk_update_request: { title: "title", reason: "reason" } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("script")
    end

    it "requires an existing post for flags" do
      parent = create(:post)
      reason = create(:post_flag_reason, target_date: 1.year.ago, target_date_kind: "after")
      post post_flags_path(format: :json), params: { post_flag: { post_id: 0, reason_name: reason.name } }
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body["errors"]).to include("post")

      reason = create(:needs_parent_id_post_flag_reason)
      post post_flags_path(format: :json), params: { post_flag: { post_id: 0, reason_name: reason.name, parent_id: parent.id } }
      expect(response).to have_http_status(:unprocessable_content)
    end

    it "refuses invalid regular expressions" do
      create(:artist, other_names: ["other"])
      get artists_path(format: :json), params: { search: { any_other_name_matches: "(" } }
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "creates wiki pages with a parent and no body" do
    sign_in_as create(:privileged_user, created_at: 1.year.ago)
    parent = create(:wiki_page)
    post wiki_pages_path(format: :json), params: { wiki_page: { title: "child_page", parent: parent.title } }
    expect(response).to have_http_status(:created)
  end

  it "accepts null as the notes of an artist" do
    post artists_path(format: :json), params: { artist: { name: "someone", notes: nil } }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "shows the form for related tags without a search" do
    get related_tag_path
    expect(response).to have_http_status(:ok)
  end

  describe "search filters" do
    it "combines about_me with the other filters of users" do
      match = create(:user, profile_artinfo: "penguin")
      create(:user, profile_artinfo: "penguin")
      get users_path(format: :json), params: { search: { about_me: "penguin", id: match.id } }
      expect(response.parsed_body.pluck("id")).to eq([match.id])
    end

    it "sorts forum posts by ID with topic_title_matches" do
      old_topic = create(:forum_topic, title: "penguin one")
      new_topic = create(:forum_topic, title: "penguin two")
      old_topic.update_columns(updated_at: 1.day.from_now)
      get forum_posts_path(format: :json), params: { search: { topic_title_matches: "penguin" } }
      expect(response.parsed_body.pluck("topic_id")).to eq([new_topic.id, old_topic.id])
    end

    it "sorts the do not post list by artist name with an artist filter" do
      %w[penguin_b penguin_a].each { |name| create(:avoid_posting, artist: create(:artist, name: name)) }
      get avoid_postings_path(format: :json), params: { search: { any_name_matches: "penguin", order: "artist_name" } }
      expect(response.parsed_body.pluck("artist_id")).to eq(Artist.order(:name).where("name LIKE 'penguin%'").ids)
    end
  end
end
