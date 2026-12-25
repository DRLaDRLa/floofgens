import { beforeEach, describe, expect, it, vi } from "vitest";
import { htmlResponse, jsonResponse } from "../../helpers";
import ToastManager from "@/utility/Toast";
import Comment from "@/pages/comments/comments";

describe("Comment.vote", () => {
  let alertSpy: ReturnType<typeof vi.spyOn>;

  beforeEach(() => {
    alertSpy = vi.spyOn(ToastManager, "alert").mockImplementation(() => {});
    vi.spyOn(ToastManager, "notice").mockImplementation(() => {});
    document.body.innerHTML = '<a id="comment-vote-up-3"></a><span id="comment-score-3">0</span><a id="comment-vote-down-3"></a>';
  });

  it("sends the score and updates the counter", async () => {
    const fetchSpy = vi.spyOn(globalThis, "fetch").mockResolvedValue(jsonResponse({ score: 4, our_score: 1 }));
    await Comment.vote(3, 1);

    const [url, init] = fetchSpy.mock.calls[0];
    expect(`${init?.method} ${url} ${init?.body}`).toBe("POST /comments/3/votes.json score=1");
    expect(document.getElementById("comment-score-3")!.textContent).toBe("4");
    expect(document.getElementById("comment-vote-up-3")!.className).toBe("score-positive");
    expect(alertSpy).not.toHaveBeenCalled();
  });

  it.each([
    ["the server's message", jsonResponse({ success: false, message: "Votes are disabled" }, { status: 403 }), "Votes are disabled"],
    ["a fallback for a non-JSON error page", htmlResponse(502), "Failed to vote on comment."],
  ])("shows %s when the vote is refused", async (_name, response, text) => {
    vi.spyOn(globalThis, "fetch").mockResolvedValue(response);
    await Comment.vote(3, 1);

    expect(alertSpy).toHaveBeenCalledExactlyOnceWith(text);
    expect(document.getElementById("comment-score-3")!.textContent).toBe("0");
  });
});
