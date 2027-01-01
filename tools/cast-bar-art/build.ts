/**
 * Cuts the photoreal decorations of the cast bar by school from AI-made pictures and films (ADR-0182, ADR-0195).
 *
 *   bun tools/cast-bar-art/build.ts build   writes addons/Lustre/Textures/castbar/ and shipped.json, the hashes the
 *                                           tests compare
 *   bun tools/cast-bar-art/build.ts check   makes them again and compares them with the shipped files
 *
 * The strands (fire, smoke, vine, thread, arc) lie straight and repeat from left to right. SchoolArt.lua bends them
 * round the bar in short pieces. A strand's pictures lie below one another: the frames of a film, or its body and its
 * hot core. LAYOUT has the numbers that SchoolArt.lua shares; scripts/cast-art.test.ts compares them.
 *
 *   fire.png, fire-core.png   512 x 2048, 64 frames of real fire: all of it, and only what is white-hot
 *   lick.png                  512 x 256, four single tongues of the same film, 16 pictures each: a row for each, and
 *                             what is white-hot of them in the lower half
 *   smoke.png                 256 x 1024, 32 frames of real smoke
 *   vine.png                  512 x 64
 *   thread.png, arc.png       512 x 64 and 512 x 128: body above, core below
 *   ice.png                   256 x 64, four crystals and four icicles: their shape above, their light below
 *   leaves.png                256 x 32, eight leaves, stalk down
 *   rime.png                  128 x 64, frost for the front of the bar
 *   runes.png                 256 x 64, eight letters of our Moonscript lit by plasma; their glow below
 *   sparks.png                64 x 32, four single sparks, one below the other, that fly to the right
 *   glint.png                 64 x 16, light along steel
 *   inside.blp                512 x 512, a pattern for the filled part of each school's bar, to add
 *
 * Needs ImageMagick and ffmpeg, so it is not part of `bun run check`. The tests read the shipped files instead.
 * `bun scripts/cast-art-sheet.ts` draws them as the AddOn lays them out.
 */
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodeBlp, encodeBlp } from "../../scripts/blp.ts";
import { G, pen, spline } from "../../scripts/circles/moonscript-script.ts";
import { decodePng, packPng } from "../../scripts/png.ts";
import { clamp01, gauss, mix, mod, smoothstep } from "../../scripts/texture-kit.ts";

const HERE = import.meta.dir;
const SOURCE = join(HERE, "originals");
export const OUT = resolve(HERE, "..", "..", "addons", "Lustre", "Textures", "castbar");
export const SHIPPED = join(HERE, "shipped.json");
/** All files together stay below this. */
export const BUDGET = 2 * 1024 * 1024;

/** The pictures of each strand, one below the other, and how high one is, in texels. */
export const LAYOUT = {
  fire: { rows: 64, tall: 32 },
  smoke: { rows: 32, tall: 32 },
  vine: { rows: 1, tall: 64 },
  thread: { rows: 2, tall: 32 },
  arc: { rows: 2, tall: 64 },
  /** Single tongues of flame, and the pictures of each. */
  lick: { rows: 4, frames: 16 },
  /** The rows of inside.blp. */
  inside: ["fire", "frost", "arcane", "shadow", "holy", "nature", "lightning", "physical"],
};

const [W, H] = [3061, 1312];
/** Light in one channel, 0 to 1. */
type Gray = { w: number; h: number; px: Float32Array };
type Rgb = { w: number; h: number; px: Uint8Array };

async function run(tool: string, args: string[], input?: Uint8Array): Promise<Uint8Array> {
  const made = Bun.spawn([tool, ...args], {
    stdin: input ?? "ignore",
    stdout: "pipe",
    stderr: "pipe",
  });
  const [out, err, code] = await Promise.all([
    new Response(made.stdout).bytes(),
    new Response(made.stderr).text(),
    made.exited,
  ]);
  if (code !== 0) throw new Error(`${tool} ${args.join(" ")}: ${err}`);
  return out;
}

async function picture(name: string): Promise<Rgb> {
  const px = await run("magick", [join(SOURCE, `${name}.webp`), "-depth", "8", "rgb:-"]);
  return { w: W, h: H, px };
}

