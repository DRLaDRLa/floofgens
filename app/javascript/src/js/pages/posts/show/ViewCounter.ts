import State from "@/utility/StateUtils";

const DEFAULT_DWELL = 2;

type ChallengeWindow = Window & { __pvc?: () => number };

export interface ViewCounterEnv {
  doc?: Document;
  win?: ChallengeWindow;
  fetchFn?: typeof fetch;
  dwell?: number;
  now?: () => number;
  setTimer?: (fn: () => void, ms: number) => number;
  clearTimer?: (id: number) => void;
}

/**
 * Post a view once the tab has been visible for `dwell` in total.
 */
export function startViewCounter (env: ViewCounterEnv = {}): void {
  const doc = env.doc ?? document;
  const win = (env.win ?? window) as ChallengeWindow;
  const fetchFn = env.fetchFn ?? ((...args: Parameters<typeof fetch>) => fetch(...args));
  const now = env.now ?? (() => Date.now());
  const setTimer = env.setTimer ?? ((fn, ms) => window.setTimeout(fn, ms));
  const clearTimer = env.clearTimer ?? ((id) => window.clearTimeout(id));

  const el = doc.getElementById("post-view-challenge");
  const { endpoint, iat, proof, uid, dwell } = el?.dataset ?? {};
  if (!el || !endpoint || !iat || !proof) {
    return;
  }

  let remainingMs = (env.dwell ?? (Number(dwell) || DEFAULT_DWELL)) * 1000;
  let timer: number | undefined;
  let startedAt = 0;
  let done = false;

  const isActive = (): boolean => doc.visibilityState === "visible" && !(doc as Document & { prerendering?: boolean }).prerendering;

  async function send (): Promise<void> {
    if (done) {
      return;
    }
    done = true;

    let answer: string;
    try {
      answer = String(win.__pvc?.());
      if (answer === "undefined") {
        return;
      }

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
    if (timer === undefined) {
      return;
    }
    clearTimer(timer);
    timer = undefined;
    remainingMs -= now() - startedAt;
  }

  function resume (): void {
    if (done || timer !== undefined || !isActive()) {
      return;
    }
    startedAt = now();
    timer = setTimer(() => {
      timer = undefined;
      void send();
    }, Math.max(0, remainingMs));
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
