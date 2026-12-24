# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostVersion do
  include_context "as admin"

  # ------------------------------------------------------------------ #
  # #obsolete_added_tags                                                 #
  # ------------------------------------------------------------------ #

  describe "#obsolete_added_tags" do
    it "returns a space-joined string of obsolete added tags" do
      post = create(:post)
      v2   = create(:post_version, post: post, tags: "alpha beta")
      # Make 'beta' obsolete by removing it from the current post state
      post.update_columns(tag_string: "alpha")
      expect(v2.obsolete_added_tags).to include("beta")
    end

    it "returns an empty string when there are no obsolete added tags" do
      # Use controlled tag_string so v2's tags match v1's — no added tags at all
      post = create(:post, tag_string: "alpha")
      v2   = create(:post_version, post: post, tags: "alpha")
      expect(v2.obsolete_added_tags).to eq("")
    end
  end

  # ------------------------------------------------------------------ #
  # #obsolete_removed_tags                                               #
  # ------------------------------------------------------------------ #

  describe "#obsolete_removed_tags" do
    it "returns a space-joined string of obsolete removed tags" do
      post = create(:post)
      v1   = post.versions.first
      v1.update_columns(tags: "alpha comeback", rating: "s")
      v2 = create(:post_version, post: post, tags: "alpha", rating: "s")
      # 'comeback' is back on the current post state; reload clears memoized @tag_array
      post.update_columns(tag_string: "alpha comeback")
      post.reload
      expect(v2.obsolete_removed_tags).to include("comeback")
    end

    it "returns an empty string when there are no obsolete removed tags" do
      # Use controlled tag_string so v2's tags match v1's — no removed tags at all
      post = create(:post, tag_string: "alpha")
      v2   = create(:post_version, post: post, tags: "alpha")
      expect(v2.obsolete_removed_tags).to eq("")
    end
  end

  # ------------------------------------------------------------------ #
  # #unchanged_tags                                                      #
  # ------------------------------------------------------------------ #

  describe "#unchanged_tags" do
    it "returns a space-joined string of tags unchanged between versions" do
      post = create(:post)
      v1   = post.versions.first
      v1.update_columns(tags: "alpha beta")
      v2 = create(:post_version, post: post, tags: "alpha gamma")
      expect(v2.unchanged_tags).to include("alpha")
    end

    it "returns an empty string when there is no previous version" do
      post = create(:post)
      post.versions.destroy_all
      pv = create(:post_version, post: post, tags: "tagme")
      expect(pv.unchanged_tags).to eq("")
    end
  end

  # ------------------------------------------------------------------ #
  # #updater_name                                                       #
  # ------------------------------------------------------------------ #

  describe "#updater_name" do
    it "returns the updater's name when the association is loaded" do
      pv = PostVersion.includes(:updater).find(create(:post_version).id)
      expect(pv.updater_name).to eq(pv.updater.name)
    end

    it "returns the updater's name when the association is not loaded" do
      pv = PostVersion.find(create(:post_version).id)
      expect(pv.updater_name).to eq(User.find(pv.updater_id).name)
    end
  end
end
