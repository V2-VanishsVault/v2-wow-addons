/**
 * The 3D looks of Lustre's Textures page: six small pictures of light, one per finish (ADR-0116). The game
 * lays one over the fill of a bar in a normal BLEND, so one picture works on every bar texture and color.
 *
 * Every texel is a shade (black) under a shine (white), folded into one gray and one alpha:
 *
 *   bar * (1 - shade), then toward white by shine
 *   = bar * (1 - alpha) + gray * alpha,  alpha = 1 - (1 - shade)(1 - shine),  gray = shine / alpha
 *
 * With shine 0 the texel is black and darkens exactly as multiplying by (1 - shade) would. With shade 0 it is
 * white. The light changes only from row to row, so all columns are alike and stretching it changes nothing.
 *
 * They follow the finishes the owner first drew into textures (FINISH_LIGHTS in bar-textures.ts);
 * bar-lights.test.ts holds them to those.
 */
import type { Finish } from "./bar-textures.ts";
import { clamp01, once, type Picture, smoothstep } from "./texture-kit.ts";

export const LIGHT_W = 8;
export const LIGHT_H = 64;

/** Shade and shine, 0 to 1, at height t: 0 the bar's top edge, 1 its bottom edge. */
export type Light = (t: number) => { shade: number; shine: number };

const bump = (t: number, at: number, width: number): number => Math.exp(-(((t - at) / width) ** 2));

/**
 * White laid over a dark or strongly colored bar looks like chalk, and a light bar can hardly get lighter. So the
 * bar's own color is the highlight: what lies next to the lit part is shaded, the lit part is left alone, and
 * only a trace of white (WHITEST at most) goes on top of it.
 *
 * Shade is what makes a look dull, so it is spent where it shows: deep in narrow zones, at an edge or just
 * beside the lit part, and little on the rest of the face. Each look keeps 88%
 * or more of the light of an even gray bar. A texture that is brightest at its foot keeps less: Fire at least 86%.
 */
export const WHITEST = 0.06;
export const LIGHT_DRAWINGS = {
  /** A round rod: dark along both edges, a bright line a third of the way down over a face in light shade. */
  tube: (t) => ({
    shade:
      0.45 * (1 - smoothstep(0, 0.16, t)) +
      (0.15 - 0.12 * smoothstep(0.46, 0.76, t)) * smoothstep(0.35, 0.4, t) +
      0.4 * smoothstep(0.81, 1, t),
    shine: 0.06 * bump(t, 0.28, 0.08),
  }),
  /** A glass face: the top half lit, down to a sharp line; deep shade under it, less so at its foot. */
  glass: (t) =>
    t < 0.48
      ? { shade: 0.06 * (t / 0.48) ** 1.5, shine: 0.06 * (1 - t / 0.48) ** 1.2 }
      : { shade: 0.3 - 0.2 * smoothstep(0.54, 1, t), shine: 0 },
  /** A raised plate: a bright edge along the top, a dark one below, an almost even face. */
  bevel: (t) => ({
    shade:
      (0.125 - 0.06 * smoothstep(0.48, 0.85, t)) * smoothstep(0.07, 0.1, t) +
      0.37 * smoothstep(0.91, 0.94, t),
    shine: 0.06 * (1 - smoothstep(0.07, 0.1, t)),
  }),
  /** A cast bar of metal: a bright rim, a groove under it, a face that darkens, a dark foot. */
  ingot: (t) => ({
    shade:
      0.33 * smoothstep(0.08, 0.1, t) * (1 - smoothstep(0.115, 0.135, t)) +
      0.115 * smoothstep(0.16, 0.48, t) * (1 - smoothstep(0.89, 0.915, t)) +
      0.44 * smoothstep(0.89, 0.915, t),
    shine: 0.06 * (1 - smoothstep(0.08, 0.1, t)),
  }),
  /** Satin ribbon: a soft sheen high up, a weaker one below the middle, a gentle shade at the foot. */
  satin: (t) => ({
    shade:
      0.163 * (1 - bump(t, 0.28, 0.19)) - 0.08 * bump(t, 0.7, 0.13) + 0.2 * smoothstep(0.74, 1, t),
    shine: 0.06 * bump(t, 0.28, 0.13),
  }),
  /** Deep at the edges, a soft glow through the middle. */
  velvet: (t) => ({
    shade: 0.45 * Math.abs((t - 0.48) / 0.52) ** 2.3,
    shine: 0.035 * bump(t, 0.48, 0.2),
  }),
} as const satisfies Record<Finish, Light>;

/** One light as RGBA bytes, top row first. A texel that does nothing keeps the color of what is near it. */
export function lightPixels(light: Light, width = LIGHT_W, height = LIGHT_H): Uint8Array {
  const out = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    const { shade, shine } = light((y + 0.5) / height);
    const alpha = 1 - (1 - clamp01(shade)) * (1 - clamp01(shine));
    const gray = Math.round(alpha > 0 ? (255 * clamp01(shine)) / alpha : 0);
    const texel = [gray, gray, gray, Math.round(255 * alpha)];
    for (let x = 0; x < width; x++) out.set(texel, (y * width + x) * 4);
  }
  return out;
}

/** The six pictures: "light-tube" and so on, in the order the player sees them. */
export const LIGHT_PICTURES: readonly Picture[] = Object.entries(LIGHT_DRAWINGS).map(
  ([finish, light]) => ({
    name: `light-${finish}`,
    width: LIGHT_W,
    height: LIGHT_H,
    kind: "relief",
    pixels: once(() => lightPixels(light)),
  }),
);
