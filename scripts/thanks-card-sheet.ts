#!/usr/bin/env bun
/**
 * Sundry's thank-you card in each of its states, into dist/sheets/thanks-card.png:
 * `bun scripts/thanks-card-sheet.ts [size] [font.ttf]`, size 0.5 to 1.25, where 1 is 100%. Above in real size, over a cave, grass, snow and stone; below twice as
 * large. scripts/thanks-card-sheet.lua runs the real Lua on the stubs of the specs and says where each part lies.
 *
 * The words are set in Overpass, which is close to DaylightUI's own font and ships with Lustre. Name another font file
 * to see whether the words still fit. Stand-ins: the window of DaylightUI, the portrait, and the icons of the spells.
 */
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { lay, openFont, Sheet, sample, write } from "./info-bar-sheet.ts";
import { decodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const SIZE = Number(process.argv[2]) ? [String(process.argv[2])] : [];
const FONT =
  process.argv[SIZE.length ? 3 : 2] ??
  join(ROOT, "addons/Lustre/Fonts/Overpass/Overpass-Regular.ttf");
const font = openFont(FONT);
type Rgb = readonly [number, number, number];
type Picture = Parameters<typeof lay>[1];

const GROUNDS: readonly Rgb[] = [
  [24, 23, 29],
  [92, 112, 58],
  [226, 232, 241],
  [118, 112, 104],
];
/** DaylightUI's window: its ground with its strength, and its line. */
const WINDOW: Rgb = [20, 20, 23];
const WINDOW_ALPHA = 0.85;
const LINE: Rgb = [6, 6, 7];
/** The moment of the sparkle that is drawn, in seconds. */
const MOMENT = 0.3;

const opened = new Map<string, Picture>();
function open(name: string): Picture {
  let found = opened.get(name);
  if (!found) {
    const path = name.replace("Interface\\AddOns\\", "addons\\").replaceAll("\\", "/");
    const { width, height, rgba } = decodePng(new Uint8Array(readFileSync(join(ROOT, path))));
    found = { name, width, height, pixels: () => rgba } as unknown as Picture;
    opened.set(name, found);
  }
  return found;
}

/** Stands in for a picture of the game's: color and strength at a point, 0 to 1 each way. */
type StandIn = (x: number, y: number) => [Rgb, number];
const shade = (c: Rgb, by: number): Rgb => [c[0] * by, c[1] * by, c[2] * by];

/** A head and shoulders. The game cuts its portraits round; the card's own mask cuts the rest. */
const portrait: StandIn = (x, y) => {
  const head = Math.hypot((x - 0.5) / 0.19, (y - 0.4) / 0.24) < 1;
  const body = Math.hypot((x - 0.5) / 0.4, (y - 1.02) / 0.38) < 1;
  const light = 1.15 - 0.6 * x;
  const color: Rgb = head ? [205, 160, 128] : body ? [96, 74, 120] : [52, 60, 78];
  return [shade(color, light), 1];
};
/** A square icon with the dark edge that the game's have. mark = where its sign is. */
const tile =
  (color: Rgb, mark: (x: number, y: number) => boolean): StandIn =>
  (x, y) => {
    const edge = Math.min(x, y, 1 - x, 1 - y);
    if (edge < 0.04) return [[10, 10, 12], 1];
    const glow = 1.25 - Math.hypot(x - 0.5, y - 0.45) * 1.5;
    return [mark(x, y) ? [246, 236, 205] : shade(color, glow), 1];
  };
const cross = (x: number, y: number): boolean =>
  Math.max(Math.abs(x - 0.5) * 3.4, Math.abs(y - 0.5)) < 0.3 ||
  Math.max(Math.abs(x - 0.5), Math.abs(y - 0.5) * 3.4) < 0.3;
const moon = (x: number, y: number): boolean =>
  Math.hypot(x - 0.47, y - 0.5) < 0.28 && Math.hypot(x - 0.6, y - 0.42) > 0.24;
const question = (x: number, y: number): boolean => {
  const far = Math.hypot(x - 0.5, y - 0.36);
  const bow = far > 0.1 && far < 0.2 && !(x < 0.5 && y > 0.38);
  return (
    bow || (Math.abs(x - 0.5) < 0.05 && y > 0.5 && y < 0.64) || Math.hypot(x - 0.5, y - 0.74) < 0.06
  );
};
function standIn(file: string): StandIn {
  if (file === "portrait") return portrait;
  if (file.includes("QuestionMark")) return tile([120, 40, 32], question);
  if (file.startsWith("classicon")) return tile([92, 70, 150], moon);
  return file === "1243" ? tile([188, 146, 62], cross) : tile([58, 96, 176], moon);
}

type Card = { title: string; wide: number; high: number; lines: string[][] };
function cards(): Card[] {
  const run = Bun.spawnSync(["luajit", "scripts/thanks-card-sheet.lua", ...SIZE], {
    cwd: ROOT,
    stdout: "pipe",
    stderr: "pipe",
  });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString() || "luajit did not run");
  const out: Card[] = [];
  for (const line of run.stdout.toString().trim().split("\n")) {
    const fields = line.split("\t");
    if (fields[0] === "card")
      out.push({
        title: fields[1] ?? "",
        wide: Number(fields[2]),
        high: Number(fields[3]),
        lines: [],
      });
    else out.at(-1)?.lines.push(fields);
  }
  return out;
}

