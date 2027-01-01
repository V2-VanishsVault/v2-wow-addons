#!/usr/bin/env bun
/**
 * The flight window and the postcard as the AddOn draws them, into dist/sheets/:
 *   bun scripts/flight-window-sheet.ts          flight-window.png and flight-card.png, with Lustre Postcards
 *   bun scripts/flight-window-sheet.ts bare     the same two without it: -bare.png
 *   bun scripts/flight-window-sheet.ts places   every picture of the pack in the Standard and the Small window, to
 *                                               choose its row in Places.lua: flight-places-<1, 2, ...>.png
 *   bun scripts/flight-window-sheet.ts joins    neighbors on real flights, halfway between them: flight-joins.png
 * scripts/flight-window-sheet.lua runs the real Lua on the stubs of the specs and says where each texture lies; here
 * they are only laid down with the shipped files. To compare with the mockup of scripts/flight-sheet.ts.
 *
 * It cannot show what only the game can: its fonts, how it moves, and whether a mask keeps step with its picture. Needs
 * ImageMagick for the words.
 */
import { mkdirSync, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp } from "./blp.ts";
import { decodePng, encodePng } from "./png.ts";
import { clamp01, mix } from "./texture-kit.ts";

const ROOT = resolve(import.meta.dir, "..");
const FONT = join(ROOT, "addons", "Lustre", "Fonts");
type Pixels = { width: number; height: number; rgba: Uint8Array };

const files = new Map<string, Pixels | null>();
function open(name: string): Pixels | null {
  let found = files.get(name);
  if (found === undefined) {
    if (name.startsWith("Interface\\Buttons")) found = null;
    else {
      const path = name.replace("Interface\\AddOns\\", "addons\\").replaceAll("\\", "/");
      const bytes = new Uint8Array(readFileSync(join(ROOT, path)));
      found = name.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
    }
    files.set(name, found);
  }
  return found;
}

/** A texel between its four nearest, held at the edge. null: a plain white file. */
function texel(p: Pixels | null, u: number, v: number): number[] {
  if (!p) return [255, 255, 255, 255];
  const [x, y] = [clamp01(u) * p.width - 0.5, clamp01(v) * p.height - 0.5];
  const [x0, y0] = [Math.floor(x), Math.floor(y)];
  const out = [0, 0, 0, 0];
  for (let j = 0; j < 2; j++)
    for (let i = 0; i < 2; i++) {
      const share = (1 - Math.abs(x - x0 - i)) * (1 - Math.abs(y - y0 - j));
      const col = Math.max(0, Math.min(p.width - 1, x0 + i));
      const at = (Math.max(0, Math.min(p.height - 1, y0 + j)) * p.width + col) * 4;
      for (let k = 0; k < 4; k++) out[k] = (out[k] ?? 0) + share * (p.rgba[at + k] ?? 0);
    }
  return out;
}

class Canvas {
  px: Uint8Array;
  constructor(
    readonly w: number,
    readonly h: number,
  ) {
    this.px = new Uint8Array(w * h * 4).fill(255);
  }
  blend(x: number, y: number, c: number[], a: number): void {
    if (x < 0 || y < 0 || x >= this.w || y >= this.h) return;
    const at = (y * this.w + x) * 4;
    for (let k = 0; k < 3; k++)
      this.px[at + k] = Math.round(mix(this.px[at + k] ?? 0, c[k] ?? 0, clamp01(a)));
  }
}

/** One line of text, as coverage. */
function words(text: string, size: number): Pixels {
  const run = Bun.spawnSync(
    [
      ...["magick", "-background", "none", "-fill", "white", "-font", font(), "-pointsize"],
      ...[String(size), `label:${text}`, "-depth", "8", "png:-"],
    ],
    { stdout: "pipe", stderr: "pipe" },
  );
  if (run.exitCode !== 0) throw new Error(run.stderr.toString());
  const size2 = Bun.spawnSync(["magick", "png:-", "-format", "%w %h", "info:"], {
    stdin: run.stdout,
  });
  const [width = 0, height = 0] = size2.stdout.toString().split(" ").map(Number);
  const rgba = Bun.spawnSync(["magick", "png:-", "-depth", "8", "rgba:-"], { stdin: run.stdout });
  return { width, height, rgba: new Uint8Array(rgba.stdout) };
}
let fontFile = "";
function font(): string {
  fontFile ||= [...new Bun.Glob("**/*Bold.ttf").scanSync(FONT)].sort()[0] ?? "";
  return join(FONT, fontFile);
}

