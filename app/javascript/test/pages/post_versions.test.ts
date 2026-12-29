import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import { jsonResponse } from "../helpers";
import PostVersion from "@/pages/post_versions/post_versions";
import TaskQueue from "@/utility/TaskQueue";
import ToastManager from "@/utility/Toast";

describe("PostVersion.undo_selected", () => {
  let toast: { message: string, timeout: number, dismiss: ReturnType<typeof vi.fn> };
  let alertSpy: ReturnType<typeof vi.spyOn>;

  beforeEach(() => {
    toast = { message: "", timeout: 0, dismiss: vi.fn() };
    vi.spyOn(ToastManager, "create").mockReturnValue(toast as any);
    alertSpy = vi.spyOn(ToastManager, "alert").mockImplementation(() => {});
    vi.spyOn(TaskQueue, "add").mockImplementation(async (task) => task());
    document.body.innerHTML = [1, 2]
      .map((id) => `<div class="post-version" data-post-version-id="${id}"><input type="checkbox" class="post-version-select" checked></div>`)
      .join("");
  });

  afterEach(() => vi.restoreAllMocks());

  const undo = () => PostVersion.undo_selected({ preventDefault: () => {} });

  it("reports success once every undo went through", async () => {
    const fetchSpy = vi.spyOn(globalThis, "fetch").mockImplementation(async () => new Response(null, { status: 204 }));
    await undo();

    expect(fetchSpy.mock.calls.map(([url, init]) => `${init?.method} ${url}`).sort())
      .toEqual(["PUT /post_versions/1/undo.json", "PUT /post_versions/2/undo.json"]);
    expect(toast.message).toBe("Successfully undone 2 changes.");
    expect(alertSpy).not.toHaveBeenCalled();
  });

  it("shows the server's message when an undo is refused", async () => {
    vi.spyOn(globalThis, "fetch")
      .mockResolvedValueOnce(new Response(null, { status: 204 }))
      .mockResolvedValueOnce(jsonResponse({ message: "Editing is disabled" }, { status: 403 }));
    await undo();

    expect(toast.dismiss).toHaveBeenCalled();
    expect(alertSpy).toHaveBeenCalledExactlyOnceWith("Failed to undo 1 of 2 changes: Editing is disabled");
  });
});
