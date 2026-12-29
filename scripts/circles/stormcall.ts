// Stormcall: lightning, water, wind, fire and stone in one storm.
import { curve, D, type Drawn, len, type P, type Plane, pol, rnd, ss } from "./light.ts";
import { bent, bloom, type Cut, draw, flat, mix, Pen, shipped, swell, veil } from "./wild-kit.ts";

const SIZE: [number, number, number][] = [
  [512, 4, 1],
  [256, 6, 1.12],
  [256, 6, 1.8],
];
const pen = (c: Cut) => new Pen(...SIZE[c]);
/** A jagged path: midpoints thrown aside again and again, less each time. */
function jag(a: P, b: P, amp: number, R: () => number, levels = 5): P[] {
  let q: P[] = [a, b];
  for (let l = 0; l < levels; l++) {
    const o: P[] = [q[0]];
    for (let i = 1; i < q.length; i++) {
      const A = q[i - 1],
        B = q[i],
        t = 0.36 + 0.28 * R(),
        dx = B[0] - A[0],
        dy = B[1] - A[1],
        s = (R() < 0.5 ? -1 : 1) * amp * (0.55 + 0.6 * R());
      o.push([A[0] + dx * t - dy * s, A[1] + dy * t + dx * s], B);
    }
    q = o;
    amp *= 0.92;
  }
  return q;
}
function bolt(p: Pen, q: P[], w: number, R: () => number, depth: number, a = 1, end = 0.25) {
  p.path(
    q,
    (u) => w * (1 - (1 - end) * u ** 1.4) * (0.8 + 0.4 * Math.sin(u * 40)),
    (u) => a * (1 - 0.25 * u),
  );
  if (!depth) return;
  const n = q.length - 1;
  for (
    let i = Math.round(n * 0.1);
    i < n * 0.93;
    i += Math.round(n * (depth === 2 ? 0.1 : 0.2) * (0.6 + 0.9 * R()))
  ) {
    const A = q[Math.max(0, i - 3)],
      B = q[Math.min(n, i + 3)],
      dir = Math.atan2(B[0] - A[0], B[1] - A[1]) / D,
      o = Math.atan2(q[i][0], q[i][1]) / D;
    const turn = Math.sin((o - dir) * D) > 0 ? 1 : -1,
      s = R() < 0.8 ? turn : -turn; // mostly outward, away from the portrait
    const L = depth === 2 ? 0.34 + 0.42 * R() : 0.12 + 0.2 * R(),
      F = flat(q[i], dir + s * (24 + 26 * R()));
    let e = F(0, L);
    const l = len(e);
    if (l > 2.17) e = [(e[0] * 2.17) / l, (e[1] * 2.17) / l];
    if (l < 1.06 && len(q[i]) > 1.06) continue;
    bolt(
      p,
      jag(q[i], e, 0.16, R, depth === 2 ? 4 : 3),
      w * (depth === 2 ? 0.52 : 0.55),
      R,
      depth - 1,
      a * 0.92,
      0.3,
    );
  }
}
const chord = (k: number): [P, P] => [pol(2.08, k * 120), pol(2.02, k * 120 + 132)];
function bolts(c: Cut) {
  const p = pen(c);
  for (let k = 0; k < 3; k++) {
    const R = rnd([11, 5, 23][k]),
      [a, b] = chord(k),
      m = pol(1.24, k * 120 + 66),
      q = [...jag(a, m, 0.13, R, 4), ...jag(m, b, 0.13, R, 4).slice(1)];
    bolt(p, q, c === 2 ? 3.5 : 3.6, R, c === 2 ? 1 : 2);
    p.star(a, 0.15, 0.08, k * 120, 1);
    p.dot(a, 0.03);
  }
  return p.done(0.5);
}
function forks(c: Cut) {
  const p = pen(c);
  for (let k = 0; k < 3; k++)
    for (const [s, d] of [
      [3, 0],
      [8, 1],
    ]) {
      const R = rnd(s * 7 + k * 31),
        [a, b] = chord(k),
        m = pol(1.32 + 0.16 * d, k * 120 + 60 + 8 * d),
        q = [...jag(a, m, 0.17, R, 4), ...jag(m, b, 0.17, R, 4).slice(1)];
      bolt(p, q, d ? 1.3 : 1.7, R, 1, 0.85, 0.5);
    }
  return p.done(0.5);
}
/** Waves that rise, curl over and run into the next. Every line runs from the sea's floor to the tip of the curl. */
const BACK: P[] = [
  [-1.0, 0.05],
  [-0.64, 0.07],
  [-0.36, 0.24],
  [-0.15, 0.56],
  [0.04, 0.86],
  [0.24, 1.0],
  [0.43, 0.93],
  [0.535, 0.72],
  [0.49, 0.52],
  [0.4, 0.47],
  [0.345, 0.56],
  [0.385, 0.66],
];
const FACE: P[] = [
  [0.56, -0.02],
  [0.3, 0.0],
  [0.13, 0.12],
  [0.06, 0.33],
  [0.09, 0.55],
  [0.19, 0.72],
  [0.32, 0.79],
  [0.425, 0.72],
  [0.43, 0.6],
  [0.4, 0.55],
  [0.375, 0.57],
  [0.385, 0.61],
];
const WAVES = [84, 62, 78, 58, 78];
function water(c: Cut) {
  const p = pen(c),
    W = WAVES;
  let a = 0;
  const R = rnd(4);
  for (const w of W) {
    const H = 0.62 + (0.16 * (w - 58)) / 26,
      r0 = 1.2,
      mid = a + w / 2,
      F = (x: number, y: number): P => pol(r0 + y * H, mid + x * w);
    const C = (q: P[], n = 9) => curve(q, n).map((z) => F(z[0], z[1])),
      stream = (s: number) =>
        C(BACK.map((q, i) => [mix(q[0], FACE[i][0], s), mix(q[1], FACE[i][1], s)] as P));
    const back = stream(0),
      face = stream(1),
      body = [...back, ...face.slice().reverse()];
    p.fill(body, 0.96, true);
    p.path(back.slice(22), c === 2 ? 7 : 7, 1, true);
    p.fill(body, (q) =>
      c === 2 ? 0.34 * ss(1.35, 1.6, len(q)) : 0.04 + 0.2 * ss(1.3, 1.95, len(q)),
    );
    const n = c === 2 ? 0 : c ? 2 : 5;
    for (let j = 1; j <= n; j++) {
      const s = j / (n + 1),
        q = stream(s),
        e = Math.round(q.length * (0.74 + 0.1 * (j % 2)));
      p.path(
        q.slice(0, e),
        (u) => (j % 2 ? 1.05 : 1.5) * (0.3 + 0.7 * Math.sin(Math.PI * u ** 0.8)),
        (u) => (j % 2 ? 0.75 : 0.95) * ss(0, 0.15, u),
      );
    }
    p.path(
      back,
      (u) => (c === 2 ? 3.4 : 3.3) * (0.2 + 0.8 * Math.sin(Math.PI * Math.min(1, u * 0.82 + 0.06))),
      (u) => ss(0, 0.1, u),
    );
    p.path(
      face,
      (u) => (c === 2 ? 2.2 : 2.2) * (0.25 + 0.75 * Math.sin(Math.PI * Math.min(1, u + 0.04))),
      (u) => 0.95 * ss(0, 0.1, u),
    );
    if (c < 2) {
      p.path(
        C([
          [-0.5, -0.05],
          [-0.2, -0.1],
          [0.12, -0.12],
          [0.42, -0.1],
          [0.7, -0.03],
        ]),
        swell(1.2, 0.25),
        0.7,
      );
      const at = (u: number) => back[Math.round(u * (back.length - 1))]; // foam breaks from the crest in small claws
      for (let k = 0; k < 9; k++) {
        const u = 0.42 + k * 0.043 + 0.012 * R(),
          q = at(u),
          z = at(u + 0.02),
          dx = z[0] - q[0],
          dy = z[1] - q[1],
          l = Math.hypot(dx, dy),
          L = (0.06 + 0.075 * R()) * (k % 2 ? 0.7 : 1.15),
          t = (f: number, g: number): P => [
            q[0] + ((dx * f - dy * g) / l) * L,
            q[1] + ((dy * f + dx * g) / l) * L,
          ];
        p.line(
          [t(-0.5, -0.06), t(0.45, 0.16), t(1.05, 0.55), t(1.35, 1.0)],
          (u) => 3.2 * (1 - u) ** 0.8 * Math.min(1, u * 5 + 0.3) + 0.4,
          1,
          6,
        );
      }
      for (let k = 0; k < 14; k++) {
        const q = at(0.36 + 0.5 * R()),
          l = len(q),
          z = Math.min(2.15, l + 0.05 + 0.2 * R() ** 1.5) / l;
        p.dot([q[0] * z, q[1] * z], 0.005 + 0.013 * R() ** 2, 0.95);
      } // spray
    }
    a += w;
  }
  return p.done();
}
/** Wind: long bundles that part, run together and curl over at the end; embers and spray ride on them. */
function air(c: Cut) {
  const p = pen(c),
    R = rnd(12);
  for (let k = 0; k < 3; k++) {
    const a = k * 120 - 6,
      n = c === 2 ? 2 : c ? 4 : 7,
      M = [104, 92, 112][k];
    for (let j = 0; j < n; j++) {
      const s = j / (n - 1),
        curl = j === 0 || (c < 2 && j === n - 3),
        L = curl ? (j ? M - 34 : M - 8) : M - 12 - 40 * R(),
        q: P[] = [],
        ph = R() * 1.4;
      for (let i = 0; i <= 90; i++) {
        const u = i / 90,
          A = L * u;
        q.push(
          pol(
            1.955 +
              0.25 *
                (0.5 - s) *
                (0.2 + 0.8 * Math.sin(Math.PI * Math.min(1, A / M)) ** 1.4 + 0.25 * ss(0.6, 1, u)) +
              0.045 * Math.sin((A / M) * 7 + 0.3 + 0.5 * ph),
            a + 9 * s + A,
          ),
        );
      }
      if (curl) {
        const e = q[90],
          b = q[88],
          g = Math.atan2(e[0] - b[0], e[1] - b[1]) / D,
          r0 = j ? 0.085 : 0.135,
          cx = flat(e, g);
        for (let i = 1; i <= 46; i++) {
          const u = i / 46,
            t = u * 560 * D,
            r = r0 * (1 - 0.84 * u);
          q.push(cx(r0 - r * Math.cos(t), r * Math.sin(t)));
        }
      }
      const wd = c === 2 ? 2 : curl ? 2.7 : [1, 1.9, 0.8, 1.4][j % 4];
      p.path(
        q,
        (u) => wd * (0.2 + 0.8 * Math.sin(Math.PI * Math.min(1, u ** 0.8 * 0.9 + 0.03))),
        (u) => ss(0, 0.22, u) * (curl ? 1 : 0.8 * (1 - 0.6 * ss(0.7, 1, u))),
      );
    }
    if (c < 2)
      for (let i = 0; i < 16; i++) {
        const g = a + M * 0.55 + 64 * R(),
          r = 1.8 + 0.36 * R(),
          z = R() ** 2,
          F = bent(r, g),
          l = 0.02 + 0.05 * z;
        p.path(
          [F(-l, -0.01), F(l, 0.012)],
          (u) => 2.6 * Math.sin(Math.PI * u) * (0.5 + 0.6 * z) + 0.4,
          0.95,
        );
      } // embers, stretched by the gale
  }
  return p.done();
}
export function stormcall(): Drawn {
  const art: Record<string, Plane> = {};
  for (const [n, f] of [
    ["bolts", bolts],
    ["water", water],
    ["air", air],
    ["forks", forks],
  ] as const) {
    art[n] = f(0);
    art[`${n}-mid`] = f(1);
    if (n !== "forks") art[`${n}-small`] = f(2);
  }
  art["bolts-bloom"] = bloom(art.bolts, 128, [0.9, 0.7, 0.7]);
  art["water-bloom"] = bloom(art.water);
  art.glow = draw(64, (r) => {
    const g = (c: number, w: number) => Math.exp(-(((r - c) / w) ** 2));
    return 0.8 * g(1.42, 0.34) + 0.35 * g(1.9, 0.25) + 0.4 * g(1.05, 0.25);
  });
  art.veil = veil(64, 2.1, 5, 0.08);
  return shipped(art);
}