const FILM = { w: 1456, h: 624, frames: 97 };
async function film(name: string): Promise<Rgb[]> {
  const raw = await run("ffmpeg", [
    ...["-v", "error", "-i", join(SOURCE, `${name}.mp4`), "-an"],
    ...["-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
  ]);
  const size = FILM.w * FILM.h * 3;
  return Array.from({ length: Math.floor(raw.length / size) }, (_, i) => ({
    w: FILM.w,
    h: FILM.h,
    px: raw.subarray(i * size, (i + 1) * size),
  }));
}

/** One number for each pixel. */
function map(p: Rgb, f: (r: number, g: number, b: number) => number): Gray {
  const px = new Float32Array(p.w * p.h);
  for (let i = 0; i < px.length; i++)
    px[i] = f((p.px[i * 3] ?? 0) / 255, (p.px[i * 3 + 1] ?? 0) / 255, (p.px[i * 3 + 2] ?? 0) / 255);
  return { w: p.w, h: p.h, px };
}
const brightest = (r: number, g: number, b: number): number => Math.max(r, g, b);
const luma = (r: number, g: number, b: number): number => 0.3 * r + 0.59 * g + 0.11 * b;

/** The mean of a box of the picture, with its sides between pixels. The cleanest way to make it smaller. */
function mean(p: Gray, x0: number, x1: number, y0: number, y1: number): number {
  let [sum, all] = [0, 0];
  for (let y = Math.floor(y0); y < y1; y++) {
    if (y < 0 || y >= p.h) continue;
    const high = Math.min(y + 1, y1) - Math.max(y, y0);
    for (let x = Math.floor(x0); x < x1; x++) {
      if (x < 0 || x >= p.w) continue;
      const part = high * (Math.min(x + 1, x1) - Math.max(x, x0));
      sum += part * (p.px[y * p.w + x] ?? 0);
      all += part;
    }
  }
  return all > 0 ? sum / all : 0;
}

/** Gives back the fine edges that making it smaller took. */
function sharpen(p: Gray, by: number, round = true): Gray {
  const px = new Float32Array(p.px.length);
  const at = (x: number, y: number) =>
    p.px[
      Math.max(0, Math.min(p.h - 1, y)) * p.w +
        (round ? mod(x, p.w) : Math.max(0, Math.min(p.w - 1, x)))
    ] ?? 0;
  for (let y = 0; y < p.h; y++)
    for (let x = 0; x < p.w; x++) {
      const here = at(x, y);
      const near =
        (4 * here +
          2 * (at(x - 1, y) + at(x + 1, y) + at(x, y - 1) + at(x, y + 1)) +
          at(x - 1, y - 1) +
          at(x + 1, y - 1) +
          at(x - 1, y + 1) +
          at(x + 1, y + 1)) /
        16;
      px[y * p.w + x] = clamp01(here + by * (here - near));
    }
  return { ...p, px };
}

/** Where a strand runs: the middle row of each column, as smooth as `soft` columns. */
function middle(p: Gray, soft: number): Float32Array {
  const [sum, all] = [new Float32Array(p.w), new Float32Array(p.w)];
  for (let y = 0; y < p.h; y++)
    for (let x = 0; x < p.w; x++) {
      const v = p.px[y * p.w + x] ?? 0;
      const w = v < 0.12 ? 0 : v * v;
      sum[x] = (sum[x] ?? 0) + w * y;
      all[x] = (all[x] ?? 0) + w;
    }
  const out = new Float32Array(p.w);
  for (let x = 0; x < p.w; x++) {
    let [s, a] = [0, 1e-9];
    for (let c = Math.max(0, x - 3 * soft); c <= Math.min(p.w - 1, x + 3 * soft); c++) {
      const g = gauss(c - x, soft);
      s += g * (sum[c] ?? 0);
      a += g * (all[c] ?? 0);
    }
    out[x] = s / a;
  }
  return out;
}

type Cut = {
  /** How many columns of the source make the picture; the next `over` ones run softly into its start. */
  from?: number;
  long: number;
  over: number;
  /** Two stretches of the source instead, one after the other, without what is bad between them. */
  parts?: readonly (readonly [number, number])[];
  /** How many rows above and below the strand's middle. */
  up: number;
  down: number;
  w: number;
  h: number;
  sharp?: number;
};
/** Lays a strand straight, cuts it out, makes it smaller and lets its right end run into its left one. */
function strand(p: Gray, line: Float32Array, c: Cut): Gray {
  const px = new Float32Array(c.w * c.h);
  const from = c.from ?? 0;
  for (let y = 0; y < c.h; y++)
    for (let x = 0; x < c.w; x++) {
      const long = c.parts ? c.parts.reduce((n, [a, b]) => n + b - a - c.over, 0) : c.long;
      const box = (x0: number): number => {
        const x1 = x0 + long / c.w;
        const mid = line[Math.min(p.w - 1, Math.round((x0 + x1) / 2))] ?? 0;
        const step = (c.up + c.down) / c.h;
        return mean(p, x0, x1, mid - c.up + y * step, mid - c.up + (y + 1) * step);
      };
      const at = (x * long) / c.w;
      // Nothing is cut off hard above and below.
      const rim = smoothstep(0, 2.5, y + 0.5) * smoothstep(0, 2.5, c.h - y - 0.5);
      if (c.parts) {
        let [start, sum] = [0, 0];
        for (const [a, b] of c.parts) {
          // Its end lies over the start of the next one, the last one's over that of the first.
          const far = mod(at - start, long);
          if (far < b - a)
            sum += box(a + far) * smoothstep(0, c.over, far) * smoothstep(0, c.over, b - a - far);
          start += b - a - c.over;
        }
        px[y * c.w + x] = rim * sum;
        continue;
      }
      const x0 = from + at;
      const part = smoothstep(0, 1, at / c.over);
      const here = box(x0);
      px[y * c.w + x] = rim * (part >= 1 ? here : mix(box(x0 + c.long), here, part));
    }
  return sharpen({ w: c.w, h: c.h, px }, c.sharp ?? 0.9);
}

/** Softer by so many pixels. Its ends meet. */
function blur(p: Gray, by: number): Gray {
  const far = Math.ceil(by * 2.5);
  const way = (q: Gray, dx: number, dy: number): Gray =>
    change(q, (_, i) => {
      const [x, y] = [i % p.w, Math.floor(i / p.w)];
      let [sum, all] = [0, 0];
      for (let d = -far; d <= far; d++) {
        const row_ = y + d * dy;
        if (row_ < 0 || row_ >= p.h) continue;
        const g = gauss(d, by);
        sum += g * (q.px[row_ * p.w + mod(x + d * dx, p.w)] ?? 0);
        all += g;
      }
      return sum / all;
    });
  return way(way(p, 1, 0), 0, 1);
}

/** Pictures one below the other. */
function stack(list: readonly Gray[]): Gray {
  const first = list[0] as Gray;
  const px = new Float32Array(first.w * first.h * list.length);
  for (const [i, p] of list.entries()) px.set(p.px, i * first.w * first.h);
  return { w: first.w, h: first.h * list.length, px };
}

/** White, or `shade`, as solid as `alpha` says. Steps that nobody sees make the file smaller. */
function save(alpha: Gray, shade?: Gray, step = 6): Uint8Array {
  const px = new Uint8Array(alpha.w * alpha.h * 4);
  for (let i = 0; i < alpha.px.length; i++) {
    const a = Math.round((clamp01(alpha.px[i] ?? 0) * 255) / step) * step;
    const v = shade ? Math.round((clamp01(shade.px[i] ?? 0) * 255) / 4) * 4 : 255;
    px.set(a < 7 ? [255, 255, 255, 0] : [v, v, v, a].map((n) => Math.min(255, n)), i * 4);
  }
  return packPng(alpha.w, alpha.h, px);
}
const change = (p: Gray, f: (v: number, i: number) => number): Gray => ({
  ...p,
  px: p.px.map(f),
});

type Files = [string, Uint8Array][];

/** A loop: what comes after its end is mixed into its start. */
function loop(frames: readonly Gray[], count: number, every: number, over: number): Gray[] {
  const at = (i: number) => frames[i * every] as Gray;
  return Array.from({ length: count }, (_, i) =>
    i >= over
      ? at(i)
      : change(at(i), (v, k) =>
          mix(at(i + count).px[k] ?? 0, v, smoothstep(0, 1, (i + 0.5) / over)),
        ),
  );
}

/** The mean of some frames, to find the strand's way: it stays in its place. */
function still(frames: readonly Gray[]): Gray {
  const first = frames[0] as Gray;
  const px = new Float32Array(first.px.length);
  for (const f of frames) for (let i = 0; i < px.length; i++) px[i] = (px[i] ?? 0) + (f.px[i] ?? 0);
  return { ...first, px: px.map((v) => v / frames.length) };
}

async function fire(): Promise<Files> {
  const all = await film("fire");
  const body = all.map((f) => map(f, brightest));
  const line = middle(still(body.filter((_, i) => i % 8 === 0)), 46);
  // Between the two stretches the film has a ragged knot that never moves.
  const cut: Cut = {
    ...{ long: 0, over: 90, up: 56, down: 30, w: 512, h: LAYOUT.fire.tall },
    parts: [
      [0, 622],
      [712, 1450],
    ],
  };
  const { rows } = LAYOUT.fire;
  const low = loop(
    body.map((f) => strand(f, line, cut)),
    rows,
    1,
    20,
  );
  // Green is what yellow and white have and red has not: how hot it is.
  const hot = loop(
    all.map((f) =>
      strand(
        map(f, (_r, g) => g),
        line,
        cut,
      ),
    ),
    rows,
    1,
    20,
  );
  return [
    ["fire.png", save(change(stack(low), (v) => clamp01((v - 0.06) * 1.06) ** 1.25))],
    ["fire-core.png", save(change(stack(hot), (v) => clamp01((v - 0.3) / 0.55) ** 1.35))],
    ["lick.png", licks(all, line)],
  ];
}

/** Where a tongue rises out of the flames of the film, in which pictures, and how far it drifts in each. */
const TONGUES = [
  { first: 8, last: 33, x: 590, drift: -4.2 },
  { first: 36, last: 58, x: 1122, drift: -4.6 },
  { first: 39, last: 55, x: 414, drift: -3.5 },
  { first: 44, last: 65, x: 1236, drift: -3.6 },
];
const TONGUE = { up: 92, down: 6, half: 49 };
/**
 * Single tongues, each followed from its birth until it has burnt out. Their foot is at the foot of the cell. Each
 * stands by itself: it comes to a point at its foot, where the other flames of the film would give it a broad sole.
 */
function licks(all: readonly Rgb[], line: Float32Array): Uint8Array {
  const { rows, frames } = LAYOUT.lick;
  const size = 32;
  const when = (t: (typeof TONGUES)[number], n: number) => mix(t.first, t.last, n / (frames - 1));
  /** How far its stem is from where the drift has it, for each picture. */
  const stems = TONGUES.map((t) => {
    const far = Array.from({ length: frames }, (_, n) => {
      const now = when(t, n);
      const p = map(all[Math.round(now)] as Rgb, brightest);
      const mid = t.x + (now - t.first) * t.drift;
      const foot = line[Math.round(mid)] ?? 0;
      let [sum, weight] = [0, 1];
      for (let y = Math.round(foot - 48); y < foot - 20; y++)
        for (let d = -30; d <= 30; d++) {
          const v = (p.px[y * p.w + Math.round(mid + d)] ?? 0) ** 3;
          sum += v * d;
          weight += v;
        }
      return sum / weight;
    });
    return far.map((_, n) => {
      let [sum, weight] = [0, 0];
      for (const [i, d] of far.entries()) {
        sum += d * gauss(i - n, 2);
        weight += gauss(i - n, 2);
      }
      return sum / weight;
    });
  });
  const make = (light: (r: number, g: number, b: number) => number): Gray => {
    const px = new Float32Array(frames * size * rows * size);
    for (const [row_, t] of TONGUES.entries())
      for (let n = 0; n < frames; n++) {
        const now = when(t, n);
        const p = map(all[Math.round(now)] as Rgb, light);
        const mid = t.x + (now - t.first) * t.drift + (stems[row_]?.[n] ?? 0);
        const foot = line[Math.round(mid)] ?? 0;
        const [dx, dy] = [(2 * TONGUE.half) / size, (TONGUE.up + TONGUE.down) / size];
        for (let y = 0; y < size; y++)
          for (let x = 0; x < size; x++) {
            const [x0, y0] = [mid - TONGUE.half + x * dx, foot - TONGUE.up + y * dy];
            const high = 1 - (y + 0.5) / size;
            const side = Math.abs((x + 0.5) / size - 0.5) * 2;
            const wide = mix(0.2, 1, smoothstep(0.02, 0.5, high));
            const alone = smoothstep(1, 0.4, side / wide);
            const rim = smoothstep(0, 3, y + 0.5) * smoothstep(0, 0.1, high);
            px[(row_ * size + y) * frames * size + n * size + x] =
              mean(p, x0, x0 + dx, y0, y0 + dy) * alone * rim;
          }
      }
    return sharpen({ w: frames * size, h: rows * size, px }, 0.5, false);
  };
  // Red alone is full nearly everywhere in a flame, and would leave a flat shape without its folds.
  const low = change(
    make((r, g, b) => 0.5 * brightest(r, g, b) + 0.5 * luma(r, g, b)),
    (v) => clamp01((v - 0.05) * 1.15) ** 1.35,
  );
  const hot = change(
    make((_r, g) => g),
    (v) => 0.9 * clamp01((v - 0.42) / 0.55) ** 1.3,
  );
  return save(stack([low, hot]));
}

async function smoke(): Promise<Files> {
  const all = (await film("smoke")).map((f) => map(f, luma));
  const line = middle(still(all.filter((_, i) => i % 8 === 0)), 60);
  const cut: Cut = {
    from: 190,
    long: 1060,
    over: 200,
    up: 82,
    down: 66,
    w: 256,
    h: LAYOUT.smoke.tall,
  };
  // Its threads are finer than a pixel of the bar. So it gets a soft body, and its folds lie bright on that.
  const cells = all.map((f) => {
    const fine = strand(f, line, { ...cut, sharp: 0 });
    const body = blur(fine, 2.6);
    const near = blur(fine, 0.6);
    return change(near, (v, i) => 0.5 * v + 1.15 * (body.px[i] ?? 0));
  });
  const made = loop(cells, LAYOUT.smoke.rows, 2, 14);
  return [["smoke.png", save(change(stack(made), (v) => smoothstep(0.03, 0.36, v)))]];
}

async function thread(): Promise<Files> {
  const p = await picture("thread");
  const body = map(p, brightest);
  const line = middle(body, 24);
  const cut: Cut = { long: 2660, over: 380, up: 78, down: 78, w: 512, h: LAYOUT.thread.tall };
  const low = change(strand(body, line, cut), (v) => clamp01((v - 0.07) * 1.5) ** 0.85);
  const hot = change(
    strand(
      map(p, (_r, g) => g),
      line,
      cut,
    ),
    (v) => clamp01((v - 0.28) * 2.4),
  );
  return [["thread.png", save(stack([low, hot]))]];
}

async function arc(): Promise<Files> {
  const p = await picture("arc");
  const body = map(p, brightest);
  const line = middle(body, 130);
  const cut: Cut = { long: 2700, over: 340, up: 165, down: 165, w: 512, h: LAYOUT.arc.tall };
  const fine = strand(body, line, cut);
  // The air round it glows, which the picture shows only a little of.
  const low = change(fine, (v, i) => {
    let [sum, all] = [0, 0];
    for (let y = -5; y <= 5; y++)
      for (let x = -5; x <= 5; x++) {
        const row_ = Math.floor(i / fine.w) + y;
        if (row_ < 0 || row_ >= fine.h) continue;
        const g = gauss(Math.hypot(x, y), 2.1);
        sum += g * (fine.px[row_ * fine.w + mod((i % fine.w) + x, fine.w)] ?? 0);
        all += g;
      }
    return clamp01(Math.max(clamp01((v - 0.03) * 2.6) ** 0.8, (sum / all) * 1.5));
  });
  const hot = change(
    strand(
      map(p, (_r, g) => g),
      line,
      cut,
    ),
    (v) => clamp01((v - 0.12) * 2.6),
  );
  return [["arc.png", save(stack([low, hot]))]];
}

async function vine(): Promise<Files> {
  const p = await picture("vine");
  // Its own light and shade is the picture; how solid it is, is only where it is not black.
  const solid = map(p, (r, g, b) => smoothstep(0.05, 0.16, Math.max(r, g, b)));
  const shade = map(p, (r, g, b) => luma(r, g, b) * smoothstep(0.05, 0.16, Math.max(r, g, b)));
  const line = middle(solid, 60);
  const cut: Cut = { long: 2760, over: 290, up: 172, down: 172, w: 512, h: LAYOUT.vine.tall };
  const a = strand(solid, line, { ...cut, sharp: 0.5 });
  const s = strand(shade, line, { ...cut, sharp: 0.5 });
  return [
    [
      "vine.png",
      save(
        a,
        change(a, (v, i) => clamp01(((s.px[i] ?? 0) / Math.max(v, 0.06)) * 1.55)),
      ),
    ],
  ];
}

/** Things in a row, each from its own place. */
type Place = { x: number; y: number; w: number; turn?: number };
function row(
  solid: Gray,
  shade: Gray,
  places: readonly Place[],
  size: number,
  crisp: number,
): { a: Gray; s: Gray } {
  const w = size * places.length;
  const [a, s] = [new Float32Array(w * size), new Float32Array(w * size)];
  const sub = 10;
  for (const [n, at] of places.entries()) {
    const [c, d] = [Math.cos(at.turn ?? 0), Math.sin(at.turn ?? 0)];
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        let [all, lit] = [0, 0];
        for (let j = 0; j < sub; j++)
          for (let i = 0; i < sub; i++) {
            const u = ((x + (i + 0.5) / sub) / size - 0.5) * at.w;
            const v = ((y + (j + 0.5) / sub) / size - 0.5) * at.w;
            const [px, py] = [Math.round(at.x + u * c - v * d), Math.round(at.y + u * d + v * c)];
            if (px < 0 || py < 0 || px >= solid.w || py >= solid.h) continue;
            // A neighbor looks in at the corners of a turned cell.
            if (at.turn !== undefined && Math.hypot(u, v) > at.w * 0.53) continue;
            all += solid.px[py * solid.w + px] ?? 0;
            lit += shade.px[py * solid.w + px] ?? 0;
          }
        a[y * w + n * size + x] = all / sub ** 2;
        s[y * w + n * size + x] = lit / sub ** 2;
      }
  }
  const [A, S] = [
    sharpen({ w, h: size, px: a }, crisp / 2, false),
    sharpen({ w, h: size, px: s }, crisp, false),
  ];
  return { a: A, s: change(A, (v, i) => (S.px[i] ?? 0) / Math.max(v, 0.06)) };
}

