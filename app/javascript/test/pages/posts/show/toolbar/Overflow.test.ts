import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { planOverflow, type OverflowLayout } from "@/pages/posts/show/toolbar/Overflow";

// Two rows of fixed buttons, then three overflowable ones, as on posts#show
function layout (overrides: Partial<OverflowLayout> = {}): OverflowLayout {
  return {
    available: 1000,
    gap: 10,
    rows: [[100, 50], [80]],
    items: [
      { width: 40, priority: 3 },
      { width: 90, priority: 2 },
      { width: 100, priority: 1 },
    ],
    toggle: 40,
    singleLine: false,
    ...overrides,
  };
}

describe("planOverflow", () => {
  it("keeps everything inline when it fits", () => {
    expect(planOverflow(layout())).toEqual(new Set());
  });

  it("hides the lowest priority first", () => {
    // Last row: 80 + 40 + 90 + 100 + 3 gaps = 340; without the last item, plus the toggle: 80 + 40 + 90 + 40 + 30 = 280
    expect(planOverflow(layout({ available: 300 }))).toEqual(new Set([2]));
  });

  it("accounts for the toggle once something overflows", () => {
    // Hiding the 100px item alone leaves 280px, one too many
    expect(planOverflow(layout({ available: 279 }))).toEqual(new Set([2, 1]));
  });

  it("breaks priority ties by hiding the rightmost button", () => {
    const items = [{ width: 50, priority: 1 }, { width: 50, priority: 1 }];
    // 80 + 50 + 50 + 2 gaps = 200; dropping one adds the toggle: 80 + 50 + 40 + 20 = 190
    expect(planOverflow(layout({ items, available: 195 }))).toEqual(new Set([1]));
  });

  it("hides everything when even the fixed buttons do not fit", () => {
    expect(planOverflow(layout({ available: 50 }))).toEqual(new Set([0, 1, 2]));
  });

  it("keeps the toolbar on one line on desktop", () => {
    // Merged, only the 40px item fits next to the toggle: 100 + 50 + 80 + 40 + 40 + 4 gaps = 350
    expect(planOverflow(layout({ available: 350, singleLine: true }))).toEqual(new Set([1, 2]));
    // The same width has room for everything when the rows are on separate lines
    expect(planOverflow(layout({ available: 350, singleLine: false }))).toEqual(new Set());
  });

  it("falls back to separate lines when the fixed buttons cannot share one", () => {
    // Merged fixed + toggle = 100 + 50 + 80 + 40 + 3 gaps = 300
    expect(planOverflow(layout({ available: 299, singleLine: true }))).toEqual(new Set([2]));
    expect(planOverflow(layout({ available: 299, singleLine: false }))).toEqual(new Set([2]));
  });
});

describe("ToolbarOverflow", () => {
  const observers: Array<() => void> = [];
  let available = 1000;
  let desktop = false;

  beforeEach(() => {
    observers.length = 0;
    available = 1000;
    desktop = false;

    vi.stubGlobal("ResizeObserver", class {
      constructor (callback: () => void) { observers.push(callback); }
      observe () {}
      unobserve () {}
      disconnect () {}
    });
    vi.stubGlobal("matchMedia", (query: string) => ({ matches: desktop, media: query }));

    // jsdom has no layout: widths come from data-w, and hidden elements measure 0
    vi.spyOn(HTMLElement.prototype, "getBoundingClientRect").mockImplementation(function (this: HTMLElement) {
      const width = this.classList.contains("hidden") ? 0 : Number(this.dataset.w ?? 0);
      return { width } as DOMRect;
    });

    document.body.innerHTML = `
      <section id="ptbr-wrapper">
        <div class="ptbr-row" style="column-gap: 10px">
          <div class="ptbr-vote" data-w="100"></div>
          <div class="ptbr-favorite" data-w="50"></div>
        </div>
        <div class="ptbr-row" style="column-gap: 10px">
          <div class="ptbr-edit" data-w="80"></div>
          <div class="ptbr-notes hidden" data-w="60"></div>
          <button class="st-button kinetic ptbr-overflowable share" data-w="40" data-overflow-priority="3">Share</button>
          <button class="st-button kinetic ptbr-overflowable set" data-w="90" data-overflow-priority="2">Set</button>
          <button class="st-button kinetic ptbr-overflowable pool" data-w="100" data-overflow-priority="1">Pool</button>
          <div class="ptbr-etc hidden" data-w="40">
            <button class="ptbr-etc-toggle"></button>
            <div class="ptbr-etc-menu hidden"></div>
          </div>
        </div>
      </section>
    `;
    Object.defineProperty(document.getElementById("ptbr-wrapper"), "clientWidth", { get: () => available });
  });

  afterEach(() => {
    vi.restoreAllMocks();
  });

  async function load () {
    return (await import("@/pages/posts/show/toolbar/Overflow")).default.instance;
  }

  const inline = () => $(".ptbr-row > .ptbr-overflowable").toArray().map((el) => el.textContent);
  const menu = () => $(".ptbr-etc-menu > *").toArray().map((el) => el.textContent);
  const resize = (width: number) => {
    available = width;
    observers.forEach((callback) => callback());
  };

  it("keeps everything inline and hides the toggle when there is room", async () => {
    await load();

    expect(inline()).toEqual(["Share", "Set", "Pool"]);
    expect(menu()).toEqual([]);
    expect($(".ptbr-etc").hasClass("hidden")).toBe(true);
  });

  it("moves buttons into the menu in their original order, without the kinetic style", async () => {
    available = 250;
    await load();

    expect(inline()).toEqual(["Share"]);
    expect(menu()).toEqual(["Set", "Pool"]);
    expect($(".ptbr-etc").hasClass("hidden")).toBe(false);
    expect($(".ptbr-etc-menu .set").hasClass("kinetic")).toBe(false);
    expect($(".ptbr-row .share").hasClass("kinetic")).toBe(true);
  });

  it("moves buttons back as the toolbar grows, and reports an empty menu", async () => {
    available = 250;
    const overflow = await load();
    const onEmpty = vi.fn();
    overflow.onEmpty = onEmpty;

    resize(300);
    expect(inline()).toEqual(["Share", "Set"]);
    expect(menu()).toEqual(["Pool"]);
    expect(onEmpty).not.toHaveBeenCalled();

    resize(1000);
    expect(inline()).toEqual(["Share", "Set", "Pool"]);
    expect($(".ptbr-row .pool").hasClass("kinetic")).toBe(true);
    expect($(".ptbr-etc").hasClass("hidden")).toBe(true);
    expect(onEmpty).toHaveBeenCalledOnce();
  });

  it("skips resizes that do not change the width", async () => {
    available = 250;
    await load();

    // A height-only resize must not undo a manual change
    $(".ptbr-etc").before($(".ptbr-etc-menu .set"));
    resize(250);
    expect(inline()).toEqual(["Share", "Set"]);
  });

  it("fits the whole toolbar on one line on desktop", async () => {
    desktop = true;
    // Merged: 100 + 50 + 80 + 40 (share) + 40 (toggle) + 4 gaps = 350
    available = 350;
    await load();

    expect(inline()).toEqual(["Share"]);
    expect(menu()).toEqual(["Set", "Pool"]);
  });

  it("does nothing without overflowable buttons", async () => {
    $(".ptbr-overflowable").remove();
    const overflow = await load();

    expect(observers).toHaveLength(0);
    expect(() => overflow.update(true)).not.toThrow();
  });
});
