// Finds the smallest size at which a picture still looks like the drawing.
export type Picture = { size: number; alpha: Float32Array };

function half(p: Picture): Picture {
  const size = p.size / 2;
  const alpha = new Float32Array(size * size);
  const at = (i: number) => p.alpha[i] as number;
  for (let y = 0; y < size; y++)
    for (let x = 0; x < size; x++) {
      const i = y * 2 * p.size + x * 2;
      alpha[y * size + x] = (at(i) + at(i + 1) + at(i + p.size) + at(i + p.size + 1)) / 4;
    }
  return { size, alpha };
}

/** A picture as shown at n pixels: bilinear, 3 by 3 samples a pixel, turned a little so no grid lines up. */
function shown(p: Picture, n: number): Float32Array {
  const out = new Float32Array(n * n);
  const c = Math.cos(0.3);
  const s = Math.sin(0.3);
  const at = (x: number, y: number) =>
    x < 0 || y < 0 || x >= p.size || y >= p.size ? 0 : (p.alpha[y * p.size + x] as number);
  for (let y = 0; y < n; y++)
    for (let x = 0; x < n; x++) {
      let v = 0;
      for (let q = 0; q < 9; q++) {
        const X = (x + ((q % 3) + 0.5) / 3) / n - 0.5;
        const Y = (y + (Math.floor(q / 3) + 0.5) / 3) / n - 0.5;
        const u = (X * c + Y * s + 0.5) * p.size - 0.5;
        const t = (-X * s + Y * c + 0.5) * p.size - 0.5;
        const i = Math.floor(u);
        const j = Math.floor(t);
        v +=
          (at(i, j) * (1 - u + i) + at(i + 1, j) * (u - i)) * (1 - t + j) +
          (at(i, j + 1) * (1 - u + i) + at(i + 1, j + 1) * (u - i)) * (t - j);
      }
      out[y * n + x] = v / 9;
    }
  return out;
}

/** Halves a picture while 99 of 100 lit pixels stay within `limit` of 255 of the drawing at n pixels, down to 32 texels. */
export function shrink(drawn: Picture, n: number, limit: number): Picture {
  const wanted = shown(drawn, n);
  let keep = drawn;
  for (let next = drawn; next.size > 32; ) {
    next = half(next);
    const got = shown(next, n);
    const off: number[] = [];
    for (let i = 0; i < got.length; i++) {
      const a = wanted[i] as number;
      const b = got[i] as number;
      if (a > 2 || b > 2) off.push(Math.abs(b - a));
    }
    off.sort((a, b) => a - b);
    if ((off[Math.floor(off.length * 0.99)] ?? 0) > limit) break;
    keep = next;
  }
  return keep;
}
