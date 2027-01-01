/**
 * Writes and reads BLP2 pictures with DXT1 colors, the game's own compressed format (ADR-0141). Only what we ship:
 * no transparency, no smaller copies (mipmaps), sides that are powers of two.
 *
 * DXT1 keeps each block of 4 x 4 pixels as two colors of 16 bits and, for each pixel, 2 bits that pick one of the two
 * or one of the two steps between them. So a picture takes half a byte for each pixel, on disk and in the game's
 * memory, and the game's graphics card reads it as it is.
 *
 * The file: a header of 148 bytes, 1,024 bytes for a color table that DXT leaves empty, then the blocks.
 */

const HEADER = 148;
const START = HEADER + 1024;

type Rgb = [number, number, number];

const isPower = (n: number): boolean => n >= 4 && (n & (n - 1)) === 0;
const to565 = (c: Rgb): number => {
  const part = (v: number, most: number) =>
    Math.max(0, Math.min(most, Math.round((v * most) / 255)));
  return (part(c[0], 31) << 11) | (part(c[1], 63) << 5) | part(c[2], 31);
};
const from565 = (v: number): Rgb => {
  const [r, g, b] = [(v >> 11) & 31, (v >> 5) & 63, v & 31];
  return [(r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2)];
};
/** The four colors of a block whose first color is the larger number. */
function ramp(a: number, b: number): Rgb[] {
  const [p, q] = [from565(a), from565(b)];
  const between = (k: number): Rgb => [
    Math.round((p[0] * (3 - k) + q[0] * k) / 3),
    Math.round((p[1] * (3 - k) + q[1] * k) / 3),
    Math.round((p[2] * (3 - k) + q[2] * k) / 3),
  ];
  return [p, q, between(1), between(2)];
}

/** How far along from the first color to the second each of the four is. */
const ALONG = [0, 1, 1 / 3, 2 / 3] as const;

type Fit = { a: number; b: number; picks: Uint8Array; error: number };

/** The best picks for two colors, and how far off they are. The eye sees green best, blue least. */
function judge(px: Float64Array, a: number, b: number): Fit {
  if (a < b) [a, b] = [b, a];
  const colors = ramp(a, b);
  const picks = new Uint8Array(16);
  let error = 0;
  for (let i = 0; i < 16; i++) {
    let best = Number.POSITIVE_INFINITY;
    // Two equal colors mean another kind of block, whose fourth color is clear: then only the first is used.
    for (let k = 0; k < (a === b ? 1 : 4); k++) {
      const c = colors[k] as Rgb;
      const [r, g, bl] = [
        (px[i * 3] ?? 0) - c[0],
        (px[i * 3 + 1] ?? 0) - c[1],
        (px[i * 3 + 2] ?? 0) - c[2],
      ];
      const off = 0.3 * r * r + 0.55 * g * g + 0.15 * bl * bl;
      if (off < best) {
        best = off;
        picks[i] = k;
      }
    }
    error += best;
  }
  return { a, b, picks, error };
}

/** The two colors along the line that the block's colors lie closest to. */
function ends(px: Float64Array): [Rgb, Rgb] {
  const mean: Rgb = [0, 0, 0];
  for (let i = 0; i < 48; i++) mean[i % 3] = (mean[i % 3] ?? 0) + (px[i] ?? 0) / 16;
  const m = [0, 0, 0, 0, 0, 0];
  for (let i = 0; i < 16; i++) {
    const d = [0, 1, 2].map((k) => (px[i * 3 + k] ?? 0) - (mean[k] ?? 0)) as Rgb;
    m[0] = (m[0] ?? 0) + d[0] * d[0];
    m[1] = (m[1] ?? 0) + d[0] * d[1];
    m[2] = (m[2] ?? 0) + d[0] * d[2];
    m[3] = (m[3] ?? 0) + d[1] * d[1];
    m[4] = (m[4] ?? 0) + d[1] * d[2];
    m[5] = (m[5] ?? 0) + d[2] * d[2];
  }
  const [rr, rg, rb, gg, gb, bb] = m as [number, number, number, number, number, number];
  let axis: Rgb = [0.5, 0.7, 0.4];
  for (let n = 0; n < 8; n++) {
    const next: Rgb = [
      rr * axis[0] + rg * axis[1] + rb * axis[2],
      rg * axis[0] + gg * axis[1] + gb * axis[2],
      rb * axis[0] + gb * axis[1] + bb * axis[2],
    ];
    const long = Math.hypot(...next);
    if (long < 1e-9) return [mean, mean];
    axis = [next[0] / long, next[1] / long, next[2] / long];
  }
  let [low, high] = [Number.POSITIVE_INFINITY, Number.NEGATIVE_INFINITY];
  for (let i = 0; i < 16; i++) {
    let t = 0;
    for (let k = 0; k < 3; k++) t += ((px[i * 3 + k] ?? 0) - (mean[k] ?? 0)) * (axis[k] ?? 0);
    low = Math.min(low, t);
    high = Math.max(high, t);
  }
  const at = (t: number): Rgb => [
    mean[0] + axis[0] * t,
    mean[1] + axis[1] * t,
    mean[2] + axis[2] * t,
  ];
  return [at(high), at(low)];
}

