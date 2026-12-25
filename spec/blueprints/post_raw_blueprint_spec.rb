# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostRawBlueprint do
  include_context "as admin"

  let(:file_keys) { %w[md5 file_ext file_url sample_url preview_file_url] }
  let(:base_keys) do
    %w[
      id created_at updated_at up_score down_score score source rating is_note_locked is_rating_locked
      is_status_locked is_pending is_flagged is_deleted uploader_id approver_id last_noted_at
      last_comment_bumped_at fav_count tag_string tag_count file_size image_width image_height parent_id
      has_children last_commented_at has_active_children bit_flags locked_tags description comment_count
      change_seq bg_color duration is_comment_disabled is_comment_locked video_samples hotness
      public_comment_count has_sample has_visible_children children_ids pool_ids is_favorited vote_by
    ] + TagCategory::REVERSE_MAPPING.values.map { |category| "tag_count_#{category}" }
  end

  # Goes through the model, since that is how the controllers serialize it
  def json_for(post, viewer)
    CurrentUser.scoped(viewer) { post.as_json }
  end

  it "includes the file for everyone when the post is visible" do
    post = create(:post)
    [User.anonymous, create(:user), create(:admin_user)].each do |viewer|
      expect(json_for(post, viewer).keys).to match_array(base_keys + file_keys)
    end
  end

  it "includes the file of a deleted post only for staff" do
    post = create(:deleted_post)
    [User.anonymous, create(:user), create(:privileged_user), create(:former_staff_user)].each do |viewer|
      expect(json_for(post, viewer).keys).to match_array(base_keys)
    end
    [create(:janitor_user), create(:admin_user)].each do |viewer|
      expect(json_for(post, viewer).keys).to match_array(base_keys + file_keys)
    end
  end

  it "hides the file of a login-restricted post from anonymous users" do
    post = create(:post)
    allow(Danbooru.config.custom_configuration).to receive(:user_needs_login_for_post?).and_return(true)
    expect(json_for(post, User.anonymous).keys).to match_array(base_keys)
    expect(json_for(post, create(:user)).keys).to match_array(base_keys + file_keys)
  end

  it "returns the viewer's own vote and favorite" do
    post = create(:post)
    voter = create(:user)
    CurrentUser.scoped(voter) { VoteManager.vote!(post: post, user: voter, score: 1) }
    CurrentUser.scoped(voter) { FavoriteManager.add!(user: voter, post: post) }
    post = Post.find(post.id)

    expect(json_for(post, voter)).to include("vote_by" => 1, "is_favorited" => true)
    expect(json_for(post, create(:user))).to include("vote_by" => 0, "is_favorited" => false)
  end
end
