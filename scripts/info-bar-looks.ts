/**
 * What the Info Bar needs beside its realistic looks (tools/info-bar-art/, ADR-0141): the frame round a bar.
 *
 * The frame's light comes from exactly the top left. Looks.lua lays it round the bar with its four sides, lit at the
 * top and left, on a bar that lies and on one that stands.
 */
import { once, type Picture } from "./texture-kit.ts";

/** The frame: a rounded molding, gray, from outside (top) to inside. Looks.lua colors it and lays the four sides. */
const TRIM: readonly number[] = [18, 150, 255, 214, 150, 92, 40, 12];
function trim(): Uint8Array {
  const out = new Uint8Array(8 * 8 * 4);
  for (let i = 0; i < 64; i++) {
    const row = Math.floor(i / 8);
    const gray = TRIM[row] as number;
    // The last row is the shadow the frame throws on the material.
    out.set([gray, gray, gray, row === 7 ? 120 : 255], i * 4);
  }
  return out;
}

export const LOOK_PICTURES: readonly Picture[] = [
  { name: "infobar/trim", width: 8, height: 8, kind: "tinted", pixels: once(trim) },
];
