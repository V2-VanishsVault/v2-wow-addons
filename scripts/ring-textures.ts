/**
 * The portrait rings, our own work (ADR-0051), drawn by code. scripts/textures.ts writes the files.
 *
 * Every style is drawn for DaylightUI's round, square and angled portraits, in its three widths, as
 * "ring-<style>-<shape>-<width>". Angled is drawn for the left end; the game mirrors it for the right
 * one. One set serves both of DaylightUI's looks: the 2.0 look's own line is only 2 to 4 px wide, so
 * there the same ring keeps its outer edge and grows inward over the black gap and the picture's rim.
 *
 * Kind "tinted": the light is the gray in RGB, the outline is in alpha, so a tint keeps the relief.
 *
 * All sizes are shares of half the canvas: the outer edge of a round ring is OUTER, a square's
 * half-side is SQUARE of that, the opening is the width's ratio of the outside. A dark outline runs on
 * both sides, where DaylightUI's Classic red threat band has one; in the 2.0 look its outer half lies
 * on the frame border's own inner black line.
 */
import {
  clamp01,
  mix,
  mod,
  once,
  type Picture,
  sdSegment,
  smoothstep,
  TAU,
} from "./texture-kit.ts";

const SIZE = 128;
const OUTER = 0.6;
const SQUARE = 0.886;
const LEAN = 0.21;
/** The outline's width, round and straight-sided, as wide as DaylightUI's. */
export const RIM = { round: 0.025, straight: 0.023 };
/** How round a straight-sided ring's outer corners are, so no tip shows past the red band. */
const CORNER = 0.02;
export type ShapeId = "round" | "square" | "angled";
export type WidthId = "thin" | "normal" | "thick";
export const RING_SHAPES: readonly ShapeId[] = ["round", "square", "angled"];
export const RING_WIDTHS: Record<WidthId, number> = { thin: 0.85, normal: 0.772, thick: 0.68 };
/** To add a style: its key here and its case in relief(). */
export const RING_STYLES = ["bevel", "twin", "rope", "gem"] as const;
export type RingStyle = (typeof RING_STYLES)[number];

/** Where a point is on the band: t 0 at the outer edge, 1 at the opening; s along the middle of the
 * side it is on, of length len; over: how far (canvas shares) it is outside the band; W: its width. */
type Spot = { t: number; s: number; len: number; side: number; over: number; W: number };
type Frame = {
  round: boolean;
  ratio: number;
  at: (x: number, y: number) => Spot;
  /** Points spread evenly along the band's middle, one on every corner (stud-textures.ts). */
  points: (pitch: number) => [number, number][];
};

export function frame(shape: ShapeId, ratio: number): Frame {
  const midK = (1 + ratio) / 2;
  if (shape === "round") {
    const W = OUTER * (1 - ratio);
    const len = TAU * OUTER * midK;
    return {
      round: true,
      ratio,
      at: (x, y) => {
        const r = Math.hypot(x, y);
        const t = (OUTER - r) / W;
        const s = (mod(Math.atan2(x, -y), TAU) / TAU) * len;
        return { t, s, len, side: 0, over: Math.max(-t, t - 1, 0) * W, W };
      },
      points: (pitch) => {
        const n = Math.max(8, 4 * Math.round(len / pitch / 4));
        return Array.from({ length: n }, (_, i): [number, number] => {
          const a = (i / n) * TAU;
          return [Math.sin(a) * OUTER * midK, -Math.cos(a) * OUTER * midK];
        });
      },
    };
  }
  const H = OUTER * SQUARE;
  const k = 2 * LEAN;
  // Clockwise from the top left, y down.
  const c: [number, number][] = [
    [-1, -1],
    [1, -1],
    [1, 1],
    [shape === "angled" ? -1 + k : -1, 1],
  ];
  const sides = c.map((a, i) => {
    const b = c[(i + 1) % 4] as [number, number];
    const len = Math.hypot(b[0] - a[0], b[1] - a[1]);
    const ux = (b[0] - a[0]) / len;
    const uy = (b[1] - a[1]) / len;
    return { a, ux, uy, nx: uy, ny: -ux, h: (a[0] * uy - a[1] * ux) * H, len: len * H * midK };
  });
  // The outline drawn in by CORNER: whatever is within CORNER of it has rounded corners.
  const inner = sides.map((e, i) => {
    const q = sides[(i + 3) % 4] as (typeof sides)[number];
    const d1 = e.h - CORNER;
    const d0 = q.h - CORNER;
    const det = q.nx * e.ny - q.ny * e.nx;
    return [(d0 * e.ny - d1 * q.ny) / det, (q.nx * d1 - e.nx * d0) / det] as const;
  });
  /** How far a point is outside the outline, in canvas shares. */
  const past = (x: number, y: number) => {
    let line = -9;
    let d = 9;
    sides.forEach((e, i) => {
      line = Math.max(line, x * e.nx + y * e.ny - e.h + CORNER);
      const a = inner[i] as readonly [number, number];
      const b = inner[(i + 1) % 4] as readonly [number, number];
      d = Math.min(d, sdSegment(x, y, a[0], a[1], b[0], b[1]));
    });
    return line <= 0 ? 0 : Math.max(0, d - CORNER);
  };
  return {
    round: false,
    ratio,
    at: (x, y) => {
      let best = -1;
      let side = 0;
      sides.forEach((e, i) => {
        const g = (x * e.nx + y * e.ny) / e.h;
        if (g > best) {
          best = g;
          side = i;
        }
      });
      const e = sides[side] as (typeof sides)[number];
      const W = e.h * (1 - ratio);
      const t = (1 - best) / (1 - ratio);
      const s = (x - e.a[0] * H * midK) * e.ux + (y - e.a[1] * H * midK) * e.uy;
      return { t, s, len: e.len, side, over: t < 0.5 ? past(x, y) : Math.max(t - 1, 0) * W, W };
    },
    points: (pitch) =>
      sides.flatMap((e) => {
        const n = Math.max(2, Math.round(e.len / pitch));
        return Array.from({ length: n }, (_, i): [number, number] => {
          const d = (i / n) * e.len;
          return [e.a[0] * H * midK + e.ux * d, e.a[1] * H * midK + e.uy * d];
        });
      }),
  };
}

