import { describe, expect, test } from "bun:test";
import { readdirSync, readFileSync, statSync } from "node:fs";
import { join, resolve } from "node:path";
import { BUDGET, hash, LAYOUT, OUT, SHIPPED } from "../tools/cast-bar-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { cells, type Look, type Measure, measure, seam, USUAL } from "./cast-art-sheet.ts";
import { decodePng } from "./png.ts";

const ROOT = resolve(import.meta.dir, "..");
const LUA = readFileSync(join(ROOT, "addons/Lustre/CastBar/SchoolArt.lua"), "utf8");
const names = readdirSync(OUT).sort();

describe("the files of the cast bar's decorations", () => {
  test("are the ones the build made", () => {
    const pinned = JSON.parse(readFileSync(SHIPPED, "utf8")) as Record<string, string>;
    expect(names).toEqual(Object.keys(pinned).sort());
    for (const name of names) expect(hash(readFileSync(join(OUT, name)))).toBe(pinned[name] ?? "");
  });
  test("have sides the game can load, and stay within the budget", () => {
    let all = 0;
    for (const name of names) {
      const bytes = new Uint8Array(readFileSync(join(OUT, name)));
      const made = name.endsWith(".blp") ? decodeBlp(bytes) : decodePng(bytes);
      for (const side of [made.width, made.height]) expect(Math.log2(side) % 1).toBe(0);
      all += statSync(join(OUT, name)).size;
    }
    expect(all).toBeLessThan(BUDGET);
  });
  test("are all used", () => {
    for (const name of names) expect(LUA).toContain(name.replace(/\.\w+$/, ""));
  });
  test("have as many pictures as the AddOn thinks", () => {
    for (const name of ["fire", "smoke", "vine", "thread", "arc"] as const)
      expect(LUA).toMatch(new RegExp(`ROWS = \\{[^}]*\\b${name} = ${LAYOUT[name].rows}\\b`));
    const { rows, frames } = LAYOUT.lick;
    expect(LUA).toContain(`LICK = { rows = ${rows}, frames = ${frames} }`);
    expect(LUA).toMatch(new RegExp(`ROWS = \\{[^}]*\\binside = ${LAYOUT.inside.length}\\b`));
    expect(LUA).toContain(`SCHOOLS = { ${LAYOUT.inside.map((id) => `"${id}"`).join(", ")} }`);
  });
});

/** ADR-0195: how far, and how much. */
const REACH = 0.3;
const LOOSE = 0.45;
const EDGE = 1 / 3;
const FRONT = 1 / 6;
const moments = Array.from({ length: 25 }, (_, i) => ((i + 1) / 25).toFixed(2)).join(",");

function worst(look: Look): Map<string, Measure> {
  const out = new Map<string, Measure>();
  for (const cell of cells(look)) {
    const now = measure(cell, look);
    const old = out.get(cell.school) ?? { reach: 0, loose: 0, top: 0, foot: 0, front: 0 };
    for (const key of Object.keys(now) as (keyof Measure)[])
      old[key] = Math.max(old[key], now[key]);
    out.set(cell.school, old);
  }
  return out;
}

describe("the budget of a decoration over a whole cast (ADR-0195)", () => {
  const looks: [string, Look][] = [
    ["the usual bar", { ...USUAL, moments }],
    ["a long cast", { ...USUAL, seconds: 8, moments }],
    ["slanted ends", { ...USUAL, left: -0.3, right: 0.3, moments }],
    ["an icon, from the right", { ...USUAL, past: 27, back: true, moments }],
    ["a low bar", { ...USUAL, wide: 200, tall: 14, moments }],
    ["a tall bar", { ...USUAL, wide: 360, tall: 40, moments }],
    ["standing still", { ...USUAL, moments: "rest" }],
  ];
  for (const [name, look] of looks)
    test(name, () => {
      const over: string[] = [];
      const all = worst(look);
      expect(all.size).toBe(8);
      for (const [school, m] of all) {
        if (process.env.SHOW) console.log(name, school, m);
        if (m.reach > REACH) over.push(`${school} reaches ${m.reach.toFixed(2)} H`);
        if (m.loose > LOOSE) over.push(`${school}'s loose pieces reach ${m.loose.toFixed(2)} H`);
        if (m.top > EDGE) over.push(`${school} covers ${m.top.toFixed(2)} of the top`);
        if (m.foot > EDGE) over.push(`${school} covers ${m.foot.toFixed(2)} of the foot`);
        if (m.front > FRONT) over.push(`${school} covers ${m.front.toFixed(2)} of the front`);
      }
      expect(over).toEqual([]);
    }, 60_000);
});

describe("a strand that goes round the bar", () => {
  const winds = ["fire", "shadow", "holy", "nature"];
  /** So much is the border's line. */
  const LINE = 1.25;
  test("is clear of the bar where it goes behind it", () => {
    const look: Look = { ...USUAL, moments, schools: winds };
    const over = cells(look)
      .map((c) => ({ at: `${c.school} ${c.share}`, deep: seam(c, look) }))
      .filter((m) => m.deep > LINE);
    expect(over).toEqual([]);
  });
  test("is not too faint to be seen: from a third of the cast on it stands out somewhere", () => {
    const look: Look = { ...USUAL, moments, schools: winds };
    const all = cells(look).filter((c) => c.share >= 0.3);
    for (const school of winds) {
      const far = all.filter((c) => c.school === school).map((c) => measure(c, look).reach);
      far.sort((a, b) => a - b);
      expect(far[far.length >> 1] ?? 0).toBeGreaterThan(0.12);
    }
  });
});
