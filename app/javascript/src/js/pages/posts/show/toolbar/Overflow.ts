/** Natural widths of the toolbar contents, in pixels. */
export interface OverflowLayout {
  /** Width of the toolbar container */
  available: number;
  /** Gap between adjacent buttons */
  gap: number;
  /** Widths of the always-visible buttons, per row */
  rows: number[][];
  /** Buttons that can move into the overflow menu; they sit at the end of the last row */
  items: { width: number; priority: number }[];
  /** Width of the overflow menu toggle */
  toggle: number;
  /** Fit the whole toolbar on one line instead of giving each row its own */
  singleLine: boolean;
}

/** Sub-pixel rounding can make an exact fit look one pixel too wide. */
const TOLERANCE = 0.5;

function lineWidth (widths: number[], gap: number): number {
  if (widths.length === 0) return 0;
  return widths.reduce((sum, width) => sum + width, 0) + (gap * (widths.length - 1));
}

/**
 * Picks the buttons that should move into the overflow menu.
 * Hides the lowest priority first; among equal priorities, the one furthest to the right.
 * @returns Indices into `layout.items`
 */
export function planOverflow (layout: OverflowLayout): Set<number> {
  const { available, gap, rows, items, toggle } = layout;

  const fitsWith = (fixed: number[], hidden: Set<number>): boolean => {
    const widths = [...fixed, ...items.filter((_, index) => !hidden.has(index)).map((item) => item.width)];
    if (hidden.size > 0) widths.push(toggle);
    return lineWidth(widths, gap) <= available + TOLERANCE;
  };

  const all = new Set(items.map((_, index) => index));
  const merged = rows.flat();
  // Falls back to one line per row if even the fixed buttons do not fit on one line
  const fixed = layout.singleLine && (fitsWith(merged, new Set()) || fitsWith(merged, all))
    ? merged
    : (rows[rows.length - 1] ?? []);

  const order = [...all].sort((a, b) => (items[a].priority - items[b].priority) || (b - a));
  const hidden = new Set<number>();
  for (const index of order) {
    if (fitsWith(fixed, hidden)) break;
    hidden.add(index);
  }
  return hidden;
}

/**
 * Moves the lower priority toolbar buttons into the overflow menu when the toolbar runs out of space.
 * Nodes are moved rather than cloned, so hotkeys and click handlers bound to them keep working.
 */
export default class ToolbarOverflow {

  /* ============================== */
  /* ===== Singleton pattern ====== */
  /* ============================== */

  private static _instance: ToolbarOverflow | null = null;
  public static get instance (): ToolbarOverflow {
    if (!ToolbarOverflow._instance)
      ToolbarOverflow._instance = new ToolbarOverflow();
    return ToolbarOverflow._instance;
  }


  /* ============================== */
  /* ======= Initialization ======= */
  /* ============================== */

  private wrapper: HTMLElement | null;
  private rows: HTMLElement[];
  private items: HTMLElement[];
  private etc: HTMLElement | null;
  private menu: HTMLElement | null;

  /** Container width at the last layout pass; skips the height-only resizes that the layout itself causes */
  private lastWidth = -1;

  /** Called when the menu runs out of buttons, so it can be closed */
  public onEmpty: (() => void) | null = null;

  private constructor () {
    if (ToolbarOverflow._instance)
      throw new Error("ToolbarOverflow is a singleton class. Use ToolbarOverflow.instance to access the instance.");

    this.wrapper = document.getElementById("ptbr-wrapper");
    this.rows = Array.from(this.wrapper?.querySelectorAll<HTMLElement>(".ptbr-row") ?? []);
    this.items = Array.from(this.wrapper?.querySelectorAll<HTMLElement>(".ptbr-overflowable") ?? []);
    this.etc = this.wrapper?.querySelector<HTMLElement>(".ptbr-etc") ?? null;
    this.menu = this.etc?.querySelector<HTMLElement>(".ptbr-etc-menu") ?? null;
    if (!this.wrapper || !this.etc || !this.menu || this.rows.length === 0 || this.items.length === 0) return;

    const observer = new ResizeObserver(() => this.update());
    observer.observe(this.wrapper);
    this.update();

    // Button widths change once the web fonts load
    void document.fonts?.ready.then(() => this.update(true));
  }


  /* ============================== */
  /* =========== Layout =========== */
  /* ============================== */

  /** Re-distributes the buttons between the toolbar and the overflow menu. */
  public update (force = false): void {
    if (!this.wrapper || !this.etc || !this.menu || this.rows.length === 0 || this.items.length === 0) return;
    const available = this.wrapper.clientWidth;
    if (!force && available === this.lastWidth) return;
    this.lastWidth = available;

    // Measure every button inline, then move the ones that do not fit
    for (const item of this.items) this.place(item, false);
    this.etc.classList.remove("hidden");

    const lastRow = this.rows[this.rows.length - 1];
    const hidden = planOverflow({
      available,
      gap: parseFloat(getComputedStyle(lastRow).columnGap) || 0,
      rows: this.rows.map((row) => this.fixedWidths(row)),
      items: this.items.map((item) => ({
        width: item.getBoundingClientRect().width,
        priority: Number(item.dataset.overflowPriority) || 0,
      })),
      toggle: this.etc.getBoundingClientRect().width,
      // Mirrors breakpoints.$desktop in base/_breakpoints.scss; on mobile, the rows never merge
      singleLine: window.matchMedia("(min-width: 50rem)").matches,
    });

    this.items.forEach((item, index) => this.place(item, hidden.has(index)));
    this.etc.classList.toggle("hidden", hidden.size === 0);
    if (hidden.size === 0) this.onEmpty?.();
  }

  /** Widths of the buttons in a row that never overflow, skipping the ones that are not displayed. */
  private fixedWidths (row: HTMLElement): number[] {
    const widths: number[] = [];
    for (const child of Array.from(row.children) as HTMLElement[]) {
      if (child === this.etc || this.items.includes(child)) continue;
      const width = child.getBoundingClientRect().width;
      if (width > 0) widths.push(width);
    }
    return widths;
  }

  /** Puts a button into the menu, or back into the row in front of the menu toggle. */
  private place (item: HTMLElement, overflow: boolean): void {
    if (overflow) this.menu.append(item);
    else this.etc.before(item);
    item.classList.toggle("kinetic", !overflow);
  }
}