/** The places of the things in ice.webp and leaves.webp, in pixels of the source. */
const ICE: Place[] = [
  // The crystals without the many small ones at their foot: a few large blades each.
  { x: 378, y: 262, w: 330 },
  { x: 1912, y: 262, w: 336 },
  { x: 2700, y: 236, w: 268 },
  { x: 1214, y: 232, w: 262 },
  ...[392, 1146, 1916, 2676].map((x) => ({ x: x - 6, y: 1016, w: 416 })),
];
/** Each leaf from the end of its stalk to its tip. */
const LEAVES = [
  [230, 228, 682, 588],
  [904, 226, 1420, 562],
  [1690, 560, 2098, 150],
  [2850, 182, 2352, 566],
  [232, 738, 700, 1164],
  [990, 1160, 1356, 724],
  [2150, 760, 1664, 1160],
  [2834, 1110, 2386, 728],
].map(([x0 = 0, y0 = 0, x1 = 0, y1 = 0]): Place => {
  const long = Math.hypot(x1 - x0, y1 - y0);
  return {
    x: (x0 + x1) / 2,
    y: (y0 + y1) / 2,
    w: long * 1.06,
    turn: Math.atan2(y1 - y0, x1 - x0) + Math.PI / 2,
  };
});

async function things(): Promise<Files> {
  const ice = await picture("ice");
  const lit = map(ice, luma);
  // Clear ice is dark where one looks through it. It is still there: what light lies round a pixel makes it solid.
  const small = await run(
    "magick",
    [
      ...["-size", `${W}x${H}`, "-depth", "8", "gray:-", "-threshold", "9%"],
      ...["-morphology", "Close", "Disk:9", "-blur", "0x2", "-depth", "8", "gray:-"],
    ],
    new Uint8Array(lit.px.map((v) => v * 255)),
  );
  const shape: Gray = { w: W, h: H, px: Float32Array.from(small, (v) => v / 255) };
  const solid = change(shape, (v, i) => v * (0.72 + 0.28 * smoothstep(0.05, 0.5, lit.px[i] ?? 0)));
  const cold = row(
    solid,
    change(solid, (v, i) => v * clamp01((lit.px[i] ?? 0) * 1.15)),
    ICE,
    32,
    0.2,
  );
  // Where they grow out of the bar they melt into it: crystals at their foot, icicles at their root.
  const rooted = (_v: number, i: number): number => {
    const y = (Math.floor(i / 256) + 0.5) / 32;
    return i % 256 < 128 ? smoothstep(1, 0.8, y) : smoothstep(0, 0.16, y);
  };
  cold.a = change(cold.a, (v, i) => v * rooted(v, i));
  // The light on it is a picture of its own, so that its shadows take the deep color and not black. Never so bright at
  // the foot that the facets go.
  const shine = change(
    cold.a,
    (v, i) => v * Math.min(0.8, smoothstep(0.24, 0.9, cold.s.px[i] ?? 0)),
  );
  const green = await picture("leaves");
  const flat = map(green, (r, g, b) => smoothstep(0.06, 0.17, Math.max(r, g, b)));
  const veins = map(green, luma);
  const leaf = row(
    flat,
    change(flat, (v, i) => v * clamp01((veins.px[i] ?? 0) * 1.9)),
    LEAVES,
    32,
    0.8,
  );
  return [
    ["ice.png", save(stack([cold.a, shine]))],
    ["leaves.png", save(leaf.a, leaf.s)],
  ];
}

