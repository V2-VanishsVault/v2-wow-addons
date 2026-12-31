/**
 * The pictures of the inlay of an arrow seen from the side (addons/Lustre/ArrowTilt.lua): the metal setting of each
 * set, the cut stones, and one soft spot for the shade and the glow. Used by build.ts.
 *
 * A setting is round, so the game never turns it: the arrow turns round it, and its light stays at the upper left of
 * the screen, as the arrow's does. A stone does turn, so its picture has no side the light comes from.
 */
export const SEAT_SIZE = 128;
/** How much of its picture a setting or a stone of radius 1 fills. In ArrowTilt.lua too: FIT. */
export const FIT = 0.92;

type Point = [number, number];
const clamp = (v: number) => Math.max(0, Math.min(1, v));
const smooth = (a: number, b: number, v: number) => {
  const t = clamp((v - a) / (b - a));
  return t * t * (3 - 2 * t);
};

/** Each pixel is the mean of 4 x 4 points; at(x, y) answers gray and alpha, y down, the round thing has radius 1. */
function paint(at: (x: number, y: number) => [number, number]): Uint8Array {
  const out = new Uint8Array(SEAT_SIZE ** 2 * 4);
  const N = 4;
  for (let py = 0; py < SEAT_SIZE; py++)
    for (let px = 0; px < SEAT_SIZE; px++) {
      let gray = 0;
      let alpha = 0;
      for (let j = 0; j < N; j++)
        for (let i = 0; i < N; i++) {
          const x = (((px + (i + 0.5) / N) / SEAT_SIZE) * 2 - 1) / FIT;
          const y = (((py + (j + 0.5) / N) / SEAT_SIZE) * 2 - 1) / FIT;
          const [g, a] = at(x, y);
          gray += g * a;
          alpha += a;
        }
      const v = alpha > 0 ? Math.round((255 * gray) / alpha) : 255;
      out.set([v, v, v, Math.round((255 * alpha) / N ** 2)], (py * SEAT_SIZE + px) * 4);
    }
  return out;
}

type Seat = {
  /** The height at a radius: the ring, then the fall to the plate the stone is cut into. */
  profile: [number, number][];
  /** How dull the metal is in the shade, how much the light adds, how sharp and strong the reflection is. */
  ambient: number;
  light: number;
  shine: number;
  sharp: number;
  /** How dark the ring's shadow on the plate is. */
  shadow: number;
};
const SEATS: Record<"modern" | "gilded" | "flat", Seat> = {
  modern: {
    profile: [
      [0, 0.0],
      [0.68, 0.0],
      [0.76, 0.1],
      [0.8, 0.12],
      [0.88, 0.12],
      [1, 0.0],
    ],
    ambient: 0.3,
    light: 0.5,
    shine: 0.6,
    sharp: 14,
    shadow: 0.62,
  },
  gilded: {
    profile: [
      [0, 0.02],
      [0.68, 0.0],
      [0.74, 0.08],
      [0.79, 0.1],
      [0.84, 0.05],
      [0.89, 0.1],
      [0.93, 0.1],
      [1, 0.0],
    ],
    ambient: 0.36,
    light: 0.46,
    shine: 0.5,
    sharp: 9,
    shadow: 0.55,
  },
  flat: {
    profile: [
      [0, 0.0],
      [0.7, 0.0],
      [0.76, 0.05],
      [0.93, 0.05],
      [1, 0.0],
    ],
    ambient: 0.5,
    light: 0.36,
    shine: 0,
    sharp: 1,
    shadow: 0.35,
  },
};

