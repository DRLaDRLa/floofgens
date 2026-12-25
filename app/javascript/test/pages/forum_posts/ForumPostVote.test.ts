import { beforeEach, describe, expect, it, vi } from "vitest";
import { htmlResponse, jsonResponse } from "../../helpers";
import ToastManager from "@/utility/Toast";
import ForumPostVote from "@/pages/forum_posts/ForumPostVote";

const VOTE = { id: 1, forum_post_id: 5, creator_id: 2, creator_name: "some_user", score: 1 };

function render (userVote: string = "none"): HTMLElement {
  const category = (name: string, score: number) => `
    <li>
      <button class="forum-vote" data-action="${score}"></button>
      <ul class="forum-post-votes" data-vote="${name}">${userVote === name ? '<li class="own-forum-vote"></li>' : ""}</ul>
    </li>`;
  document.body.innerHTML = `
    <ul class="forum-post-vote-list" data-forum-id="5" data-user-vote="${userVote}" data-state="ready">
      ${category("up", 1)}${category("down", -1)}
    </ul>`;
  const list = document.querySelector<HTMLElement>(".forum-post-vote-list")!;
  new ForumPostVote(list);
  return list;
}

const click = (list: HTMLElement, score: number) => list.querySelector<HTMLElement>(`[data-action="${score}"]`)!.click();
const ready = (list: HTMLElement) => vi.waitFor(() => expect(list.dataset.state).toBe("ready"));

describe("ForumPostVote", () => {
  let alertSpy: ReturnType<typeof vi.spyOn>;
  let fetchSpy: ReturnType<typeof vi.spyOn>;

  beforeEach(() => {
    alertSpy = vi.spyOn(ToastManager, "alert").mockImplementation(() => {});
    fetchSpy = vi.spyOn(globalThis, "fetch");
  });

  const requests = () => fetchSpy.mock.calls.map(([url, init]: any) => `${init.method} ${url} ${init.body ?? ""}`.trim());

  it("casts a vote", async () => {
    fetchSpy.mockResolvedValue(jsonResponse(VOTE, { status: 201 }));
    const list = render();
    click(list, 1);
    await ready(list);

    expect(requests()).toEqual(["POST /forum_posts/5/votes.json forum_post_vote%5Bscore%5D=1"]);
    expect(list.dataset.userVote).toBe("up");
    expect(list.dataset.voteCount).toBe("1");
  });

  it("removes the vote when the same button is clicked again", async () => {
    fetchSpy.mockResolvedValue(jsonResponse({}));
    const list = render("up");
    click(list, 1);
    await ready(list);

    expect(requests()).toEqual(["DELETE /forum_posts/5/votes.json"]);
    expect(list.dataset.userVote).toBe("none");
  });

  it("replaces an existing vote with a different one", async () => {
    fetchSpy.mockResolvedValueOnce(jsonResponse({})).mockResolvedValueOnce(jsonResponse(VOTE, { status: 201 }));
    const list = render("down");
    click(list, 1);
    await ready(list);

    expect(requests()).toEqual(["DELETE /forum_posts/5/votes.json", "POST /forum_posts/5/votes.json forum_post_vote%5Bscore%5D=1"]);
    expect(list.dataset.userVote).toBe("up");
  });

  it("shows the server's message and lets the user try again", async () => {
    fetchSpy.mockResolvedValue(jsonResponse({ success: false, message: "Votes are disabled", code: null }, { status: 403 }));
    const list = render();
    click(list, 1);
    await ready(list);

    expect(alertSpy).toHaveBeenCalledExactlyOnceWith("Votes are disabled");
    expect(list.dataset.userVote).toBe("none");

    fetchSpy.mockResolvedValue(jsonResponse(VOTE, { status: 201 }));
    click(list, 1);
    await ready(list);
    expect(list.dataset.userVote).toBe("up");
  });

  it("shows no vote when the old one was removed but the new one is refused", async () => {
    fetchSpy
      .mockResolvedValueOnce(jsonResponse({}))
      .mockResolvedValueOnce(jsonResponse({ success: false, message: "Throttled: Too many requests" }, { status: 429 }));
    const list = render("down");
    click(list, 1);
    await ready(list);

    expect(alertSpy).toHaveBeenCalledExactlyOnceWith("Throttled: Too many requests");
    expect(list.dataset.userVote).toBe("none");
    expect(list.dataset.voteCount).toBe("0");
  });

  it("does not cast the new vote when removing the old one fails", async () => {
    fetchSpy.mockResolvedValue(htmlResponse(502));
    const list = render("down");
    click(list, 1);
    await ready(list);

    expect(fetchSpy).toHaveBeenCalledOnce();
    expect(alertSpy).toHaveBeenCalledExactlyOnceWith("Failed to remove vote.");
    expect(list.dataset.userVote).toBe("down");
  });
});
