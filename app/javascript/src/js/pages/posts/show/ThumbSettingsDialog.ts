import Dialog from "@/components/dialog";
import CurrentPost from "@/models/CurrentPost";
import HTTP from "@/utility/HTTP";
import ToastManager from "@/utility/Toast";
import PostVideo from "./Video";

// Should match parse_video_timestamp in app/helpers/timestamp_helper.rb
const TIMESTAMP_REGEX = /^(?:(?:(\d+):)?(\d+):)?(\d+(?:\.\d+)?)$/;

interface StillTimestampElements {
  input: JQuery<HTMLInputElement>;
  status: JQuery<HTMLElement>;
  fromPlayerButton: JQuery<HTMLButtonElement>;
  toPlayerButton: JQuery<HTMLButtonElement>;
}

export default class ThumbSettingsDialog {

  /* ============================== */
  /* ===== Singleton pattern ====== */
  /* ============================== */

  private static _instance: ThumbSettingsDialog | null = null;
  public static get instance (): ThumbSettingsDialog {
    if (!ThumbSettingsDialog._instance)
      ThumbSettingsDialog._instance = new ThumbSettingsDialog();
    return ThumbSettingsDialog._instance;
  }


  /* ============================== */
  /* ======= Initialization ======= */
  /* ============================== */

  private dialog: Dialog | null = null;
  private form: JQuery<HTMLFormElement>;
  private stillTimestampElements: StillTimestampElements;
  private okButton: JQuery<HTMLButtonElement>;

  private submitting = false;

  private constructor () {
    if (ThumbSettingsDialog._instance)
      throw new Error("ThumbSettingsDialog is a singleton class. Use ThumbSettingsDialog.instance to access the instance.");

    this.form = $("#thumb-settings-dialog");
    if (!this.form.length) return;

    this.stillTimestampElements = {} as StillTimestampElements;
    this.stillTimestampElements.input = this.form.find("#thumb-settings-dialog-still-timestamp-input");
    this.stillTimestampElements.status = this.form.find("#thumb-settings-dialog-still-timestamp-status");
    this.stillTimestampElements.fromPlayerButton = this.form.find("#thumb-settings-dialog-still-timestamp-from-player");
    this.stillTimestampElements.toPlayerButton = this.form.find("#thumb-settings-dialog-still-timestamp-to-player");

    this.okButton = this.form.find("#thumb-settings-dialog-ok");

    $("#thumb-settings-post-link").on("click", (event) => {
      event.preventDefault();
      void this.open();
    });

    this.stillTimestampElements.input.on("input", () => this.syncStillTimestampUI());

    this.stillTimestampElements.fromPlayerButton.on("click", () => this.copyTimestampFromVideoPlayer());
    this.stillTimestampElements.toPlayerButton.on("click", () => this.copyTimestampToVideoPlayer());

    this.form.on("submit", (event) => {
      event.preventDefault();
      void this.submit();
    });
    this.form.find("#thumb-settings-dialog-cancel").on("click", () => this.close());
  }

  public get isOpen (): boolean { return this.dialog?.isOpen ?? false; }

  public async open (): Promise<void> {
    if (!this.dialog) this.dialog = new Dialog(this.form);

    const currentValue = CurrentPost.thumb_settings.still_timestamp;
    this.stillTimestampElements.input.val(ThumbSettingsDialog.formatTimestamp(currentValue));
    this.syncStillTimestampUI();
    this.dialog.open();
    this.stillTimestampElements.input.trigger("focus");
  }

  public close (): void {
    this.dialog?.close();
  }

  private syncStillTimestampStatus (): void {
    enum Status {
      Ok,
      Error,
      Warning,
    }

    const status = (() => {
      const timestamp = this.newStillTimestamp;
      if (this.newStillTimestamp === null) {
        this.stillTimestampElements.status.text("Invalid value");
        return Status.Error;
      }

      if (timestamp !== "") {
        const duration = CurrentPost.files.meta.duration;
        if (duration != null && ThumbSettingsDialog.parseVideoTimestamp(timestamp) > duration) {
          this.stillTimestampElements.status.text("Value exceeds duration and will be clamped.");
          return Status.Warning;
        }
      }

      this.stillTimestampElements.status.text("");
      return Status.Ok;
    })();

    this.stillTimestampElements.status
      .prop("hidden", status == Status.Ok)
      .toggleClass("status-error", status == Status.Error)
      .toggleClass("status-warning", status == Status.Warning);
  }

