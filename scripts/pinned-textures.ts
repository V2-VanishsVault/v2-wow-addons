#!/usr/bin/env bun
/**
 * Lustre's pinned pictures: approved files that `bun run textures:build` does not draw. The file in
 * addons/Lustre/Textures/ is what ships; pinned-textures.json holds its size, kind, set and SHA-256.
 *
 *   bun scripts/pinned-textures.ts add <set> <file.png>...
 *       Copies approved files into the set's place and lists them. A file that packs smaller with exactly
 *       the same pixels is packed.
 *       Run `bun run textures:build` afterwards: it writes the manifest.
 *
 * The sets, and why each is pinned:
 *   real     ornament-<id>-<shape>-real: the realistic portrait images. AI-made from our own drawings
 *            (ornament-textures.ts), then fitted to them. Kind "art". The AI pictures and the fitting are
 *            in tools/lustre-art/. `bun tools/lustre-art/fit.ts check` fits them again and compares.
 *   circles  circles/<id>-<layer>: the twelve class circles, our own work (ADR-0051), all drawn by
 *            scripts/circles/. Kind "light", and "mask" for the wedges. Drawing them takes too long for
 *            `bun run check`. `bun scripts/circles/build.ts check` draws them again and compares.
 *   arrows   arrows/<name>: the layers of the arrows (ADR-0113), the owner's own art and our drawings to its
 *            shape, all made by tools/lustre-arrows/build.ts. Kind "tinted" for metals and gems, "art" for the
 *            black outlines and the clear picture. Pinned because drawing them needs ImageMagick.
 *            `bun tools/lustre-arrows/build.ts check` draws them again and compares.
 *   bars     bars/<name>: the realistic bar textures, gray strips cut from the AI-made pictures of the Info Bar by
 *            tools/bar-texture-art/build.ts, which also pins them. Kind "bar". Pinned because cutting them needs
 *            ImageMagick. `bun tools/bar-texture-art/build.ts check` cuts them again and compares.
 *   pack-circles  <id>-<art>: the seventeen circles of the pack Lustre Circles (ADR-0152), our own work, drawn by
 *            scripts/circles/pack.ts, which also pins them. The one set that is not Lustre's: it lies in
 *            addons/LustreCircles/Textures/, and is in PACK_PINNED and not in PINNED.
 */
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { basename, dirname, join, resolve } from "node:path";
import { decodePng, packPng } from "./png.ts";
import type { PictureKind } from "./texture-kit.ts";

export type PinnedSet = "real" | "circles" | "arrows" | "bars" | "pack-circles";
export type PinnedPicture = {
  /** The path under Textures/, without the extension. */
  name: string;
  set: PinnedSet;
  width: number;
  height: number;
  kind: PictureKind;
  sha256: string;
};

const DIR = resolve(import.meta.dir, "..", "addons", "Lustre", "Textures");
/** Where the pictures of Lustre Circles are. */
export const PACK_DIR = resolve(import.meta.dir, "..", "addons", "LustreCircles", "Textures");
export const PINNED_FILE = join(import.meta.dir, "pinned-textures.json");

const byName = (a: { name: string }, b: { name: string }): number =>
  a.name < b.name ? -1 : a.name > b.name ? 1 : 0;

const ALL = (JSON.parse(readFileSync(PINNED_FILE, "utf8")) as PinnedPicture[]).sort(byName);
/** Every pinned picture of Lustre, in file-name order. */
export const PINNED: readonly PinnedPicture[] = ALL.filter((p) => p.set !== "pack-circles");
/** Those of Lustre Circles. */
export const PACK_PINNED: readonly PinnedPicture[] = ALL.filter((p) => p.set === "pack-circles");

/** True for a path under Textures/ where only pinned pictures belong. */
export const isPinnedPath = (path: string): boolean =>
  /^(circles|arrows|bars)\//.test(path) || /^ornament-.*-real\.png$/.test(path);

const sha256 = (bytes: Uint8Array): string => createHash("sha256").update(bytes).digest("hex");

/** What is wrong with a pinned picture's file in a folder, or nothing. */
export function pinnedProblem(p: PinnedPicture, dir: string = DIR): string | undefined {
  const path = join(dir, `${p.name}.png`);
  if (!existsSync(path))
    return `textures: ${path} is missing; it is a source file, restore it from Git`;
  if (sha256(readFileSync(path)) !== p.sha256)
    return `textures: ${path} is not the approved file (its SHA-256 is not the one in pinned-textures.json)`;
  return undefined;
}

function kindOf(set: PinnedSet, name: string): PictureKind {
  if (set === "real") return "art";
  if (set === "bars") return "bar";
  if (set === "arrows") return /-(metal|gem)$/.test(name) ? "tinted" : "art";
  return /-wedge$/.test(name) ? "mask" : "light";
}

/**
 * Writes the list anew with these pictures of Lustre Circles in place of those that drawn() is true for. The list is
 * read again here, so what another run pinned meanwhile stays.
 */
export function writePackPins(
  pins: readonly PinnedPicture[],
  drawn: (name: string) => boolean,
): void {
  const now = JSON.parse(readFileSync(PINNED_FILE, "utf8")) as PinnedPicture[];
  const list = [...now.filter((p) => p.set !== "pack-circles" || !drawn(p.name)), ...pins].sort(
    byName,
  );
  writeFileSync(PINNED_FILE, `${JSON.stringify(list, null, 2)}\n`);
}

/** The entry and the packed file for an approved picture. */
export function pin(set: PinnedSet, file: string): { entry: PinnedPicture; bytes: Uint8Array } {
  const approved = new Uint8Array(readFileSync(file));
  const { width, height, rgba } = decodePng(approved);
  const base = basename(file, ".png");
  const name = set === "real" ? base : `${set}/${base}`;
  if (!isPinnedPath(`${name}.png`)) throw new Error(`${file} is not named like the set "${set}"`);
  const packed = packPng(width, height, rgba);
  const bytes = packed.length < approved.length ? packed : approved;
  const kind = kindOf(set, name);
  return { entry: { name, set, width, height, kind, sha256: sha256(bytes) }, bytes };
}

if (import.meta.main) {
  const [command, set, ...files] = process.argv.slice(2);
  const known = set === "real" || set === "circles" || set === "arrows" || set === "bars";
  if (command !== "add" || !known || files.length === 0) {
    console.error(
      "usage: bun scripts/pinned-textures.ts add real|circles|arrows|bars <file.png>...",
    );
    process.exit(1);
  }
  const entries = new Map(ALL.map((p) => [p.name, p]));
  for (const file of files) {
    const { entry, bytes } = pin(set, file);
    const path = join(DIR, `${entry.name}.png`);
    mkdirSync(dirname(path), { recursive: true });
    writeFileSync(path, bytes);
    entries.set(entry.name, entry);
    console.log(`pinned: ${entry.name}, ${bytes.length} bytes`);
  }
  const list = [...entries.values()].sort(byName);
  writeFileSync(PINNED_FILE, `${JSON.stringify(list, null, 2)}\n`);
}
