#!/usr/bin/env bun
/**
 * The twelve class circles, our own work (ADR-0051): line art and invented scripts drawn by code. Each design is
 * drawn in its own worker, but that still takes too long for `bun run check:textures`: the files in
 * addons/Lustre/Textures/circles/ are pinned by their SHA-256 (scripts/pinned-textures.ts).
 *
 *   bun scripts/circles/build.ts check [design...]      draw every layer and compare its pixels with the pinned files
 *   bun scripts/circles/build.ts <folder> [design...]   draw every layer into a folder; bun scripts/pinned-textures.ts
 *                                                       add circles <folder>/*.png then pins them
 *
 * Every layer is white with its strength in alpha; the game colors it. Each circle has up to four cuts of
 * its line art: full, "-mid", "-small" and "-tiny". The game gets no smaller copies of a picture, so each
 * cut is drawn close to the size it is shown at. A picture ships at the smallest size that cannot be told
 * from the drawing at the largest size it is shown at.
 *
 * Every design also has a narrow version, "<id>-narrow-<layer>": the same drawings with their radii pressed together
 * (narrow.ts, ADR-0148).
 *
 * The files: astral, moonscript and summoner (mage) each have a raster and a script of their own. The other nine
 * share light.ts and summoner-raster.ts, and one kit per family: warlock-kit.ts, holy-kit.ts (with holy-hand.ts, the
 * writing), martial-kit.ts and wild-kit.ts. How a design turns and is colored is data in CircleDesigns.lua.
 */
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { PINNED, pinnedProblem } from "../pinned-textures.ts";
import { decodePng, packPng } from "../png.ts";
import { astral } from "./astral.ts";
import type { Drawn, Layer } from "./light.ts";
import { moonscript } from "./moonscript.ts";
import { narrowed } from "./narrow.ts";
import { oathbound } from "./oathbound.ts";
import { rogue } from "./rogue.ts";
import { shrink } from "./shrink.ts";
import { stormcall } from "./stormcall.ts";
import { summoner } from "./summoner.ts";
import { vesper } from "./vesper.ts";
import { warlockHex } from "./warlock-hex.ts";
import { warlockSmoke } from "./warlock-smoke.ts";
import { warrior } from "./warrior.ts";
import { wildgrove } from "./wildgrove.ts";
import { wildhunt } from "./wildhunt.ts";

/** The mage circles' drawn layers by full name: 8-bit alpha of a square picture. */
export type Layers = Map<string, Uint8Array>;

const DESIGNS: Record<string, () => Drawn> = {
  astral: () => mage("astral", astral),
  summoner: () => mage("summoner", summoner),
  moonscript: () => mage("moonscript", moonscript),
  "warlock-smoke": warlockSmoke,
  "warlock-hex": warlockHex,
  oathbound,
  vesper,
  warrior,
  rogue,
  wildgrove,
  wildhunt,
  stormcall,
};

const TEXTURES = resolve(import.meta.dir, "..", "..", "addons", "Lustre", "Textures");

/** The largest size in pixels a cut of a mage circle is drawn at. 420 is a 4K screen with a large player frame. */
const FULL = 420;
const MID = 300;
const SMALL = 170;
const SHOWN: Record<string, number> = {
  "astral-spark": 40,
  "summoner-spark": 36,
  "moonscript-spark": 50,
};

function shownAt(name: string): number {
  if (name === "astral-wedge") return FULL * 1.5; // laid over 1.5 times the canvas
  const own = SHOWN[name];
  if (own) return own;
  if (name.endsWith("-mid")) return MID;
  // Moonscript has no mid cut: its small one is used there too.
  if (name.endsWith("-small")) return name.startsWith("moonscript") ? MID : SMALL;
  return FULL;
}

/** Drawn with the others, but Circles.lua uses the small cut there. */
const UNUSED = new Set([
  "astral-glow-tiny",
  "moonscript-moons-glow-tiny",
  "moonscript-triangles-glow-tiny",
  "moonscript-script-glow-tiny",
]);

