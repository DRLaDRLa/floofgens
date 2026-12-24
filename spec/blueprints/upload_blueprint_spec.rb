# frozen_string_literal: true

require "rails_helper"

RSpec.describe UploadBlueprint do
  let(:uploader) { create(:user) }
  let!(:upload) do
    CurrentUser.scoped(uploader) { create(:upload, uploader: uploader) }.tap do |upload|
      upload.update_columns(status: "duplicate: 7", backtrace: "secret", md5_confirmation: "abc")
    end
  end
  let(:public_keys) do
    %w[
      id uploader_id uploader_name post_id duplicate_post_id parent_id
      source rating description tag_string submitted_tag_string locked_tags locked_rating as_pending
      md5 file_ext file_size image_width image_height is_animated has_sound duration
      status processing_step error_message warning_messages
      created_at updated_at processing_started_at processed_at requeued_at
    ]
  end

  # Goes through the model, since that is how the controller and the status page serialize it
  def json_for(viewer)
    CurrentUser.scoped(viewer) { upload.as_json }
  end

  it "hides the debugging fields from the uploader and other users" do
    [User.anonymous, uploader, create(:privileged_user)].each do |viewer|
      expect(json_for(viewer).keys).to match_array(public_keys)
    end
  end

  it "shows the debugging fields to staff" do
    %i[staff_user janitor_user moderator_user admin_user].each do |factory|
      json = json_for(create(factory))
      expect(json.keys).to match_array(public_keys + %w[backtrace md5_confirmation])
      expect(json).to include("backtrace" => "secret", "md5_confirmation" => "abc")
    end
  end

  it "includes the computed fields" do
    expect(json_for(uploader)).to include("uploader_name" => uploader.name, "duplicate_post_id" => 7)
  end

  it "keeps the duration a string and the warnings a list" do
    upload.update_columns(duration: 12.5, warning_messages: ["warning"])
    expect(json_for(uploader)).to include("duration" => "12.5", "warning_messages" => ["warning"])
  end
end
