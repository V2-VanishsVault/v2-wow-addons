// The Astral mage circle: draws its layers as 8-bit alpha. scripts/circles/build.ts shrinks and writes them.
import { blur, type P, Plane, polar } from "./astral-raster.ts";
import { pen, ringText } from "./astral-script.ts";
import type { Layers } from "./build.ts";
export const HALF = 2.25; // canvas half width in portrait radii: the canvas is 4.5 R wide
// Four cuts of one drawing: full for large portraits, mid for about 100 px, small for about 60 px, and tiny: the small
// one at 128 texels with lines a third heavier.
// Textures get no mipmaps, so each cut is drawn close to the size it is shown at.
type Spec = { size: number; cut: "" | "mid" | "small"; tag?: string; heavy?: number };
export const TEXT = {
  full: "1ab^k7 3gcf5 |2jehd8 4li~a6 |3ck'b 1fdgi7 |4he_cj5 2bal^8 |1kgf6 3djec7 |4ia'h 2lgbk5 |",
  small: "1abk7 3gcf5 |2jeh8 4lia6 |3ckb 1di7 |4hej5 2bla8 |",
  inner: ["1gakc7 2jeb5", "3lfh8 4cidg6", "2hbja5 3kel7", "4dcf6 1ihgb8"],
};
const sat = (deg: number, r = 1.875) => polar(r, deg);
export const SPARKS = { star: [90, 210, 330], r: 1.875 };

