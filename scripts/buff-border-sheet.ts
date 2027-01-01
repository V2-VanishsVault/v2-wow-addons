#!/usr/bin/env bun
/**
 * A contact sheet of the borders of buffs and debuffs, to judge them before they ship: `bun scripts/buff-border-sheet.ts`.
 *
 *   dist/sheets/buff-borders.png   every border style on the icons of the buff bars, the unit frames and the raid
 *                                  frames, two side by side at their real size and one three times as large. Left to
 *                                  right on dark, snow and grass; top to bottom with DaylightUI's icon border at 2
 *                                  pixels (as it is at first), 1 and 4
 *
 * scripts/buff-border-sheet.lua runs the AddOn's own Lua and says where each texture lies; here they are only laid down.
 * The pictures in the icons are plain stand-ins.
 */
import { spawnSync } from "node:child_process";
import { join, resolve } from "node:path";
import { Sheet, write } from "./info-bar-sheet.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const GROUNDS = [
  [24, 23, 29],
  [232, 238, 246],
  [92, 112, 58],
] as const;
const ZOOM = 3;
const TAPS = [0.125, 0.375, 0.625, 0.875];

type Corner = { at: string; box: number[] };
type Quad = { what: "tex" | "cap" | "icon"; box: number[]; colors: number[]; round: Corner[] };
export type Cell = { style: string; kind: string; width: number; size: number; quads: Quad[] };

/** What the AddOn would draw, in its order. */
export function cells(): Cell[] {
  const run = spawnSync("luajit", [join("scripts", "buff-border-sheet.lua")], {
    cwd: ROOT,
    encoding: "utf8",
    maxBuffer: 1 << 26,
  });
  if (run.status !== 0) throw new Error(run.stderr || "luajit did not run");
  const out: Cell[] = [];
  for (const line of run.stdout.trim().split("\n")) {
    const [what = "", ...rest] = line.split("\t");
    if (what === "cell") {
      const [style = "", kind = "", width, size] = rest;
      out.push({ style, kind, width: Number(width), size: Number(size), quads: [] });
      continue;
    }
    const round: Corner[] = [];
    for (let i = 12; i < rest.length; i += 5)
      round.push({ at: rest[i] ?? "", box: rest.slice(i + 1, i + 5).map(Number) });
    const [box, colors] = [rest.slice(0, 4).map(Number), rest.slice(4, 12).map(Number)];
    out.at(-1)?.quads.push({ what: what as Quad["what"], box, colors, round });
  }
  return out;
}

/** Whether a corner's curve leaves a spot: outside its box all is left. */
function inside({ at, box }: Corner, x: number, y: number): boolean {
  const [l = 0, t = 0, r = 0, b = 0] = box;
  if (x < l || x > r || y < t || y > b) return true;
  const [cx, cy] = [at.includes("LEFT") ? r : l, at.includes("TOP") ? b : t];
  return Math.hypot(x - cx, y - cy) <= r - l;
}

/** A stand-in for an icon's picture at 0 to 1: a bright shape on a dark ground, as most of the game's are. */
function picture(kind: string, u: number, v: number): number[] {
  const far = Math.hypot(u - 0.5, v - 0.5) * 2;
  const shade = 1 - 0.55 * clamp01(far) ** 2;
  if (kind.includes("debuff")) {
    const flame = clamp01(1.25 - Math.hypot((u - 0.5) * 2.6, (v - 0.58) * 1.9) * 1.3);
    return [mix(52, 240, flame) * shade, mix(18, 150, flame ** 2) * shade, mix(34, 60, flame)];
  }
  const leaf = clamp01(1.4 - Math.hypot(u - v, (u + v - 1) * 0.55) * 4);
  return [mix(38, 236, leaf) * shade, mix(46, 214, leaf) * shade, mix(78, 130, leaf) * shade];
}