  private copyTimestampFromVideoPlayer (): void {
    const timestamp = PostVideo.instance.currentTimestamp;
    this.stillTimestampElements.input.val(ThumbSettingsDialog.formatTimestamp(timestamp));
    this.syncStillTimestampUI();
  }

  private copyTimestampToVideoPlayer (): void {
    const timestamp = this.newStillTimestamp;
    if (!timestamp) return;

    const value = ThumbSettingsDialog.parseVideoTimestamp(timestamp);
    if (value !== null) PostVideo.instance.currentTimestamp = value;
  }

  private syncStillTimestampUI (): void {
    this.syncStillTimestampStatus();
    this.syncTimestampToVideoPlayerButton();
    this.syncOkButton();
  }

  private syncTimestampToVideoPlayerButton (): void {
    this.stillTimestampElements.toPlayerButton.prop("disabled", !this.newStillTimestamp);
  }

  private syncOkButton (): void {
    this.okButton.prop("disabled", this.submitting || this.newStillTimestamp === null);
  }

  private get newStillTimestamp (): string {
    const timestamp = String(this.stillTimestampElements.input.val() ?? "").trim();
    return timestamp === "" || TIMESTAMP_REGEX.test(timestamp) ? timestamp : null;
  }


  /* ============================== */
  /* ========== Requests ========== */
  /* ============================== */

  private async submit (): Promise<void> {
    const newStillTimestamp = this.newStillTimestamp;
    if (this.submitting || this.newStillTimestamp === null) return;

    const body = new URLSearchParams({ "thumb_settings[still_timestamp]": newStillTimestamp });

    this.submitting = true;
    this.syncOkButton();
    try {
      const response = await HTTP.post(`/posts/${CurrentPost.id}/thumb_settings.json`, body);
      if (response.ok) {
        if (response.status === 204) {
          ToastManager.notice("Settings are identical: no changes saved.");
        } else {
          ToastManager.defer("Thumbnail timestamp has been assigned, it will be regenerated soon.");
          ThumbSettingsDialog.reloadPage();
          return;
        }
        this.close();
        return;
      }
      ToastManager.alert("Error: " + await HTTP.errorMessage(response));
    } catch {
      ToastManager.alert("Error: Request failed");
    } finally {
      this.submitting = false;
      this.syncOkButton();
    }
  }


  /* ============================== */
  /* ========== Helpers =========== */
  /* ============================== */

  private static reloadPage (): void {
    window.location.reload();
  }

  // Should match parse_video_timestamp in app/helpers/timestamp_helper.rb
  private static parseVideoTimestamp (str: string): number | null {
    if (str == null) return null;

    const trimmed = str.trim();
    if (trimmed === "") return null;

    const match = trimmed.match(TIMESTAMP_REGEX);
    if (!match) return null;

    const hours = match[1] !== undefined ? Number.parseInt(match[1], 10) : 0;
    const minutes = match[2] !== undefined ? Number.parseInt(match[2], 10) : 0;
    const seconds = Number.parseFloat(match[3]);

    if (Number.isNaN(hours) || Number.isNaN(minutes) || Number.isNaN(seconds)) {
      return null;
    }

    return (hours * 3600) + (minutes * 60) + seconds;
  }

  // Should match format_view_timestamp in app/helpers/timestamp_helper.rb
  private static formatTimestamp (totalSeconds: number | null | undefined): string {
    if (totalSeconds == null) return "";

    // Rounded before splitting, so that 59.9996 carries over into the minutes
    const totalMs = Math.round(totalSeconds * 1000);
    const pad = (value: number, length = 2) => String(value).padStart(length, "0");

    const hours = Math.floor(totalMs / 3_600_000);
    const minutes = Math.floor((totalMs % 3_600_000) / 60_000);
    const seconds = Math.floor((totalMs % 60_000) / 1000);
    const milliseconds = totalMs % 1000;

    const fraction = milliseconds ? `.${pad(milliseconds, 3).replace(/0+$/, "")}` : "";
    const result = `${pad(minutes)}:${pad(seconds)}${fraction}`;
    return hours > 0 ? `${pad(hours)}:${result}` : result;
  }
}
