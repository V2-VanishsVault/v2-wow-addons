/**
 * The drawn parts of Lustre's Day and Night (ADR-0143): for each shape the mask that cuts the sky to it and the rim
 * round it, and the sun. The skies, landscapes and the moon are pictures: tools/day-arc-art/.
 *
 * A rim is a rounded wire, gray, lit from the top left; the game colors it. Its middle lies on the mask's edge.
 */
import { clamp01, gauss, mix, once, type Picture, smoothstep } from "./texture-kit.ts";

/** Half the thickness of a rim, in texels. */
const WIRE = 4;
/** How far a shape stays from the edge of its file, so that its rim is whole. */
const MARGIN = WIRE + 1;
/** The ring's edges as parts of its width, as tools/day-arc-art/build.ts bends the sky. */
export const RING = { outer: 0.49, inner: 0.37 };

/** The distance to a shape's edge in texels, below 0 inside. */
type Distance = (x: number, y: number) => number;

/** Half an ellipse that stands on the lower edge. Close to its edge the distance is right to a fraction of a texel. */
const dome =
  (w: number, h: number): Distance =>
  (x, y) => {
    const [rx, ry] = [w / 2 - MARGIN, h - 2 * MARGIN];
    const [dx, dy] = [x - w / 2, h - MARGIN - y];
    const k = Math.hypot(dx / rx, dy / ry);
    const slope = Math.hypot(dx / (rx * rx), dy / (ry * ry));
    const round = slope > 1e-9 ? (k * (k - 1)) / slope : -Math.min(rx, ry);
    return Math.max(round, -dy);
  };
const ring =
  (w: number): Distance =>
  (x, y) => {
    const r = Math.hypot(x - w / 2, y - w / 2);
    return Math.max(r - RING.outer * w, RING.inner * w - r);
  };
const capsule =
  (w: number, h: number): Distance =>
  (x, y) => {
    const r = h / 2 - MARGIN;
    const from = MARGIN + r;
    return Math.hypot(x - Math.max(from, Math.min(w - from, x)), y - h / 2) - r;
  };

export const ARC_SHAPES: readonly { name: string; w: number; h: number; d: Distance }[] = [
  { name: "arch", w: 512, h: 256, d: dome(512, 256) },
  { name: "low", w: 512, h: 128, d: dome(512, 128) },
  { name: "ring", w: 512, h: 512, d: ring(512) },
  { name: "line", w: 512, h: 32, d: capsule(512, 32) },
];

function mask(w: number, h: number, d: Distance): Uint8Array {
  const out = new Uint8Array(w * h * 4).fill(255);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++)
      out[(y * w + x) * 4 + 3] = Math.round(255 * clamp01(0.5 - d(x + 0.5, y + 0.5)));
  return out;
}

function rim(w: number, h: number, d: Distance): Uint8Array {
  const out = new Uint8Array(w * h * 4);
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const [px, py] = [x + 0.5, y + 0.5];
      const here = d(px, py);
      const a = clamp01(WIRE + 0.5 - Math.abs(here));
      if (a <= 0) continue;
      // The wire's surface: across it rises to the middle and falls again, along it is flat.
      const gx = (d(px + 0.5, py) - d(px - 0.5, py)) * 1;
      const gy = (d(px, py + 0.5) - d(px, py - 0.5)) * 1;
      const long = Math.hypot(gx, gy) || 1;
      const lean = Math.max(-1, Math.min(1, here / WIRE));
      const [nx, ny] = [(gx / long) * lean, (gy / long) * lean];
      const nz = Math.sqrt(Math.max(0, 1 - lean * lean));
      const light = Math.max(0, -0.5 * nx - 0.62 * ny + 0.6 * nz);
      const gray = clamp01(0.2 + 0.62 * light + 0.35 * light ** 12) * mix(0.45, 1, nz ** 0.6);
      const v = Math.round(255 * clamp01(gray));
      out.set([v, v, v, Math.round(a * 255)], (y * w + x) * 4);
    }
  return out;
}

const SUN = 128;
/** A white disc with a soft edge and a little light round it; the game colors it by its height. */
function sun(): Uint8Array {
  const out = new Uint8Array(SUN * SUN * 4).fill(255);
  for (let y = 0; y < SUN; y++)
    for (let x = 0; x < SUN; x++) {
      const r = Math.hypot(x + 0.5 - SUN / 2, y + 0.5 - SUN / 2);
      const disc = 1 - smoothstep(36, 42, r);
      const halo = 0.55 * gauss(Math.max(0, r - 38), 9) * (1 - smoothstep(54, 63, r));
      out[(y * SUN + x) * 4 + 3] = Math.round(255 * Math.max(disc, halo));
    }
  return out;
}

export const ARC_PICTURES: readonly Picture[] = [
  ...ARC_SHAPES.flatMap(({ name, w, h, d }): Picture[] => [
    {
      name: `dayarc/${name}-mask`,
      width: w,
      height: h,
      kind: "mask",
      pixels: once(() => mask(w, h, d)),
    },
    {
      name: `dayarc/${name}-rim`,
      width: w,
      height: h,
      kind: "tinted",
      pixels: once(() => rim(w, h, d)),
    },
  ]),
  { name: "dayarc/sun", width: SUN, height: SUN, kind: "light", pixels: once(sun) },
];