async function rime(): Promise<Files> {
  const p = map(await picture("cracks"), luma);
  const px = new Float32Array(128 * 64);
  for (let y = 0; y < 64; y++)
    for (let x = 0; x < 128; x++) {
      const [x0, y0] = [820 + x * 3.4, 60 + y * 6.4];
      const v = mean(p, x0, x0 + 3.4, y0, y0 + 6.4);
      // Strong at the end of the bar, at its left, and soon gone; more of it along the edges than where the words are.
      const edge = Math.abs((y + 0.5) / 32 - 1);
      const far = (x + 0.5) / 128;
      px[y * 128 + x] =
        smoothstep(0.16, 0.56, v) * mix(0.5, 1, edge ** 1.5) * smoothstep(1, 0, far) ** 1.2;
    }
  return [["rime.png", save(blur({ w: 128, h: 64, px }, 0.8))]];
}

/** Letters that branch: a plain curl is a comma at real size. */
const LETTERS = "DAEublBT";
async function runes(): Promise<Files> {
  const size = 32;
  const p = map(await picture("plasma"), brightest);
  const line = middle(p, 50);
  const silk = strand(p, line, {
    ...{ long: 1100, over: 120, up: 60, down: 60, w: 256, h: size, sharp: 1.2 },
  });
  const ink = new Float32Array(256 * size);
  const glow = new Float32Array(256 * size);
  for (const [n, letter] of [...LETTERS].entries()) {
    const glyph = G[letter];
    if (!glyph) throw new Error(`no letter ${letter}`);
    const lines = glyph.s.map((s) => pen(spline(s), 0.15, 0.33));
    const all = lines.flat();
    const [x0, x1] = [Math.min(...all.map((q) => q[0])), Math.max(...all.map((q) => q[0]))];
    const [y0, y1] = [Math.min(...all.map((q) => q[1])), Math.max(...all.map((q) => q[1]))];
    const k = (size - 9) / Math.max(x1 - x0, y1 - y0);
    for (let y = 0; y < size; y++)
      for (let x = 0; x < size; x++) {
        const [a, b] = [
          (x + 0.5 - size / 2) / k + (x0 + x1) / 2,
          (size / 2 - y - 0.5) / k + (y0 + y1) / 2,
        ];
        let d = 99;
        for (const line_ of lines)
          for (const [i, q] of line_.entries()) {
            const o = line_[i - 1];
            if (!o) continue;
            const [ux, uy] = [q[0] - o[0], q[1] - o[1]];
            const t = clamp01(((a - o[0]) * ux + (b - o[1]) * uy) / (ux * ux + uy * uy || 1));
            const far = Math.hypot(a - o[0] - t * ux, b - o[1] - t * uy);
            d = Math.min(d, (far - mix(o[2], q[2], t) / 2) * k);
          }
        const i = y * 256 + n * size + x;
        const light = silk.px[i] ?? 0;
        ink[i] = smoothstep(0.7, -0.5, d - 0.95) * mix(0.72, 1, clamp01(light * 2));
        const rim = smoothstep(0, 4, Math.min(x, y, size - 1 - x, size - 1 - y));
        glow[i] =
          rim * (0.62 * gauss(Math.max(0, d), 1.4) + 0.5 * light * gauss(Math.max(0, d), 5));
      }
  }
  return [
    [
      "runes.png",
      save(
        stack([
          { w: 256, h: size, px: ink },
          { w: 256, h: size, px: glow },
        ]),
      ),
    ],
  ];
}

