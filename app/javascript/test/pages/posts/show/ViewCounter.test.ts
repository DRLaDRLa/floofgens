import { startViewCounter } from "@/pages/posts/show/ViewCounter";
import { readFileSync } from "node:fs";
import { resolve } from "node:path";
import { beforeEach, describe, expect, it, vi } from "vitest";

// Shared with spec/logical/post_view/challenge_spec.rb: Ruby generated these programs and their answers.
const fixtures = JSON.parse(readFileSync(
  resolve(process.cwd(), "spec/fixtures/files/post_view/programs.json"),
  "utf8",
)) as { js: string; answer: string }[];

describe("post view challenge: Ruby <-> JS parity", () => {
  it.each(fixtures.map((f, i) => [i, f] as const))("program %i", (_i, fixture) => {
    const fn = new Function(`return function () { ${fixture.js} }`)() as () => number;
    expect(String(fn())).toBe(fixture.answer);
  });
});

describe("startViewCounter", () => {
  let timers: { fn: () => void; ms: number }[];
  let fetchFn: ReturnType<typeof vi.fn>;

  function setup (opts: { visible?: boolean; uid?: string; dwell?: string; pvc?: () => number } = {}): void {
    document.body.innerHTML = `<span id="post-view-challenge" hidden data-endpoint="/posts/1/view" data-iat="100" data-token="abc"${opts.uid ? ` data-uid="${opts.uid}"` : ""}${opts.dwell ? ` data-dwell="${opts.dwell}"` : ""}></span>`;
    Object.defineProperty(document, "visibilityState", { value: opts.visible === false ? "hidden" : "visible", configurable: true });
    timers = [];
    fetchFn = vi.fn().mockResolvedValue({});
    startViewCounter({
      win: { __pvc: opts.pvc ?? (() => 42) } as never,
      fetchFn: fetchFn as never,
      setTimer: (fn, ms) => { timers.push({ fn, ms }); return timers.length; },
      clearTimer: () => undefined,
    });
  }

  beforeEach(() => {
    document.body.innerHTML = "";
    timers = [];
    fetchFn = vi.fn().mockResolvedValue({});
  });

  it("posts iat, token and the evaluated answer after the dwell", () => {
    setup();
    expect(fetchFn).not.toHaveBeenCalled();
    timers[0].fn();
    const [url, init] = fetchFn.mock.calls[0] as [string, RequestInit];
    expect(url).toBe("/posts/1/view");
    expect(JSON.parse(init.body as string)).toEqual({ iat: "100", token: "abc", answer: "42" });
  });

  it("includes uid for logged-in viewers", () => {
    setup({ uid: "7" });
    timers[0].fn();
    expect(JSON.parse((fetchFn.mock.calls[0][1] as RequestInit).body as string).uid).toBe("7");
  });

  it("waits for the dwell time the server rendered", () => {
    setup({ dwell: "3" });
    expect(timers[0].ms).toBe(3000);
  });

  it("falls back to a default dwell time without one", () => {
    setup();
    expect(timers[0].ms).toBe(2000);
  });

  it("does not schedule while the tab is hidden", () => {
    setup({ visible: false });
    expect(timers).toHaveLength(0);
  });

  it("sends nothing when the challenge throws", () => {
    setup({ pvc: () => { throw new Error("boom"); } });
    timers[0].fn();
    expect(fetchFn).not.toHaveBeenCalled();
  });

  it("does nothing without a challenge element", () => {
    document.body.innerHTML = "";
    startViewCounter({ fetchFn: fetchFn as never });
    expect(timers).toHaveLength(0);
  });
});