function put(s: Sheet, cell: Cell, left: number, top: number): void {
  const { size, width, kind } = cell;
  for (const q of cell.quads) {
    const [l = 0, t = 0, r = 0, b = 0] =
      q.what === "icon" ? [width, width, size - width, size - width] : q.box;
    for (let y = Math.floor(t); y < b; y++)
      for (let x = Math.floor(l); x < r; x++) {
        if (q.what === "icon") {
          const at = (n: number) => (n + 0.5 - width) / (size - 2 * width);
          s.blend(left + x, top + y, picture(kind, at(x), at(y)), 1);
          continue;
        }
        let n = 0;
        for (const dy of TAPS)
          for (const dx of TAPS) {
            const [px, py] = [x + dx, y + dy];
            if (px < l || px > r || py < t || py > b) continue;
            const clear = q.round.every((c) => inside(c, px, py));
            if (q.what === "cap" ? !clear : clear) n++;
          }
        const at = clamp01((x + 0.5 - l) / (r - l));
        const c = [0, 1, 2, 3].map((k) => mix(q.colors[k] ?? 0, q.colors[k + 4] ?? 0, at));
        s.blend(
          left + x,
          top + y,
          c.slice(0, 3).map((v) => v * 255),
          ((c[3] ?? 0) * n) / 16,
        );
      }
  }
  if (kind.startsWith("raid")) return;
  // The time on the icon's upper edge and the count, in DaylightUI's sizes.
  const high = Math.max(8, Math.floor(size * 0.3 + 4.5));
  const wide = high * 0.95;
  write(s, "4m", left + Math.round((size - wide) / 2), top + Math.round(high * 0.35), high);
  if (kind === "debuff") write(s, "3", left + size - 7, top + size - 3, 10);
}

/** The ground has a little life in it, so that a clear edge can be judged. */
function ground(s: Sheet, color: readonly number[]): void {
  for (let y = 0; y < s.height; y++)
    for (let x = 0; x < s.width; x++) {
      const n =
        Math.sin(x * 0.31) * Math.sin(y * 0.27 + x * 0.09) + 0.4 * Math.sin(x * 1.7 + y * 2.3);
      s.blend(
        x,
        y,
        color.map((c) => Math.max(0, Math.min(255, c + 9 * n))),
        1,
      );
    }
}

export function sheet(): void {
  const all = cells();
  const widths = [...new Set(all.map((c) => c.width))];
  const styles = [...new Set(all.map((c) => c.style))];
  const [HIGH, GAP, PAD] = [120, 3, 14];
  const first = all.filter((c) => c.width === all[0]?.width && c.style === all[0]?.style);
  const real = first.reduce((sum, c) => sum + 2 * c.size + GAP + PAD, PAD);
  const wide = real + first.reduce((sum, c) => sum + ZOOM * (c.size + 6), PAD);
  const s = new Sheet(wide * GROUNDS.length, HIGH * styles.length * widths.length);
  for (const [g, color] of GROUNDS.entries())
    for (const [j, width] of widths.entries())
      for (const [i, style] of styles.entries()) {
        const row = new Sheet(wide, HIGH);
        ground(row, color);
        const ours = all.filter((c) => c.width === width && c.style === style);
        write(row, `${style}, ${width} px`, PAD, 20, 13);
        let x = PAD;
        let large = real;
        for (const cell of ours) {
          const gap = cell.kind.startsWith("raid") ? 2 : GAP;
          for (const k of [0, 1]) put(row, cell, x + k * (cell.size + gap), 46);
          x += 2 * cell.size + GAP + PAD;
          const near = new Sheet(cell.size + 6, cell.size + 6);
          ground(near, color);
          put(near, cell, 3, 3);
          for (let v = 0; v < near.height * ZOOM; v++)
            for (let u = 0; u < near.width * ZOOM; u++) {
              const at = (Math.floor(v / ZOOM) * near.width + Math.floor(u / ZOOM)) * 4;
              row.blend(large + u, v, near.rgba.subarray(at, at + 3), 1);
            }
          large += near.width * ZOOM;
        }
        const top = (j * styles.length + i) * HIGH;
        for (let y = 0; y < HIGH; y++)
          s.rgba.set(
            row.rgba.subarray(y * wide * 4, (y + 1) * wide * 4),
            ((top + y) * s.width + g * wide) * 4,
          );
      }
  s.save("buff-borders.png");
}

if (import.meta.main) sheet();
