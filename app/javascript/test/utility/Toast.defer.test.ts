import { beforeEach, describe, expect, it, vi } from "vitest";

const KEY = "e6.toast.pending";
const HTML_KEY = "e6.toast.pending_html";
const MESSAGE = "Added post to <a href=\"/post_sets/8\">set #8</a>";

async function loadToast () {
  vi.resetModules();
  return (await import("@/utility/Toast")).default;
}

function rendered (): HTMLElement | null {
  return document.querySelector("#toast-container .toast-message");
}

describe("ToastManager.defer", () => {
  beforeEach(() => {
    sessionStorage.clear();
    document.body.innerHTML = "<div id=\"toast-container\"></div>";
  });

  it("stores the message for the next page load", async () => {
    const ToastManager = await loadToast();
    ToastManager.defer(MESSAGE);

    expect(sessionStorage.getItem(KEY)).toBe(MESSAGE);
    expect(sessionStorage.getItem(HTML_KEY)).toBeNull();
    expect(ToastManager.get(MESSAGE)).toBeNull();
  });

  it("stores the html flag alongside the message", async () => {
    const ToastManager = await loadToast();
    ToastManager.defer(MESSAGE, { html: true });

    expect(sessionStorage.getItem(HTML_KEY)).toBe("true");
  });

  it("shows the pending message as a plain-text notice on bootstrap and clears it", async () => {
    sessionStorage.setItem(KEY, MESSAGE);
    const ToastManager = await loadToast();
    ToastManager.bootstrap();

    expect(ToastManager.get(MESSAGE)?.type).toBe("notice");
    expect(rendered()?.textContent).toBe(MESSAGE);
    expect(rendered()?.querySelector("a")).toBeNull();
    expect(sessionStorage.getItem(KEY)).toBeNull();
  });

  it("renders the pending message as HTML when flagged, and clears the flag", async () => {
    sessionStorage.setItem(KEY, MESSAGE);
    sessionStorage.setItem(HTML_KEY, "true");
    const ToastManager = await loadToast();
    ToastManager.bootstrap();

    expect(rendered()?.querySelector("a")?.getAttribute("href")).toBe("/post_sets/8");
    expect(sessionStorage.getItem(HTML_KEY)).toBeNull();
  });

  it("shows the message only once", async () => {
    sessionStorage.setItem(KEY, MESSAGE);
    (await loadToast()).bootstrap();

    const ToastManager = await loadToast();
    ToastManager.bootstrap();
    expect(ToastManager.get(MESSAGE)).toBeNull();
  });

  it("creates no toast when nothing is pending", async () => {
    const ToastManager = await loadToast();
    ToastManager.bootstrap();

    expect(document.querySelectorAll("#toast-container .toast")).toHaveLength(0);
  });
});
