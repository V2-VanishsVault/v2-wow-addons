// The narrow versions: the same drawings with their radii pressed together, so the hole round the portrait stays as
// wide and the outer edge comes closer. Textures cannot do that in the game: it moves the corners of a picture, and
// each step from hole to rim would need another scale. HOLE and SQUEEZE are also in CircleDesigns.lua.
import type { Drawn, Layer } from "./light.ts";

/** In portrait radii: nothing inside HOLE moves, and all outside it keeps SQUEEZE of its distance from it. */
export const HOLE = 1.1;
export const SQUEEZE = 0.56;
/** The canvas's width in portrait radii; also in CircleDesigns.lua. */
export const narrowSize = (size: number) => 2 * (HOLE + (size / 2 - HOLE) * SQUEEZE);

/** The strength at a point, in texels, between the four round it. */
function at({ size, alpha }: Layer, x: number, y: number): number {
  const i = Math.floor(x);
  const j = Math.floor(y);
  const get = (u: number, v: number) =>
    u < 0 || v < 0 || u >= size || v >= size ? 0 : (alpha[v * size + u] as number);
  return (
    (get(i, j) * (1 - x + i) + get(i + 1, j) * (x - i)) * (1 - y + j) +
    (get(i, j + 1) * (1 - x + i) + get(i + 1, j + 1) * (x - i)) * (y - j)
  );
}

/** One layer, pressed. size = the design's canvas in portrait radii, n = the new picture's width in texels. */
export function press(from: Layer, size: number, n: number, gain = 1): Layer {
  const alpha = new Uint8Array(n * n);
  const wide = narrowSize(size);
  const grid = 6; // samples a side: the lines are pressed thinner, and must not break up
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      let sum = 0;
      for (let q = 0; q < grid * grid; q++) {
        const px = ((x + ((q % grid) + 0.5) / grid) / n - 0.5) * wide;
        const py = ((y + (Math.floor(q / grid) + 0.5) / grid) / n - 0.5) * wide;
        const r = Math.hypot(px, py);
        const k = r <= HOLE ? 1 : (HOLE + (r - HOLE) / SQUEEZE) / r;
        sum += at(
          from,
          ((px * k) / size + 0.5) * from.size - 0.5,
          ((py * k) / size + 0.5) * from.size - 0.5,
        );
      }
      alpha[y * n + x] = Math.min(255, Math.round((sum / grid / grid) * gain));
    }
  return { size: n, alpha };
}

/** Each design's canvas in portrait radii; also in CircleDesigns.lua (narrow.test.ts compares them). */
export const SIZES: Readonly<Record<string, number>> = {
  astral: 4.5,
  summoner: 4.5,
  moonscript: 4.4,
  "warlock-smoke": 4.8,
  "warlock-hex": 4.8,
  oathbound: 4.6,
  vesper: 5,
  warrior: 4.4,
  rogue: 4.4,
  wildgrove: 4.5,
  wildhunt: 4.5,
  stormcall: 4.5,
};

/**
 * The layers of a design's narrow version, "narrow-<art>": at most 256 texels wide, because the whole circle is
 * smaller, and 128 for small portraits, from the small cut's heavier lines. The soft wedge, the smoke of the veil and
 * the spark have no radii to keep, so the full version's serve both.
 */
export function narrowed(id: string, full: Drawn): Drawn {
  const size = SIZES[id];
  if (!size) throw new Error(`${id}: no size in narrow.ts`);
  const out: Drawn = new Map();
  for (const [name, layer] of full) {
    if (/^(wedge|veil|spark|ember)$|-(mid|tiny)$/.test(name)) continue;
    const small = name.endsWith("-small");
    if (small && !full.has(name.replace(/-small$/, ""))) throw new Error(`${id}: ${name} alone`);
    const soft = /glow|bloom|halo|haze|smoke/.test(name);
    const n = Math.min(layer.size, small ? 128 : 256);
    const pressed = press(layer, size, n, soft ? 1 : 1.2);
    // As in the mage circles: 43 steps of strength, which pack smaller.
    if (!soft)
      pressed.alpha.forEach((a, i) => {
        pressed.alpha[i] = Math.round((Math.round((a / 255) * 42) / 42) * 255);
      });
    out.set(`narrow-${name}`, pressed);
  }
  return out;
}