function paint(c: Canvas, left: number, top: number, k: number, args: string[]): void {
  const run = Bun.spawnSync(["luajit", "scripts/flight-window-sheet.lua", ...args], {
    cwd: ROOT,
    env: { ...process.env },
    stdout: "pipe",
    stderr: "pipe",
  });
  if (run.exitCode !== 0) throw new Error(run.stderr.toString() || "luajit did not run");
  let cut = [0, 0, 0, 0];
  for (const line of run.stdout.toString().trim().split("\n")) {
    const [what, name = "", ...rest] = line.split("\t");
    if (what === "box" || !name) continue; // or a word of the stubs
    if (what === "clip") cut = [Number(name), ...rest.map(Number)];
    else if (what === "text") {
      const [x = 0, y = 0, size = 0, r = 0, g = 0, b = 0, a = 0, outline = 0] = rest
        .slice(1)
        .map(Number);
      const p = words(name, size * k);
      const shift = rest[0] === "left" ? 0 : rest[0] === "right" ? -p.width : -p.width / 2;
      const [x0, y0] = [Math.round(left + x * k + shift), Math.round(top + y * k)];
      const lay = (dx: number, dy: number, color: number[], strength: number) => {
        for (let j = 0; j < p.height; j++)
          for (let i = 0; i < p.width; i++) {
            const on = (p.rgba[(j * p.width + i) * 4 + 3] ?? 0) / 255;
            if (on > 0) c.blend(x0 + i + dx, y0 + j + dy, color, on * strength);
          }
      };
      const d = Math.round(k);
      const round = [
        [-d, 0],
        [d, 0],
        [0, -d],
        [0, d],
        [d, d],
      ] as const;
      for (const [dx, dy] of outline ? round : []) lay(dx, dy, [0, 0, 0], 0.7 * a);
      lay(0, 0, [r * 255, g * 255, b * 255], a);
    } else {
      const n = rest.slice(0, 14).map(Number);
      const [x0 = 0, y0 = 0, x1 = 0, y1 = 0, u0 = 0, u1 = 1, v0 = 0, v1 = 1] = n;
      const [r = 1, g = 1, b = 1, a = 1, clipped = 0, sliced = 0] = n.slice(8);
      const file = open(name);
      const mask = rest[14] === "-" ? undefined : open(rest[14] ?? "");
      const [mx0 = 0, my0 = 0, mx1 = 1, my1 = 1] = rest.slice(15).map(Number);
      // Nine slices with margins of 11 in a file of 32, as the window's shadow has them.
      const slice = (t: number, long: number) =>
        t < 11 ? t / 32 : t > long - 11 ? 1 - (long - t) / 32 : 0.5;
      for (let py = Math.round(y0 * k); py < Math.round(y1 * k); py++)
        for (let px = Math.round(x0 * k); px < Math.round(x1 * k); px++) {
          const [x, y] = [(px + 0.5) / k, (py + 0.5) / k];
          const [cx0 = 0, cy0 = 0, cx1 = 0, cy1 = 0] = cut;
          if (clipped && (x < cx0 || y < cy0 || x > cx1 || y > cy1)) continue;
          const u = sliced ? slice(x - x0, x1 - x0) : mix(u0, u1, (x - x0) / (x1 - x0));
          const v = sliced ? slice(y - y0, y1 - y0) : mix(v0, v1, (y - y0) / (y1 - y0));
          const t = texel(file, u, v);
          const open2 =
            mask === undefined
              ? 1
              : (texel(mask, (x - mx0) / (mx1 - mx0), (y - my0) / (my1 - my0))[3] ?? 0) / 255;
          const color = [(t[0] ?? 0) * r, (t[1] ?? 0) * g, (t[2] ?? 0) * b];
          c.blend(left + px, top + py, color, ((t[3] ?? 0) / 255) * a * open2);
        }
    }
  }
}

const [NOON, DAWN, DUSK, NIGHT] = ["0.5", "0.25", "0.75", "0"];
const green = (w: number, h: number): Canvas => {
  const c = new Canvas(w, h);
  for (let i = 0; i < c.px.length; i += 4) c.px.set([70, 84, 62, 255], i);
  return c;
};
async function save(name: string, c: Canvas): Promise<void> {
  mkdirSync(join(ROOT, "dist", "sheets"), { recursive: true });
  await Bun.write(join(ROOT, "dist", "sheets", `${name}.png`), encodePng(c.w, c.h, c.px));
}

/** Neighbors on flights of the game, with the sharpest changes: snow, forest, desert, sea and night. */
const JOINS = [
  ["ironforge", "thelsamar"],
  ["ironforge", "southshore"],
  ["everlook", "talrendis"],
  ["everlook", "orgrimmar"],
  ["everlook", "moonglade"],
  ["ratchet", "theramore"],
  ["gadgetzan", "theramore"],
  ["thalanaar", "theramore"],
  ["orgrimmar", "splintertree"],
  ["sentinel-hill", "stormwind"],
  ["stormwind", "darkshire"],
  ["darkshire", "sentinel-hill"],
  ["darkshire", "booty-bay"],
  ["darkshire", "nethergarde"],
  ["undercity", "sepulcher"],
  ["undercity", "tarren-mill"],
  ["undercity", "hammerfall"],
  ["cenarion-hold", "marshals-refuge"],
  ["gadgetzan", "feathermoon"],
  ["thorium-point", "ironforge"],
  ["lakeshire", "morgans-vigil"],
  ["bloodvenom", "everlook"],
  ["rutheran", "auberdine"],
  ["kargath", "stonard"],
  ["chillwind", "aerie-peak"],
  ["ironforge", "rogmar"],
  ["darkshire", "farholde"],
] as const;