const widthOf = (words: string, size: number): number =>
  [...words].reduce((sum, ch) => sum + font(ch.codePointAt(0) ?? 32).advance * size, 0);

/** Words as the game cuts them where the room ends. */
function cut(words: string, size: number, room: number): string {
  if (widthOf(words, size) <= room) return words;
  let kept = words;
  while (kept && widthOf(`${kept}...`, size) > room) kept = kept.slice(0, -1);
  return `${kept}...`;
}

/** A star at the moment: it grows and lights up, then turns and goes out. */
function star(s: Sheet, left: number, top: number, k: number, n: number[]): void {
  const [x = 0, y = 0, size = 0, delay = 0, ...tint] = n;
  const lit = clamp01((MOMENT - delay) / 0.16);
  const gone = clamp01((MOMENT - delay - 0.16) / 0.4);
  const half = (size * k * mix(0.3, 1, lit)) / 2;
  const turn = (-gone * 45 * Math.PI) / 180;
  const picture = open("Interface\\AddOns\\Sundry\\Media\\thanks-spark.png");
  const [cx, cy] = [left + x * k, top + y * k];
  for (let py = Math.floor(cy - half * 1.5); py < cy + half * 1.5; py++)
    for (let px = Math.floor(cx - half * 1.5); px < cx + half * 1.5; px++) {
      const [dx, dy] = [(px + 0.5 - cx) / half, (py + 0.5 - cy) / half];
      const u = dx * Math.cos(turn) - dy * Math.sin(turn);
      const v = dx * Math.sin(turn) + dy * Math.cos(turn);
      if (Math.abs(u) > 1 || Math.abs(v) > 1) continue;
      const c = sample(picture, ((u + 1) / 2) * picture.width, ((v + 1) / 2) * picture.height);
      const at = (py * s.width + px) * 4;
      const strength = (lit * (1 - gone) * (c[3] ?? 0)) / 255;
      // It adds its light to what is there.
      const sum = [0, 1, 2].map((i) =>
        Math.min(255, (s.rgba[at + i] ?? 0) + strength * 255 * (tint[i] ?? 1)),
      );
      s.blend(px, py, sum, 1);
    }
}

