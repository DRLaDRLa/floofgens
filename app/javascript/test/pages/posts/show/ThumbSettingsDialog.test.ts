import { beforeEach, describe, expect, it, vi } from "vitest";
import { jsonResponse, setMeta, setSiteData } from "../../../helpers";

const { alertSpy, deferSpy, noticeSpy, dialogs, video } = vi.hoisted(() => ({
  alertSpy: vi.fn(),
  deferSpy: vi.fn(),
  noticeSpy: vi.fn(),
  dialogs: [] as FakeDialog[],
  video: { currentTimestamp: 0 },
}));

class FakeDialog {
  isOpen = false;
  constructor (public element: unknown) { dialogs.push(this); }
  open = vi.fn(() => { this.isOpen = true; });
  close = vi.fn(() => { this.isOpen = false; });
}

vi.mock("@/components/dialog", () => ({ default: FakeDialog }));
vi.mock("@/utility/Toast", () => ({ default: { alert: (msg: string) => alertSpy(msg), create: vi.fn(), notice: (msg: string) => noticeSpy(msg), defer: (msg: string) => deferSpy(msg) } }));
vi.mock("@/pages/posts/show/Video", () => ({ default: { instance: video } }));

const POST_ID = 42;

function render (stillTimestamp: number | null = null): void {
  document.body.innerHTML = `
    <a href="#" id="thumb-settings-post-link">Edit Thumbnail Settings</a>
    <form id="thumb-settings-dialog">
      <input type="text" id="thumb-settings-dialog-still-timestamp-input">
      <div id="thumb-settings-dialog-still-timestamp-status"></div>
      <button type="button" id="thumb-settings-dialog-still-timestamp-from-player">From Player</button>
      <button type="button" id="thumb-settings-dialog-still-timestamp-to-player">To Player</button>
      <button type="button" id="thumb-settings-dialog-cancel">Cancel</button>
      <button type="submit" id="thumb-settings-dialog-ok">OK</button>
    </form>`;
  setSiteData("post-data", { id: POST_ID, files: { meta: { duration: 100 } }, thumb_settings: { still_timestamp: stillTimestamp } });
  setSiteData("site-user", {});
  setMeta("csrf-token", "tok");
}

async function load () {
  const ThumbSettingsDialog = (await import("@/pages/posts/show/ThumbSettingsDialog")).default;
  const reload = vi.spyOn(ThumbSettingsDialog as any, "reloadPage").mockImplementation(() => {});
  void ThumbSettingsDialog.instance;
  return { ThumbSettingsDialog, reload };
}

async function open (stillTimestamp: number | null = null) {
  render(stillTimestamp);
  const loaded = await load();
  document.querySelector<HTMLElement>("#thumb-settings-post-link")!.click();
  return loaded;
}

const element = <T extends HTMLElement = HTMLButtonElement>(suffix: string) => document.querySelector<T>(`#thumb-settings-dialog-${suffix}`)!;
const input = () => element<HTMLInputElement>("still-timestamp-input");
const status = () => element("still-timestamp-status");
const ok = () => element("ok");
const type = (value: string) => $(input()).val(value).trigger("input");
const submit = () => $("#thumb-settings-dialog").trigger("submit");
const stubFetch = (response: unknown) => vi.spyOn(globalThis, "fetch").mockResolvedValue(response as Response);

