#!/usr/bin/env bun
/**
 * The seventeen circles of the pack Lustre Circles (ADR-0152), our own work: line art drawn by code. pack-a.ts and
 * pack-b.ts say what there is, addons/LustreCircles/Designs/ how it turns and is colored. The files in
 * addons/LustreCircles/Textures/ are pinned by their SHA-256 (scripts/pinned-textures.ts).
 *
 *   bun scripts/circles/pack.ts build [id...]   draw into addons/LustreCircles/Textures/ and pin; without ids it also
 *                                               removes pictures that are no longer drawn
 *   bun scripts/circles/pack.ts draw [id...]    draw all again and compare the pixels with the pinned files
 *   bun scripts/circles/pack.ts check           quick, draws nothing: files, list and budget (part of check:textures)
 *
 * Every picture is white with its strength in alpha; the game colors it.
 */
import { createHash } from "node:crypto";
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  statSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join } from "node:path";
import {
  PACK_DIR,
  PACK_PINNED,
  type PinnedPicture,
  pinnedProblem,
  writePackPins,
} from "../pinned-textures.ts";
import { decodePng, packPng } from "../png.ts";
import type { Layer } from "./light.ts";

/** The budgets in bytes: what the pack may take, and one circle of it. */
export const PACK_BUDGET = 2.5 * 1024 * 1024;
export const CIRCLE_BUDGET = 160 * 1024;

type Pictures = Readonly<Record<string, () => Layer>>;

/** Loaded only to draw: the check needs none of the drawing code. */
async function pictures(): Promise<Pictures> {
  const [{ PACK_A }, { PACK_B }] = await Promise.all([
    import("./pack-a.ts"),
    import("./pack-b.ts"),
  ]);
  for (const name of Object.keys(PACK_B))
    if (name in PACK_A) throw new Error(`${name} is in pack-a.ts and in pack-b.ts`);
  return { ...PACK_A, ...PACK_B };
}

const idOf = (name: string): string => name.slice(0, name.indexOf("-"));

function pixels({ alpha }: Layer): Uint8Array {
  const out = new Uint8Array(alpha.length * 4).fill(255);
  alpha.forEach((a, i) => {
    out[i * 4 + 3] = a;
  });
  return out;
}

/** What is wrong with the files as they are on disk. */
export function packProblems(
  dir: string = PACK_DIR,
  pins: readonly PinnedPicture[] = PACK_PINNED,
  budget: number = PACK_BUDGET,
  each: number = CIRCLE_BUDGET,
): string[] {
  const problems = pins.flatMap((p) => pinnedProblem(p, dir) ?? []);
  const known = new Set(pins.map((p) => `${p.name}.png`));
  const sizes = new Map<string, number>();
  for (const file of existsSync(dir) ? readdirSync(dir).sort() : []) {
    if (!known.has(file))
      problems.push(`textures: ${join(dir, file)} is not in pinned-textures.json`);
    sizes.set(idOf(file), (sizes.get(idOf(file)) ?? 0) + statSync(join(dir, file)).size);
  }
  let all = 0;
  for (const [id, bytes] of sizes) {
    all += bytes;
    if (bytes > each)
      problems.push(`textures: the circle ${id} takes ${bytes} bytes, over its budget of ${each}`);
  }
  if (all > budget)
    problems.push(`textures: Lustre Circles takes ${all} bytes, over the budget of ${budget}`);
  return problems;
}

async function build(ids: readonly string[]): Promise<void> {
  const all = await pictures();
  const wanted = (name: string) => ids.length === 0 || ids.includes(idOf(name));
  const pins = new Map<string, PinnedPicture>();
  mkdirSync(PACK_DIR, { recursive: true });
  for (const [name, draw] of Object.entries(all).filter(([name]) => wanted(name))) {
    const layer = draw();
    const bytes = packPng(layer.size, layer.size, pixels(layer));
    writeFileSync(join(PACK_DIR, `${name}.png`), bytes);
    pins.set(name, {
      name,
      set: "pack-circles",
      width: layer.size,
      height: layer.size,
      kind: name.endsWith("-wedge") ? "mask" : "light",
      sha256: createHash("sha256").update(bytes).digest("hex"),
    });
  }
  for (const file of readdirSync(PACK_DIR))
    if (file.endsWith(".png") && wanted(file) && !pins.has(file.slice(0, -4)))
      unlinkSync(join(PACK_DIR, file));
  writePackPins([...pins.values()], wanted);
  console.log(`circles of the pack: ${pins.size} pictures pinned`);
}

async function compare(ids: readonly string[]): Promise<string[]> {
  const all = await pictures();
  const wanted = (name: string) => ids.length === 0 || ids.includes(idOf(name));
  const problems = PACK_PINNED.filter((p) => wanted(p.name) && !(p.name in all)).map(
    (p) => `${p.name}: pinned, but not drawn`,
  );
  const pinned = new Set(PACK_PINNED.map((p) => p.name));
  for (const [name, draw] of Object.entries(all).filter(([name]) => wanted(name))) {
    if (!pinned.has(name)) {
      problems.push(`${name}: drawn, but not pinned`);
      continue;
    }
    const file = decodePng(new Uint8Array(readFileSync(join(PACK_DIR, `${name}.png`))));
    const layer = draw();
    if (file.width !== layer.size || Buffer.compare(file.rgba, pixels(layer)) !== 0)
      problems.push(`${name}: the drawing has other pixels than the pinned file`);
  }
  return problems;
}

if (import.meta.main) {
  const [command, ...ids] = process.argv.slice(2);
  if (command === "build") await build(ids);
  else if (command === "draw" || command === "check") {
    const problems = [...packProblems(), ...(command === "draw" ? await compare(ids) : [])];
    for (const problem of problems) console.error(problem);
    if (problems.length > 0) process.exit(1);
    console.log(`circles of the pack ${command}: OK (${PACK_PINNED.length} pictures)`);
  } else {
    console.error("usage: bun scripts/circles/pack.ts build [id...] | draw [id...] | check");
    process.exit(1);
  }
}