/** A mage circle, finished. Line art keeps 43 steps of alpha (off by 3 of 255 at most), which packs smaller. */
function mage(id: string, draw: (layers: Layers) => void): Drawn {
  const layers: Layers = new Map();
  draw(layers);
  const out: Drawn = new Map();
  for (const [name, bytes] of layers) {
    if (UNUSED.has(name)) continue;
    const drawn = {
      size: Math.sqrt(bytes.length),
      alpha: Float32Array.from(bytes),
    };
    const limit = /bloom|wedge|(moons|triangles|script)-glow/.test(name) ? 8 : 4;
    const p = name.endsWith("-tiny") ? drawn : shrink(drawn, Math.round(shownAt(name)), limit);
    const soft = /glow|bloom|halo|wedge/.test(name);
    const alpha = Uint8Array.from(p.alpha, (a) =>
      Math.round(soft ? a : Math.round((Math.round((a / 255) * 42) / 42) * 255)),
    );
    out.set(name.slice(id.length + 1), { size: p.size, alpha });
  }
  return out;
}

/** White, with the layer in alpha. */
function pixels({ alpha }: Layer): Uint8Array {
  const out = new Uint8Array(alpha.length * 4).fill(255);
  alpha.forEach((a, i) => {
    out[i * 4 + 3] = a;
  });
  return out;
}

/** Draws one design in a worker: this file, started again. */
function inWorker(id: string): Promise<Drawn> {
  return new Promise((done, fail) => {
    const worker = new Worker(import.meta.url);
    worker.onmessage = (event: MessageEvent<Drawn>) => {
      worker.terminate();
      done(event.data);
    };
    worker.onerror = (event) => fail(new Error(`${id}: ${event.message}`));
    worker.postMessage(id);
  });
}

/** What differs between the drawn layers of a design and its pinned files. */
function compare(id: string, drawn: Drawn): string[] {
  const problems: string[] = [];
  const pinned = new Map(
    PINNED.filter((p) => p.name.startsWith(`circles/${id}-`)).map((p) => [p.name, p]),
  );
  for (const [layer, picture] of drawn) {
    const name = `circles/${id}-${layer}`;
    const pin = pinned.get(name);
    pinned.delete(name);
    const problem = pin ? pinnedProblem(pin) : `${name}: not pinned`;
    if (problem) {
      problems.push(problem);
      continue;
    }
    const file = decodePng(new Uint8Array(readFileSync(join(TEXTURES, `${name}.png`))));
    if (file.width !== picture.size || Buffer.compare(file.rgba, pixels(picture)) !== 0)
      problems.push(`${name}: the drawing has other pixels than the pinned file`);
  }
  for (const name of pinned.keys()) problems.push(`${name}: pinned, but not drawn`);
  return problems;
}

async function main(args: string[]): Promise<number> {
  const [where, ...asked] = args;
  const ids = asked.length > 0 ? asked : Object.keys(DESIGNS);
  const unknown = ids.filter((id) => !DESIGNS[id]);
  if (!where || unknown.length > 0) {
    if (unknown.length > 0) console.error(`no design named ${unknown.join(", ")}`);
    console.error("usage: bun scripts/circles/build.ts check | <folder> [design...]");
    console.error(`designs: ${Object.keys(DESIGNS).join(", ")}`);
    return 1;
  }
  const all = await Promise.all(ids.map(async (id) => ({ id, drawn: await inWorker(id) })));
  const count = all.reduce((n, { drawn }) => n + drawn.size, 0);
  if (where === "check") {
    const problems = all.flatMap(({ id, drawn }) => compare(id, drawn));
    // A pinned circle that no design here draws has no source.
    for (const p of PINNED)
      if (
        p.set === "circles" &&
        !Object.keys(DESIGNS).some((id) => p.name.startsWith(`circles/${id}-`))
      )
        problems.push(`${p.name}: no script draws it`);
    for (const problem of problems) console.error(problem);
    if (problems.length > 0) return 1;
    console.log(`circles check: OK (${ids.length} designs, ${count} layers)`);
    return 0;
  }
  mkdirSync(where, { recursive: true });
  for (const { id, drawn } of all)
    for (const [layer, picture] of drawn)
      writeFileSync(
        join(where, `${id}-${layer}.png`),
        packPng(picture.size, picture.size, pixels(picture)),
      );
  console.log(`circles: ${count} layers in ${where}`);
  return 0;
}

if (!Bun.isMainThread) {
  self.onmessage = (event: MessageEvent<string>) => {
    const drawn = DESIGNS[event.data]?.();
    if (drawn) for (const [name, layer] of narrowed(event.data, drawn)) drawn.set(name, layer);
    self.postMessage(drawn);
  };
} else if (import.meta.main) {
  process.exit(await main(process.argv.slice(2)));
}