/** Single sparks that no other one crosses, from the tail to the head. */
const STREAKS = [
  [1110, 485, 1637, 398],
  [1212, 927, 1406, 984],
  [662, 844, 1018, 1000],
  [1144, 645, 1974, 650],
] as const;
async function sparks(): Promise<Files> {
  const p = map(await picture("sparks"), brightest);
  const [w, h, sub] = [64, 8, 12];
  const px = new Float32Array(w * h * STREAKS.length);
  for (const [n, [x0, y0, x1, y1]] of STREAKS.entries()) {
    const long = Math.hypot(x1 - x0, y1 - y0);
    const [ux, uy] = [(x1 - x0) / long, (y1 - y0) / long];
    for (let y = 0; y < h; y++)
      for (let x = 0; x < w; x++) {
        let sum = 0;
        for (let j = 0; j < sub; j++)
          for (let i = 0; i < sub; i++) {
            const along = ((x + (i + 0.5) / sub) / w) * long;
            const off = ((y + (j + 0.5) / sub) / h - 0.5) * 22;
            sum +=
              p.px[
                Math.round(y0 + along * uy + off * ux) * p.w +
                  Math.round(x0 + along * ux - off * uy)
              ] ?? 0;
          }
        const far = (x + 0.5) / w;
        px[(n * h + y) * w + x] =
          clamp01((sum / sub ** 2) * 2.6) *
          far ** 1.1 *
          smoothstep(1, 0.94, far) *
          smoothstep(0, 1.5, Math.min(y + 0.5, h - y - 0.5));
      }
  }
  return [["sparks.png", save({ w, h: h * STREAKS.length, px })]];
}

