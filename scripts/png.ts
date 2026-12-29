/**
 * PNG files for the texture scripts: a plain encoder, a packer that finds a small file with the same
 * pixels, and a decoder for both. No dependencies but zlib.
 *
 * DaylightUI ships 8-bit RGB and RGBA files with every row filter, and the game draws them. So packPng
 * writes only those: no palettes, no gray, no 16 bits, no interlacing.
 */
import { constants, deflateSync, inflateSync } from "node:zlib";

const CRC_TABLE = (() => {
  const table = new Uint32Array(256);
  for (let n = 0; n < 256; n++) {
    let c = n;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
    table[n] = c >>> 0;
  }
  return table;
})();

export function crc32(bytes: Uint8Array): number {
  let c = 0xffffffff;
  for (const b of bytes) c = (CRC_TABLE[(c ^ b) & 0xff] ?? 0) ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type: string, data: Uint8Array): Uint8Array {
  const out = new Uint8Array(12 + data.length);
  const view = new DataView(out.buffer);
  view.setUint32(0, data.length);
  for (let i = 0; i < 4; i++) out[4 + i] = type.charCodeAt(i);
  out.set(data, 8);
  view.setUint32(8 + data.length, crc32(out.subarray(4, 8 + data.length)));
  return out;
}

const PNG_SIGNATURE = new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]);

type Channels = 3 | 4;

function join(parts: readonly Uint8Array[]): Uint8Array {
  const out = new Uint8Array(parts.reduce((sum, p) => sum + p.length, 0));
  let o = 0;
  for (const p of parts) {
    out.set(p, o);
    o += p.length;
  }
  return out;
}

function pngFile(width: number, height: number, channels: Channels, data: Uint8Array): Uint8Array {
  const ihdr = new Uint8Array(13);
  const view = new DataView(ihdr.buffer);
  view.setUint32(0, width);
  view.setUint32(4, height);
  ihdr[8] = 8; // bit depth
  ihdr[9] = channels === 4 ? 6 : 2; // RGBA or RGB
  return join([
    PNG_SIGNATURE,
    chunk("IHDR", ihdr),
    chunk("IDAT", data),
    chunk("IEND", new Uint8Array(0)),
  ]);
}

/** What a row filter predicts for a byte, from the ones to the left, above, and above left. */
function predict(filter: number, left: number, up: number, corner: number): number {
  if (filter === 1) return left;
  if (filter === 2) return up;
  if (filter === 3) return (left + up) >> 1;
  if (filter !== 4) return 0;
  const p = left + up - corner;
  const a = Math.abs(p - left);
  const b = Math.abs(p - up);
  const c = Math.abs(p - corner);
  return a <= b && a <= c ? left : b <= c ? up : corner;
}

const FILTERS = [0, 1, 2, 3, 4] as const;

/** An image's rows, each with the filter byte first, all with one filter. */
function filtered(pixels: Uint8Array, line: number, channels: Channels, filter: number) {
  const height = pixels.length / line;
  const out = new Uint8Array(height * (line + 1));
  let o = 0;
  for (let y = 0; y < height; y++) {
    out[o++] = filter;
    const at = y * line;
    for (let x = 0; x < line; x++) {
      const left = x >= channels ? (pixels[at + x - channels] as number) : 0;
      const up = y > 0 ? (pixels[at + x - line] as number) : 0;
      const corner = x >= channels && y > 0 ? (pixels[at + x - line - channels] as number) : 0;
      out[o++] = (pixels[at + x] as number) - predict(filter, left, up, corner);
    }
  }
  return out;
}

/** Each row from the filter whose bytes, read as signed, add up to the least: the usual guess. */
function mixed(byFilter: readonly Uint8Array[], line: number): Uint8Array {
  const out = new Uint8Array(byFilter[0] as Uint8Array);
  for (let at = 0; at < out.length; at += line + 1) {
    let least = Number.POSITIVE_INFINITY;
    for (const rows of byFilter) {
      let sum = 0;
      for (let i = at + 1; i <= at + line; i++) {
        const v = rows[i] as number;
        sum += v < 128 ? v : 256 - v;
      }
      if (sum >= least) continue;
      least = sum;
      out.set(rows.subarray(at, at + line + 1), at);
    }
  }
  return out;
}

