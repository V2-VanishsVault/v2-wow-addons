#!/usr/bin/env bun
/**
 * The window for the welcome, the news and the overlaps (ADR-0198), into dist/sheets/welcome.png:
 * `bun scripts/welcome-sheet.ts`. scripts/welcome-sheet.lua runs the real Lua on the stubs of the specs and says where
 * each part lies. Here they are laid down, with Lustre's words.
 *
 * It shows the words, the places and the sizes. It cannot show DaylightUI's own look: its buttons, switches, colors
 * and font are only hinted at.
 */
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { lay, Sheet, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import type { Picture } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
/** How many pixels one unit of the game takes. */
const K = 1.5;
type Rgb = [number, number, number];

/** How wide each character is, for a text of the size 1. */
function widths(): string {
  const nowhere = new Sheet(1, 1);
  const rows: string[] = [];
  for (let code = 32; code < 127; code++)
    rows.push(`[${code}] = ${write(nowhere, String.fromCharCode(code), 0, -99, 1)}`);
  return `return { ${rows.join(", ")} }\n`;
}

const opened = new Map<string, Picture>();
function open(name: string): Picture {
  let found = opened.get(name);
  if (!found) {
    const path = join(ROOT, name.replace("Interface\\AddOns\\", "addons\\").replaceAll("\\", "/"));
    const bytes = new Uint8Array(readFileSync(path));
    const { width, height, rgba } = path.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
    found = { name, width, height, pixels: () => rgba } as unknown as Picture;
    opened.set(name, found);
  }
  return found;
}

/** A filled box with round corners, between two heights. */
function box(
  s: Sheet,
  [x0, y0, x1, y1]: number[],
  radius: number,
  color: Rgb,
  alpha: number,
  [top, foot]: number[],
): void {
  const [l, t, r, b] = [x0 ?? 0, y0 ?? 0, x1 ?? 0, y1 ?? 0];
  for (let y = Math.floor(t); y < b; y++) {
    if (y < (top ?? 0) || y >= (foot ?? s.height)) continue;
    for (let x = Math.floor(l); x < r; x++) {
      const dx = Math.max(l + radius - x - 0.5, x + 0.5 - r + radius, 0);
      const dy = Math.max(t + radius - y - 0.5, y + 0.5 - b + radius, 0);
      const inside = Math.min(1, Math.max(0, radius - Math.hypot(dx, dy) + 0.5));
      s.blend(x, y, color, alpha * (radius > 0 ? inside : 1));
    }
  }
}

const ACCENT: Rgb = [214, 160, 70];
const WHITE: Rgb = [255, 255, 255];

function paint(s: Sheet, left: number, top: number, page: string, file: string): void {
  const run = Bun.spawnSync(["luajit", "scripts/welcome-sheet.lua", file, page], {
    cwd: ROOT,
    stdout: "pipe",
    stderr: "pipe",
  });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString() || "luajit did not run");
  for (const line of run.stdout.toString().trim().split("\n")) {
    const [what, kind = "", ...rest] = line.split("\t");
    const n = rest.map(Number);
    if (what === "box") {
      const area = [left, top, left + Number(kind) * K, top + (n[0] ?? 0) * K];
      box(s, area, 9 * K, [24, 24, 30], 1, [0, s.height]);
    } else if (what === "text") {
      const [x = 0, y = 0, size = 0, r = 1, g = 1, b = 1, from = 0, to = 0] = n;
      const words = rest.at(-1) ?? "";
      if (y < from - 1 || y + size > to) continue;
      const shift = kind === "right" ? write(new Sheet(1, 1), words, 0, -999, size * K) : 0;
      const color: Rgb = [r * 255, g * 255, b * 255];
      write(s, words, left + x * K - shift, top + (y + size) * K, size * K, color);
    } else {
      const area = n.slice(0, 4).map((v, i) => (i % 2 ? top : left) + v * K);
      const [r = 1, g = 1, b = 1, a = 1] = n.slice(4, 8);
      const clip = [top + (n[10] ?? 0) * K, top + (n[11] ?? 0) * K];
      const [x0 = 0, y0 = 0, x1 = 0, y1 = 0] = area;
      const fill = (radius: number, color: Rgb, alpha: number): void =>
        box(s, area, radius * K, color, alpha, clip);
      if (kind === "picture") {
        const whole = open(rest[8] ?? "");
        const size = [Math.round((x1 - x0) / (n[9] ?? 1)), Math.round(y1 - y0)] as const;
        const canvas = new Sheet(s.width, s.height);
        canvas.rgba.set(s.rgba);
        lay(canvas, whole, Math.round(x0), Math.round(y0), size[0], size[1]);
        for (let y = Math.round(y0); y < y1; y++)
          for (let x = Math.round(x0); x < x1; x++)
            s.blend(x, y, canvas.rgba.slice((y * s.width + x) * 4), 1);
      } else if (kind === "fill") fill(6, [r * 255, g * 255, b * 255], a);
      else if (kind === "rule") fill(0, WHITE, a);
      else if (kind.startsWith("switch")) {
        const on = kind === "switchOn";
        fill(9, on ? ACCENT : WHITE, on ? 0.9 : 0.16);
        const dot = on ? [x1 - 16 * K, y0 + 2 * K, x1 - 2 * K, y1 - 2 * K] : undefined;
        box(s, dot ?? [x0 + 2 * K, y0 + 2 * K, x0 + 16 * K, y1 - 2 * K], 7 * K, WHITE, 0.95, clip);
      } else if (kind === "close") {
        for (let i = 6 * K; i < 14 * K; i += 0.25)
          for (const x of [x0 + i, x0 + 20 * K - i])
            s.blend(Math.round(x), Math.round(y0 + i), WHITE, 0.35);
      } else fill(6, /Main|On/.test(kind) ? ACCENT : WHITE, /Main|On/.test(kind) ? 0.55 : 0.12);
    }
  }
}

const dir = mkdtempSync(join(tmpdir(), "welcome-sheet-"));
try {
  const file = join(dir, "widths.lua");
  writeFileSync(file, widths());
  const [wide, high, gap] = [720 * K, 560 * K, 30];
  const s = new Sheet(2 * wide + 3 * gap, 2 * high + 3 * gap, [70, 84, 62]);
  ["cover", "features", "overlaps", "guide"].forEach((page, i) => {
    paint(s, gap + (i % 2) * (wide + gap), gap + Math.floor(i / 2) * (high + gap), page, file);
  });
  s.save("welcome.png");
} finally {
  rmSync(dir, { recursive: true });
}
