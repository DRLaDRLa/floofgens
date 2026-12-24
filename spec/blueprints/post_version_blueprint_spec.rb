# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostVersionBlueprint do
  let(:updater) { create(:user) }
  let(:post) { CurrentUser.scoped(updater) { create(:post) } }
  let(:previous) { post.versions.first }
  let(:version) { CurrentUser.scoped(updater) { create(:post_version, post: post) } }

  let(:public_keys) { %w[id post_id version updated_at is_hidden] }
  let(:previous_keys) { %w[removed_tags original_tags removed_locked_tags] }
  let(:detail_keys) do
    %w[
      tags added_tags locked_tags added_locked_tags rating rating_changed parent_id parent_changed
      source source_changed description description_changed reason updater_id updater_name
    ]
  end

  # Reloads the version, since it memoizes the previous one
  # Goes through the model, since that is how the controller serializes it
  def json_for(viewer, record = version)
    CurrentUser.scoped(viewer) { PostVersion.find(record.id).as_json }
  end

  def non_staff
    [User.anonymous, updater, create(:privileged_user), create(:former_staff_user)]
  end

  def staff
    %i[staff_user janitor_user moderator_user admin_user].map { |factory| create(factory) }
  end

  it "shows the details of visible versions to everyone" do
    [*non_staff, *staff].each do |viewer|
      json = json_for(viewer)
      expect(json.keys).to match_array(public_keys + detail_keys + previous_keys)
      expect(json["updater_name"]).to eq(updater.name)
    end
  end

  it "shows all details of a post's first version" do
    expect(json_for(User.anonymous, previous).keys).to match_array(public_keys + detail_keys + previous_keys)
  end

  it "shows the details of hidden versions only to staff" do
    version.update_columns(is_hidden: true)
    non_staff.each { |viewer| expect(json_for(viewer).keys).to match_array(public_keys) }
    staff.each { |viewer| expect(json_for(viewer).keys).to match_array(public_keys + detail_keys + previous_keys) }
  end

  it "shows what was removed from a hidden previous version only to staff" do
    version
    previous.update_columns(is_hidden: true)
    non_staff.each { |viewer| expect(json_for(viewer).keys).to match_array(public_keys + detail_keys) }
    staff.each { |viewer| expect(json_for(viewer).keys).to match_array(public_keys + detail_keys + previous_keys) }
  end
end
