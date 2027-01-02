# frozen_string_literal: true

require "rails_helper"

RSpec.describe ImageSampler do
  describe ".with_still_image with at_timestamp" do
    # animated.mp4 is 2.04 seconds long
    def snapshot(at_timestamp)
      described_class.with_still_image(file_fixture("animated.mp4").to_s, file_ext: "mp4", at_timestamp: at_timestamp) do |path|
        File.binread(path)
      end
    end

    it "takes a different frame at a later timestamp" do
      expect(snapshot(1.5)).not_to eq(snapshot(nil))
    end

    it "takes the first frame at zero" do
      expect(snapshot(0)).to eq(snapshot(nil))
    end

    it "still produces an image at the very end of the video" do
      expect(snapshot(2.04)).to be_present
    end

    context "with generated videos" do
      let(:tmpdir) { Dir.mktmpdir }
      let(:video) { File.join(tmpdir, "video.mp4") }

      after { FileUtils.remove_entry(tmpdir) }

      def ffmpeg(*)
        system(Danbooru.config.ffmpeg_path, "-v", "error", "-y", *, video, exception: true)
      end

      def snapshot_of_video(at_timestamp)
        described_class.with_still_image(video, file_ext: "mp4", at_timestamp: at_timestamp) { |path| File.binread(path) }
      end

      it "takes the frame on screen at a timestamp between two frames" do
        # 25 fps, every frame different: the frame shown at 1.02 s is the one that started at 1.00 s
        ffmpeg("-f", "lavfi", "-i", "testsrc2=d=3:s=64x64:r=25", "-c:v", "mpeg4")
        expect(snapshot_of_video(1.02)).to eq(snapshot_of_video(1.0))
      end

      it "takes the frame on screen when frames are seconds apart" do
        ffmpeg("-f", "lavfi", "-i", "testsrc2=d=5:s=64x64:r=1", "-c:v", "mpeg4")
        expect(snapshot_of_video(2.5)).to eq(snapshot_of_video(2.0))
        expect(snapshot_of_video(2.5)).not_to eq(snapshot_of_video(3.0))
      end

      it "produces an image when the audio outlasts the picture" do
        # About 2 seconds of picture and 6 of sound
        ffmpeg("-i", file_fixture("animated.mp4").to_s, "-f", "lavfi", "-i", "sine=d=6", "-c:v", "copy", "-c:a", "aac")
        expect(snapshot_of_video(4.0)).to be_present
      end
    end
  end
end
