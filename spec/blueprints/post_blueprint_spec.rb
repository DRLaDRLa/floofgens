# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostBlueprint do
  include_context "as admin"

  # The original's URL in both posts API formats
  def urls_for(post, viewer)
    CurrentUser.scoped(viewer) do
      [
        described_class.render_as_hash(post, view: :basic).dig(:files, :original, :url),
        PostLegacyBlueprint.render_as_hash(post).dig(:file, :url),
      ]
    end
  end

  it "includes the file URL for everyone when the post is visible" do
    post = create(:post)
    [User.anonymous, create(:user), create(:admin_user)].each do |viewer|
      expect(urls_for(post, viewer)).to all(be_present)
    end
  end

  it "includes the file URL of a deleted post only for staff" do
    post = create(:deleted_post)
    [User.anonymous, create(:user), create(:privileged_user), create(:former_staff_user)].each do |viewer|
      expect(urls_for(post, viewer)).to all(be_nil)
    end
    [create(:janitor_user), create(:admin_user)].each do |viewer|
      expect(urls_for(post, viewer)).to all(be_present)
    end
  end

  it "hides the file URL of a login-restricted post from anonymous users" do
    post = create(:post)
    allow(Danbooru.config.custom_configuration).to receive(:user_needs_login_for_post?).and_return(true)
    expect(urls_for(post, User.anonymous)).to all(be_nil)
    expect(urls_for(post, create(:user))).to all(be_present)
  end

  it "returns the viewer's own vote and favorite" do
    post = create(:post)
    voter = create(:user)
    CurrentUser.scoped(voter) do
      VoteManager.vote!(post: post, user: voter, score: 1)
      FavoriteManager.add!(user: voter, post: post)
    end
    post = Post.find(post.id)

    [[voter, 1, true], [create(:user), 0, false]].each do |viewer, vote, favorited|
      CurrentUser.scoped(viewer) do
        expect(described_class.render_as_hash(post, view: :basic)[:stats]).to include(vote: vote, is_favorited: favorited)
        expect(PostLegacyBlueprint.render_as_hash(post)).to include(vote: vote, is_favorited: favorited)
      end
    end
  end

  describe "thumb_settings" do
    def thumb_settings_for(post)
      described_class.render_as_hash(post, view: :basic)[:thumb_settings]
    end

    it "is empty for an image" do
      expect(thumb_settings_for(create(:post))).to eq({})
    end

    it "includes the still timestamp of a video" do
      post = create(:post, file_ext: "mp4", duration: 10, still_timestamp: 2.5)
      expect(thumb_settings_for(post)).to eq({ still_timestamp: 2.5 })
    end

    it "includes a nil still timestamp for a video without one" do
      post = create(:post, file_ext: "mp4", duration: 10)
      expect(thumb_settings_for(post)).to eq({ still_timestamp: nil })
    end
  end
end