function draw(s: Sheet, card: Card, left: number, top: number, k: number): void {
  const fill = (area: number[], paint: (x: number, y: number) => [ArrayLike<number>, number]) => {
    const [l, t, r, f] = area.map((v) => Math.round(v * k)) as [number, number, number, number];
    for (let y = t; y < f; y++)
      for (let x = l; x < r; x++) {
        const [color, alpha] = paint((x + 0.5 - l) / (r - l), (y + 0.5 - t) / (f - t));
        s.blend(left + x, top + y, color, alpha);
      }
  };
  for (let i = 4; i > 0; i--) fill([-i, -i, card.wide + i, card.high + i], () => [[0, 0, 0], 0.07]);
  fill([0, 0, card.wide, card.high], () => [WINDOW, WINDOW_ALPHA]);
  const [w, h] = [card.wide, card.high];
  for (const edge of [
    [0, 0, w, 1],
    [0, h - 1, w, h],
    [0, 1, 1, h - 1],
    [w - 1, 1, w, h - 1],
  ])
    fill(edge, () => [LINE, 1]);
  for (const [kind, ...rest] of card.lines) {
    if (kind === "star") star(s, left, top, k, rest.map(Number));
    else if (kind === "text") {
      const [x = 0, y = 0, right = 0, size = 0, r = 1, g = 1, b = 1] = rest.map(Number);
      const words = cut(rest[7] ?? "", size, right - x);
      const color: Rgb = [r * 255, g * 255, b * 255];
      write(s, words, left + x * k, top + (y + size * 0.9) * k, size * k, color, font);
    } else {
      const [name = "", ...more] = rest;
      const [l = 0, t = 0, r = 0, f = 0, red = 1, green = 1, blue = 1, a = 1, end = 1] =
        more.map(Number);
      const file = more[9] ?? "-";
      const color: Rgb = [red * 255, green * 255, blue * 255];
      if (name === "ring") {
        const size = Math.round((r - l) * k);
        lay(s, open(file), left + Math.round(l * k), top + Math.round(t * k), size, size, color);
      } else if (name === "face") {
        const paint = standIn(file);
        const crop = file.includes("QuestionMark") ? 0.84 : 1;
        fill([l, t, r, f], (x, y) => {
          const edge = (0.5 - Math.hypot(x - 0.5, y - 0.5)) * (r - l) * k;
          return [paint(0.5 + (x - 0.5) * crop, 0.5 + (y - 0.5) * crop)[0], clamp01(edge + 0.5)];
        });
      } else if (name === "icon" || name === "back") {
        const paint = standIn(file);
        fill([l, t, r, f], (x, y) => paint(0.08 + 0.84 * x, 0.08 + 0.84 * y));
      } else fill([l, t, r, f], (x) => [color, mix(a, end, x)]);
    }
  }
}

const all = cards();
const GAP = 20;
const [wide, high] = [all[0]?.wide ?? 0, all[0]?.high ?? 0];
const sheetWide = GROUNDS.length * (wide + GAP);
const rows = Math.ceil(all.length / GROUNDS.length);
const small = rows * (high + GAP) + GAP;
const columns = 2;
const big = Math.ceil(all.length / columns) * (2 * high + 50) + GAP;
const s = new Sheet(sheetWide, small + big, [58, 62, 66]);
GROUNDS.forEach((ground, i) => {
  for (let y = 0; y < small; y++)
    for (let x = i * (wide + GAP); x < (i + 1) * (wide + GAP); x++) s.blend(x, y, ground, 1);
});
all.forEach((card, i) => {
  const [column, row] = [i % GROUNDS.length, Math.floor(i / GROUNDS.length)];
  draw(s, card, column * (wide + GAP) + GAP / 2, row * (high + GAP) + GAP, 1);
});
all.forEach((card, i) => {
  const left = GAP / 2 + (i % columns) * (2 * (wide + GAP));
  const top = small + Math.floor(i / columns) * (2 * high + 50) + 36;
  write(s, card.title, left, top - 9, 16, [225, 228, 232], font);
  draw(s, card, left, top, 2);
});
s.save("thanks-card.png");
for (const card of all)
  for (const [kind, x, , right, size, , , , words = ""] of card.lines)
    if (kind === "text" && widthOf(words, Number(size)) > Number(right) - Number(x))
      console.log(`cut in "${card.title}": ${words}`);
