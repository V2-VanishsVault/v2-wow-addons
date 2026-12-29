#!/usr/bin/env bun
/**
 * Fits the AI-made portrait images to our drawings: from originals/<id>-<shape>.webp to the 15 files
 * addons/Lustre/Textures/ornament-<id>-<shape>-real.png. See README.md.
 *
 *   bun tools/lustre-art/fit.ts check [id...]       fit them and compare every pixel with the shipped files
 *   bun tools/lustre-art/fit.ts <folder> [id...]    fit them into a folder; then
 *                                                   bun scripts/pinned-textures.ts add real <folder>/*.png
 *   bun tools/lustre-art/fit.ts keep <id>-<shape> <picture.png>
 *                                                   store a new 2048 x 2048 original, without its unseen pixels
 *
 * Needs magick (ImageMagick, with WebP) to read the originals, and cwebp for keep. The same input gives the
 * same pixels. Repairs to single pictures are in repair.ts. Coordinates below are in 800ths of the picture,
 * y down: the ring's radius is 180, the middle 400, 400.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { inOpening, type ShapeName } from "../../scripts/ornament-engine.ts";
import { decodePng, packPng } from "../../scripts/png.ts";
import { repair } from "./repair.ts";

const IDS = ["drake", "phoenix", "serpent", "briar", "crystal"] as const;
const SHAPES: readonly ShapeName[] = ["round", "square", "angled"];
type Id = (typeof IDS)[number];
/** The width and height of a shipped picture, and of an original. */
const SIZE = 256;
const ORIGINAL_SIZE = 2048;
const TEXTURES = resolve(import.meta.dir, "..", "..", "addons", "Lustre", "Textures");
const original = (id: Id, shape: ShapeName) =>
  join(import.meta.dir, "originals", `${id}-${shape}.webp`);
const shipped = (id: Id, shape: ShapeName) => `ornament-${id}-${shape}-real.png`;

/** How each picture is lit so it reads at a small size. */
type Tone = {
  gamma: number;
  sat: number;
  contrast: number;
  local: number;
  sharp: number;
  rim: number;
};
const TONE: Record<Id, Tone> = {
  drake: { gamma: 0.85, sat: 1.0, contrast: 1.02, local: 0.08, sharp: 0.12, rim: 0.14 },
  phoenix: { gamma: 0.9, sat: 1.0, contrast: 1.02, local: 0.06, sharp: 0.12, rim: 0 },
  serpent: { gamma: 0.84, sat: 1.1, contrast: 1.04, local: 0.08, sharp: 0.12, rim: 0.12 },
  briar: { gamma: 0.76, sat: 1.06, contrast: 1.08, local: 0.3, sharp: 0.35, rim: 0.12 },
  crystal: { gamma: 1.05, sat: 1.5, contrast: 1.06, local: 0.3, sharp: 0.4, rim: 0 },
};
const clamp = (v: number, a = 0, b = 1) => Math.max(a, Math.min(b, v));
const ramp = (a: number, b: number, x: number) => {
  const t = clamp((x - a) / (b - a));
  return t * t * (3 - 2 * t);
};

/** Small local bends, where a picture strays from our drawing. Returns where to read the source from. */
function bend(id: Id, shape: ShapeName, x: number, y: number): [number, number] {
  let dx = 0,
    dy = 0;
  if (id === "serpent") {
    // The eye moves onto the spot where the threat light burns; the neck behind it is a little shorter.
    const top = 1 - ramp(290, 385, y);
    dx += 51 * top * (1 - clamp((x - 325) / 245));
    if (shape !== "round") {
      // the neck fills out like our drawing's hood, down to the opening
      const deep = shape === "square" ? 31 : 31 - 17 * ramp(430, 550, x);
      const v = y < 243 ? ramp(105, 262, y) / ramp(105, 262, 243) : 1 - ramp(243, 385, y);
      dy += deep * v * ramp(330, 465, x);
    }
  }
  return [x - dx, y - dy];
}