async function light(): Promise<Files> {
  const p = map(await picture("thread"), brightest);
  const line = middle(p, 24);
  const cut: Cut = { from: 500, long: 900, over: 100, up: 60, down: 60, w: 64, h: 16 };
  const streak = strand(p, line, cut);
  const glint = change(
    streak,
    (v, i) => clamp01(v * 2.2 - 0.06) * gauss(((i % 64) - 31.5) / 32, 0.42) ** 1.2,
  );
  return [["glint.png", save(glint)]];
}

/** The inside of one birch leaf, four times as large. */
async function veins(): Promise<Gray> {
  const size = { w: 1760, h: 520 };
  const px = await run("magick", [
    ...[join(SOURCE, "leaves.webp"), "-crop", "440x130+1690+880", "+repage", "-colorspace", "gray"],
    ...["-filter", "Mitchell", "-resize", `${size.w}x${size.h}!`, "-depth", "8", "gray:-"],
  ]);
  return { ...size, px: Float32Array.from(px, (v) => v / 255) };
}

/** The side branches of the arc, where each lies in the source, and where it goes in the pattern, turned or not. */
const BRANCHES = [
  { x: 640, y: 500, w: 200, h: 150, to: [20, 2], flip: false },
  { x: 650, y: 684, w: 190, h: 156, to: [118, 30], flip: true },
  { x: 1220, y: 715, w: 160, h: 160, to: [205, 4], flip: false },
  { x: 2230, y: 520, w: 110, h: 125, to: [286, 34], flip: true },
  { x: 2240, y: 670, w: 170, h: 155, to: [352, 6], flip: false },
  { x: 250, y: 690, w: 90, h: 130, to: [440, 28], flip: true },
] as const;
async function web(): Promise<Gray> {
  const p = map(await picture("arc"), brightest);
  const px = new Float32Array(512 * 64);
  for (const b of BRANCHES)
    for (let y = 0; y < 34; y++)
      for (let x = 0; x < 84; x++) {
        const [dx, dy] = [b.w / 84, b.h / 34];
        const [x0, y0] = [b.x + (b.flip ? 83 - x : x) * dx, b.y + y * dy];
        const v = mean(p, x0, x0 + dx, y0, y0 + dy);
        const rim = smoothstep(0, 12, Math.min(x, 83 - x)) * smoothstep(0, 5, Math.min(y, 33 - y));
        const i = Math.min(63, b.to[1] + y) * 512 + ((b.to[0] + x) % 512);
        px[i] = Math.max(px[i] ?? 0, clamp01((v - 0.02) * 6) * rim);
      }
  return { w: 512, h: 64, px };
}

