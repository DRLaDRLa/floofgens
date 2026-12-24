# frozen_string_literal: true

require "rails_helper"

RSpec.describe PostFlagBlueprint do
  let(:creator) { create(:user) }
  let(:uploader) { create(:user) }
  let!(:flag) do
    post = CurrentUser.scoped(uploader) { create(:post, uploader: uploader) }
    CurrentUser.scoped(creator) { create(:post_flag, post: post, note: "secret") }
  end
  let(:public_keys) do
    %w[id post_id reason reason_name is_resolved is_deletion needs_parent_id needs_staff_reason created_at updated_at]
  end

  before { stub_note_visibility(:staff) }

  def stub_note_visibility(level)
    allow(Danbooru.config.custom_configuration).to receive(:flag_reason_visibility).and_return(level)
  end

  # Goes through the model, since that is how controllers serialize it
  def json_for(viewer)
    CurrentUser.scoped(viewer) { flag.as_json }
  end

  it "hides the flagger and the note from anonymous users, members and the uploader" do
    [User.anonymous, create(:user), create(:privileged_user), uploader].each do |viewer|
      expect(json_for(viewer).keys).to match_array(public_keys)
    end
  end

  it "shows the flagger and the note to the flagger and staff" do
    [creator, *%i[staff_user janitor_user moderator_user admin_user].map { |factory| create(factory) }].each do |viewer|
      json = json_for(viewer)
      expect(json.keys).to match_array(public_keys + %w[creator_id note])
      expect(json).to include("creator_id" => creator.id, "note" => "secret")
    end
  end

  # The note may be visible to more people than the flagger is
  it "keeps the flagger hidden from users who can only see the note" do
    stub_note_visibility(:uploader)
    expect(json_for(uploader).keys).to match_array(public_keys + %w[note])
    expect(json_for(create(:user)).keys).to match_array(public_keys)

    stub_note_visibility(:users)
    expect(json_for(create(:user)).keys).to match_array(public_keys + %w[note])
    expect(json_for(User.anonymous).keys).to match_array(public_keys)

    stub_note_visibility(:all)
    expect(json_for(User.anonymous).keys).to match_array(public_keys + %w[note])
  end
end
