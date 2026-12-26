# frozen_string_literal: true

require "rails_helper"

# Responses are validated by spec/support/openapi.rb. This covers the shapes that other specs don't request.
RSpec.describe "OpenAPI documentation" do
  include_context "as admin"

  let(:file) { { "codec" => "vp9", "fps" => 29.97, "size" => 1000, "width" => 640, "height" => 480 } }

  formats = [{}, { mode: "extended" }, { mode: "thumbnail" }, { v1: "true" }]

  before { allow(Post).to receive(:tag_match).and_return(Post.all) }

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