/** With the picks fixed, the two colors that come closest to all 16 pixels (least squares). */
function refit(px: Float64Array, picks: Uint8Array): [Rgb, Rgb] | undefined {
  let [aa, ab, bb] = [0, 0, 0];
  const ax: Rgb = [0, 0, 0];
  const bx: Rgb = [0, 0, 0];
  for (let i = 0; i < 16; i++) {
    const t = ALONG[picks[i] ?? 0] ?? 0;
    const s = 1 - t;
    aa += s * s;
    ab += s * t;
    bb += t * t;
    for (let k = 0; k < 3; k++) {
      ax[k] = (ax[k] ?? 0) + s * (px[i * 3 + k] ?? 0);
      bx[k] = (bx[k] ?? 0) + t * (px[i * 3 + k] ?? 0);
    }
  }
  const det = aa * bb - ab * ab;
  if (Math.abs(det) < 1e-9) return undefined;
  return [
    [0, 1, 2].map((k) => ((ax[k] ?? 0) * bb - (bx[k] ?? 0) * ab) / det) as Rgb,
    [0, 1, 2].map((k) => ((bx[k] ?? 0) * aa - (ax[k] ?? 0) * ab) / det) as Rgb,
  ];
}

/** One step up and down in red, green and blue, as numbers of 16 bits. */
const STEPS = [
  [11, 31],
  [5, 63],
  [0, 31],
] as const;

function fitBlock(px: Float64Array): Fit {
  const [first, second] = ends(px);
  let best = judge(px, to565(first), to565(second));
  for (let n = 0; n < 6; n++) {
    const again = refit(px, best.picks);
    if (!again) break;
    const next = judge(px, to565(again[0]), to565(again[1]));
    if (next.error >= best.error) break;
    best = next;
  }
  // Rounding to 16 bits is not always best: try the neighbors of both colors until none is better.
  for (let better = true, n = 0; better && n < 8; n++) {
    better = false;
    for (const which of ["a", "b"] as const)
      for (const [shift, most] of STEPS)
        for (const step of [-1, 1]) {
          const color = best[which];
          const v = ((color >> shift) & most) + step;
          if (v < 0 || v > most) continue;
          const moved = (color & ~(most << shift)) | (v << shift);
          const next = judge(px, which === "a" ? moved : best.a, which === "b" ? moved : best.b);
          if (next.error < best.error) {
            best = next;
            better = true;
          }
        }
  }
  return best;
}

/** rgba: straight pixels, top row first. Transparency is left out. */
export function encodeBlp(width: number, height: number, rgba: Uint8Array): Uint8Array {
  if (!isPower(width) || !isPower(height))
    throw new Error(`blp: ${width} x ${height} is not made of powers of two`);
  if (rgba.length !== width * height * 4) throw new Error("blp: the pixels do not fit the size");
  const size = (width * height) / 2;
  const out = new Uint8Array(START + size);
  const view = new DataView(out.buffer);
  out.set([0x42, 0x4c, 0x50, 0x32]); // "BLP2"
  view.setUint32(4, 1, true); // not JPEG
  out.set([2, 0, 0, 0], 8); // DXT, no bits of transparency, DXT1, no smaller copies
  view.setUint32(12, width, true);
  view.setUint32(16, height, true);
  view.setUint32(20, START, true); // where the first of 16 sizes begins, and how long it is
  view.setUint32(84, size, true);
  const px = new Float64Array(48);
  let at = START;
  for (let top = 0; top < height; top += 4)
    for (let left = 0; left < width; left += 4) {
      for (let i = 0; i < 16; i++) {
        const from = ((top + (i >> 2)) * width + left + (i & 3)) * 4;
        for (let k = 0; k < 3; k++) px[i * 3 + k] = rgba[from + k] ?? 0;
      }
      const { a, b, picks } = fitBlock(px);
      view.setUint16(at, a, true);
      view.setUint16(at + 2, b, true);
      let bits = 0;
      for (let i = 15; i >= 0; i--) bits = bits * 4 + (picks[i] ?? 0);
      view.setUint32(at + 4, bits, true);
      at += 8;
    }
  return out;
}

export function decodeBlp(bytes: Uint8Array): { width: number; height: number; rgba: Uint8Array } {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (bytes.length < START || String.fromCharCode(...bytes.slice(0, 4)) !== "BLP2")
    throw new Error("blp: not a BLP2 file");
  if (view.getUint32(4, true) !== 1 || bytes[8] !== 2 || bytes[9] !== 0 || bytes[10] !== 0)
    throw new Error("blp: only DXT1 without transparency is read");
  const [width, height] = [view.getUint32(12, true), view.getUint32(16, true)];
  const [start, size] = [view.getUint32(20, true), view.getUint32(84, true)];
  if (size !== (width * height) / 2 || start + size !== bytes.length)
    throw new Error("blp: the file is not as long as its header says");
  const rgba = new Uint8Array(width * height * 4);
  let at = start;
  for (let top = 0; top < height; top += 4)
    for (let left = 0; left < width; left += 4) {
      const [a, b] = [view.getUint16(at, true), view.getUint16(at + 2, true)];
      const bits = view.getUint32(at + 4, true);
      if (a < b) throw new Error("blp: a block with a clear color");
      const colors = ramp(a, b);
      for (let i = 0; i < 16; i++) {
        const c = colors[(bits >>> (i * 2)) & 3] as Rgb;
        rgba.set([...c, 255], ((top + (i >> 2)) * width + left + (i & 3)) * 4);
      }
      at += 8;
    }
  return { width, height, rgba };
}