/** What a style says about a point inside the band: its height (in band widths) and its own gray. */
type Relief = {
  h: (x: number, y: number) => number;
  tone: (x: number, y: number) => number;
  steep: number;
};

/** A rounded hump over 0..1. */
const hump = (t: number) => Math.sqrt(clamp01(4 * t * (1 - t)));

function relief(style: RingStyle, f: Frame): Relief {
  const W0 = OUTER * (f.round ? 1 : SQUARE) * (1 - f.ratio);
  const at = f.at;
  // On a thin ring the repeats follow a floor, or they would be under two pixels long.
  const pitchOf = (k: number, floor: number) => Math.max(k * W0, floor);
  switch (style) {
    case "bevel":
      // Two slopes and a flat top.
      return {
        steep: 1,
        h: (x, y) => {
          const t = clamp01(at(x, y).t);
          return 0.42 * Math.min(1, t / 0.36, (1 - t) / 0.36);
        },
        tone: () => 0.95,
      };
    case "twin":
      // A bold outer rail and a fine inner one with a dark channel between.
      return {
        steep: 0.8,
        h: (x, y) => {
          const t = clamp01(at(x, y).t);
          return t < 0.46 ? 0.24 * hump(t / 0.46) : t > 0.7 ? 0.16 * hump((t - 0.7) / 0.3) : 0;
        },
        tone: (x, y) => {
          const { t } = at(x, y);
          const channel = smoothstep(0.42, 0.5, t) * (1 - smoothstep(0.66, 0.74, t));
          return mix(1, 0.36, channel);
        },
      };
    case "rope": {
      const phase = (x: number, y: number) => {
        const p = at(x, y);
        const n = Math.max(3, Math.round(p.len / pitchOf(0.8, 0.085)));
        return mod((p.s / p.len) * n + (p.t - 0.5) * 0.95, 1);
      };
      return {
        steep: 0.95,
        h: (x, y) => 0.3 * hump(clamp01(at(x, y).t)) + 0.26 * hump(phase(x, y)),
        tone: (x, y) => {
          const v = phase(x, y);
          return mix(0.4, 1, smoothstep(0, 0.14, Math.min(v, 1 - v)));
        },
      };
    }
    default: {
      // Cut stone: a row of kites, each split into four flat faces by its ridges.
      const cell = (x: number, y: number) => {
        const p = at(x, y);
        const n = Math.max(3, Math.round(p.len / pitchOf(1.75, 0.15)));
        const u = (p.s / p.len) * n;
        return {
          v: (u - Math.floor(u)) * 2 - 1,
          w: clamp01(p.t) * 2 - 1,
          i: Math.floor(u) + p.side * 7,
        };
      };
      return {
        steep: 0,
        h: () => 0,
        tone: (x, y) => {
          const { v, w } = cell(x, y);
          const a = Math.abs(v);
          const b = Math.abs(w);
          const inside = a + b < 1;
          const p = at(x, y);
          // Which way this face looks, up to the light or away.
          const up = facing(f, x, y);
          const outer = w < 0 ? 1 : -1;
          let g: number;
          if (inside) g = 0.82 + 0.12 * outer * up + (v * w > 0 ? 0.14 : -0.14);
          else g = 0.56 + 0.12 * outer * up + (v > 0 ? 0.08 : -0.05);
          const ridge = Math.abs(a + b - 1) * p.W;
          return Math.max(g, 0.98 * (1 - smoothstep(0.006, 0.02, ridge)));
        },
      };
    }
  }
}

