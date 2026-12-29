/**
 * What the texture scripts share: small math, and the type of a finished picture. It imports nothing,
 * so scripts/textures.ts and the files it draws from can all use it without a circular import.
 */

export const TAU = Math.PI * 2;
export const clamp01 = (v: number): number => Math.max(0, Math.min(1, v));
export const smoothstep = (e0: number, e1: number, x: number): number => {
  const t = clamp01((x - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
};
export const mix = (a: number, b: number, t: number): number => a + (b - a) * t;
export const mod = (a: number, n: number): number => ((a % n) + n) % n;
export const gauss = (d: number, sigma: number): number => Math.exp(-(d * d) / (2 * sigma * sigma));

/** The distance from a point to the segment a-b (unsigned). */
export function sdSegment(x: number, y: number, ax: number, ay: number, bx: number, by: number) {
  const pax = x - ax;
  const pay = y - ay;
  const bax = bx - ax;
  const bay = by - ay;
  const len = bax * bax + bay * bay;
  const h = len === 0 ? 0 : clamp01((pax * bax + pay * bay) / len);
  return Math.hypot(pax - bax * h, pay - bay * h);
}

/**
 * How the game lays a picture down:
 *   relief     black to white, strength in alpha: BLEND, untinted, over a band or a bar of any color
 *   tinted     a gray drawing with its own outline in alpha: SetVertexColor or SetGradient colors it
 *   highlight  white, strength in alpha: laid over a tinted picture in a light tint, because a tint
 *              multiplies and can never make a highlight brighter than itself
 *   art        its own colors: BLEND with a white vertex color, never tinted
 *   light      white, strength in alpha, laid with ADD or BLEND in the player's colors (class circles)
 *   mask       for a MaskTexture: only its alpha counts
 *   bar        an opaque gray strip for a bar, which the game tints with the bar's color
 */
export type PictureKind = "relief" | "tinted" | "highlight" | "art" | "light" | "mask" | "bar";

/**
 * A drawing that is more than one shape in alpha, so it makes its own pixels. Shipped as PNG.
 * pixels() returns straight (not premultiplied) RGBA, top row first; it draws only the first time.
 */
export type Picture = {
  /** The path under the target's folder, without the extension: "gem", "metal/divine-azure". */
  name: string;
  width: number;
  height: number;
  kind: PictureKind;
  /** A bar texture whose two ends meet, so it repeats along x without a seam. */
  tile?: "x";
  pixels: () => Uint8Array;
};

/** Runs a drawing once, however often its pixels are asked for. */
export function once<T>(draw: () => T): () => T {
  let done: { value: T } | undefined;
  return () => {
    done ??= { value: draw() };
    return done.value;
  };
}