describe("ThumbSettingsDialog", () => {
  beforeEach(() => {
    alertSpy.mockReset();
    deferSpy.mockReset();
    noticeSpy.mockReset();
    dialogs.length = 0;
    video.currentTimestamp = 0;
  });

  it("does nothing when the dialog is not rendered", async () => {
    document.body.innerHTML = "";
    setSiteData("post-data", { id: POST_ID });
    const { ThumbSettingsDialog } = await load();
    expect(ThumbSettingsDialog.instance.isOpen).toBe(false);
  });

  it("opens from the sidebar link and closes from cancel", async () => {
    const { ThumbSettingsDialog } = await open();
    expect(ThumbSettingsDialog.instance.isOpen).toBe(true);

    element("cancel").click();
    expect(ThumbSettingsDialog.instance.isOpen).toBe(false);
    expect(dialogs).toHaveLength(1);
  });

  // Same formats as format_view_timestamp in spec/helpers/timestamp_helper_spec.rb
  it.each([
    [null, ""],
    [0, "00:00"],
    [5.5, "00:05.5"],
    [65, "01:05"],
    [754.5, "12:34.5"],
    [3600, "01:00:00"],
    [4810.25, "01:20:10.25"],
    [1.23456, "00:01.235"],
    [12.3456, "00:12.346"],
    [59.9996, "01:00"],
    [3599.9996, "01:00:00"],
  ])("prefills a stored %s as \"%s\"", async (stored, expected) => {
    await open(stored);
    expect(input().value).toBe(expected);
  });

  it("flags an invalid value and disables OK and To Player", async () => {
    await open();
    type("abc");

    expect(status().textContent).toBe("Invalid value");
    expect(status().classList.contains("status-error")).toBe(true);
    expect(status().hidden).toBe(false);
    expect(ok().disabled).toBe(true);
    expect(element("still-timestamp-to-player").disabled).toBe(true);
  });

  it("warns about a value past the duration but allows it", async () => {
    await open();
    type("1:41");

    expect(status().classList.contains("status-warning")).toBe(true);
    expect(status().classList.contains("status-error")).toBe(false);
    expect(ok().disabled).toBe(false);
  });

  it.each(["", "1:40", "0"])("accepts \"%s\" without a status message", async (value) => {
    await open();
    type("abc");
    type(value);

    expect(status().hidden).toBe(true);
    expect(ok().disabled).toBe(false);
  });

  it("copies the time from the player", async () => {
    await open();
    video.currentTimestamp = 75.25;
    element("still-timestamp-from-player").click();

    expect(input().value).toBe("01:15.25");
    expect(element("still-timestamp-to-player").disabled).toBe(false);
  });

  it("seeks the player to the entered time", async () => {
    await open();
    type("1:00:01.5");
    element("still-timestamp-to-player").click();
    expect(video.currentTimestamp).toBe(3601.5);
  });

  it("posts the trimmed value, then reloads", async () => {
    const fetchSpy = stubFetch(jsonResponse({ id: POST_ID }, { status: 201 }));
    const { reload } = await open();
    type(" 1:05 ");
    submit();
    await vi.waitFor(() => expect(reload).toHaveBeenCalledTimes(1));

    const [url, init] = fetchSpy.mock.calls[0];
    expect(url).toBe(`/posts/${POST_ID}/thumb_settings.json`);
    expect(init?.method).toBe("POST");
    expect(new URLSearchParams(String(init?.body)).get("thumb_settings[still_timestamp]")).toBe("1:05");
    expect(deferSpy).toHaveBeenCalledTimes(1);
  });

  it("closes without reloading when nothing changed", async () => {
    stubFetch(jsonResponse(null, { status: 204 }));
    const { reload } = await open();
    submit();
    await vi.waitFor(() => expect(dialogs[0].close).toHaveBeenCalled());

    expect(noticeSpy).toHaveBeenCalledWith("Settings are identical: no changes saved.");
    expect(reload).not.toHaveBeenCalled();
  });

  it.each([
    ["the backend message", () => Promise.resolve(jsonResponse({ message: "Nope." }, { status: 422 })), "Error: Nope."],
    ["a generic message", () => Promise.reject(new Error("offline")), "Error: Request failed"],
  ])("alerts with %s on failure", async (_name, respond, message) => {
    vi.spyOn(globalThis, "fetch").mockImplementation(respond);
    const { reload } = await open();
    submit();
    await vi.waitFor(() => expect(alertSpy).toHaveBeenCalledWith(message));

    await vi.waitFor(() => expect(ok().disabled).toBe(false));
    expect(reload).not.toHaveBeenCalled();
    expect(dialogs[0].close).not.toHaveBeenCalled();
  });

  it("does not submit an invalid value, or twice", async () => {
    const fetchSpy = vi.spyOn(globalThis, "fetch").mockReturnValue(new Promise(() => {}));
    await open();

    type("abc");
    submit();
    expect(fetchSpy).not.toHaveBeenCalled();

    type("5");
    submit();
    submit();
    expect(fetchSpy).toHaveBeenCalledTimes(1);
    expect(ok().disabled).toBe(true);
  });
});