/** For each school a part of its picture that fills the bar, pale on black. None has the shape of its own strand. */
async function inside(): Promise<Files> {
  const names = ["fire", "cracks", "plasma", "smoke", "thread", "leaves", "arc", "sparks"];
  const from: Record<string, Omit<Cut, "w" | "h">> = {
    fire: { from: 400, long: 900, over: 260, up: 30, down: 30 },
    plasma: { from: 300, long: 1900, over: 300, up: 88, down: 88 },
    smoke: { from: 900, long: 1500, over: 300, up: 84, down: 84 },
    thread: { from: 300, long: 2200, over: 300, up: 60, down: 60 },
    arc: { from: 100, long: 2500, over: 300, up: 130, down: 130 },
    cracks: { from: 1000, long: 1500, over: 260, up: 90, down: 90 },
    leaves: { from: 330, long: 1120, over: 260, up: 110, down: 110 },
    sparks: { from: 640, long: 900, over: 300, up: 90, down: 90 },
  };
  const rows: Gray[] = [];
  for (const name of names) {
    const cut = from[name];
    if (!cut) throw new Error(name);
    const fixed = { cracks: 700, leaves: 260, sparks: 660 }[name];
    const p =
      name === "leaves"
        ? await veins()
        : map(await picture(name), name === "fire" ? (_r, g) => g : luma);
    const line = fixed ? new Float32Array(W).fill(fixed) : middle(p, name === "arc" ? 130 : 50);
    let raw = strand(p, line, { ...cut, w: 512, h: 64, sharp: name === "cracks" ? 0.2 : 1 });
    if (name === "smoke") raw = blur(raw, 5); // fog
    if (name === "thread")
      // Broad light without a thread in it: so soft that only its bright and dark places are left.
      raw = blur(
        strand(map(await picture("cracks"), luma), new Float32Array(W).fill(500), {
          ...{ from: 200, long: 2400, over: 400, up: 260, down: 260, w: 512, h: 64, sharp: 0 },
        }),
        9,
      );
    if (name === "arc") raw = await web();
    if (name === "sparks") raw = await steel();
    // All as strong as one another: the darkest part is none, the brightest is full.
    const all = [...raw.px].sort((a, b) => a - b);
    const [low, high] = [
      all[Math.floor(all.length * 0.35)] ?? 0,
      all[Math.floor(all.length * 0.985)] ?? 1,
    ];
    rows.push(change(raw, (v) => clamp01((v - low) / Math.max(0.02, high - low)) ** 1.1));
  }
  const p = stack(rows);
  const px = new Uint8Array(p.w * p.h * 4).fill(255);
  for (const [i, v] of p.px.entries()) px.fill(Math.round(v * 255), i * 4, i * 4 + 3);
  return [["inside.blp", encodeBlp(p.w, p.h, px)]];
}

