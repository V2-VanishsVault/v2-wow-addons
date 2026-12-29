/**
 * The Studs portrait ring, our own work (ADR-0051), drawn by code. scripts/textures.ts writes the files.
 * It has two layers:
 *
 *   ring-studbed-<shape>-<width>     256 x 256, tinted: a smooth gray ring that takes the color or gradient.
 *   studs-<material>-<shape>-<width> 256 x 256, right above it: raised studs in their own metal, with the
 *                                    shadow each one throws on the ring in its alpha. The same with "-s"
 *                                    (128 x 128) has fewer, larger studs, for small portraits.
 *
 * Materials: steel, gold and iron have their own colors (art, never tinted). One picked color takes two
 * textures: "tint" is gray and tinted; "gloss" lies over it, white and untinted (highlight), because a
 * tinted texture can never be brighter than the picked color.
 *
 * The ring is lit from straight above, so its angled picture can be mirrored. The studs are lit from the
 * upper left, so a mirrored one would be lit from the right: angled-r is a picture of its own.
 */
import {
  bleed,
  frame,
  RIM,
  RING_SHAPES,
  RING_WIDTHS,
  type ShapeId,
  type WidthId,
} from "./ring-textures.ts";
import { clamp01, once, type Picture, type PictureKind, smoothstep } from "./texture-kit.ts";

const SIZE = 256; // twice the other rings: a stud is only a few texels wide
const SMALL_SIZE = 128; // only ever shown at half that
export type StudShape = ShapeId | "angled-r";
export const STUD_SHAPES: readonly StudShape[] = [...RING_SHAPES, "angled-r"];
export const STUD_MATERIALS = ["steel", "gold", "iron", "tint", "gloss"] as const;
export type StudMaterial = (typeof STUD_MATERIALS)[number];
const KINDS: Record<StudMaterial, PictureKind> = {
  steel: "art",
  gold: "art",
  iron: "art",
  tint: "tinted",
  gloss: "highlight",
};

type Studs = Record<WidthId, { r: number; pitch: number }>;
/** A stud's radius and the distance between two, in shares of half the canvas. */
const NORMAL: Studs = {
  thin: { r: 0.052, pitch: 0.2 },
  normal: { r: 0.057, pitch: 0.222 },
  thick: { r: 0.073, pitch: 0.25 },
};
/** For small portraits: 8 on a round ring, corners and one per side on the others. */
const SMALL: Studs = {
  thin: { r: 0.1, pitch: 0.44 },
  normal: { r: 0.102, pitch: 0.44 },
  thick: { r: 0.108, pitch: 0.44 },
};

type Rgb = [number, number, number];
type Ramp = readonly (readonly [number, Rgb])[];
const ramp = (steps: readonly (readonly [number, string])[]): Ramp =>
  steps.map(([t, hex]) => [
    t,
    [0, 2, 4].map((i) => Number.parseInt(hex.slice(i, i + 2), 16) / 255) as Rgb,
  ]);
/** Shade to color, dark to light: steps of the V2 Color Palette's slate, amber and neutral. */
const RAMPS: Record<"steel" | "gold" | "iron", Ramp> = {
  steel: ramp([
    [0, "181c25"],
    [0.25, "363e4f"],
    [0.5, "8895b2"],
    [0.75, "c2c9d8"],
    [0.92, "eff1f5"],
    [1, "ffffff"],
  ]),
  gold: ramp([
    [0, "271e01"],
    [0.25, "755903"],
    [0.5, "dca707"],
    [0.75, "f9d057"],
    [0.92, "fef4d8"],
    [1, "ffffff"],
  ]),
  iron: ramp([
    [0, "070707"],
    [0.25, "2e2e30"],
    [0.5, "55555a"],
    [0.75, "8a8a90"],
    [0.92, "cfcfd1"],
    [1, "f8f8f8"],
  ]),
};
/** Up to here the shade darkens the picked color; above it white is laid over the color instead. */
const KNEE = 0.62;
const gloss = (t: number): number => 0.94 * clamp01((t - KNEE) / (1 - KNEE)) ** 1.35;
const COLORED = ["steel", "gold", "iron", "tint"] as const;
type Colored = (typeof COLORED)[number];