class Img {
  d: Float32Array;
  constructor(
    readonly n: number,
    d?: Float32Array,
  ) {
    this.d = d ?? new Float32Array(n * n * 4);
  } // premultiplied RGBA, 0..1
}
/** A picture's RGBA bytes, straight colors. */
async function read(path: string): Promise<Uint8Array> {
  const magick = Bun.spawn(["magick", path, "-depth", "8", "rgba:-"], { stderr: "inherit" });
  const bytes = new Uint8Array(await new Response(magick.stdout).arrayBuffer());
  if ((await magick.exited) !== 0 || bytes.length !== ORIGINAL_SIZE ** 2 * 4)
    throw new Error(
      `${path}: not a picture of ${ORIGINAL_SIZE} x ${ORIGINAL_SIZE} pixels that magick can read`,
    );
  return bytes;
}
/** Clears what nobody sees: haze under 10 of 255, and every loose speck smaller than 1/2500 of the picture. */
function clean(raw: Uint8Array): Img {
  const n = ORIGINAL_SIZE,
    out = new Img(n),
    seen = new Uint8Array(n * n);
  for (let s = 0; s < n * n; s++) {
    if (seen[s] || raw[s * 4 + 3]! < 10) continue;
    const isle = [s];
    seen[s] = 1;
    for (let k = 0; k < isle.length; k++) {
      const p = isle[k]!,
        x = p % n;
      for (const q of [x ? p - 1 : -1, x < n - 1 ? p + 1 : -1, p - n, p + n])
        if (q >= 0 && q < n * n && !seen[q] && raw[q * 4 + 3]! >= 10) {
          seen[q] = 1;
          isle.push(q);
        }
    }
    if (isle.length < (n * n) / 2500) for (const p of isle) raw[p * 4 + 3] = 0;
  }
  for (let i = 0; i < n * n; i++) {
    if (raw[i * 4 + 3]! < 10) raw.fill(0, i * 4, i * 4 + 4);
    const a = raw[i * 4 + 3]! / 255;
    for (let k = 0; k < 3; k++) out.d[i * 4 + k] = (raw[i * 4 + k]! / 255) * a;
    out.d[i * 4 + 3] = a;
  }
  return out;
}
/** The picture with its bends. */
function warp(im: Img, id: Id, shape: ShapeName): Img {
  if (id !== "serpent") return im;
  const { n, d } = im,
    out = new Img(n),
    s = 800 / n;
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      const [u8, v8] = bend(id, shape, (x + 0.5) * s, (y + 0.5) * s);
      const u = u8 / s - 0.5,
        v = v8 / s - 0.5,
        x0 = Math.floor(u),
        y0 = Math.floor(v),
        fx = u - x0,
        fy = v - y0;
      if (x0 < 0 || y0 < 0 || x0 >= n - 1 || y0 >= n - 1) continue;
      for (let k = 0; k < 4; k++) {
        const at = (i: number, j: number) => d[((y0 + j) * n + x0 + i) * 4 + k]!;
        out.d[(y * n + x) * 4 + k] =
          (at(0, 0) * (1 - fx) + at(1, 0) * fx) * (1 - fy) +
          (at(0, 1) * (1 - fx) + at(1, 1) * fx) * fy;
      }
    }
  return out;
}
/** Resamples with a Lanczos window (premultiplied, so no color leaks from clear pixels). */
function resize(im: Img, m: number): Img {
  if (m === im.n) return im;
  const { n } = im,
    r = n / m,
    L = 2.5;
  const sinc = (x: number) => (Math.abs(x) < 1e-6 ? 1 : Math.sin(Math.PI * x) / (Math.PI * x));
  const w: [number, number[]][] = [];
  for (let i = 0; i < m; i++) {
    const c = (i + 0.5) * r - 0.5,
      a = Math.max(0, Math.ceil(c - L * r)),
      b = Math.min(n - 1, Math.floor(c + L * r)),
      k: number[] = [];
    for (let j = a; j <= b; j++) {
      const t = (j - c) / r;
      k.push(sinc(t) * sinc(t / L));
    }
    const s = k.reduce((p, q) => p + q, 0);
    w.push([a, k.map((q) => q / s)]);
  }
  const tmp = new Float32Array(m * n * 4),
    out = new Img(m);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < m; x++) {
      const [a, k] = w[x]!;
      for (let c = 0; c < 4; c++) {
        let s = 0;
        for (let j = 0; j < k.length; j++) s += k[j]! * im.d[(y * n + a + j) * 4 + c]!;
        tmp[(y * m + x) * 4 + c] = s;
      }
    }
  for (let y = 0; y < m; y++) {
    const [a, k] = w[y]!;
    for (let x = 0; x < m; x++)
      for (let c = 0; c < 4; c++) {
        let s = 0;
        for (let j = 0; j < k.length; j++) s += k[j]! * tmp[((a + j) * m + x) * 4 + c]!;
        out.d[(y * m + x) * 4 + c] = s;
      }
  }
  for (let i = 0; i < m * m; i++) {
    const a = clamp(out.d[i * 4 + 3]!);
    out.d[i * 4 + 3] = a;
    for (let c = 0; c < 3; c++) out.d[i * 4 + c] = clamp(out.d[i * 4 + c]!, 0, a);
  }
  return out;
}
/** A Gaussian blur; nothing outside the picture. */
function blur(src: Float32Array, n: number, sigma: number): Float32Array {
  const r = Math.ceil(sigma * 2.6),
    k: number[] = [];
  let s = 0;
  for (let i = -r; i <= r; i++) {
    const g = Math.exp(-(i * i) / (2 * sigma * sigma));
    k.push(g);
    s += g;
  }
  const t = new Float32Array(n * n),
    o = new Float32Array(n * n);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      let v = 0;
      for (let i = -r; i <= r; i++) {
        const q = x + i;
        if (q >= 0 && q < n) v += k[i + r]! * src[y * n + q]!;
      }
      t[y * n + x] = v / s;
    }
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      let v = 0;
      for (let i = -r; i <= r; i++) {
        const q = y + i;
        if (q >= 0 && q < n) v += k[i + r]! * t[q * n + x]!;
      }
      o[y * n + x] = v / s;
    }
  return o;
}
/** Straight colors, with the color of the nearest solid pixel spread under soft and clear ones. */
function spread(im: Img, solid: number, far: number): { rgb: Float32Array; a: Float32Array } {
  const { n, d } = im,
    rgb = new Float32Array(n * n * 3),
    a = new Float32Array(n * n),
    done = new Uint8Array(n * n);
  const mean = [0, 0, 0];
  let w = 0,
    front: number[] = [];
  for (let i = 0; i < n * n; i++) {
    a[i] = d[i * 4 + 3]!;
    if (a[i]! > 0.004)
      for (let k = 0; k < 3; k++) rgb[i * 3 + k] = Math.min(1, d[i * 4 + k]! / a[i]!);
    if (a[i]! >= solid) {
      done[i] = 1;
      w++;
      for (let k = 0; k < 3; k++) mean[k]! += rgb[i * 3 + k]!;
    }
  }
  for (let i = 0; i < n * n; i++) if (done[i]) front.push(i);
  for (let step = 0; step < far && front.length; step++) {
    const sum = new Map<number, number[]>();
    for (const p of front) {
      const x = p % n;
      for (let j = -1; j <= 1; j++)
        for (let i = -1; i <= 1; i++) {
          const q = p + j * n + i;
          if (x + i < 0 || x + i >= n || q < 0 || q >= n * n || done[q]) continue;
          const s = sum.get(q) ?? [0, 0, 0, 0],
            g = i && j ? 0.7 : 1;
          for (let k = 0; k < 3; k++) s[k]! += rgb[p * 3 + k]! * g;
          s[3]! += g;
          sum.set(q, s);
        }
    }
    front = [];
    for (const [q, s] of sum) {
      done[q] = 1;
      for (let k = 0; k < 3; k++) rgb[q * 3 + k] = s[k]! / s[3]!;
      front.push(q);
    }
  }
  for (let i = 0; i < n * n; i++)
    if (!done[i]) for (let k = 0; k < 3; k++) rgb[i * 3 + k] = mean[k]! / w; // one flat color far away packs small
  return { rgb, a };
}
/** Tone, local contrast, a rim of light at the top edge, and color strength. */
function light(im: Img, id: Id): Img {
  const { n } = im,
    t = TONE[id],
    _s = 800 / n;
  const { rgb, a } = spread(im, 0.96, 6);
  const lum = new Float32Array(n * n);
  for (let i = 0; i < n * n; i++)
    lum[i] = rgb[i * 3]! * 0.3 + rgb[i * 3 + 1]! * 0.59 + rgb[i * 3 + 2]! * 0.11;
  const la = new Float32Array(n * n);
  for (let i = 0; i < n * n; i++) la[i] = lum[i]! * a[i]!;
  const wide = blur(la, n, n / 64),
    wa = blur(a, n, n / 64),
    soft = blur(a, n, n / 170);
  const out = new Img(n);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      const i = y * n + x;
      if (a[i]! <= 0) continue;
      const c = [rgb[i * 3]!, rgb[i * 3 + 1]!, rgb[i * 3 + 2]!];
      const l = Math.max(1e-4, c[0]! * 0.3 + c[1]! * 0.59 + c[2]! * 0.11);
      const around = wide[i]! / Math.max(0.02, wa[i]!);
      let L = clamp(l + (l - around) * t.local) ** t.gamma;
      L = clamp(0.5 + (L - 0.5) * t.contrast);
      L = L < 0.85 ? L : 0.85 + 0.15 * (1 - Math.exp(-(L - 0.85) / 0.15)); // highlights roll off, never clip flat
      if (t.rim) {
        const gx = soft[y * n + Math.min(n - 1, x + 1)]! - soft[y * n + Math.max(0, x - 1)]!,
          gy = soft[Math.min(n - 1, y + 1) * n + x]! - soft[Math.max(0, y - 1) * n + x]!;
        const g = Math.hypot(gx, gy) || 1,
          edge = 1 - ramp(0.55, 0.93, soft[i]!),
          face = clamp((gy * 0.9 + gx * 0.3) / g + 0.35, 0, 1);
        L = L + (1 - L) * t.rim * edge * face * (0.35 + 0.65 * clamp(l * 2.2));
      }
      const q = L / l;
      for (let k = 0; k < 3; k++) {
        const v = c[k]! * q;
        out.d[i * 4 + k] = clamp(L + (v - L) * t.sat) * a[i]!;
      }
      out.d[i * 4 + 3] = a[i]!;
    }
  return out;
}
/** Nothing over the portrait: cut where our drawings are cut, just inside the ring's outer edge. */
function cut(im: Img, shape: ShapeName) {
  const { n, d } = im,
    c = n / 2,
    R = 0.45 * c;
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      let q = 0;
      for (let j = 0; j < 4; j++)
        for (let i = 0; i < 4; i++)
          q += inOpening(shape, (x + (i + 0.5) / 4 - c) / R, -(y + (j + 0.5) / 4 - c) / R) ? 0 : 1;
      if (q < 16) for (let k = 0; k < 4; k++) d[(y * n + x) * 4 + k]! *= q / 16;
    }
}
/** One picture, fitted: SIZE x SIZE RGBA. */
async function fit(id: Id, shape: ShapeName): Promise<Uint8Array> {
  const pic = clean(await read(original(id, shape)));
  repair(pic, id, shape);
  let im = resize(warp(pic, id, shape), 1024);
  im = light(im, id);
  cut(im, shape);
  im = resize(im, SIZE);
  // Sharpen the straight colors, never the outline, so no halo can appear at it.
  const size = SIZE,
    { rgb, a } = spread(im, 0.9, 16),
    t = TONE[id],
    out = new Uint8Array(size * size * 4);
  for (let k = 0; k < 3; k++) {
    const c = new Float32Array(size * size);
    for (let i = 0; i < c.length; i++) c[i] = rgb[i * 3 + k]!;
    const b = blur(c, size, (0.7 * size) / 256);
    for (let i = 0; i < c.length; i++) {
      const v = a[i]! > 0.02 ? c[i]! + (c[i]! - b[i]!) * t.sharp : c[i]!;
      out[i * 4 + k] = clamp(Math.round((v * 255) / 2) * 2, 0, 255);
    }
  }
  for (let i = 0; i < a.length; i++)
    out[i * 4 + 3] = a[i]! < 0.02 ? 0 : a[i]! > 0.985 ? 255 : Math.round(a[i]! * 255);
  return out;
}

