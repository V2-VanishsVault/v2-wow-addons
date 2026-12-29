/**
 * Tests for scripts/lustre.ts: the accents are vivid, work as text colors and differ, every
 * gradient palette keeps each key's meaning and keeps the keys of a group apart, and the files on
 * disk are current.
 */
import { describe, expect, test } from "bun:test";
import { mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { type Rgb, srgbToOklab } from "./color.ts";
import { PACKS, rawLayers, readSampler } from "./gradients.ts";
import {
  ACCENT_PICKS,
  ACROSS,
  ARROW_COLORS,
  accentDistance,
  accentProblems,
  accentStops,
  accents,
  build,
  check,
  endsDistance,
  endsMixChroma,
  facets,
  GROUPS,
  type GradientPalette,
  gradientPalettes,
  keepsMeaning,
  MIN_ACCENT_APART,
  MIN_ACCENT_LIGHT,
  MIN_ENDS_APART,
  MIN_MIX_CHROMA,
  openWheel,
  outputs,
  type Pair,
  packPalette,
  pairDistance,
  paletteProblems,
  resample,
  trimDark,
  v2Colors,
} from "./lustre.ts";
import { readHexStylesheet, SOURCE_DIR } from "./palette.ts";

const sampler = readSampler();
const hex = readHexStylesheet(SOURCE_DIR);
const accentList = accents(sampler);
const palettes = gradientPalettes(sampler, hex);
const base = v2Colors(hex);

/** The stops of a CSS gradient, as the packs write them. */
const css = (value: string) => rawLayers(value)[0] ?? [];
const hexes = (colors: readonly (readonly number[])[]) =>
  colors.map((c) => c.map((v) => Math.round(v * 255)));

describe("accents", () => {
  test("the vivid packs give them all, with unique keys and names", () => {
    const counts = Object.fromEntries(PACKS.map((p) => [p.short, ACCENT_PICKS[p.short].length]));
    expect(counts).toEqual({
      color: 0,
      synthwave: 11,
      cyberpunk: 2,
      pastel: 0,
      pop: 14,
      "rare-earth": 3,
    });
    expect(accentList.length).toBe(30);
    expect(new Set(accentList.map((a) => a.key)).size).toBe(30);
    expect(new Set(accentList.map((a) => `${a.pack}: ${a.name}`)).size).toBe(30);
    for (const a of accentList) {
      expect(a.key).toMatch(/^[a-z]+(-[a-z]+)*$/);
      expect(a.pack).toMatch(/^V2 [A-Z]/);
      expect(a.name).toMatch(/^[A-Z]/);
    }
  });

  test("each has 3 to 5 vivid stops, readable on a dark window, with two different ends", () => {
    for (const a of accentList) expect([a.key, ...accentProblems(a.stops)]).toEqual([a.key]);
  });

  test("no two look the same, from left to right or from right to left", () => {
    accentList.forEach((a, i) => {
      for (const b of accentList.slice(i + 1))
        expect(accentDistance(a.stops, b.stops)).toBeGreaterThan(MIN_ACCENT_APART);
    });
  });

  test("the rules refuse what an accent must not be", () => {
    const red: Rgb = [1, 0.2, 0.2];
    const blue: Rgb = [0.1, 0.5, 1];
    const amber: Rgb = [1, 0.7, 0.1];
    expect(accentProblems([red, amber, blue])).toContain("two stops mix to gray");
    expect(accentProblems([red, [1, 0.4, 0.1], amber])).toEqual([]);
    expect(accentProblems([red, amber])).toEqual(["2 stops, not 3 to 5"]);
    expect(accentProblems([[0, 0, 0], red, amber])).toContain("a stop is too dark for text");
    expect(accentProblems([red, [0.45, 0.05, 0.85], blue])).toContain(
      "the middle is too dark for text",
    );
    expect(accentProblems([[1, 1, 1], red, amber])).toContain("a stop is almost white");
    expect(accentProblems([red, [0.6, 0.6, 0.62], amber])).toContain(
      "a stop is gray or washed out",
    );
    expect(
      accentProblems([
        [1, 0.8, 0.8],
        [1, 0.9, 0.7],
        [0.8, 0.9, 1],
      ]),
    ).toContain("not colorful enough");
    expect(accentProblems([red, amber, red])).toContain("the two ends look alike");
  });

  test("the way straight from the first stop to the last is vivid too, as glows go that way", () => {
    // Lime, turquoise, indigo: every neighbor mixes well, but lime and indigo make gray.
    const lime: Rgb = [0.52, 0.8, 0.09];
    const turquoise: Rgb = [0, 0.9, 0.82];
    const indigo: Rgb = [0.42, 0.3, 0.95];
    expect(accentProblems([lime, turquoise, indigo])).toEqual(["the two ends mix to gray"]);
    expect(endsMixChroma([lime, turquoise, indigo])).toBeLessThan(MIN_MIX_CHROMA);
    for (const a of accentList)
      expect([a.key, endsMixChroma(a.stops) >= MIN_MIX_CHROMA]).toEqual([a.key, true]);
  });

  test("a dark end is cut off, not painted lighter, and a long dark end is left to be refused", () => {
    const light = (c: Rgb) => srgbToOklab(...c)[0];
    // Dark purple to pink: a little of the start goes, the end stays as it was.
    const colors = trimDark(css("linear-gradient(#6a1ae0, #ff40c0)")).map((s) => s.color.rgb);
    expect(light(colors[0] as Rgb)).toBeGreaterThanOrEqual(MIN_ACCENT_LIGHT);
    expect(hexes(colors.slice(-1))).toEqual([[255, 64, 192]]);
    const bright = css("linear-gradient(#ff8000, #ffff00)");
    expect(trimDark(bright)).toEqual(bright);
    const black = css("linear-gradient(#000000, #200000 50%, #ff0000)");
    expect(light(trimDark(black)[0]?.color.rgb as Rgb)).toBeLessThan(MIN_ACCENT_LIGHT);
  });

  test("a wheel starts where its ends are most vivid", () => {
    // Opened as written, it would run from orange to purple, whose mix is a dull pink.
    const wheel = "conic-gradient(#ff9000, #ff2080, #a040ff, #ff9000)";
    const stops = accentStops(wheel, "synthwave");
    expect(accentProblems(stops)).toEqual([]);
    expect(endsMixChroma(stops)).toBeGreaterThan(endsMixChroma(resample(openWheel(css(wheel)))));
  });

  test("resample keeps a gradient's own stops instead of mixing them", () => {
    // Three stops are enough for a straight run.
    expect(hexes(resample(css("linear-gradient(#ff0000, #ffff00)")))).toEqual([
      [255, 0, 0],
      [255, 128, 0],
      [255, 255, 0],
    ]);
    // Four stops lie at thirds, not at quarters: all four survive, with one mix in the middle.
    const four = hexes(resample(css("linear-gradient(#ff0000, #00ff00, #0000ff, #ffff00)")));
    expect(four.length).toBe(5);
    expect([four[0], four[1], four[3], four[4]]).toEqual([
      [255, 0, 0],
      [0, 255, 0],
      [0, 0, 255],
      [255, 255, 0],
    ]);
  });

  test("a color wheel is opened, so its two ends differ", () => {
    const wheel = css("conic-gradient(#ff0000, #00ff00, #0000ff, #ff0000)");
    const [red, green, blue] = [
      [255, 0, 0],
      [0, 255, 0],
      [0, 0, 255],
    ];
    const colors = (turn: number) => hexes(openWheel(wheel, turn).map((s) => s.color.rgb));
    expect(colors(0)).toEqual([red, green, blue]);
    expect(colors(1)).toEqual([green, blue, red]);
    for (const turn of [0, 1])
      openWheel(wheel, turn).forEach((s, i) => {
        expect(s.pos).toBeCloseTo(i / 2, 6);
      });
    const line = css("linear-gradient(#ff0000, #00ff00)");
    expect(openWheel(line)).toEqual(line);
  });

  test("facets takes a jewel's shades once, from dark to light", () => {
    const jewel = css("conic-gradient(#3399ff, #0068d0, #007fff, #0068d0, #3399ff)");
    expect(hexes(facets(jewel))).toEqual([
      [0, 104, 208],
      [0, 127, 255],
      [51, 153, 255],
    ]);
  });
});

describe("gradient palettes", () => {
  test("V2 Colors comes first, ids are ours, and a pack with few matches gets no palette", () => {
    expect(palettes.map((p) => p.id)).toEqual([
      "lustre-v2",
      "lustre-color",
      "lustre-synthwave",
      "lustre-pop",
      "lustre-rare-earth",
    ]);
    // Cyberpunk is vivid, but has nothing red, orange or yellow: most of its keys would be V2 Colors.
    const keys = Object.keys(base.set).length;
    expect(packPalette(sampler, "cyberpunk", base).kept.length).toBeGreaterThan(keys / 2);
  });

  test("every palette covers every key, dark to light, with each group's keys apart", () => {
    const keys = GROUPS.flatMap((g) => Object.keys(g.keys));
    expect(new Set(keys).size).toBe(keys.length);
    for (const p of palettes) {
      expect(Object.keys(p.set).sort()).toEqual([...keys].sort());
      expect(paletteProblems(p)).toEqual([]);
    }
  });

  test("threat, casts that can and cannot be interrupted, and reactions stay distinct", () => {
    const groups = [
      ["THREAT_ON", "THREAT_WARN", "THREAT_LOST", "THREAT_OFFTANK"],
      ["CAST", "CHANNEL", "CAST_INTERRUPTED", "CAST_WAIT", "CAST_LOCKED", "CAST_SHIELDED"],
      ["FRIENDLY", "NEUTRAL", "HOSTILE", "TAPPED"],
    ];
    for (const p of palettes)
      for (const keys of groups)
        keys.forEach((a, i) => {
          for (const b of keys.slice(i + 1)) {
            const apart = pairDistance(p.set[a] as Pair, p.set[b] as Pair);
            const ends = endsDistance(p.set[a] as Pair, p.set[b] as Pair);
            expect({ id: p.id, a, b, ok: apart >= 0.1 && ends >= 0.09 }).toEqual({
              id: p.id,
              a,
              b,
              ok: true,
            });
          }
        });
  });

  test("no reaction color meets the threat warning", () => {
    for (const p of palettes)
      for (const [a, b] of ACROSS) {
        const ok = endsDistance(p.set[a] as Pair, p.set[b] as Pair) >= MIN_ENDS_APART;
        expect({ id: p.id, a, b, ok }).toEqual({ id: p.id, a, b, ok: true });
      }
    const warn = base.set.THREAT_WARN as Pair;
    const bad = {
      ...base,
      set: { ...base.set, NEUTRAL: { lo: warn.hi, hi: [1, 0.9, 0.4] as Rgb } },
    };
    expect(paletteProblems(bad).join("\n")).toContain("NEUTRAL and THREAT_WARN meet");
  });

  test("every pair keeps the meaning of its V2 Colors pair", () => {
    for (const p of palettes)
      for (const [key, pair] of Object.entries(p.set)) {
        const ok = keepsMeaning(pair, base.set[key] as Pair, key);
        expect({ id: p.id, key, ok }).toEqual({ id: p.id, key, ok: true });
      }
  });

  test("a dark end may turn, the light end may not, and warm keys turn less", () => {
    const mana = base.set.MANA as Pair;
    const purple: Rgb = [0.4, 0.1, 0.9];
    expect(keepsMeaning({ lo: purple, hi: mana.hi }, mana)).toBe(true);
    expect(keepsMeaning({ lo: mana.lo, hi: [0.75, 0.45, 1] }, mana)).toBe(false);
    // A neutral bar that starts in red would say hostile.
    const neutral = base.set.NEUTRAL as Pair;
    expect(keepsMeaning({ lo: [0.9, 0.15, 0.15], hi: neutral.hi }, neutral)).toBe(false);
    // Orange to yellow is fine for a combo bar, but a neutral one would look like a threat warning.
    const orange: Pair = { lo: [0.98, 0.57, 0.13], hi: [1, 0.85, 0.05] };
    expect(keepsMeaning(orange, neutral)).toBe(true);
    expect(keepsMeaning(orange, neutral, "NEUTRAL")).toBe(false);
    // Khaki, whatever it stands in for.
    expect(keepsMeaning({ lo: [0.64, 0.52, 0.15], hi: neutral.hi }, neutral)).toBe(false);
    // Gray stays gray, and a color never turns into one.
    const locked = base.set.CAST_LOCKED as Pair;
    expect(keepsMeaning(mana, locked)).toBe(false);
    expect(keepsMeaning(locked, mana)).toBe(false);
  });

  test("bars are colorful: both ends of every colored pair, in every palette", () => {
    const gray = ["PRIEST", "TAPPED", "FALLBACK", "CAST_LOCKED", "CAST_SHIELDED"];
    const chroma = (c: Rgb) => {
      const [, a, b] = srgbToOklab(...c);
      return Math.hypot(a, b);
    };
    for (const p of palettes)
      for (const [key, pair] of Object.entries(p.set)) {
        if (gray.includes(key)) continue;
        const ok = chroma(pair.lo) > 0.08 && chroma(pair.hi) > 0.1;
        expect({ id: p.id, key, ok }).toEqual({ id: p.id, key, ok: true });
      }
  });

  test("paletteProblems names a missing key, a flat pair and two keys that look alike", () => {
    const hostile = base.set.HOSTILE as Pair;
    const { MANA: _mana, ...rest } = base.set;
    const bad: GradientPalette = {
      ...base,
      set: { ...rest, FRIENDLY: hostile, CAST: { lo: hostile.hi, hi: hostile.hi } },
    };
    const problems = paletteProblems(bad).join("\n");
    expect(problems).toContain("MANA is missing");
    expect(problems).toContain("CAST does not go from dark to light");
    expect(problems).toContain("FRIENDLY and HOSTILE look alike");
    // Far apart by their means, yet a warning would start in the red "attacking you" ends in.
    const on = base.set.THREAT_ON as Pair;
    const warn = { lo: on.hi, hi: (base.set.THREAT_WARN as Pair).hi };
    expect(pairDistance(on, warn)).toBeGreaterThan(0.1);
    const meeting = { ...base, set: { ...base.set, THREAT_WARN: warn } };
    expect(paletteProblems(meeting).join("\n")).toContain("THREAT_ON and THREAT_WARN meet");
  });
});

describe("the arrows' colors", () => {
  test("are 8 metals and 14 gems, each a color of its own group in the Rare Earth pack", () => {
    expect([ARROW_COLORS.metals.length, ARROW_COLORS.gems.length]).toEqual([8, 14]);
    const groups = sampler.packs["rare-earth"]?.groups ?? [];
    for (const [key, color] of [...ARROW_COLORS.metals, ...ARROW_COLORS.gems]) {
      if (key === "pearl") continue; // white, which the sampler's one pearl gradient does not use
      const rgb = [0, 2, 4].map((i) => Number.parseInt(color.slice(i, i + 2), 16)).join(", ");
      const own = groups.filter((g) => g.group.toLowerCase().replace(" ", "-") === key);
      expect([
        key,
        own.some((g) => g.gradients.some((x) => x.value.includes(`rgb(${rgb})`))),
      ]).toEqual([key, true]);
    }
  });
});

describe("the files", () => {
  test("are deterministic, short-lined and carry their license note", () => {
    const [a, b] = [outputs(), outputs()];
    expect([...a]).toEqual([...b]);
    for (const name of ["Palette.lua", "Gradients.lua"]) {
      const lua = a.get(name) ?? "";
      expect(lua).toContain("Vanish's Vault");
      expect(lua).toContain("LICENSE.md");
      for (const line of lua.split("\n")) expect(line.length).toBeLessThanOrEqual(120);
    }
    expect(a.get("ArrowColors.lua")).toContain("LICENSE.v2-rare-earth-gradients.md");
    // Nothing of V2 Pastel is in the data, so its license is not beside it.
    for (const { pack, short } of PACKS)
      expect([pack, a.has(`LICENSE.${pack}.md`)]).toEqual([pack, short !== "pastel"]);
    expect(a.get("NOTICE.md")).not.toContain("Pastel");
  });

  test("on disk are current", () => {
    expect(check()).toEqual([]);
  });

  test("check reports missing, stale and foreign files, and build repairs them", () => {
    const dir = mkdtempSync(join(tmpdir(), "lustre-data-"));
    try {
      expect(check(dir).length).toBe(outputs().size);
      build(dir);
      expect(check(dir)).toEqual([]);
      writeFileSync(join(dir, "Palette.lua"), "-- changed\n");
      writeFileSync(join(dir, "Old.lua"), "-- old\n");
      expect(check(dir)).toEqual([
        `lustre: ${join(dir, "Palette.lua")} is stale; run bun run lustre:build`,
        `lustre: ${join(dir, "Old.lua")} is not generated; run bun run lustre:build`,
      ]);
      build(dir);
      expect(check(dir)).toEqual([]);
    } finally {
      rmSync(dir, { recursive: true, force: true });
    }
  });
});
