import { beforeEach, describe, expect, it, vi } from "vitest";
import { tick } from "../../helpers";

const mascot = (id: number, front: string | null) => ({
  id,
  background_url: `/back${id}.png`,
  front_url: front,
  background_color: "#000",
  foreground_color: "#fff",
  is_layered: false,
  artist_name: `Artist ${id}`,
  artist_url: "https://example.com",
});

const front = () => document.body.style.getPropertyValue("--bg-image-front");
const swap = () => document.getElementById("mascot-swap")!.click();

describe("MascotManager front images", () => {
  let loaded: () => void;

  beforeEach(async () => {
    const pending = new Promise<void>((resolve) => { loaded = resolve; });
    HTMLImageElement.prototype.decode = vi.fn(() => pending);

    document.body.removeAttribute("style");
    const data = btoa(JSON.stringify({ 1: mascot(1, null), 2: mascot(2, "/front2.png") }));
    document.body.innerHTML = `
      <script type="text/plain" id="home-mascots" data-encoding="base64" data-current="1">${data}</script>
      <div id="mascot-artist"></div>
      <button id="mascot-swap"></button>`;
    vi.resetModules();
    await import("@/pages/static/home/MascotManager");
    await tick();
  });

  it("waits for both images, then clears the front one on the next swap", async () => {
    swap();
    await tick();
    expect(front()).toBe("");

    loaded();
    await tick();
    expect(front()).toContain("/front2.png");

    swap();
    expect(front()).toBe("");
    expect(document.body.style.getPropertyValue("--bg-image")).toContain("/back1.png");
  });

  it("ignores a mascot that was swapped away while loading", async () => {
    swap();
    swap();
    loaded();
    await tick();
    expect(front()).toBe("");
    expect(document.getElementById("mascot-artist")!.textContent).toContain("Artist 1");
  });
});