export function seat(set: keyof typeof SEATS): Uint8Array {
  const s = SEATS[set];
  const slopeAt = (r: number) => {
    // The mean slope over a short way, so that no edge is a step.
    const height = (v: number) => {
      for (let i = 1; i < s.profile.length; i++) {
        const [r0, h0] = s.profile[i - 1] as [number, number];
        const [r1, h1] = s.profile[i] as [number, number];
        if (v <= r1) return h0 + ((h1 - h0) * Math.max(0, v - r0)) / (r1 - r0);
      }
      return 0;
    };
    return (height(Math.min(1, r + 0.02)) - height(Math.max(0, r - 0.02))) / 0.04;
  };
  const L = [-0.5, -0.62, 0.6] as const; // to the light, y down
  const half = [L[0], L[1], L[2] + 1] as const;
  const halfLong = Math.hypot(...half);
  return paint((x, y) => {
    const r = Math.hypot(x, y);
    if (r > 1) return [0, 0];
    const slope = slopeAt(r);
    const n = [(-slope * x) / (r || 1), (-slope * y) / (r || 1), 1] as const;
    const long = Math.hypot(...n);
    const dot = (a: readonly number[]) =>
      ((a[0] ?? 0) * n[0] + (a[1] ?? 0) * n[1] + (a[2] ?? 0) * n[2]) / long;
    let v = s.ambient + s.light * clamp(dot(L) / 0.98) * 1.2;
    v += s.shine * clamp(dot(half) / halfLong) ** (s.sharp * 6);
    if (set !== "flat" && r > 0.7) {
      // Polished metal shows the sky and the ground: two soft bands across the ring.
      const round = Math.atan2(y, x);
      v += 0.07 * Math.cos(2 * (round + 2.25)) + 0.03 * Math.cos(5 * round + 1);
    }
    // The plate lies under the ring, which throws its shadow from the upper left.
    const inside = 1 - smooth(0.68, 0.72, r);
    const shade = 1 - smooth(0.0, 0.3, 0.72 - Math.hypot(x - 0.1, y - 0.13));
    v *= 1 - s.shadow * inside * shade;
    // A dark seam where the plate meets the ring.
    v *= 1 - 0.45 * Math.exp(-(((r - 0.695) / 0.018) ** 2));
    return [clamp(v), 1];
  });
}

/** White, thinner to its rim: black it is a shade, in the stone's color a glow, white a glint. */
export function spot(): Uint8Array {
  return paint((x, y) => {
    const r = Math.min(1, Math.hypot(x, y));
    return [1, (1 - r * r) ** 2 * 1];
  });
}

/** Points along the rim of a stone, clockwise; radius 1. The path is what the rim itself follows. */
export type Cut = { rim: Point[]; middle: Point; path: string };

/** A cut stone: a table in the middle and two rows of facets round it. As an SVG body in units of radius 1. */
export function cutSvg(cut: Cut): string {
  const { rim, middle } = cut;
  const n = rim.length;
  const to = (p: Point, share: number): Point => [
    middle[0] + (p[0] - middle[0]) * share,
    middle[1] + (p[1] - middle[1]) * share,
  ];
  const table = rim.map((p, i): Point => {
    const q = rim[(i + 1) % n] as Point;
    return to([(p[0] + q[0]) / 2, (p[1] + q[1]) / 2], 0.56);
  });
  const grey = (v: number) => {
    const c = Math.round(255 * clamp(v));
    return `rgb(${c},${c},${c})`;
  };
  const shape = (points: Point[], v: number) =>
    `<path d="M${points.map((p) => p.map((c) => c.toFixed(3)).join(",")).join(" L")} Z" ` +
    `fill="${grey(v)}" stroke="${grey(v)}" stroke-width="0.012" stroke-linejoin="round"/>`;
  // The brightness jumps from facet to facet, and comes out the same from every side.
  const flash = (i: number) => [0, 0.2, 0.06, 0.28, 0.02, 0.14][i % 6] as number;
  const bits: string[] = [];
  for (let i = 0; i < n; i++) {
    const [p, q] = [rim[i] as Point, rim[(i + 1) % n] as Point];
    const [t, before] = [table[i] as Point, table[(i + n - 1) % n] as Point];
    bits.push(shape([p, q, t], 0.4 + flash(i)));
    bits.push(shape([before, p, t], 0.64 + flash(i + 3)));
  }
  bits.push(shape(table, 0.7));
  // The far side of the stone, seen through its table.
  for (let i = 0; i < n; i += 2)
    bits.push(
      shape(
        [middle, to(table[i] as Point, 0.94), to(table[(i + 1) % n] as Point, 0.94)],
        0.58 + flash(i / 2 + 1) * 1.1,
      ),
    );
  return (
    `<defs><clipPath id="c"><path d="${cut.path}"/></clipPath></defs>` +
    `<path d="${cut.path}" fill="${grey(0.5)}"/><g clip-path="url(#c)">${bits.join("")}</g>` +
    `<path d="${cut.path}" fill="none" stroke="#000" stroke-opacity="0.3" stroke-width="0.05"/>`
  );
}