/** Fits one picture in a worker: this file, started again. */
function inWorker(id: Id, shape: ShapeName): Promise<Uint8Array> {
  return new Promise((done, fail) => {
    const worker = new Worker(import.meta.url);
    worker.onmessage = (event: MessageEvent<Uint8Array>) => {
      worker.terminate();
      done(event.data);
    };
    worker.onerror = (event) => fail(new Error(`${id}-${shape}: ${event.message}`));
    worker.postMessage([id, shape]);
  });
}

/** Stores an original without the pixels nobody sees and without metadata. Every other pixel stays as it is. */
async function keep(name: string, picture: string): Promise<void> {
  const raw = await read(picture);
  clean(raw);
  const header = `P7\nWIDTH ${ORIGINAL_SIZE}\nHEIGHT ${ORIGINAL_SIZE}\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n`;
  const file = join(import.meta.dir, "originals", `${name}.webp`);
  const cwebp = Bun.spawn(
    ["cwebp", "-quiet", "-lossless", "-z", "9", "-metadata", "none", "-o", file, "--", "-"],
    {
      stdin: new Blob([header, raw]),
      stderr: "inherit",
    },
  );
  if ((await cwebp.exited) !== 0) throw new Error(`cwebp could not write ${file}`);
  console.log(`lustre-art: kept ${file}`);
}

