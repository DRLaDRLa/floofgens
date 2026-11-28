import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";

/** Mirrors the markup in new.html.erb (the parts DeletionExamples touches). */
function render ({ hidden = false } = {}): void {
  document.body.innerHTML = `
    <div id="deletion-examples" data-visible="${!hidden}" data-action="artist" data-status="waiting">
      <div id="deletion-examples-toggle">
        <button type="button" class="st-button" data-action="reveal"
          aria-controls="deletion-examples" aria-expanded="${!hidden}"
          aria-label="${hidden ? "Show" : "Hide"} quality issue examples">
          <span id="show">Show quality issue examples</span>
          <span id="hide">Hide quality issue examples</span>
        </button>
      </div>
      <div id="deletion-examples-container">
        Issues like these will get your post deleted
        <div id="deletion-examples-list">
          <img class="thumbnail" src="/example-1.png">
          <img class="thumbnail" src="/example-2.png">
        </div>
      </div>
    </div>`;
}

function clearCookies (): void {
  for (const cookie of document.cookie.split(";")) {
    const name = cookie.split("=")[0].trim();
    if (name) document.cookie = `${name}=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/`;
  }
}

async function load () {
  const CStorage = (await import("@/utility/storage/Cookie")).default;
  const DeletionExamples = (await import("@/pages/uploads/new/DeletionExamples")).default;
  return { DeletionExamples, instance: DeletionExamples.instance, CStorage };
}

const wrapper = () => document.getElementById("deletion-examples")!;
const toggle = () => document.querySelector<HTMLElement>("#deletion-examples-toggle button")!;

describe("DeletionExamples", () => {
  beforeEach(() => {
    // The class is a singleton bound to the DOM at construction time, so every spec needs a fresh module + fresh markup.
    vi.resetModules();
    clearCookies();
    render();
  });

  afterEach(() => {
    vi.restoreAllMocks();
    clearCookies();
  });

  describe("singleton", () => {
    it("returns the same instance on every access", async () => {
      const { DeletionExamples } = await load();

      expect(DeletionExamples.instance).toBe(DeletionExamples.instance);
    });

    it("throws when constructed directly after the instance exists", async () => {
      const { DeletionExamples } = await load();

      expect(() => new (DeletionExamples as unknown as new () => unknown)())
        .toThrow("DeletionExamples is a singleton class");
    });
  });

  describe("visible", () => {
    it("defaults to visible when the cookie is not set", async () => {
      const { instance } = await load();

      expect(instance.visible).toBe(true);
    });

    it("reads the hidden state from the cookie", async () => {
      const { CStorage } = await import("@/utility/storage/Cookie").then((m) => ({ CStorage: m.default }));
      CStorage.Posts.DeletionExamplesHidden = true;
      const { instance } = await load();

      expect(instance.visible).toBe(false);
    });

    it("does not touch the server-rendered markup on construction", async () => {
      render({ hidden: true });
      await load();

      expect(wrapper().dataset.visible).toBe("false");
      expect(toggle().getAttribute("aria-expanded")).toBe("false");
      expect(toggle().getAttribute("aria-label")).toBe("Show quality issue examples");
    });

    it("updates the markup and cookie when set directly", async () => {
      const { instance, CStorage } = await load();

      instance.visible = false;
      expect(instance.visible).toBe(false);
      expect(CStorage.Posts.DeletionExamplesHidden).toBe(true);
      expect(wrapper().dataset.visible).toBe("false");

      instance.visible = true;
      expect(instance.visible).toBe(true);
      expect(CStorage.Posts.DeletionExamplesHidden).toBe(false);
      expect(wrapper().dataset.visible).toBe("true");
    });
  });

  describe("toggle button", () => {
    it("hides the examples on click and persists it in the cookie", async () => {
      const { instance, CStorage } = await load();
      expect(instance.visible).toBe(true);

      toggle().click();

      expect(instance.visible).toBe(false);
      expect(CStorage.Posts.DeletionExamplesHidden).toBe(true);
      expect(document.cookie).toContain("deletion_examples_hidden=1");
      expect(wrapper().dataset.visible).toBe("false");
      expect(toggle().getAttribute("aria-expanded")).toBe("false");
      expect(toggle().getAttribute("aria-label")).toBe("Show quality issue examples");
    });

    it("shows the examples again on a second click", async () => {
      const { instance, CStorage } = await load();

      toggle().click();
      toggle().click();

      expect(instance.visible).toBe(true);
      expect(CStorage.Posts.DeletionExamplesHidden).toBe(false);
      expect(wrapper().dataset.visible).toBe("true");
      expect(toggle().getAttribute("aria-expanded")).toBe("true");
      expect(toggle().getAttribute("aria-label")).toBe("Hide quality issue examples");
    });

    it("starts from the hidden state when the page was rendered hidden", async () => {
      render({ hidden: true });
      const { CStorage } = await import("@/utility/storage/Cookie").then((m) => ({ CStorage: m.default }));
      CStorage.Posts.DeletionExamplesHidden = true;
      const { instance } = await load();

      toggle().click();

      expect(instance.visible).toBe(true);
      expect(wrapper().dataset.visible).toBe("true");
      expect(toggle().getAttribute("aria-expanded")).toBe("true");
      expect(toggle().getAttribute("aria-label")).toBe("Hide quality issue examples");
    });

    it("leaves the example thumbnails in the DOM when hidden (visibility is CSS-driven)", async () => {
      await load();

      toggle().click();

      expect(document.querySelectorAll("#deletion-examples-list .thumbnail")).toHaveLength(2);
    });
  });

  describe("persistence", () => {
    it("remembers the hidden state on the next page load", async () => {
      const first = await load();
      toggle().click();
      expect(first.instance.visible).toBe(false);

      // Simulate a reload: fresh module graph, server renders the hidden state from the cookie.
      vi.resetModules();
      render({ hidden: true });
      const second = await load();

      expect(second.instance).not.toBe(first.instance);
      expect(second.instance.visible).toBe(false);
      expect(wrapper().dataset.visible).toBe("false");
    });
  });

  describe("missing markup", () => {
    it("does not throw when the section is not on the page", async () => {
      document.body.innerHTML = "";
      const { instance, CStorage } = await load();

      expect(instance.visible).toBe(true);
      expect(() => { instance.visible = false; }).not.toThrow();
      expect(CStorage.Posts.DeletionExamplesHidden).toBe(true);
    });
  });
});
