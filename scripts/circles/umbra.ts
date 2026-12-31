// Umbra: a black sun. The light stands outside its rim; thin tendrils curl from the rim into the dark.
import { D, type Drawn, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { band, field, fieldSize, pen, ringNoise, shipped, turnTo } from "./tree-kit.ts";
import { type Cut, draw, mix, veil } from "./wild-kit.ts";

const RIM = 1.72;
const BEAD = 38; // where the light breaks through the rim

/** The corona: streamers that lean and thin out, brightest at the rim. */
const corona = (c: Cut) =>
  field(
    fieldSize(c),
    (r, deg) => {
      const d = r - RIM;
      if (d < -0.02) return 0;
      const a = deg - 26 * d + 5 * Math.sin((deg * 5 + d * 260) * D);
      const plume = ss(0.3, 0.72, ringNoise(a, 44, 3)) ** 1.3;
      const long = 0.07 + 0.36 * plume;
      const hair = 1 - Math.abs(2 * ringNoise(a, c === 2 ? 90 : 230, 7, d * 0.3) - 1);
      const fine = 1 - Math.abs(2 * ringNoise(a, c === 2 ? 60 : 420, 12, d * 0.2) - 1);
      const body = Math.exp(-((d / long) ** 1.15));
      const strands = c === 2 ? 0.55 + 0.45 * hair : 0.16 + 0.62 * hair ** 2.2 + 0.4 * fine ** 3;
      return (
        ss(-0.012, 0.004, d) *
        ss(2.22, 2.02, r) *
        Math.max(0.95 * Math.exp(-d / 0.035), 1.25 * body * strands)
      );
    },
    c === 0 ? 3 : 5,
  );

/** One tendril: it leaves the rim along it, sinks through the dark, and winds up toward the face. */
function tendril(a: number, deep: number, sweep: number, coil: number, turns: number): P[] {
  const q: P[] = [];
  for (let i = 0; i <= 60; i++) {
    const u = i / 60;
    q.push(pol(mix(RIM - 0.005, deep, ss(0, 1, u) * 0.55 + 0.45 * u ** 1.4), a + sweep * u ** 0.9));
  }
  const e = q[60];
  const b = q[58];
  let h = Math.atan2(e[1] - b[1], e[0] - b[0]);
  let [x, y] = e;
  const n = Math.round(60 * turns);
  const step = (turns * 2 * Math.PI) / n;
  for (let i = 1; i <= n; i++) {
    const radius = coil * (1 - 0.8 * (i / n));
    h += step; // back up, away from the face
    x += Math.cos(h) * radius * step;
    y += Math.sin(h) * radius * step;
    q.push([x, y]);
  }
  return q;
}
function tendrils(c: Cut) {
  const p = pen(c);
  const R = rnd(31);
  const n = c === 2 ? 7 : 11;
  for (let i = 0; i < n; i++) {
    const a = (i * 360) / n + (c === 2 ? 0 : 7 * (R() - 0.5));
    const deep = c === 2 ? 1.24 : 1.17 + 0.05 * R();
    const sweep = c === 2 ? 40 : 40 + 9 * R();
    const q = tendril(a, deep, sweep, c === 2 ? 0.12 : 0.1 + 0.02 * R(), 1.45);
    const w = c === 2 ? 4.4 : 10.5;
    p.path(
      q,
      (u) => w * (1 - u) ** 1.25 + (c === 2 ? 0.8 : 1.1),
      (u) => 1 - 0.2 * u,
    );
    if (c === 2) continue;
    // Thin ones run along it, let go, and wind up on their own.
    for (const [late, less, coil] of [
      [9, 0.2, 0.05],
      [19, 0.36, 0.036],
    ])
      p.path(
        tendril(a + late, deep + less, sweep * (0.75 - less * 0.7), coil, 1.4),
        (u) => 4.2 * (1 - u) ** 1.2 + 0.7,
        (u) => 0.9 - 0.3 * u,
      );
  }
  return p.done();
}
/** The two rims: a hard one at the edge with a bead of light, and a thin broken one next to the face. */
const rims = (c: Cut) =>
  field(
    fieldSize(c),
    (r, deg) => {
      const px = [1, 1.6, 3.2][c];
      const bead = Math.exp(-((turnTo(deg, BEAD) / 9) ** 2));
      const thick = (0.013 + 0.012 * ringNoise(deg, 9, 21) + 0.05 * bead) * px ** 0.6;
      const edge = ss(thick, thick * 0.35, Math.abs(r - RIM - thick * 0.5));
      const inner =
        ss(0.011 * px, 0.004 * px, Math.abs(r - 1.09 - 0.012 * ringNoise(deg, 20, 5))) *
        ss(0.25, 0.6, ringNoise(deg, 22, 9));
      return Math.max(edge * (0.72 + 0.28 * ss(0.3, 0.6, ringNoise(deg, 14, 2))), 0.7 * inner);
    },
    4,
  );

export function umbra(): Drawn {
  const art: Record<string, Plane> = {};
  for (const [n, f] of [
    ["corona", corona],
    ["tendrils", tendrils],
    ["rims", rims],
  ] as const) {
    art[n] = f(0);
    art[`${n}-mid`] = f(1);
    art[`${n}-small`] = f(2);
  }
  art.body = field(256, (r, deg) => {
    const smoke = 0.06 * (ringNoise(deg, 26, 4, r) - 0.5);
    return ss(1.02, 1.3, r + smoke) * ss(RIM + 0.012, RIM - 0.004, r);
  });
  art.halo = draw(64, (r) => 0.95 * band(r, RIM + 0.06, 0.2) * ss(RIM - 0.12, RIM + 0.05, r));
  art.veil = veil(64, 1.5, 12, 0.02);
  return shipped(art);
}
