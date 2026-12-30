/**
 * Cuts the scenes of Lustre's Day and Night from AI-made pictures (ADR-0143).
 *
 *   bun tools/day-arc-art/build.ts build   writes addons/Lustre/Textures/scenes/ and shipped.json, the hashes the
 *                                          tests compare
 *   bun tools/day-arc-art/build.ts check   makes them again and compares them with the shipped files
 *
 * The files:
 *   sky-<night, dawn, day, dusk>.blp   512 x 256, for the arch and the low arc
 *   land-<forest, mountains, desert>.png   512 x 128, the quarter of a scene over its lower edge, clear above
 *   line.blp                           1024 x 64, the whole day from midnight to midnight
 *   ring.blp                           512 x 512, the same bent to a circle: midnight at the bottom, noon at the top
 *   moon.png                           128 x 128
 *
 * Needs ImageMagick (`magick`), so it is not part of `bun run check`. The tests read the shipped files instead.
 */
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp, encodeBlp } from "../../scripts/blp.ts";
import { decodePng, packPng } from "../../scripts/png.ts";
import { clamp01, mix, mod, smoothstep, TAU } from "../../scripts/texture-kit.ts";

const HERE = import.meta.dir;
const SOURCE = join(HERE, "originals");
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "scenes");
export const SHIPPED = join(HERE, "shipped.json");

export const SKIES = ["night", "dawn", "day", "dusk"] as const;
export const LANDS = ["forest", "mountains", "desert"] as const;
type Sky = (typeof SKIES)[number];

/** The originals' size, and the 2 to 1 part of it that is the scene: its lower edge is the scene's. */
const [W, H] = [1344, 756];
const TALL = W / 2;
/** Where the band of the ring and the line begins in a sky, from its top, in pixels: where its colors are strongest. */
const BAND: Record<Sky, number> = { night: 380, dawn: 520, day: 500, dusk: 470 };
/** The ring's edges, as parts of its width. scripts/day-arc-textures.ts cuts it there. */
export const RING = { outer: 0.49, inner: 0.37 };

async function magick(args: string[], input?: Uint8Array): Promise<Uint8Array> {
  const run = Bun.spawn(["magick", ...args], {
    stdin: input ?? "ignore",
    stdout: "pipe",
    stderr: "pipe",
  });
  const [out, err, code] = await Promise.all([
    new Response(run.stdout).bytes(),
    new Response(run.stderr).text(),
    run.exited,
  ]);
  if (code !== 0) throw new Error(`magick ${args.join(" ")}: ${err}`);
  return out;
}
const original = (name: string): string => join(SOURCE, `${name}.webp`);
/** The dawn is pale beside the others. */
const grade = (name: Sky): string[] => (name === "dawn" ? ["-modulate", "98,165,100"] : []);

function opaque(rgb: Uint8Array): Uint8Array {
  const out = new Uint8Array((rgb.length / 3) * 4).fill(255);
  for (let i = 0; i < rgb.length / 3; i++) out.set(rgb.subarray(i * 3, i * 3 + 3), i * 4);
  return out;
}

async function sky(name: Sky): Promise<Uint8Array> {
  const rgb = await magick([
    original(name),
    ...["-crop", `${W}x${TALL}+0+${H - TALL}`, "+repage", ...grade(name)],
    ...["-filter", "Lanczos", "-resize", "512x256!", "-depth", "8", "rgb:-"],
  ]);
  return encodeBlp(512, 256, opaque(rgb));
}

/** Cuts the plain magenta away. What is left at the edge of a tree loses its magenta light too. */
async function land(name: string): Promise<Uint8Array> {
  const [w, h] = [W, W / 4];
  const rgb = await magick([
    ...[original(name), "-crop", `${w}x${h}+0+${H - h}`, "+repage", "-depth", "8", "rgb:-"],
  ]);
  const rgba = new Uint8Array(w * h * 4);
  for (let i = 0; i < w * h; i++) {
    const [r, g, b] = [rgb[i * 3] ?? 0, rgb[i * 3 + 1] ?? 0, rgb[i * 3 + 2] ?? 0];
    const magenta = Math.min(r, b) - g; // 255 for the background, below 0 for leaves, near 0 for rock
    const a = 1 - smoothstep(24, 150, magenta);
    const spill = Math.max(0, magenta);
    rgba.set([r - spill, g, b - spill, Math.round(a * 255)], i * 4);
  }
  // Magick weighs the colors by their alpha as it makes the picture smaller, so no dark or pink line stays.
  const small = await magick(
    [
      ...["-size", `${w}x${h}`, "-depth", "8", "rgba:-", "-filter", "Lanczos"],
      ...["-resize", "512x128!", "-depth", "8", "rgba:-"],
    ],
    rgba,
  );
  for (let i = 0; i < 512 * 128; i++)
    if ((small[i * 4 + 3] ?? 0) === 0) small.fill(0, i * 4, i * 4 + 4);
  return packPng(512, 128, small);
}

