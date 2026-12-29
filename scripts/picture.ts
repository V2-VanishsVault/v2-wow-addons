/** Makes a picture smaller, for the icons that are pictures (firefly.ts, jewel.ts). */

/**
 * RGBA bytes at size x size from a square picture of red, green and blue times alpha, then alpha,
 * all 0 to 1: each pixel is the mean of the part of the picture it covers.
 */
export function shrink(from: Float64Array, width: number, size: number): Uint8Array {
  const scale = width / size;
  const out = new Uint8Array(size * size * 4);
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0, 0];
      for (let v = Math.floor(y * scale); v < Math.min(width, (y + 1) * scale); v++) {
        const tall = Math.min(v + 1, (y + 1) * scale) - Math.max(v, y * scale);
        for (let u = Math.floor(x * scale); u < Math.min(width, (x + 1) * scale); u++) {
          const part = tall * (Math.min(u + 1, (x + 1) * scale) - Math.max(u, x * scale));
          for (let c = 0; c < 4; c++)
            sum[c] = (sum[c] ?? 0) + part * (from[(v * width + u) * 4 + c] ?? 0);
        }
      }
      const a = sum[3] ?? 0;
      const i = (y * size + x) * 4;
      if (a <= 0) continue;
      for (let c = 0; c < 3; c++) out[i + c] = Math.round(((sum[c] ?? 0) / a) * 255);
      out[i + 3] = Math.round((a / (scale * scale)) * 255);
    }
  }
  return out;
}