async function main(args: string[]): Promise<number> {
  const [where, ...rest] = args;
  const names = IDS.flatMap((id) => SHAPES.map((shape) => `${id}-${shape}`));
  if (where === "keep" && rest.length === 2 && names.includes(rest[0]!)) {
    await keep(rest[0]!, rest[1]!);
    return 0;
  }
  const ids = rest.length > 0 ? IDS.filter((id) => rest.includes(id)) : IDS;
  if (!where || where === "keep" || rest.some((id) => !(IDS as readonly string[]).includes(id))) {
    console.error(
      "usage: bun tools/lustre-art/fit.ts check | <folder> [id...], or keep <id>-<shape> <picture.png>",
    );
    console.error(`ids: ${IDS.join(", ")}; shapes: ${SHAPES.join(", ")}`);
    return 1;
  }
  const jobs = ids.flatMap((id) => SHAPES.map((shape) => ({ id, shape })));
  const count = jobs.length;
  let problems = 0;
  if (where !== "check") mkdirSync(where, { recursive: true });
  const next = async (): Promise<void> => {
    for (let job = jobs.shift(); job; job = jobs.shift()) {
      const px = await inWorker(job.id, job.shape),
        name = shipped(job.id, job.shape);
      if (where !== "check") writeFileSync(join(where, name), packPng(SIZE, SIZE, px));
      else if (
        Buffer.compare(decodePng(new Uint8Array(readFileSync(join(TEXTURES, name)))).rgba, px) !== 0
      ) {
        console.error(`${name}: the fitting gives other pixels than the shipped file`);
        problems++;
      }
    }
  };
  await Promise.all(Array.from({ length: 5 }, next)); // five at a time: each needs about 300 MB
  if (problems > 0) return 1;
  console.log(
    where === "check"
      ? `lustre-art check: OK (${count} pictures)`
      : `lustre-art: ${count} pictures in ${where}`,
  );
  return 0;
}

if (!Bun.isMainThread)
  self.onmessage = async (event: MessageEvent<[Id, ShapeName]>) =>
    postMessage(await fit(...event.data));
else if (import.meta.main) process.exitCode = await main(process.argv.slice(2));
