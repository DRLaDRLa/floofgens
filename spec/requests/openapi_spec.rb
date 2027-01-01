# frozen_string_literal: true

require "rails_helper"

# Responses are validated by spec/support/openapi.rb. This covers the shapes that other specs don't request.
RSpec.describe "OpenAPI documentation" do
  include_context "as admin"

  let(:file) { { "codec" => "vp9", "fps" => 29.97, "size" => 1000, "width" => 640, "height" => 480 } }

  formats = [{}, { mode: "extended" }, { mode: "thumbnail" }, { v1: "true" }]

  before do
    allow(Post).to receive(:tag_match).and_return(Post.all)
    allow(Danbooru.config.custom_configuration).to receive_messages(upload_karma_free_threshold: 1)
  end

  formats.each do |format|
    context "with #{format.presence || 'the default format'}" do
      it "describes images, converted and unconverted videos, and deleted posts" do
        image = create(:post, tag_string: "fox", source: "https://example.com", locked_tags: "wolf")
        create(:post, parent: image)
        create(:post, is_deleted: true)
        create(:post, file_ext: "webm", duration: 12.5)
        create(:post, file_ext: "webm", duration: 12.5).update_column(:video_samples, {
          "original" => file.slice("codec", "fps"),
          "variants" => { "mp4" => file },
          "samples" => { "480p" => file },
        })

        get posts_path(format: :json), params: format
        expect(response).to have_http_status(:ok)
        posts = format[:v1] ? response.parsed_body["posts"] : response.parsed_body
        expect(posts.size).to eq(5)
      end

      it "describes a single post" do
        get posts_path(format: :json), params: { md5: create(:post).md5, **format }
        expect(response).to have_http_status(:ok)
      end
    end
  end

  it "describes errors" do
    { posts_path(format: :json, md5: "0" * 32) => 404, posts_path(format: :json, page: "x") => 410, tags_path(format: :json, limit: 1000) => 410 }.each do |path, status|
      get path
      expect(response).to have_http_status(status)
    end
  end

  it "describes creating, editing and reverting" do
    sign_in_as create(:user)

    { pool: { name: "openapi_pool", post_ids_string: create(:post).id.to_s }, wiki_page: { title: "openapi_wiki", body: "text" }, artist: { name: "openapi_artist" } }.each do |type, attributes|
      post polymorphic_path(type.to_s.pluralize, format: :json), params: { type => attributes }
      expect(response).to have_http_status(:created)
      record = type.to_s.classify.constantize.last
      changes = { pool: { description: "new" }, wiki_page: { body: "new" }, artist: { group_name: "new" } }[type]

      patch polymorphic_path(record, format: :json), params: { type => changes }
      expect(response).to have_http_status(:no_content)
      expect(record.reload).to have_attributes(changes)

      put polymorphic_path([:revert, record], format: :json), params: { version_id: record.versions.first.id }
      expect(response).to have_http_status(:no_content)
    end
  end

  it "describes deleting and reverting notes" do
    note = create(:note)
    sign_in_as create(:user)
    delete note_path(note, format: :json)
    expect(response).to have_http_status(:no_content)
    put revert_note_path(note, format: :json), params: { version_id: note.versions.first.id }
    expect(note.reload.is_active).to be(true)
  end

  it "describes creating, editing and deleting sets" do
    sign_in_as create(:user)
    post post_sets_path(format: :json), params: { post_set: { name: "OpenAPI", shortname: "openapi" } }
    expect(response).to have_http_status(:created)
    set = PostSet.last
    patch post_set_path(set, format: :json), params: { post_set: { is_public: true } }
    expect(set.reload.is_public).to be(true)
    delete post_set_path(set, format: :json)
    expect(response).to have_http_status(:no_content)
  end

  it "describes searches by image file" do
    allow(IqdbProxy).to receive_messages(enabled?: true, query_file: [])
    post iqdb_queries_path(format: :json), params: { file: fixture_file_upload("sample.jpg") }
    expect(IqdbProxy).to have_received(:query_file)
  end

  # Filters that a controller doesn't permit are refused with a 403
  it "only describes filters that are accepted" do
    user = create(:user, created_at: 1.year.ago)
    sign_in_as user
    lists = YAML.load_file(OpenapiSchema::OUTPUT_PATH)["paths"].filter_map do |path, operations|
      search = operations.dig("get", "parameters")&.find { |param| param["name"] == "search" }
      # Autocomplete is a separate service, and related tags don't work without a query
      [path, search["schema"]["properties"]] if search && ["/tags/autocomplete.json", "/related_tag.json"].exclude?(path)
    end

    refused = lists.flat_map do |path, filters|
      filters.filter_map do |name, schema|
        get path, params: { search: { name => name.end_with?("_at") ? "2026-01-01" : schema["enum"]&.first || user.id.to_s } }
        "#{path} #{name}: #{response.status}" unless response.successful?
      end
    end
    expect(refused).to be_empty
  end

  it "describes writing in the forum" do
    sign_in_as create(:user)
    post forum_topics_path(format: :json), params: { forum_topic: { title: "OpenAPI", category_id: create(:forum_category).id, original_post_attributes: { body: "text" } } }
    expect(response).to have_http_status(:created)
    topic = ForumTopic.last

    post forum_posts_path(format: :json), params: { forum_post: { topic_id: topic.id, body: "reply" } }
    expect(response).to have_http_status(:created)
    reply = ForumPost.last
    patch forum_post_path(reply, format: :json), params: { forum_post: { body: "new" } }
    expect(response).to have_http_status(:no_content)
    patch forum_topic_path(topic, format: :json), params: { forum_topic: { title: "New" } }
    expect(response).to have_http_status(:no_content)

    [hide_forum_post_path(reply, format: :json), subscribe_forum_topic_path(topic, format: :json), unsubscribe_forum_topic_path(topic, format: :json), hide_forum_topic_path(topic, format: :json)].each do |path|
      post path
      expect(response).to have_http_status(:created)
    end
    post mark_all_as_read_forum_topics_path(format: :json)
    expect(response).to have_http_status(:no_content)
  end

  it "describes managing bulk update requests" do
    sign_in_as create(:user, created_at: 1.year.ago)
    create(:forum_category, id: Danbooru.config.alias_implication_forum_category) unless ForumCategory.exists?(Danbooru.config.alias_implication_forum_category)
    post bulk_update_requests_path(format: :json), params: { bulk_update_request: { title: "OpenAPI", reason: "for testing", script: "alias openapi_a -> openapi_b" } }
    expect(response).to have_http_status(:created)
    request = BulkUpdateRequest.last
    patch bulk_update_request_path(request, format: :json), params: { bulk_update_request: { script: "alias openapi_a -> openapi_c" } }
    expect(response).to have_http_status(:no_content)
    delete bulk_update_request_path(request, format: :json)
    expect(response).to have_http_status(:no_content)
  end

  it "describes managing saved searches" do
    sign_in_as create(:user)
    post saved_searches_path(format: :json), params: { saved_search: { query: "openapi" } }
    expect(response).to have_http_status(:ok)
    saved_search = SavedSearch.last
    patch saved_search_path(saved_search, format: :json), params: { saved_search: { name: "openapi", is_tracked: true } }
    expect(response).to have_http_status(:ok)
    post mark_all_seen_saved_searches_path(format: :json)
    expect(response).to have_http_status(:no_content)
    delete saved_search_path(saved_search, format: :json)
    expect(response).to have_http_status(:no_content)
  end

  it "describes the rising tags" do
    allow(SearchTrendHourly).to receive(:rising_tags_list).and_return([{ name: "a_b", pretty_name: "a b", post_count: 1, category: 0 }])
    get rising_search_trends_path(format: :json)
    expect(response).to have_http_status(:ok)
  end

  it "describes posting and editing blips" do
    sign_in_as create(:user)
    post blips_path(format: :json), params: { blip: { body: "OpenAPI" } }
    expect(response).to have_http_status(:created)
    patch blip_path(Blip.last, format: :json), params: { blip: { body: "OpenAPI 3" } }
    expect(response).to have_http_status(:no_content)
    get blip_path(Blip.last, format: :json)
    expect(response).to have_http_status(:ok)
  end

  it "describes marking all messages as read" do
    sign_in_as create(:user)
    put mark_all_as_read_dmails_path(format: :json)
    expect(response).to have_http_status(:no_content)
  end

  it "describes withdrawing alias and implication requests" do
    member = create(:user)
    records = CurrentUser.scoped(member) { [create(:tag_alias), create(:tag_implication)] }
    sign_in_as member
    records.each do |record|
      delete polymorphic_path(record, format: :json)
      expect(response).to have_http_status(:no_content)
      expect(record.reload.status).to eq("deleted")
    end
  end

  it "describes tag previews" do
    create(:active_tag_alias, antecedent_name: "old_name", consequent_name: "new_name")
    sign_in_as create(:user)
    post preview_tags_path(format: :json), params: { tags: "old_name artist:somebody" }
    expect(response.parsed_body).to include(a_hash_including("name" => "old_name", "alias" => "new_name"), a_hash_including("resolved" => "somebody"))
  end

  it "rejects undocumented keys" do
    create(:post)
    allow(PostBlueprint).to receive(:render_as_hash).and_return([PostBlueprint.render_as_hash(Post.first, view: :basic).merge(surprise: 1)])
    expect { get posts_path(format: :json) }.to raise_error(OpenapiFirst::ResponseInvalidError)
  end

  it "rejects undocumented parameters, also inside search and the request body" do
    post_id = create(:post).id
    sign_in_as create(:user)
    expect { get tags_path(format: :json, surprise: 1) }.to raise_error(OpenapiValidation::UndocumentedParameterError)
    expect { get tags_path(format: :json, search: { surprise: 1 }) }.to raise_error(OpenapiValidation::UndocumentedParameterError)
    expect { post favorites_path(format: :json), params: { post_id: post_id, surprise: 1 } }.to raise_error(OpenapiValidation::UndocumentedParameterError)
  end
end