/** 1 where the band's outside looks up, -1 where it looks down. */
function facing(f: Frame, x: number, y: number): number {
  const e = 0.002;
  const gy = f.at(x, y + e).t - f.at(x, y - e).t;
  const gx = f.at(x + e, y).t - f.at(x - e, y).t;
  return gy / (Math.hypot(gx, gy) || 1);
}

/** The light comes from straight above, like DaylightUI's lit rings, so left and right match. */
const LIGHT = [0, -0.64, 0.77] as const;

function draw(style: RingStyle, shape: ShapeId, width: WidthId, size: number): Uint8Array {
  const f = frame(shape, RING_WIDTHS[width]);
  const rim = f.round ? RIM.round : RIM.straight;
  const { h, tone, steep } = relief(style, f);
  const out = new Uint8Array(size * size * 4);
  const n = 4;
  const e = 0.004;
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      let a = 0;
      let g = 0;
      for (let j = 0; j < n * n; j++) {
        const x = ((px + ((j % n) + 0.5) / n) / size) * 2 - 1;
        const y = ((py + (Math.floor(j / n) + 0.5) / n) / size) * 2 - 1;
        const p = f.at(x, y);
        if (p.over > rim) continue;
        a++;
        if (p.over > 0) {
          g += 0.3; // the outline: a deep shade of the ring's own color
          continue;
        }
        let v = tone(x, y);
        if (steep) {
          const k = steep / (2 * e);
          // Heights are in band widths and k has none, so a slope is the same on every width.
          const nx = (h(x - e, y) - h(x + e, y)) * k * p.W;
          const ny = (h(x, y - e) - h(x, y + e)) * k * p.W;
          const lit = (nx * LIGHT[0] + ny * LIGHT[1] + LIGHT[2]) / Math.hypot(nx, ny, 1);
          v *= mix(1, lit / LIGHT[2], 0.8);
        }
        g += Math.max(0.3, Math.min(1, v));
      }
      if (!a) continue;
      const i = (py * size + px) * 4;
      const gray = Math.round((g / a) * 255);
      out[i] = out[i + 1] = out[i + 2] = gray;
      out[i + 3] = Math.round((a / (n * n)) * 255);
    }
  }
  bleed(out, size);
  return out;
}

/** Clear texels next to the ring take its gray: the game filters color and alpha apart, so black
 * there would show as a dark fringe. */
export function bleed(px: Uint8Array, size: number): void {
  const known = new Uint8Array(size * size).map((_, i) => ((px[i * 4 + 3] ?? 0) > 0 ? 1 : 0));
  for (let pass = 0; pass < 3; pass++) {
    const was = known.slice();
    for (let y = 1; y < size - 1; y++)
      for (let x = 1; x < size - 1; x++) {
        const i = y * size + x;
        if (was[i]) continue;
        let sum = 0;
        let n = 0;
        for (const d of [-1, 1, -size, size])
          if (was[i + d]) {
            sum += px[(i + d) * 4] ?? 0;
            n++;
          }
        if (!n) continue;
        px[i * 4] = px[i * 4 + 1] = px[i * 4 + 2] = Math.round(sum / n);
        known[i] = 1;
      }
  }
}

export const RING_PICTURES: readonly Picture[] = RING_STYLES.flatMap((style) =>
  RING_SHAPES.flatMap((shape) =>
    (Object.keys(RING_WIDTHS) as WidthId[]).map(
      (width): Picture => ({
        name: `ring-${style}-${shape}-${width}`,
        width: SIZE,
        height: SIZE,
        kind: "tinted",
        pixels: once(() => draw(style, shape, width, SIZE)),
      }),
    ),
  ),
);
