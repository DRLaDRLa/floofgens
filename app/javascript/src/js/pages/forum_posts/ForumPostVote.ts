import ToastManager from "@/utility/Toast";
import CurrentUser from "@/models/CurrentUser";
import HTTP from "@/utility/HTTP";

interface VoteResponse {
  id: number;
  forum_post_id: number;
  creator_id: number;
  creator_name: string;
  score: number;
}

function scoreToStr (score: number): string {
  switch (score) {
    case 1: return "up";
    case 0: return "meh";
    case -1: return "down";
    case 2: return "flip";
    default: throw new Error(`Unknown score: ${score}`);
  }
}

export default class ForumPostVote {

  private $voteList: JQuery<HTMLElement>;
  private postId: number;
  private _currentVote: string;

  constructor (element: HTMLElement) {
    this.$voteList = $(element);
    this.postId = parseInt(this.$voteList.data("forum-id"), 10);
    this._currentVote = this.$voteList.attr("data-user-vote") || "none";

    const buttons = this.$voteList.find(".forum-vote");
    if (!buttons.length) return;
    buttons.on("click", async (event) => {
      event.preventDefault();
      if (this.state !== "ready") {
        ToastManager.alert("Please wait for the current vote to finish processing.");
        return;
      }
      this.state = "loading";

      const action = parseInt($(event.currentTarget).data("action"), 10);
      const previousVote = this.currentVote;

      try {
        if (previousVote !== "none") await this.deleteVote();
        if (previousVote !== scoreToStr(action)) await this.createVote(action);
      } catch (error) {
        ToastManager.alert((error as Error).message);
      }
      this.recalculateCounts();
      this.state = "ready";
    });
  }


  // ============================== //
  // ======== Getter Magic ======== //
  // ============================== //

  get currentVote (): string {
    return this._currentVote;
  }

  set currentVote (vote: string) {
    this._currentVote = vote;
    this.$voteList.attr("data-user-vote", vote);
  }

  get state (): string {
    return this.$voteList.attr("data-state") || "ready";
  }

  set state (newState: string) {
    this.$voteList.attr("data-state", newState);
  }


  // ============================== //
  // ======== Vote Requests ======= //
  // ============================== //

  private async createVote (score: number): Promise<void> {
    const body = new URLSearchParams({ "forum_post_vote[score]": String(score) });
    const response = await HTTP.post(`/forum_posts/${this.postId}/votes.json`, body);
    if (!response.ok) throw new Error(await HTTP.errorMessage(response, "Failed to vote on forum post."));
    this.addVoteToDOM(await response.json() as VoteResponse);
  }

  private async deleteVote (): Promise<void> {
    const response = await HTTP.request(`/forum_posts/${this.postId}/votes.json`, { method: "DELETE" });
    if (!response.ok) throw new Error(await HTTP.errorMessage(response, "Failed to remove vote."));
    this.removeVoteFromDOM();
  }


  // ============================== //
  // ====== DOM Manipulation ====== //
  // ============================== //

  private addVoteToDOM (vote: VoteResponse): void {
    const voteStr = scoreToStr(vote.score);
    const $votesList = this.$voteList.find(`.forum-post-votes[data-vote="${voteStr}"]`);

    const $link = $("<a>")
      .attr({
        "href": `/users/${vote.creator_id}`,
        "rel": "nofollow",
      })
      .addClass("user-" + CurrentUser.levelString.replace(/ /g, "-").toLowerCase())
      .text(vote.creator_name.replace(/_+/g, " "));
    const $li = $("<li>").addClass("forum-post-vote own-forum-vote").append($link);
    $votesList.append($li);

    this.currentVote = voteStr;
  }

  private removeVoteFromDOM (): void {
    const $ownVote = this.$voteList.find(".own-forum-vote");
    $ownVote.remove();

    this.currentVote = "none";
  }

  private recalculateCounts (): void {
    let totalVotes = 0;
    for (const category of this.$voteList.find(".forum-post-votes")) {
      const $category = $(category);
      const count = $category.children("li").length;
      $category.attr("data-vote-count", count);
      totalVotes += count;
    }
    this.$voteList.attr("data-vote-count", totalVotes);
  }
}

$(() => {
  for (const element of $(".forum-post-vote-list"))
    new ForumPostVote(element);
});
