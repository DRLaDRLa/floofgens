# frozen_string_literal: true

require "rails_helper"

RSpec.describe Mascot do
  include_context "as admin"

  let(:fixtures) { Rails.root.join("spec/fixtures/files") }
  let(:front_png) { fixtures.join("animated.png") } # 256x256, like sample.png
  let(:front_md5) { Digest::MD5.file(front_png).hexdigest }
  let(:storage) { instance_spy(StorageManager::Local) }

  describe "validations" do
    it "accepts a PNG of the same size as the main image" do
      mascot = build(:mascot, front_file: front_png.open)
      expect(mascot).to be_valid
      expect(mascot).to have_attributes(front_md5: front_md5, front_file_ext: "png")
    end

    it "rejects a JPEG" do
      mascot = build(:mascot, front_file: fixtures.join("sample.jpg").open)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:front_file]).to include("must be a PNG")
    end

    it "applies the file limits to the front image" do
      stub_const("Mascot::MAX_DIMENSION", 100)
      mascot = build(:mascot, front_file: front_png.open)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:base]).to include(a_string_starting_with("Front image: Image width is too large"))
    end

    it "rejects a front image of a different size" do
      allow(VipsCommand).to receive(:dimensions).and_call_original
      allow(VipsCommand).to receive(:dimensions).with(front_png.to_s).and_return([256, 300])
      mascot = build(:mascot, front_file: front_png.open)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:base]).to include(a_string_including("256x300 and 256x256"))
    end

    it "compares a new main image with the stored front image" do
      mascot = create(:mascot, front_file: front_png.open)
      mascot = Mascot.find(mascot.id)
      mascot.mascot_file = fixtures.join("sample.png").open
      allow(VipsCommand).to receive(:dimensions).and_call_original
      allow(VipsCommand).to receive(:dimensions).with(mascot.front_file_path).and_return([10, 10])
      expect(mascot).not_to be_valid
      expect(mascot.errors[:base]).to include(a_string_including("10x10 and 256x256"))
    end

    it "rejects a front image identical to the main image" do
      mascot = build(:mascot, md5: front_md5, front_file: front_png.open)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:front_file]).to be_present
    end

    it "rejects a front image used by another mascot" do
      create(:mascot, front_file: front_png.open)
      mascot = build(:mascot, front_file: front_png.open)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:front_file]).to be_present
    end

    it "rejects a front image that is another mascot's main image" do
      create(:mascot, md5: front_md5)
      expect(build(:mascot, front_file: front_png.open)).not_to be_valid
    end

    it "rejects a main image that is another mascot's front image" do
      create(:mascot, front_file: front_png.open)
      mascot = build(:mascot, md5: front_md5)
      expect(mascot).not_to be_valid
      expect(mascot.errors[:mascot_file]).to be_present
    end
  end

  describe "storage" do
    let!(:mascot) { create(:mascot, md5: "back", front_file: front_png.open) }

    before do
      mascot.mascot_file = mascot.front_file = nil
      allow(Danbooru.config.custom_configuration).to receive(:storage_manager).and_return(storage)
    end

    it "removes only the front image when asked to" do
      mascot.update!(remove_front_image: "1")
      expect(mascot.reload).to have_attributes(front_md5: nil, front_file_ext: nil)
      expect(storage).to have_received(:delete_mascot).with(front_md5, "png")
      expect(storage).not_to have_received(:delete_mascot).with("back", "png")
    end

    it "keeps both files when unrelated attributes change" do
      mascot.update!(active: false, remove_front_image: "0")
      expect(mascot.front_md5).to eq(front_md5)
      expect(storage).not_to have_received(:delete_mascot)
    end

    it "does not delete a file that moved from the front to the back" do
      mascot.update!(md5: front_md5, front_md5: "back")
      expect(storage).not_to have_received(:delete_mascot)
    end

    it "deletes both files with the mascot" do
      mascot.remove_storage_files
      expect(storage).to have_received(:delete_mascot).with("back", "png")
      expect(storage).to have_received(:delete_mascot).with(front_md5, "png")
    end
  end

  describe "#front_url_path" do
    it "is nil without a front image" do
      expect(build(:mascot).front_url_path).to be_nil
    end

    it "contains the front image's md5" do
      expect(build(:mascot, front_md5: "abc", front_file_ext: "png").front_url_path).to end_with("/mascots/abc.png")
    end
  end
end