async function places(): Promise<void> {
  const all = [...new Bun.Glob("*.blp").scanSync(join(ROOT, "addons/LustrePostcards/Textures"))]
    .map((name) => name.slice(0, -4))
    .sort();
  for (let sheet = 0; sheet * 15 < all.length; sheet++) {
    const c = green(3 * 530, 5 * 300);
    all.slice(sheet * 15, sheet * 15 + 15).forEach((id, i) => {
      const [x, y] = [10 + (i % 3) * 530, 10 + Math.floor(i / 3) * 300];
      paint(c, x, y, 1.5, [`standard@${id},${id}`, "0", NOON]);
      paint(c, x, y + 195, 1.3, [`small@${id},${id}`, "0", NOON]);
    });
    await save(`flight-places-${sheet + 1}`, c);
  }
}

async function joins(): Promise<void> {
  const c = green(3 * 530, 9 * 200);
  JOINS.forEach((pair, i) => {
    const at = [10 + (i % 3) * 530, 10 + Math.floor(i / 3) * 200] as const;
    paint(c, ...at, 1.5, [`standard@${pair.join(",")}`, "0.5", NOON]);
  });
  await save("flight-joins", c);
}

async function all(bare: string): Promise<void> {
  const c = green(2200, 1850);
  const moments = ["5", "88", "176", "305", "407"];
  moments.forEach((m, i) => {
    paint(c, 30 + i * 430, 30, 1, ["standard", m, NOON]);
  });
  moments.slice(0, 3).forEach((m, i) => {
    paint(c, 30 + i * 720, 200, 2, ["standard", m, NOON]);
  });
  ["240", "380", "unknown"].forEach((m, i) => {
    paint(c, 30 + i * 720, 480, 2, ["standard", m, NOON]);
  });
  [DAWN, DUSK, NIGHT].forEach((hour, i) => {
    paint(c, 30 + i * 720, 760, 2, ["standard", "311", hour, "windrider"]);
  });
  paint(c, 30, 1040, 2, ["large", "176", NOON]);
  paint(c, 30, 1380, 1, ["small", "176", NOON]);
  paint(c, 920, 1040, 2, ["small", "300", NOON]);
  paint(c, 920, 1200, 2, ["small", "20", NOON]);
  // A long name beside the longest words for the time.
  const LONG = ["gryphon", "Stonetalon Peak, Stonetalon Mountains", "Almost there"];
  paint(c, 30, 1540, 2, ["standard", "300", NOON, ...LONG]);
  paint(c, 740, 1540, 1.6, ["large", "300", NOON, ...LONG]);
  paint(c, 1440, 1540, 2, ["small", "300", NOON, ...LONG]);
  await save(`flight-window${bare}`, c);

  // The postcard: as it opens (seconds after touchdown), at rest, by night, and the short one.
  const d = new Canvas(2400, 2300);
  for (let i = 0; i < d.px.length; i += 4) {
    const left = ((i / 4) % d.w) * 2 < d.w;
    d.px.set(left ? [70, 84, 62, 255] : [214, 222, 232, 255], i);
  }
  ["postcard", "runes"].forEach((form, row) => {
    ["0.12", "0.3", "0.45", "0.6", "0.75"].forEach((m, i) => {
      paint(d, 60 + i * 470, 40 + row * 360, 1, ["card", m, NOON, form, "theramore"]);
    });
    ["theramore", "everlook"].forEach((place, i) => {
      paint(d, 60 + i * 1200, 780 + row * 590, 2, ["card", "2", NOON, form, place]);
    });
  });
  paint(d, 860, 1370, 1, ["card", "2", NIGHT, "postcard", "ratchet"]);
  paint(d, 860, 1660, 1, ["card", "2", DUSK, "postcard", "talrendis"]);
  ["standard", "large", "small"].forEach((size, i) => {
    paint(d, 60 + i * 720, 2020, 1.6, ["card", "1", NOON, "short", "theramore", size]);
  });
  await save(`flight-card${bare}`, d);
}

const what = process.argv[2];
if (what === "bare") process.env.NO_PACK = "1";
if (what === "places") await places();
else if (what === "joins") await joins();
else await all(what === "bare" ? "-bare" : "");
