# frozen_string_literal: true

require "rails_helper"

RSpec.describe Post do
  include_context "as admin"

  describe "#still_timestamp" do
    let(:video) { create(:post, file_ext: "mp4", duration: 10) }

    it "is nil by default" do
      expect(video.still_timestamp).to be_nil
    end

    it "is stored in thumb_settings" do
      video.update!(still_timestamp: 2.5)
      expect(video.reload.thumb_settings).to eq({ "still_timestamp" => 2.5 })
    end

    it "clamps assigned values to the video's length" do
      video.still_timestamp = 99
      expect(video.thumb_settings["still_timestamp"]).to eq(10)
      video.still_timestamp = -1
      expect(video.thumb_settings["still_timestamp"]).to eq(0)
    end

    it "clamps a stored value that exceeds the duration when read" do
      video.thumb_settings = { "still_timestamp" => 99 }
      expect(video.still_timestamp).to eq(10)
    end

    it "can be cleared" do
      video.still_timestamp = 5
      video.still_timestamp = nil
      expect(video.still_timestamp).to be_nil
    end

    it "is nil for a post that is not a video" do
      image = create(:post)
      image.thumb_settings = { "still_timestamp" => 5 }
      expect(image.still_timestamp).to be_nil
    end
  end

  describe "thumbnail settings without a known duration" do
    it "has no still timestamp" do
      video = create(:post, file_ext: "mp4", duration: nil)
      video.thumb_settings = { "still_timestamp" => 5 }
      expect(video.still_timestamp).to be_nil
    end
  end

  describe "change_seq" do
    # thumb_settings is part of the post's API output, so clients that sync by change_seq need to see it change
    it "is bumped when the thumbnail settings change" do
      video = create(:post, file_ext: "mp4", duration: 10)
      expect { video.update_columns(thumb_settings: { "still_timestamp" => 5 }) }.to(change { video.reload.change_seq })
    end
  end

  describe "User#can_edit_thumb_settings?" do
    it "requires the privileged level" do
      expect(create(:user).can_edit_thumb_settings?).to be(false)
      expect(create(:privileged_user).can_edit_thumb_settings?).to be(true)
    end
  end
end
