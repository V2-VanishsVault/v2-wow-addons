// Two invented hands, written with the curved-script engine: "Vow", an illuminated book hand, and "Breath", a prayer in one hair.
// The letters are drawn from nothing: no shape stands for a sound, and none is taken from an existing script.

import type { Pen } from "./holy-kit.ts";
import { pol } from "./light.ts";
import { LETTERS, type Letter, lay } from "./summoner-script.ts";

const J = 0.5;
const VOW: Record<string, Letter> = {
  // Every letter stands on a flame-shaped blade; hairs run from the foot of one to the head of the next, so a word is one weave.
  vA: {
    w: 0.94,
    s: [
      ["h", [0, J], [0.02, 0.9], [0.2, 1.3]],
      ["b", [0.24, 1.62], [0.46, 1.0], [0.16, 0.4], [0.4, -0.2]],
      ["b", [0.36, 0.66], [0.66, 0.78], [0.84, 1.16]],
      ["h", [0.4, -0.2], [0.72, 0.08], [0.94, J]],
    ],
  },
  // two blades, the second short, a hair coiled between them
  vB: {
    w: 1.36,
    s: [
      ["h", [0, J], [0.04, 0.86], [0.12, 1.1]],
      ["b", [0.12, 1.3], [0.42, 0.84], [0.14, 0.32], [0.4, -0.36]],
      ["m", [0.4, -0.36], [0.74, 0.0], [0.8, 0.44], [0.6, 0.62], [0.5, 0.4]],
      ["b", [0.6, 0.62], [0.98, 0.98], [1.16, 1.7]],
      ["h", [0.8, 0.44], [1.06, 0.3], [1.36, J]],
    ],
  },
  // a blade with a banner thrown forward over the word
  vC: {
    w: 0.98,
    s: [
      ["h", [0, J], [0.12, 0.2], [0.32, -0.14]],
      ["b", [0.2, 1.5], [0.42, 1.0], [0.2, 0.4], [0.46, -0.16]],
      ["t", [0.2, 1.5], [0.5, 2.08], [1.2, 2.16], [1.9, 1.82], [2.3, 1.94]],
      ["b", [0.46, 0.9], [0.7, 0.72], [0.66, 0.44]],
      ["h", [0.46, -0.16], [0.78, 0.06], [0.98, J]],
    ],
  },
  // a blade whose foot swings back under the word
  vD: {
    w: 0.96,
    s: [
      ["h", [0, J], [0.06, 0.9], [0.2, 1.12]],
      ["b", [0.2, 1.22], [0.52, 0.86], [0.34, 0.36], [0.5, -0.1]],
      ["t", [0.5, -0.1], [0.42, -0.62], [-0.3, -0.84], [-1.1, -0.6], [-1.5, -0.72]],
      ["b", [0.62, 1.3], [0.78, 1.02], [0.68, 0.76]],
      ["h", [0.46, 0.1], [0.74, 0.2], [0.96, J]],
    ],
  },
  // a crescent lying on its back edge, a spark thrown off its horn
  vE: {
    w: 1.2,
    s: [
      ["b", [0.92, 1.42], [0.2, 1.12], [0.1, 0.3], [0.74, -0.2]],
      ["b", [0.94, 1.02], [0.56, 0.74], [0.62, 0.4], [0.98, 0.2]],
      ["d", [1.14, 1.12]],
      ["h", [0, J], [0.06, 0.44], [0.16, 0.5]],
      ["h", [0.74, -0.2], [1.06, 0.06], [1.2, J]],
    ],
  },
  // a coil that lets down a blade
  vF: {
    w: 1.16,
    s: [
      ["m", [0.52, 0.78], [0.34, 0.7], [0.3, 0.98], [0.62, 1.18], [0.9, 0.84]],
      ["b", [0.88, 1.0], [0.98, 0.5], [0.62, 0.14], [0.36, -0.24]],
      ["h", [0, J], [0.2, 0.3], [0.6, 0.3], [1.16, J]],
    ],
  },
};
const BREATH: Record<string, Letter> = {
  // Moons, leaves and thrown hairs on a thread that runs through their middle. No round loops and no waves: those read as Latin.
  // three hairs fanned back from one point, like the edge of a wing
  bA: {
    w: 1.5,
    s: [
      ["b", [1.0, 0.1], [0.5, 0.5], [0.1, 1.2], [-0.1, 2.1]],
      ["b", [1.0, 0.1], [0.7, 0.7], [0.5, 1.3], [0.5, 2.0]],
      ["b", [1.0, 0.1], [1.0, 0.7], [1.1, 1.1], [1.3, 1.5]],
      ["h", [0, J], [0.5, 0.06], [1.0, 0.1], [1.5, J]],
    ],
  },
  // a moon open to the word before, a long hair falling from its lower horn
  bB: {
    w: 1.3,
    s: [
      ["h", [0, J], [0.4, 0.4], [0.9, 0.62]],
      ["b", [0.1, 1.6], [0.86, 1.24], [0.92, 0.3], [0.2, -0.4]],
      ["t", [0.2, -0.4], [-0.5, -0.84], [-1.4, -0.8], [-2.1, -0.4]],
      ["h", [0.88, 0.6], [1.1, 0.52], [1.3, J]],
    ],
  },
  // a leaf standing on its point, veined, a drop above
  bC: {
    w: 1.3,
    s: [
      ["h", [0, J], [0.24, 0.44], [0.5, 0.1]],
      ["b", [0.5, -0.5], [0.06, 0.3], [0.3, 1.2], [0.96, 1.7]],
      ["b", [0.5, -0.5], [0.96, 0.1], [1.1, 0.9], [0.96, 1.7]],
      ["h", [0.52, -0.4], [0.6, 0.4], [0.86, 1.3]],
      ["d", [1.16, 2.2]],
      ["h", [1.0, 0.4], [1.16, 0.5], [1.3, J]],
    ],
  },
  // a serpent of light lying along the thread, both ends flung out
  bD: {
    w: 1.9,
    s: [
      ["h", [0, J], [0.08, 0.0], [0.3, -0.4]],
      ["t", [1.6, 1.0], [1.0, 1.9], [0.0, 2.0], [-1.0, 1.5]],
      ["b", [1.6, 1.0], [1.7, 0.4], [0.9, 0.3], [0.3, -0.4]],
      ["h", [0.3, -0.4], [1.1, -0.2], [1.9, J]],
    ],
  },
  // two moons back to back, one small
  bE: {
    w: 1.5,
    s: [
      ["h", [0, J], [0.08, 0.5], [0.16, 0.6]],
      ["b", [0.7, 1.7], [0.1, 1.2], [0.14, 0.2], [0.6, -0.3]],
      ["b", [0.94, 1.2], [1.24, 0.8], [1.2, 0.3], [0.9, 0.0]],
      ["h", [0.16, 0.6], [0.7, 0.5], [1.24, 0.56], [1.5, J]],
    ],
  },
  // a feather leaning into the wind, two barbs
  bF: {
    w: 1.4,
    s: [
      ["b", [0.1, -0.8], [0.4, 0.2], [0.8, 1.3], [1.6, 2.3]],
      ["b", [0.42, 0.3], [0.9, 0.4], [1.3, 1.0]],
      ["b", [0.26, -0.2], [0.8, -0.2], [1.2, 0.2]],
      ["h", [0, J], [0.2, 0.3], [0.42, 0.3]],
      ["h", [0.42, 0.3], [0.9, 0.4], [1.4, J]],
    ],
  },
};
Object.assign(LETTERS, VOW, BREATH);
/** Writes words from angle a0 to a1 on a base circle r0; one unit is `unit` radii high. Returns the angles between the words. */
export function write(
  p: Pen,
  words: string[],
  r0: number,
  a0: number,
  a1: number,
  unit: number,
  thick: number,
  thin: number,
  gap: number,
  o: { a?: number; slant?: number; least?: number; marks?: boolean } = {},
) {
  const t = lay(words, gap, thick, thin, o.slant ?? 0.1, o.marks ?? true),
    A = o.a ?? 1;
  const at = (x: number, y: number) =>
    pol(
      r0 + (y > 1.2 ? 1.2 + (y - 1.2) * 0.85 : y) * unit,
      a0 + ((x + gap / 2) / t.length) * (a1 - a0),
    );
  for (const s of t.strokes)
    for (let i = 0; i < s.length - 1; i++) {
      const B = p.X(at(s[i].x, s[i].y)),
        C = p.X(at(s[i + 1].x, s[i + 1].y)),
        w = (v: number) => Math.max(p.W(o.least ?? 0.8), v * unit * p.k);
      p.p.seg(B[0], B[1], C[0], C[1], w(s[i].w), w(s[i + 1].w), A, A);
    }
  return t.seps.map((x) => a0 + ((x + gap / 2) / t.length) * (a1 - a0));
}
