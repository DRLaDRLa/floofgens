import { beforeEach, describe, expect, it, vi } from "vitest";

const PAYLOAD = "Invalid tag script command: [<img src=x onerror=alert(1)>";
const LINK = "Copied to <a href=\"/posts/5\">post #5</a>";

async function loadToast () {
  vi.resetModules();
  return (await import("@/utility/Toast")).default;
}

function content (): HTMLElement {
  return document.querySelector("#toast-container .toast-message");
}

describe("Toast rendering", () => {
  beforeEach(() => {
    document.body.innerHTML = "<div id=\"toast-container\"></div>";
  });

  it("renders messages as plain text by default", async () => {
    const ToastManager = await loadToast();
    ToastManager.alert(PAYLOAD);

    expect(content().textContent).toBe(PAYLOAD);
    expect(content().querySelector("img")).toBeNull();
  });

  it("renders plain text through danbooru:error", async () => {
    const ToastManager = await loadToast();
    ToastManager.bootstrap();
    $(window).trigger("danbooru:error", PAYLOAD);

    expect(content().textContent).toBe(PAYLOAD);
    expect(content().querySelector("img")).toBeNull();
  });

  it("renders HTML when opted in", async () => {
    const ToastManager = await loadToast();
    ToastManager.create(LINK, { html: true });

    expect(content().querySelector("a")?.getAttribute("href")).toBe("/posts/5");
    expect(content().textContent).toBe("Copied to post #5");
  });

  it("keeps plain text when a message is rewritten", async () => {
    const ToastManager = await loadToast();
    const toast = ToastManager.create("Working...", { type: "info" });
    toast.rewrite(PAYLOAD);

    expect(content().textContent).toBe(PAYLOAD);
    expect(content().querySelector("img")).toBeNull();
  });

  it("switches modes on rewrite when asked", async () => {
    const ToastManager = await loadToast();
    const toast = ToastManager.create("Working...", { type: "info" });
    toast.rewrite(LINK, { html: true });

    expect(toast.html).toBe(true);
    expect(content().querySelector("a")).not.toBeNull();
  });

  it("updates the mode of a deduplicated toast", async () => {
    const ToastManager = await loadToast();
    ToastManager.create(LINK);
    expect(content().querySelector("a")).toBeNull();

    ToastManager.create(LINK, { html: true });
    expect(document.querySelectorAll("#toast-container .toast")).toHaveLength(1);
    expect(content().querySelector("a")).not.toBeNull();
  });
});