async function moon(): Promise<Uint8Array> {
  const size = 128;
  const px = await magick([
    ...[original("moon"), "-fuzz", "12%", "-trim", "+repage", "-filter", "Lanczos"],
    ...["-resize", `${size}x${size}!`, "-depth", "8", "rgb:-"],
  ]);
  const rgba = opaque(px);
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const d = Math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2);
      const a = 1 - smoothstep(size / 2 - 3, size / 2 - 1, d);
      const o = (y * size + x) * 4;
      if (a === 0) rgba.fill(0, o, o + 4);
      else rgba[o + 3] = Math.round(a * 255);
    }
  return packPng(size, size, rgba);
}

type Raw = Record<Sky, Uint8Array>;
/** How much of each sky there is at a part of the day: 0 midnight, 0.25 sunrise, 0.5 noon, 0.75 sunset. */
function shares(p: number): Record<Sky, number> {
  const up = smoothstep(0.17, 0.25, p);
  const high = smoothstep(0.25, 0.34, p);
  const low = smoothstep(0.66, 0.75, p);
  const down = smoothstep(0.75, 0.83, p);
  return { night: 1 - up + down, dawn: up - high, day: high - low, dusk: low - down };
}

/** A color of the day's band. across: 0 at its upper edge, 1 at its lower one; tall = its height in the originals. */
function band(raw: Raw, p: number, across: number, tall: number): [number, number, number] {
  const out: [number, number, number] = [0, 0, 0];
  const share = shares(p);
  for (const name of SKIES) {
    if (share[name] <= 0) continue;
    // Midnight is both ends of the band: the night's picture is cut at noon, where it does not show.
    const x = mod(name === "night" ? p + 0.5 : p, 1) * (W - 1);
    const y = BAND[name] + across * tall;
    const [x0, y0] = [Math.floor(x), Math.min(H - 2, Math.floor(y))];
    const [fx, fy] = [x - x0, clamp01(y - y0)];
    for (let k = 0; k < 3; k++) {
      const at = (i: number, j: number) =>
        raw[name][((y0 + j) * W + Math.min(W - 1, x0 + i)) * 3 + k] ?? 0;
      const v = mix(mix(at(0, 0), at(1, 0), fx), mix(at(0, 1), at(1, 1), fx), fy);
      out[k] = (out[k] ?? 0) + v * share[name];
    }
  }
  return out;
}

function draw(w: number, h: number, at: (x: number, y: number) => number[]): Uint8Array {
  const out = new Uint8Array(w * h * 4).fill(255);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) out.set(at(x + 0.5, y + 0.5).map(Math.round), (y * w + x) * 4);
  return encodeBlp(w, h, out);
}

async function wholeDay(): Promise<[string, Uint8Array][]> {
  const list = await Promise.all(
    SKIES.map((name) => magick([original(name), ...grade(name), "-depth", "8", "rgb:-"])),
  );
  const raw = Object.fromEntries(SKIES.map((name, i) => [name, list[i]])) as Raw;
  const line = draw(1024, 64, (x, y) => band(raw, x / 1024, y / 64, 84));
  const ring = draw(512, 512, (x, y) => {
    const [dx, dy] = [x / 512 - 0.5, y / 512 - 0.5];
    const p = mod(Math.atan2(-dx, dy) / TAU, 1); // 0 below the middle, on over the left
    const across = (RING.outer - Math.hypot(dx, dy)) / (RING.outer - RING.inner);
    return band(raw, p, clamp01(across), 64);
  });
  return [
    ["line.blp", line],
    ["ring.blp", ring],
  ];
}

async function files(): Promise<[string, Uint8Array][]> {
  const one = async (name: string, made: Promise<Uint8Array>): Promise<[string, Uint8Array]> => [
    name,
    await made,
  ];
  const [day, ...rest] = await Promise.all([
    wholeDay(),
    ...SKIES.map((name) => one(`sky-${name}.blp`, sky(name))),
    ...LANDS.map((name) => one(`land-${name}.png`, land(name))),
    one("moon.png", moon()),
  ]);
  return [...day, ...rest];
}

export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

/** The mean difference of two pictures, 0 to 255. Another ImageMagick may round differently. */
function apart(name: string, a: Uint8Array, b: Uint8Array): number {
  const read = name.endsWith(".blp") ? decodeBlp : decodePng;
  const [p, q] = [read(a).rgba, read(b).rgba];
  if (p.length !== q.length) return 255;
  return p.reduce((sum, v, i) => sum + Math.abs(v - (q[i] ?? 0)), 0) / p.length;
}

if (import.meta.main) {
  const task = process.argv[2];
  if (task !== "build" && task !== "check")
    throw new Error("Usage: bun tools/day-arc-art/build.ts build | check");
  const made = (await files()).sort(([a], [b]) => (a < b ? -1 : 1));
  if (task === "build") {
    for (const [name, bytes] of made) writeFileSync(join(OUT, name), bytes);
    const list = Object.fromEntries(made.map(([name, bytes]) => [name, hash(bytes)]));
    writeFileSync(SHIPPED, `${JSON.stringify(list, null, 2)}\n`);
    console.log(`day-arc-art build: ${made.length} files`);
  } else {
    const wrong = made.filter(([name, bytes]) => {
      const file = join(OUT, name);
      return !existsSync(file) || apart(name, bytes, readFileSync(file)) > 0.5;
    });
    for (const [name] of wrong) console.error(`day-arc-art: ${name} is not what the sources give`);
    if (wrong.length) process.exit(1);
    console.log("day-arc-art check: OK");
  }
}