function colorOf(material: Colored, t: number): Rgb {
  if (material === "tint") {
    const g = 0.1 + 0.9 * clamp01(t / KNEE) ** 1.25;
    return [g, g, g];
  }
  const steps = RAMPS[material];
  let i = 1;
  while (i < steps.length - 1 && t > (steps[i] as [number, Rgb])[0]) i++;
  const [a, from] = steps[i - 1] as [number, Rgb];
  const [b, to] = steps[i] as [number, Rgb];
  const k = clamp01((t - a) / (b - a));
  return [0, 1, 2].map(
    (j) => (from[j] as number) + ((to[j] as number) - (from[j] as number)) * k,
  ) as Rgb;
}

const unit = (x: number, y: number, z: number): Rgb => {
  const l = Math.hypot(x, y, z);
  return [x / l, y / l, z / l];
};
/** Upper left, y down. */
const LIGHT = unit(-0.52, -0.62, 0.62);
/** Halfway between the light and the eye: where the bright dot sits. */
const HALF = unit(LIGHT[0], LIGHT[1], LIGHT[2] + 1);

/** The shade (0..1) of a polished dome at x, y in stud radii from its middle. */
function dome(x: number, y: number): number {
  const q = Math.hypot(x, y);
  const k = 0.95; // almost a half sphere: its side falls away steeply
  const nz = Math.sqrt(Math.max(0, 1 - k * k * q * q));
  const nl = x * k * LIGHT[0] + y * k * LIGHT[1] + nz * LIGHT[2];
  const nh = x * k * HALF[0] + y * k * HALF[1] + nz * HALF[2];
  let v = 0.2 + 0.52 * clamp01(nl);
  // Light coming back off the ring, on the edge away from the light.
  v +=
    0.2 *
    smoothstep(0.55, 0.9, q) *
    clamp01(-(x * LIGHT[0] + y * LIGHT[1]) / (q || 1)) *
    (1 - smoothstep(0.9, 1, q));
  v += 0.16 * clamp01(nh) ** 10; // soft bloom round the dot
  v = v * (1 - 0.45 * smoothstep(0.84, 1, q)); // the edge turns under
  return Math.max(clamp01(v), smoothstep(0.962, 0.985, nh)); // the dot
}

/** The studs of one shape and width in every material: the same geometry, so they are drawn together. */
function drawStuds(
  shape: StudShape,
  width: WidthId,
  small: boolean,
): Record<StudMaterial, Uint8Array> {
  const size = small ? SMALL_SIZE : SIZE;
  const right = shape === "angled-r";
  const f = frame(right ? "angled" : shape, RING_WIDTHS[width]);
  const rim = f.round ? RIM.round : RIM.straight;
  const { r, pitch } = (small ? SMALL : NORMAL)[width];
  const points = f.points(pitch).map(([x, y]) => [right ? -x : x, y] as const);
  const out = Object.fromEntries(
    STUD_MATERIALS.map((m) => [m, new Uint8Array(size * size * 4)]),
  ) as Record<StudMaterial, Uint8Array>;
  // White everywhere, so filtering brings no dark edge in.
  for (let i = 0; i < out.gloss.length; i++) if (i % 4 !== 3) out.gloss[i] = 255;
  const n = 5;
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      const cx = ((px + 0.5) / size) * 2 - 1;
      const cy = ((py + 0.5) / size) * 2 - 1;
      let near: readonly [number, number] | undefined;
      let d = 9;
      for (const p of points) {
        const q = Math.hypot(cx - p[0], cy - p[1]);
        if (q < d) {
          d = q;
          near = p;
        }
      }
      if (!near || d > r * 2.2) continue;
      let alpha = 0;
      let shine = 0;
      const sums = COLORED.map((): Rgb => [0, 0, 0]);
      for (let j = 0; j < n * n; j++) {
        const x = ((px + ((j % n) + 0.5) / n) / size) * 2 - 1;
        const y = ((py + (Math.floor(j / n) + 0.5) / n) / size) * 2 - 1;
        const ux = (x - near[0]) / r;
        const uy = (y - near[1]) / r;
        const q = Math.hypot(ux, uy);
        if (q <= 1) {
          const v = dome(ux, uy);
          shine += gloss(v);
          COLORED.forEach((m, at) => {
            const c = colorOf(m, v);
            const sum = sums[at] as Rgb;
            for (let k = 0; k < 3; k++) sum[k] = (sum[k] as number) + (c[k] as number);
          });
          alpha++;
          continue;
        }
        // On the ring only, never on the picture or the frame.
        if (f.at(right ? -x : x, y).over > rim) continue;
        // A dark line where the stud meets the ring, and the shadow it throws down and to the right.
        const seat = 0.62 * (1 - smoothstep(1, 1.22, q));
        const cast = 0.6 * (1 - smoothstep(0.75, 1.45, Math.hypot(ux - 0.34, uy - 0.42)));
        alpha += 1 - (1 - seat) * (1 - cast);
      }
      const i = (py * size + px) * 4;
      if (shine > 0) out.gloss[i + 3] = Math.round((shine / (n * n)) * 255);
      if (alpha <= 0) continue;
      COLORED.forEach((m, at) => {
        const sum = sums[at] as Rgb;
        for (let k = 0; k < 3; k++) out[m][i + k] = Math.round(((sum[k] as number) / alpha) * 255);
        out[m][i + 3] = Math.round((alpha / (n * n)) * 255);
      });
    }
  }
  return out;
}

