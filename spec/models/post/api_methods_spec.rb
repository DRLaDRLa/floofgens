# frozen_string_literal: true

require "rails_helper"

RSpec.describe Post do
  include_context "as admin"

  describe "ApiMethods" do
    describe "#status" do
      it "returns 'pending' for a pending post" do
        expect(create(:pending_post).status).to eq("pending")
      end

      it "returns 'deleted' for a deleted post" do
        expect(create(:deleted_post).status).to eq("deleted")
      end

      it "returns 'flagged' for a flagged post" do
        expect(create(:flagged_post).status).to eq("flagged")
      end

      it "returns 'active' for a normal post" do
        post = create(:post, is_pending: false, is_deleted: false, is_flagged: false)
        expect(post.status).to eq("active")
      end
    end

    describe "#thumbnail_attributes" do
      it "includes id, flags, tags, rating, file_ext, width, and height" do
        post = create(:post)
        attrs = post.thumbnail_attributes
        expect(attrs).to include(:id, :flags, :tags, :rating, :file_ext, :width, :height)
      end

      it "includes preview URL information for a post with a valid preview" do
        post = create(:post, file_ext: "jpg", image_width: 640, image_height: 480)
        attrs = post.thumbnail_attributes
        expect(attrs).to include(:preview_url)
      end

      it "includes the duration as a float" do
        post = create(:post, file_ext: "webm", duration: 12.5)
        expect(post.thumbnail_attributes[:duration]).to eq(12.5)
      end

      it "includes a nil duration for posts without one" do
        post = create(:post, duration: nil)
        expect(post.thumbnail_attributes[:duration]).to be_nil
      end
    end
  end
end