/** Brushed steel: a rough picture smeared out far along the bar, so that only short fine hairs are left of it. */
async function steel(): Promise<Gray> {
  const p = map(await picture("cracks"), luma);
  const rough: Gray = { w: 512, h: 64, px: new Float32Array(512 * 64) };
  for (let y = 0; y < 64; y++)
    for (let x = 0; x < 512; x++)
      rough.px[y * 512 + x] = mean(p, x * 5.9, x * 5.9 + 5.9, 200 + y * 9, 205 + y * 9);
  return change(rough, (_, i) => {
    let [sum, all] = [0, 0];
    for (let d = -60; d <= 60; d++) {
      const g = gauss(d, 24);
      sum += g * (rough.px[Math.floor(i / 512) * 512 + mod((i % 512) + d, 512)] ?? 0);
      all += g;
    }
    return sum / all;
  });
}

async function files(): Promise<Files> {
  const lists = await Promise.all([
    ...[fire(), smoke(), thread(), arc(), vine(), things()],
    ...[rime(), runes(), sparks(), light(), inside()],
  ]);
  return lists.flat();
}

export const hash = (bytes: Uint8Array): string =>
  new Bun.CryptoHasher("sha256").update(bytes).digest("hex");

/** The mean difference of two pictures, 0 to 255. Another ImageMagick or ffmpeg may round differently. */
function apart(name: string, a: Uint8Array, b: Uint8Array): number {
  const open = name.endsWith(".blp") ? decodeBlp : decodePng;
  const [p, q] = [open(a).rgba, open(b).rgba];
  if (p.length !== q.length) return 255;
  return p.reduce((sum, v, i) => sum + Math.abs(v - (q[i] ?? 0)), 0) / p.length;
}

if (import.meta.main) {
  const task = process.argv[2];
  if (task !== "build" && task !== "check")
    throw new Error("Usage: bun tools/cast-bar-art/build.ts build | check");
  const made = (await files()).sort(([a], [b]) => (a < b ? -1 : 1));
  const known = new Set(made.map(([name]) => name));
  if (task === "build") {
    mkdirSync(OUT, { recursive: true });
    for (const [name, bytes] of made) writeFileSync(join(OUT, name), bytes);
    const list = Object.fromEntries(made.map(([name, bytes]) => [name, hash(bytes)]));
    writeFileSync(SHIPPED, `${JSON.stringify(list, null, 2)}\n`);
    for (const [name, bytes] of made)
      console.log(`  ${name}  ${(bytes.length / 1024).toFixed(0)} KiB`);
    const size = made.reduce((sum, [, bytes]) => sum + bytes.length, 0);
    console.log(`cast-bar-art build: ${made.length} files, ${(size / 1048576).toFixed(2)} MiB`);
    if (size > BUDGET) throw new Error("cast-bar-art: over the budget");
  } else {
    const wrong = made.filter(([name, bytes]) => {
      const file = join(OUT, name);
      return !existsSync(file) || apart(name, bytes, readFileSync(file)) > 0.5;
    });
    for (const [name] of wrong) console.error(`cast-bar-art: ${name} is not what the sources give`);
    const more = readdirSync(OUT).filter((name) => !known.has(name));
    for (const name of more) console.error(`cast-bar-art: ${name} is made by nothing`);
    if (wrong.length || more.length) process.exit(1);
    console.log("cast-bar-art check: OK");
  }
}