/** An RGBA PNG (color type 6, 8 bits), top row first, filter 0; `level` is the zlib level (tests vary it). */
export function encodePng(width: number, height: number, rgba: Uint8Array, level = 9): Uint8Array {
  const rows = filtered(rgba, width * 4, 4, 0);
  return pngFile(width, height, 4, new Uint8Array(deflateSync(rows, { level })));
}

/** The smallest file we find with exactly these pixels: RGB when all are opaque, else RGBA. */
export function packPng(width: number, height: number, rgba: Uint8Array): Uint8Array {
  let opaque = true;
  for (let i = 3; i < rgba.length; i += 4) if (rgba[i] !== 255) opaque = false;
  const pixels = opaque ? rgba.filter((_, i) => i % 4 !== 3) : rgba;
  const channels: Channels = opaque ? 3 : 4;
  const line = width * channels;
  const byFilter = FILTERS.map((f) => filtered(pixels, line, channels, f));
  const pack = (rows: Uint8Array, strategy: number, memLevel: number) => ({
    rows,
    data: new Uint8Array(deflateSync(rows, { level: 9, memLevel, strategy })),
  });
  const smaller = <T extends { data: Uint8Array }>(a: T, b: T): T =>
    b.data.length < a.data.length ? b : a;
  // The filters first, then the other zlib settings on the best of them.
  const { rows, data } = [...byFilter, mixed(byFilter, line)]
    .map((r) => pack(r, constants.Z_DEFAULT_STRATEGY, 9))
    .reduce(smaller);
  const best = [
    { data },
    pack(rows, constants.Z_DEFAULT_STRATEGY, 8),
    pack(rows, constants.Z_FILTERED, 9),
    pack(rows, constants.Z_FILTERED, 8),
  ].reduce(smaller);
  return pngFile(width, height, channels, best.data);
}

/** Reads an 8-bit RGB or RGBA PNG without interlacing: width, height and RGBA bytes. */
export function decodePng(bytes: Uint8Array): { width: number; height: number; rgba: Uint8Array } {
  for (let i = 0; i < 8; i++) if (bytes[i] !== PNG_SIGNATURE[i]) throw new Error("not a PNG");
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let o = 8;
  let width = 0;
  let height = 0;
  let channels: Channels = 4;
  const idat: Uint8Array[] = [];
  while (o < bytes.length) {
    const length = view.getUint32(o);
    const type = String.fromCharCode(...bytes.subarray(o + 4, o + 8));
    const data = bytes.subarray(o + 8, o + 8 + length);
    if (crc32(bytes.subarray(o + 4, o + 8 + length)) !== view.getUint32(o + 8 + length)) {
      throw new Error(`PNG chunk ${type} has a bad CRC`);
    }
    if (type === "IHDR") {
      width = view.getUint32(o + 8);
      height = view.getUint32(o + 12);
      if (data[8] !== 8 || (data[9] !== 6 && data[9] !== 2) || data[12] !== 0)
        throw new Error("not an 8-bit RGB or RGBA PNG without interlacing");
      channels = data[9] === 6 ? 4 : 3;
    } else if (type === "IDAT") idat.push(data);
    o += 12 + length;
  }
  const raw = new Uint8Array(inflateSync(join(idat)));
  const line = width * channels;
  if (raw.length !== height * (line + 1)) throw new Error("PNG data has the wrong length");
  const pixels = new Uint8Array(height * line);
  for (let y = 0; y < height; y++) {
    const filter = raw[y * (line + 1)] ?? 0;
    if (filter > 4) throw new Error(`PNG row filter ${filter} does not exist`);
    const at = y * line;
    for (let x = 0; x < line; x++) {
      const left = x >= channels ? (pixels[at + x - channels] ?? 0) : 0;
      const up = y > 0 ? (pixels[at + x - line] ?? 0) : 0;
      const corner = x >= channels && y > 0 ? (pixels[at + x - line - channels] ?? 0) : 0;
      pixels[at + x] = (raw[y * (line + 1) + 1 + x] ?? 0) + predict(filter, left, up, corner);
    }
  }
  if (channels === 4) return { width, height, rgba: pixels };
  const rgba = new Uint8Array(width * height * 4).fill(255);
  for (let i = 0; i < width * height; i++) rgba.set(pixels.subarray(i * 3, i * 3 + 3), i * 4);
  return { width, height, rgba };
}
