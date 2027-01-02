import { describe, expect, it, vi } from "vitest";
import { setSiteData } from "../../../helpers";

async function load () {
  setSiteData("site-user", {});
  // The custom player needs the full video.js markup; the native one only needs <video>
  (await import("@/utility/storage/Local")).default.Posts.VideoPlayer = "native";
  return (await import("@/pages/posts/show/Video")).default;
}

describe("PostVideo#currentTimestamp", () => {
  it("reads and seeks the video element", async () => {
    vi.spyOn(HTMLMediaElement.prototype, "play").mockResolvedValue();
    document.body.innerHTML = "<div><div class='video-player'><video></video></div></div>";
    const postVideo = (await load()).instance;
    const video = document.querySelector("video")!;

    video.currentTime = 3.5;
    expect(postVideo.currentTimestamp).toBe(3.5);

    postVideo.currentTimestamp = 7;
    expect(video.currentTime).toBe(7);
  });

  it("is a no-op on a page without a video", async () => {
    document.body.innerHTML = "";
    const postVideo = (await load()).instance;

    expect(() => { postVideo.currentTimestamp = 7; }).not.toThrow();
    expect(postVideo.currentTimestamp).toBeUndefined();
  });
});