/** The ring under the studs: a smooth, softly rounded band in gray, lit from straight above. */
function drawBed(shape: ShapeId, width: WidthId): Uint8Array {
  const f = frame(shape, RING_WIDTHS[width]);
  const rim = f.round ? RIM.round : RIM.straight;
  const out = new Uint8Array(SIZE * SIZE * 4);
  const n = 4;
  const e = 0.003;
  for (let py = 0; py < SIZE; py++) {
    for (let px = 0; px < SIZE; px++) {
      let a = 0;
      let g = 0;
      for (let j = 0; j < n * n; j++) {
        const x = ((px + ((j % n) + 0.5) / n) / SIZE) * 2 - 1;
        const y = ((py + (Math.floor(j / n) + 0.5) / n) / SIZE) * 2 - 1;
        const p = f.at(x, y);
        if (p.over > rim) continue;
        a++;
        if (p.over > 0) {
          g += 0.3;
          continue;
        }
        const t = clamp01(p.t);
        const gy = f.at(x, y + e).t - f.at(x, y - e).t;
        const gx = f.at(x + e, y).t - f.at(x - e, y).t;
        const up = gy / (Math.hypot(gx, gy) || 1);
        // Rounded: the outer half leans one way, the inner half the other.
        const lean = (1 - 2 * t) ** 3 * up;
        g += clamp01(0.88 + 0.22 * lean - 0.14 * Math.abs(1 - 2 * t) ** 4);
      }
      if (!a) continue;
      const i = (py * SIZE + px) * 4;
      out[i] = out[i + 1] = out[i + 2] = Math.round((g / a) * 255);
      out[i + 3] = Math.round((a / (n * n)) * 255);
    }
  }
  bleed(out, SIZE);
  return out;
}

const WIDTHS = Object.keys(RING_WIDTHS) as WidthId[];

export const STUD_PICTURES: readonly Picture[] = WIDTHS.flatMap((width) => [
  ...RING_SHAPES.map(
    (shape): Picture => ({
      name: `ring-studbed-${shape}-${width}`,
      width: SIZE,
      height: SIZE,
      kind: "tinted",
      pixels: once(() => drawBed(shape, width)),
    }),
  ),
  ...STUD_SHAPES.flatMap((shape) =>
    [false, true].flatMap((small) => {
      const all = once(() => drawStuds(shape, width, small));
      const size = small ? SMALL_SIZE : SIZE;
      return STUD_MATERIALS.map(
        (material): Picture => ({
          name: `studs-${material}-${shape}-${width}${small ? "-s" : ""}`,
          width: size,
          height: size,
          kind: KINDS[material],
          pixels: () => all()[material],
        }),
      );
    }),
  ),
]);
