#!/usr/bin/env bun
/**
 * The AddOn-list icons (".toc ## IconTexture"), our own work (ADR-0021): pictures of 64 by 64, and a larger
 * copy of each for CurseForge and Wago. Lustre, its pack, Guide Tandem and Sundry are DaylightUI plugins, so they take the dark
 * rounded tile and the blue, purple and orange blend that family of icons shares (jewel.ts, ADR-0130,
 * ADR-0131). Lightning Bug is only the bug and its light, on nothing (firefly.ts, ADR-0129).
 *
 *   bun scripts/icons.ts build    write addons/<AddOn>/Media/icon.png, and the store icons
 *   bun scripts/icons.ts check    fail when an icon is missing or stale
 *
 * The output is deterministic: the same script writes the same bytes on every machine.
 */
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { deflateSync } from "node:zlib";
import { ART_SIZE, firefly, glow } from "./firefly.ts";
import { arrow, circles, jewel, postcard, pouch } from "./jewel.ts";

const ROOT = resolve(import.meta.dir, "..");
/** An icon's width and height in pixels. */
export const SIZE = 64;
/** CurseForge's size for a project's picture. */
export const STORE_SIZE = ART_SIZE;

export type Icon = {
  addon: string;
  /** The larger copy for CurseForge and Wago, from the repository's root. */
  store: string;
  /** The icon as RGBA bytes, top row first, straight (not premultiplied) alpha. */
  draw: (size: number) => Uint8Array;
};

export const ICONS: readonly Icon[] = [
  { addon: "!LightningBug", store: "docs/store/LightningBug-icon.png", draw: firefly },
  { addon: "Lustre", store: "docs/store/Lustre-icon.png", draw: jewel },
  { addon: "GuideTandem", store: "docs/store/GuideTandem-icon.png", draw: arrow },
  { addon: "Sundry", store: "docs/store/Sundry-icon.png", draw: pouch },
  { addon: "LustreCircles", store: "docs/store/LustreCircles-icon.png", draw: circles },
  { addon: "LustrePostcards", store: "docs/store/LustrePostcards-icon.png", draw: postcard },
];

export function iconPath(icon: Icon, root = ROOT): string {
  return join(root, "addons", icon.addon, "Media", "icon.png");
}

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
  for (const byte of bytes) c = (CRC_TABLE[(c ^ byte) & 0xff] as number) ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

function chunk(type: string, data: Uint8Array): Buffer {
  const head = Buffer.alloc(8);
  head.writeUInt32BE(data.length, 0);
  head.write(type, 4, "latin1");
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([head.subarray(4), data])), 0);
  return Buffer.concat([head, data, crc]);
}

/** RGBA bytes as a PNG: 8-bit RGBA, no interlace, filter 0 on every row. */
export function encodePng(rgba: Uint8Array, width = SIZE, height = SIZE): Buffer {
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  const raw = Buffer.alloc(height * (width * 4 + 1));
  for (let y = 0; y < height; y++) {
    raw[y * (width * 4 + 1)] = 0;
    raw.set(rgba.subarray(y * width * 4, (y + 1) * width * 4), y * (width * 4 + 1) + 1);
  }
  return Buffer.concat([
    Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
    chunk("IHDR", ihdr),
    chunk("IDAT", deflateSync(raw, { level: 9 })),
    chunk("IEND", new Uint8Array(0)),
  ]);
}

/** Every file this writes, with its bytes: the icons, and the light of Lightning Bug's button. */
export function files(root = ROOT): { path: string; png: Buffer }[] {
  const light = {
    path: join(root, "addons", "!LightningBug", "Media", "glow.png"),
    png: encodePng(glow(SIZE)),
  };
  const icons = ICONS.flatMap((icon) => [
    { path: iconPath(icon, root), png: encodePng(icon.draw(SIZE)) },
    {
      path: join(root, icon.store),
      png: encodePng(icon.draw(STORE_SIZE), STORE_SIZE, STORE_SIZE),
    },
  ]);
  return [...icons, light];
}

/** Every icon that is missing or differs from what the script draws; empty when all are fresh. */
export function check(root = ROOT): string[] {
  const problems: string[] = [];
  for (const { path, png } of files(root)) {
    if (!existsSync(path)) problems.push(`missing ${path}`);
    else if (!readFileSync(path).equals(png))
      problems.push(`stale ${path} (run bun scripts/icons.ts build)`);
  }
  return problems;
}

export function build(root = ROOT): string[] {
  return files(root).map(({ path, png }) => {
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, png);
    return path;
  });
}

if (import.meta.main) {
  const command = process.argv[2];
  if (command === "build") for (const path of build()) console.log(path);
  else if (command === "check") {
    const problems = check();
    for (const problem of problems) console.error(problem);
    if (problems.length > 0) process.exit(1);
    console.log("icons check: OK");
  } else {
    console.error("usage: bun scripts/icons.ts build | check");
    process.exit(1);
  }
}
