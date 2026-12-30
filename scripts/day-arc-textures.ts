/**
 * The drawn parts of Lustre's Day and Night (ADR-0143, ADR-0150): the mask that cuts the sky to a ring, the disc and
 * the hole its two borders are made of, and the sun. The skies, landscapes and the moon are pictures:
 * tools/day-arc-art/. The other shapes stand in DaylightUI's own rectangular border and need no mask.
 */
import { clamp01, gauss, once, type Picture, smoothstep } from "./texture-kit.ts";

const SIZE = 512;
/** The ring's edges as parts of its width, as tools/day-arc-art/build.ts bends the sky. */
export const RING = { outer: 0.49, inner: 0.37 };
/** The radius of disc and hole in texels, as DISC in addons/Lustre/DayArc/Scene.lua. The rest stays clear. */
export const DISC = 254;

/** A white picture whose alpha comes from the distance to the middle. */
function round(alpha: (r: number) => number): Uint8Array {
  const out = new Uint8Array(SIZE * SIZE * 4).fill(255);
  for (let y = 0; y < SIZE; y++)
    for (let x = 0; x < SIZE; x++)
      out[(y * SIZE + x) * 4 + 3] = Math.round(
        255 * clamp01(alpha(Math.hypot(x + 0.5 - SIZE / 2, y + 0.5 - SIZE / 2))),
      );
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

const picture = (name: string, kind: Picture["kind"], alpha: (r: number) => number): Picture => ({
  name: `dayarc/${name}`,
  width: SIZE,
  height: SIZE,
  kind,
  pixels: once(() => round(alpha)),
});

export const ARC_PICTURES: readonly Picture[] = [
  picture("ring-mask", "mask", (r) => Math.min(RING.outer * SIZE - r, r - RING.inner * SIZE) + 0.5),
  picture("disc", "tinted", (r) => DISC - r + 0.5),
  picture("hole", "mask", (r) => r - DISC + 0.5),
  { name: "dayarc/sun", width: SUN, height: SUN, kind: "light", pixels: once(sun) },
];
