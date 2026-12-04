import State from "@/utility/StateUtils";

const DWELL_MS = 4000; // the server rejects anything younger than 3s

type ChallengeWindow = Window & { __pvc?: () => number };

export interface ViewCounterEnv {
  doc?: Document;
  win?: ChallengeWindow;
  fetchFn?: typeof fetch;
  dwellMs?: number;
  now?: () => number;
  setTimer?: (fn: () => void, ms: number) => number;
  clearTimer?: (id: number) => void;
}

/**
 * Counts a view once the tab has been visible for `dwellMs` in total (the clock pauses while hidden or prerendering).
 * The server renders a randomized program into `window.__pvc`; running it is the challenge, and its result is
 * sent back together with the signed proof from `#post-view-challenge`.
 * Best-effort: failures are ignored and never retried.
 */
export function startViewCounter (env: ViewCounterEnv = {}): void {
  const doc = env.doc ?? document;
  const win = (env.win ?? window) as ChallengeWindow;
  const fetchFn = env.fetchFn ?? ((...args: Parameters<typeof fetch>) => fetch(...args));
  const now = env.now ?? (() => Date.now());
  const setTimer = env.setTimer ?? ((fn, ms) => window.setTimeout(fn, ms));
  const clearTimer = env.clearTimer ?? ((id) => window.clearTimeout(id));

  const el = doc.getElementById("post-view-challenge");
  const { endpoint, iat, proof, uid } = el?.dataset ?? {};
  if (!el || !endpoint || !iat || !proof) return;

  let remaining = env.dwellMs ?? DWELL_MS;
  let timer: number | undefined;
  let startedAt = 0;
  let done = false;

  const isActive = (): boolean =>
    doc.visibilityState === "visible" && !(doc as Document & { prerendering?: boolean }).prerendering;

  async function send (): Promise<void> {
    if (done) return;
    done = true;

    let answer: string;
    try {
      answer = String(win.__pvc?.());
    } catch {
      return;
    }
    if (answer === "undefined") return;

    try {
      await fetchFn(endpoint as string, {
        method: "POST",
        credentials: "same-origin",
        keepalive: true,
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ iat, proof, answer, ...(uid ? { uid } : {}) }),
      });
    } catch {
      // Counting is best-effort.
    }
  }

  function pause (): void {
    if (timer === undefined) return;
    clearTimer(timer);
    timer = undefined;
    remaining -= now() - startedAt;
  }

  function resume (): void {
    if (done || timer !== undefined || !isActive()) return;
    startedAt = now();
    timer = setTimer(() => {
      timer = undefined;
      void send();
    }, Math.max(0, remaining));
  }

  const onChange = (): void => (isActive() ? resume() : pause());
  doc.addEventListener("visibilitychange", onChange);
  doc.addEventListener("prerenderingchange", onChange);
  onChange();
}

export default class PostViewCounter {

  /* ============================== */
  /* ===== Singleton pattern ====== */
  /* ============================== */

  private static _instance: PostViewCounter | null = null;
  public static get instance (): PostViewCounter {
    if (!PostViewCounter._instance)
      PostViewCounter._instance = new PostViewCounter();
    return PostViewCounter._instance;
  }

  private constructor () {
    if (PostViewCounter._instance)
      throw new Error("PostViewCounter is a singleton class. Use PostViewCounter.instance to access the instance.");

    State.onReady(() => startViewCounter());
  }
}