function make(layers: Layers, { size, cut, tag = cut, heavy = 1 }: Spec) {
  const small = cut === "small",
    mid = cut === "mid";
  const SS = 8,
    N = size * SS,
    S = small;
  const w = S
    ? { hair: 0.02 * heavy, fine: 0.026 * heavy, mid: 0.038 * heavy, bold: 0.052 * heavy }
    : mid
      ? { hair: 0.018, fine: 0.022, mid: 0.029, bold: 0.041 }
      : { hair: 0.0125, fine: 0.0165, mid: 0.02, bold: 0.028 };
  const local =
    (c: P, deg: number, s: number) =>
    (p: P): P => {
      const a = ((deg - 90) * Math.PI) / 180;
      return [
        c[0] + s * (p[0] * Math.cos(a) - p[1] * Math.sin(a)),
        c[1] + s * (p[0] * Math.sin(a) + p[1] * Math.cos(a)),
      ];
    };

  // --- Star: three woven triangles. First: strong line with a hairline inside. Second: strong. Third: fine, sides bowed outward.
  const star = new Plane(N, HALF);
  const tri = (a: number, r: number, bow: number, wd: number, al: number, inset = 0) =>
    [0, 1, 2].map((s) => {
      const A = polar(r - inset * 2, a + s * 120),
        B = polar(r - inset * 2, a + s * 120 + 120),
        n = polar(bow, a + s * 120 + 60),
        p: P[] = [];
      for (let i = 0; i <= 420; i++) {
        const t = i / 420,
          q = 4 * t * (1 - t);
        p.push([A[0] + (B[0] - A[0]) * t + n[0] * q, A[1] + (B[1] - A[1]) * t + n[1] * q]);
      }
      return { p, wd, al };
    });
  const T1 = [...tri(90, 2.17, 0, w.bold, 1), ...(S ? [] : tri(90, 2.17, 0, w.hair, 0.75, 0.042))];
  const T2 = tri(50, 1.955, 0, w.bold * 0.86, 0.95),
    T3 = tri(10, 1.97, 0.12, S ? w.fine : w.mid, 0.9);
  const groups = [T1, T2, T3],
    gapW = S ? 0.05 : mid ? 0.028 : 0.02;
  groups.forEach((g, gi) => {
    const over = groups[(gi + 2) % 3]; // each passes under one of the others and over the next
    for (const s of g)
      for (let i = 0; i < s.p.length - 1; i++) {
        const [x, y] = s.p[i];
        let hid = false;
        for (const o of over) {
          for (let j = 0; j < o.p.length - 1 && !hid; j += 2)
            if (Math.hypot(o.p[j][0] - x, o.p[j][1] - y) < gapW + s.wd / 2) hid = true;
          if (hid) break;
        }
        if (!hid) star.seg(s.p[i], s.p[i + 1], s.wd, s.wd, s.al);
      }
  });
  // The lines grow a little quieter where the script runs, with a long soft change instead of a cut
  const soft = (lo: number, hi: number, e: number, by: number) => (r: number) => {
    const q = Math.max(0, Math.min(1, Math.min((r - lo) / e, (hi - r) / e)));
    return 1 - by * q * q * (3 - 2 * q);
  };
  star.radial(soft(1.24, 1.82, 0.2, S ? 0.3 : 0.4));
  // First triangle: circles set into the points, the tip running on past them
  const R0 = S ? 0.17 : 0.158,
    RS = 1.875;
  [90, 210, 330].forEach((d, i) => {
    const c = sat(d, RS),
      f = local(c, d, 0.09);
    star.disc(c, R0 + (S ? 0.01 : 0.014), 1, true);
    star.circle(c, R0, S ? w.mid : w.mid * 1.05);
    if (S) {
      if (i === 0) star.star(c, 0.13, d, 1, 0.55, 0.8);
      else if (i === 1) star.moon(c, 0.075, d + 90);
      else star.disc(c, 0.055);
      return;
    }
    const pw = mid ? 0.03 : 0.025,
      th = mid ? 0.013 : 0.009;
    if (i === 0) {
      // one long spiral, ending in a drop
      const p: P[] = [];
      for (let k = 0; k <= 90; k++) {
        const t = k / 90,
          q = polar(0.012 + 0.092 * t, d + 40 + 640 * t);
        p.push([c[0] + q[0], c[1] + q[1]]);
      }
      star.path(p, (t) => th + (pw - th) * 0.75 * Math.sin(Math.PI * t) ** 0.8);
      star.disc(polar(RS + 0.012, d), 0.004);
    } else if (i === 1) {
      // eye with a star for its pupil
      pen(
        star,
        [
          [-1.15, 0],
          [-0.5, 0.62],
          [0.4, 0.62],
          [1.15, 0],
        ],
        f,
        pw,
        th,
      );
      pen(
        star,
        [
          [1.15, 0],
          [0.5, -0.62],
          [-0.4, -0.62],
          [-1.15, 0],
        ],
        f,
        pw,
        th,
      );
      star.star(c, 0.055, d, 1, 0.34, 0.8);
    } else {
      // two moons back to back, joined by a stem
      pen(
        star,
        [
          [-1.0, 0.72],
          [-0.36, 0.5],
          [-0.2, 0],
          [-0.36, -0.5],
          [-1.0, -0.72],
        ],
        f,
        pw,
        th * 1.3,
      );
      pen(
        star,
        [
          [1.0, -0.72],
          [0.36, -0.5],
          [0.2, 0],
          [0.36, 0.5],
          [1.0, 0.72],
        ],
        f,
        pw,
        th * 1.3,
      );
      pen(
        star,
        [
          [0.05, 1.15],
          [-0.06, 0.4],
          [0.06, -0.4],
          [-0.05, -1.15],
        ],
        f,
        pw * 0.7,
        th,
      );
    }
  });
  // Second triangle: each point carries two open crescents, one inside the other
  for (const d of [50, 170, 290]) {
    const r = S ? 0.125 : 0.115,
      c = polar(1.95 + r, d),
      p: P[] = [];
    for (let i = 0; i <= 60; i++) {
      const q = polar(r, d + 58 + (244 * i) / 60);
      p.push([c[0] + q[0], c[1] + q[1]]);
    }
    star.path(p, S ? 0.09 : 0.075, 1, true);
    star.path(
      p,
      (t) => (S ? 0.012 : 0.006) + (S ? 0.052 : 0.046) * Math.sin(Math.PI * t) ** 1.4,
      1,
    );
    if (!S) {
      const q: P[] = [];
      for (let i = 0; i <= 40; i++) {
        const e = polar(0.055, d + 75 + (210 * i) / 40);
        q.push([polar(2.085, d)[0] + e[0], polar(2.085, d)[1] + e[1]]);
      }
      star.path(q, (t) => 0.005 + 0.018 * Math.sin(Math.PI * t));
    }
  }
  // Third triangle: long star points just past the tips
  for (const d of [10, 130, 250]) {
    const c = polar(2.05, d);
    star.disc(c, S ? 0.07 : 0.06, 1, true);
    star.star(c, S ? 0.15 : 0.14, d, 1, S ? 0.4 : 0.3, 0.66);
  }
  // Rim: crescent arcs between the points, hairline to full and back, that meet and part with the orbit layer's
  const swell =
    (r: number, a: number, b: number, lo: number, hi: number, pk: number) =>
    (pl: Plane, al = 1) => {
      // thickest at pk, thickening inward only
      const n = 160,
        p: P[] = [],
        W: number[] = [];
      for (let i = 0; i <= n; i++) {
        const t = i / n,
          q = t < pk ? t / pk : (1 - t) / (1 - pk),
          v = lo + (hi - lo) * Math.sin((q * Math.PI) / 2) ** 2;
        p.push(polar(r - v / 2, a + (b - a) * t));
        W.push(v);
      }
      pl.path(p, (_t, i) => W[i], al);
    };
  for (const d of [30, 150, 270]) {
    swell(1.8, d - 15, d + 15, S ? 0.012 : 0.006, S ? 0.034 : 0.026, 0.5)(star);
    if (!S) star.moon(polar(1.905, d), 0.036, d);
  }
  for (const d of [70, 190, 310]) if (!S) star.star(polar(1.93, d), 0.075, d, 1, 0.34);

  // --- Script ring
  const script = new Plane(N, HALF);
  script.circle([0, 0], 1.705, S ? w.fine * 0.85 : w.hair, 0.8);
  script.circle([0, 0], 1.355, S ? w.fine * 0.85 : w.fine, 0.85);
  if (S)
    ringText(script, TEXT.small, {
      r: 1.53,
      h: 0.142,
      w: 0.05 * heavy,
      thin: 0.02 * heavy,
      space: 0.5,
    });
  else
    ringText(script, TEXT.full, {
      r: 1.53,
      h: 0.112,
      w: mid ? 0.036 : 0.031,
      thin: mid ? 0.0135 : 0.0095,
    });

  // --- Orbits: two off-centre orbits with small moons, long arcs, and short phrases of finer script
  const orbit = new Plane(N, HALF);
  const e1 = polar(0.1, 65),
    e2 = polar(0.1, 245),
    re = 1.87;
  if (!S) {
    orbit.circle(e1, re, w.hair, 0.75);
    orbit.circle(e2, re, w.hair, 0.75);
  }
  const on = (c: P, r: number, d: number): P => {
    const q = polar(r, d);
    return [q[0] + c[0], q[1] + c[1]];
  };
  if (!S)
    for (const [c, d, r] of [
      [e1, 80, 0.034],
      [e2, 232, 0.034],
      [e1, 200, 0.022],
      [e2, 5, 0.022],
    ] as [P, number, number][]) {
      const q = on(c, re, d);
      orbit.disc(q, r + 0.04, 1, true);
      if (r > 0.03) {
        orbit.moon(q, r + 0.03, d);
        orbit.disc(q, 0.013);
      } else orbit.disc(q, r);
    }
  for (const d of [20, 140, 260])
    swell(1.8, d, d + 84, S ? 0.012 : 0.006, S ? 0.042 : 0.036, 0.72)(orbit);
  // Inner circle: phrases and arcs take turns, so there is dark ground between them
  if (S) orbit.circle([0, 0], 1.2, w.fine, 0.75);
  else {
    TEXT.inner.forEach((t, i) => {
      const d = 80 - i * 90;
      if (!mid)
        ringText(orbit, t, {
          r: 1.205,
          h: 0.052,
          w: 0.0185,
          thin: 0.0085,
          start: d,
          span: 50,
          al: 0.8,
        });
      else {
        orbit.arc(1.205, d, d - 50, (t) => 0.008 + 0.02 * Math.sin(Math.PI * t));
      }
      swell(1.205, d - 55, d - 85, 0.006, 0.02, 0.5)(orbit, 0.9);
      orbit.star(polar(1.205, d - 70), 0.062, d - 70, 1, 0.34);
    });
  }

  // --- Textures: line with a tight bloom, straight alpha
  const px = size / (2 * HALF); // texels in R
  const out: Record<string, Float32Array> = {};
  const lines = { star, script, orbit },
    small1: Record<string, Float32Array> = {};
  for (const [name, p] of Object.entries(lines)) {
    const c = blur(p.down(SS).d, size, cut ? 0.3 : 0.5);
    small1[name] = c;
    if (!cut) for (let i = 0; i < c.length; i++) c[i] = Math.min(1, c[i] * 1.25);
    const b1 = blur(c, size, px * 0.013),
      b2 = blur(c, size, px * 0.045);
    out[name] = c.map(
      (v, i) =>
        1 -
        (1 - v) *
          (1 - Math.min(1, b1[i] * (cut ? 0.2 : 0.35))) *
          (1 - Math.min(1, b2[i] * (cut ? 0.3 : 0.45))),
    );
  }
  // Glow: the wide bloom of everything; turns with the star
  const sum = small1.star.map((v, i) => v * 1.2 + small1.script[i] * 0.8 + small1.orbit[i] * 0.6);
  const g1 = blur(sum, size, px * 0.07),
    g2 = blur(sum, size, px * 0.17);
  out.glow = g1.map((v, i) => {
    const x = (i % size) + 0.5 - size / 2,
      y = Math.floor(i / size) + 0.5 - size / 2,
      r = Math.hypot(x, y) / px;
    const e = Math.max(0, Math.min(1, (2.24 - r) / 0.16));
    return Math.min(1, v * 0.75 + g2[i] * 1.1) * e * e * (3 - 2 * e);
  });
  for (const [k, a] of Object.entries(out))
    layers.set(`astral-${k}${tag && `-${tag}`}`, bytes(a, size));
}
/** 8-bit alpha, the outermost texels clear. */
function bytes(a: Float32Array, n: number): Uint8Array {
  const o = new Uint8Array(n * n);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++)
      o[y * n + x] =
        x && y && x < n - 1 && y < n - 1
          ? Math.round(Math.max(0, Math.min(1, a[y * n + x])) * 255)
          : 0;
  return o;
}
function extras(layers: Layers) {
  const n = 128,
    m = new Float32Array(n * n),
    s = new Plane(1024, 1);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      const X = x + 0.5 - 64,
        Y = 64 - y - 0.5,
        a = Math.abs((Math.atan2(X, Y) * 180) / Math.PI),
        r = Math.hypot(X, Y);
      m[y * n + x] = r < 62 ? Math.max(0, Math.cos((Math.min(1, a / 48) * Math.PI) / 2)) ** 2 : 0;
    }
  layers.set("astral-wedge", bytes(m, n));
  s.star([0, 0], 0.92, 90, 1, 0.09);
  s.star([0, 0], 0.4, 45, 0.7, 0.1);
  s.disc([0, 0], 0.075);
  for (const [d, r, z] of [
    [25, 0.55, 0.022],
    [70, 0.4, 0.016],
    [118, 0.62, 0.02],
    [160, 0.36, 0.014],
    [205, 0.52, 0.018],
    [248, 0.44, 0.022],
    [300, 0.66, 0.016],
    [338, 0.4, 0.02],
  ])
    s.disc(polar(r, d), z, 0.9);
  const c = s.down(8).d,
    b = blur(c, n, 3),
    b2 = blur(c, n, 9);
  layers.set(
    "astral-spark",
    bytes(
      c.map((v, i) => {
        const r = Math.hypot((i % n) - 63.5, Math.floor(i / n) - 63.5) / 64;
        return Math.min(1, v + b[i] * 0.9 + b2[i] * 0.9) * Math.min(1, Math.max(0, (1 - r) * 5));
      }),
      n,
    ),
  );
}
export function astral(layers: Layers) {
  make(layers, { size: 512, cut: "" });
  make(layers, { size: 256, cut: "mid" });
  make(layers, { size: 256, cut: "small" });
  make(layers, { size: 128, cut: "small", tag: "tiny", heavy: 1.33 });
  extras(layers);
}
