/**
 * Tests for scripts/gradients.ts: the CSS gradient parser, its edge cases, the OKLab stop
 * refinement, sampler.json, the build and check:gradients.
 *
 * The full packs are not in the repository (ADR-0037). Tests over all 2,183 pack gradients run
 * only where the owner's catalog is found (--catalog's fallbacks: $V2_GRADIENTS_CATALOG, then the
 * default folder) and are skipped elsewhere, such as CI. Everything else runs on a small synthetic
 * catalog (scripts/fixtures/gradient-catalog.ts) or on the committed sampler.json. The picker and
 * picks.json are tested in scripts/gradient-picks.test.ts.
 */
import { afterEach, describe, expect, test } from "bun:test";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { basename, join } from "node:path";
import { oklabToSrgb } from "./color.ts";
import { fakePack, writeCatalog } from "./fixtures/gradient-catalog.ts";
import { MAX_PER_GROUP } from "./gradient-picks.ts";
import {
  ALLOWED_SOURCE_FILES,
  build,
  CATALOG_ENV,
  catalogLocation,
  catalogPaths,
  check,
  defaultCatalog,
  findCatalog,
  fixPositions,
  gameStops,
  licenseFile,
  MAX_ERROR,
  MAX_PACK_ERROR,
  makeSampler,
  NOTICE_FILE,
  nest,
  PACKS,
  PICKS_FILE,
  type Picks,
  parseColor,
  parseGradient,
  pickAll,
  pieceError,
  rawLayers,
  readCatalog,
  readPack,
  readSampler,
  renderPicks,
  renderPreview,
  renderSampler,
  requireCatalog,
  SAMPLER_FILE,
  type Sampler,
  SOURCE_DIR,
  tokenize,
  valuesOf,
} from "./gradients.ts";

const dirs: string[] = [];
const scratch = (): string => {
  const dir = mkdtempSync(join(tmpdir(), "gradients-test-"));
  dirs.push(dir);
  return dir;
};
afterEach(() => {
  for (const dir of dirs.splice(0)) rmSync(dir, { recursive: true, force: true });
});

/** The owner's catalog when this machine has it; tests that need the full packs skip without it. */
const CATALOG = findCatalog();
const NEEDS = "needs the owner's V2 gradient catalog; skipped without it (ADR-0037)";

const COUNTS: Record<string, number> = {
  color: 580,
  synthwave: 416,
  cyberpunk: 321,
  pastel: 248,
  pop: 246,
  "rare-earth": 372,
};

const readJson = <T>(path: string): T => JSON.parse(readFileSync(path, "utf8")) as T;

describe("the packs", () => {
  test.skipIf(CATALOG === null)(
    `all 2183 gradients parse, with the kinds their tokens declare (${NEEDS})`,
    () => {
      const kinds: Record<string, number> = {};
      let total = 0;
      for (const pack of PACKS) {
        const entries = readPack(CATALOG as string, pack);
        expect(entries.length).toBe(COUNTS[pack.short] as number);
        for (const e of entries) {
          kinds[e.kind] = (kinds[e.kind] ?? 0) + 1;
          for (const layer of e.gradient.layers) {
            expect(layer.stops.length).toBeGreaterThanOrEqual(2);
            for (let i = 1; i < layer.stops.length; i++) {
              expect((layer.stops[i] as { pos: number }).pos).toBeGreaterThanOrEqual(
                (layer.stops[i - 1] as { pos: number }).pos,
              );
            }
          }
        }
        total += entries.length;
      }
      expect(total).toBe(2183);
      expect(kinds).toEqual({ linear: 1624, radial: 160, conic: 354, mesh: 45 });
    },
  );

  test("the committed sampler.json records each pack's full count", () => {
    const sampler = readSampler();
    for (const pack of PACKS) expect(sampler.packs[pack.short]?.total).toBe(COUNTS[pack.short]);
  });

  test("the committed files are sound, checked without the catalog", () => {
    expect(check(SOURCE_DIR, null)).toEqual([]);
  });

  test.skipIf(CATALOG === null)(`sampler.json matches the catalog (${NEEDS})`, () => {
    expect(check(SOURCE_DIR, CATALOG)).toEqual([]);
  });
});

describe("the parser", () => {
  const first = (css: string) => parseColor(nest(tokenize(css))[0] as never);

  test("reads oklch with % and alpha, rgb, rgba, hex and keywords", () => {
    expect(first("oklch(62.8% 0.2577 29.23 / 50%)").a).toBe(0.5);
    expect(first("rgb(255 0 0)").rgb).toEqual([1, 0, 0]);
    expect(first("rgba(0, 0, 255, 0.25)").a).toBe(0.25);
    expect(first("#0f0").rgb).toEqual([0, 1, 0]);
    expect(first("transparent").a).toBe(0);
    expect(() => first("hsl(0 100% 50%)")).toThrow();
    expect(() => first("red")).toThrow(); // the packs use no named colors besides these three
  });

  test("reads angles in every unit and side or corner keywords", () => {
    const angle = (css: string) => {
      const l = parseGradient(css).layers[0] as { angle: number | string };
      return l.angle;
    };
    expect(angle("linear-gradient(0.25turn, #f00, #00f)")).toBe(90);
    expect(angle("linear-gradient(to left, #f00, #00f)")).toBe(270);
    expect(angle("linear-gradient(#f00, #00f)")).toBe(180);
    expect(angle("linear-gradient(to top right, #f00, #00f)")).toBe("tr");
    expect(() => parseGradient("linear-gradient(12px, #f00, #00f)")).toThrow();
  });

  test("reads radial, conic and stacked radial layers; refuses what it cannot draw", () => {
    const r = parseGradient("radial-gradient(circle at 25% 75%, #f00, #00f)").layers[0] as {
      shape: string;
      x: number;
      y: number;
    };
    expect([r.shape, r.x, r.y]).toEqual(["circle", 0.25, 0.75]);
    const c = parseGradient("conic-gradient(from 90deg at 50% 50%, #f00, #00f)").layers[0] as {
      from: number;
    };
    expect(c.from).toBe(90);
    expect(
      parseGradient("radial-gradient(#f00, transparent), radial-gradient(#00f, transparent)").kind,
    ).toBe("mesh");
    expect(() => parseGradient("repeating-linear-gradient(#f00, #00f)")).toThrow();
    expect(() => parseGradient("radial-gradient(closest-side, #f00, #00f)")).toThrow();
  });

  test("fixes stop positions as CSS does", () => {
    const c = first("#f00");
    const pos = fixPositions([
      { color: c },
      { color: c, pos: 0.8 },
      { color: c, pos: 0.4 },
      { color: c },
    ]).map((s) => s.pos);
    expect(pos).toEqual([0, 0.8, 0.8, 1]);
  });

  // In gamut: out-of-gamut colors clip, and MAX_DEPTH caps the pieces near the clip.
  test("adds stops until straight sRGB stays within MAX_ERROR of OKLab", () => {
    const stops = gameStops([
      { color: first("oklch(0.7 0.08 30)"), pos: 0 },
      { color: first("oklch(0.7 0.08 200)"), pos: 1 },
    ]);
    expect(stops.length).toBeGreaterThan(2);
    const a = first("oklch(0.7 0.08 30)").lab;
    const b = first("oklch(0.7 0.08 200)").lab;
    for (let t = 0; t <= 1; t += 0.05) {
      const want = oklabToSrgb(
        a[0] + (b[0] - a[0]) * t,
        a[1] + (b[1] - a[1]) * t,
        a[2] + (b[2] - a[2]) * t,
      );
      const i = stops.findIndex((s) => s.pos >= t);
      const s1 = stops[Math.max(1, i)] as { r: number; g: number; b: number; pos: number };
      const s0 = stops[Math.max(1, i) - 1] as { r: number; g: number; b: number; pos: number };
      const f = s1.pos > s0.pos ? (t - s0.pos) / (s1.pos - s0.pos) : 0;
      const got = [s0.r + (s1.r - s0.r) * f, s0.g + (s1.g - s0.g) * f, s0.b + (s1.b - s0.b) * f];
      for (let k = 0; k < 3; k++)
        expect(Math.abs((got[k] as number) - (want[k] as number))).toBeLessThanOrEqual(
          MAX_ERROR * 1.5,
        );
    }
  });

  test.skipIf(CATALOG === null)(
    `keeps every pack gradient within MAX_PACK_ERROR of a browser, near the gamut edge too (${NEEDS})`,
    () => {
      let worst = 0;
      let where = "";
      for (const pack of PACKS) {
        for (const e of readPack(CATALOG as string, pack)) {
          for (const raw of rawLayers(e.value)) {
            const err = pieceError(raw);
            if (err > worst) {
              worst = err;
              where = `${pack.short}/${e.name}`;
            }
          }
        }
      }
      if (worst > MAX_PACK_ERROR)
        throw new Error(`${where} is ${(worst * 255).toFixed(1)}/255 off a browser`);
    },
  );

  test("keeps every sampled gradient within MAX_PACK_ERROR of a browser", () => {
    for (const [short, pack] of Object.entries(readSampler().packs))
      for (const g of pack.groups)
        for (const x of g.gradients)
          for (const raw of rawLayers(x.value)) {
            const err = pieceError(raw);
            if (err > MAX_PACK_ERROR)
              throw new Error(`${short}/${x.name} is ${(err * 255).toFixed(1)}/255 off a browser`);
          }
  });

  test("refines next to a color that clips to sRGB (MAX_DEPTH 3 left this 30/255 off)", () => {
    // cyberpunk/strawberry-turquoise-fresh; oklch(0.897 0.16 182.5) clips to sRGB.
    const raw = rawLayers(
      "linear-gradient(0deg, oklch(0.642 0.243 27.6), oklch(0.897 0.16 182.5), oklch(0.814 0.178 128.2))",
    )[0] as Parameters<typeof pieceError>[0];
    expect(pieceError(raw)).toBeLessThanOrEqual(MAX_PACK_ERROR);
  });

  test("gives a transparent stop its neighbours' colors", () => {
    const stops = gameStops([
      { color: first("#f00"), pos: 0 },
      { color: first("transparent"), pos: 0.5 },
      { color: first("#00f"), pos: 1 },
    ]);
    const mid = stops.filter((s) => s.pos === 0.5);
    expect(mid.length).toBe(2);
    expect([mid[0]?.r, mid[0]?.a]).toEqual([1, 0]);
    expect([mid[1]?.b, mid[1]?.a]).toEqual([1, 0]);
  });
});

describe("check on the committed files", () => {
  const copy = (): string => {
    const src = join(scratch(), "src");
    cpSync(SOURCE_DIR, src, { recursive: true });
    return src;
  };

  test("check names a missing license and a missing notice", () => {
    const src = copy();
    expect(check(src)).toEqual([]);
    rmSync(join(src, licenseFile("v2-pop-gradients")));
    rmSync(join(src, NOTICE_FILE));
    expect(check(src)).toEqual([
      expect.stringContaining(`${licenseFile("v2-pop-gradients")} is missing`),
      expect.stringContaining(`has no ${NOTICE_FILE}`),
    ]);
  });

  test.skipIf(CATALOG === null)(`a build writes the committed files again (${NEEDS})`, () => {
    const src = copy();
    for (const path of build(src, CATALOG as string))
      expect(readFileSync(path, "utf8")).toBe(
        readFileSync(join(SOURCE_DIR, basename(path)), "utf8"),
      );
  });

  test("check reports a sampled gradient it cannot parse, by name", () => {
    const src = copy();
    const path = join(src, SAMPLER_FILE);
    const sampler = readJson<Sampler>(path);
    const g = sampler.packs.pop?.groups[0]?.gradients[0] as { name: string; value: string };
    g.value = "linear-gradient(red, bogus(1))";
    writeFileSync(path, renderSampler(sampler));
    expect(check(src)[0]).toContain(`pop/${g.name}`);
  });
});

/** A synthetic catalog, and a source folder picked and built from it at `max`. */
function synthetic(max = 2): { catalog: string; src: string } {
  const root = scratch();
  const catalog = writeCatalog(join(root, "catalog"));
  const src = join(root, "src");
  mkdirSync(src);
  writeFileSync(join(src, NOTICE_FILE), "notice\n");
  writeFileSync(join(src, "README.md"), "readme\n");
  writeFileSync(join(src, PICKS_FILE), renderPicks(pickAll(max, catalog).picks));
  build(src, catalog);
  return { catalog, src };
}

const editPicks = (src: string, edit: (p: Picks) => void): void => {
  const path = join(src, PICKS_FILE);
  const picks = readJson<Picks>(path);
  edit(picks);
  writeFileSync(path, renderPicks(picks));
};
/** A pop gradient of group One that picks.json in `src` does not pick. */
const unpickedIn = (src: string): string => {
  const picked = readJson<Picks>(join(src, PICKS_FILE)).packs.pop?.flatMap((g) => g.ids) ?? [];
  const spare = (fakePack()[0]?.gradients ?? [])
    .map((x) => `pop/${x.name}`)
    .find((id) => !picked.includes(id));
  if (!spare) throw new Error("every gradient of group One is picked");
  return spare;
};
const editSampler = (src: string, edit: (s: Sampler) => void): void => {
  const path = join(src, SAMPLER_FILE);
  const sampler = readJson<Sampler>(path);
  edit(sampler);
  writeFileSync(path, renderSampler(sampler));
};

describe("sampler.json and check:gradients on a synthetic catalog (no real packs needed)", () => {
  test("pick and build write a sampler of only the picks and the counts; check passes with and without the catalog", () => {
    const { catalog, src } = synthetic();
    const sampler = readSampler(src);
    const text = readFileSync(join(src, SAMPLER_FILE), "utf8");
    const picks = readJson<Picks>(join(src, PICKS_FILE));
    for (const pack of PACKS) {
      expect(sampler.packs[pack.short]?.total).toBe(9);
      const ids = sampler.packs[pack.short]?.groups.flatMap((g) =>
        g.gradients.map((x) => `${pack.short}/${x.name}`),
      );
      expect(ids).toEqual(picks.packs[pack.short]?.flatMap((g) => g.ids));
    }
    const picked = new Set(Object.values(picks.packs).flatMap((gs) => gs.flatMap((g) => g.ids)));
    const unpicked = fakePack()
      .flatMap((g) => g.gradients)
      .filter((x) => !picked.has(`pop/${x.name}`));
    expect(unpicked.length).toBe(5);
    for (const x of unpicked) {
      expect(text).not.toContain(`"${x.name}"`);
      expect(text).not.toContain(x.value);
    }
    expect(readFileSync(join(src, licenseFile("v2-pop-gradients")), "utf8")).toContain(
      "Test license",
    );
    expect(check(src, null)).toEqual([]);
    expect(check(src, catalog)).toEqual([]);
  });

  test("check names the ids when sampler.json and picks.json differ in membership, group or order", () => {
    const { src } = synthetic();
    const one = (p: Picks) => p.packs.pop?.[0] as { group: string; ids: string[] };
    const original = readFileSync(join(src, PICKS_FILE), "utf8");
    const dropped = one(readJson<Picks>(join(src, PICKS_FILE))).ids[1] as string;

    editPicks(src, (p) => {
      one(p).ids.pop();
    });
    expect(check(src).join("\n")).toContain(`has ${dropped}, which picks.json does not pick`);

    writeFileSync(join(src, PICKS_FILE), original);
    const spare = unpickedIn(src);
    editPicks(src, (p) => {
      one(p).ids.push(spare);
    });
    expect(check(src).join("\n")).toContain(`lacks ${spare}, which picks.json picks`);

    writeFileSync(join(src, PICKS_FILE), original);
    editPicks(src, (p) => {
      one(p).ids.reverse();
    });
    expect(check(src).join("\n")).toMatch(
      /pop: lists pop\/\S+ where picks.json has .*order differs/,
    );

    writeFileSync(join(src, PICKS_FILE), original);
    editPicks(src, (p) => {
      const moved = one(p).ids.pop() as string;
      p.packs.pop?.[1]?.ids.unshift(moved);
    });
    expect(check(src).join("\n")).toContain(`${dropped} is in group "One"`);

    writeFileSync(join(src, PICKS_FILE), original);
    expect(check(src)).toEqual([]);
  });

  test("check refuses any file outside the allow-list, so the full packs cannot come back", () => {
    const { src } = synthetic();
    writeFileSync(join(src, "v2-pop-gradients.json"), "{}");
    writeFileSync(join(src, "v2-pop-gradients.css"), ":root{}");
    mkdirSync(join(src, "packs"));
    writeFileSync(join(src, ".DS_Store"), "");
    const problems = check(src);
    expect(problems.length).toBe(3);
    for (const name of ["packs", "v2-pop-gradients.css", "v2-pop-gradients.json"])
      expect(problems.join("\n")).toContain(`${join(src, name)} is not allowed there`);
    expect(ALLOWED_SOURCE_FILES).toContain(SAMPLER_FILE);
  });

  test("check refuses extra fields in sampler.json or picks.json, so pack data cannot ride inside them", () => {
    const { catalog, src } = synthetic();
    const samplerText = readFileSync(join(src, SAMPLER_FILE), "utf8");
    const picksText = readFileSync(join(src, PICKS_FILE), "utf8");
    const spare = fakePack()[0]?.gradients.find((x) => !samplerText.includes(`"${x.name}"`));
    if (!spare) throw new Error("every gradient of group One is sampled");
    const extras: ((s: Record<string, unknown>) => void)[] = [
      (s) => {
        s.fullPacks = { pop: ":root{}" };
      },
      (s) => {
        const pop = (s.packs as Record<string, Record<string, unknown>>).pop;
        if (pop) pop.unpicked = [{ name: spare.name, value: spare.value, kind: "linear" }];
      },
      (s) => {
        const g = (s as unknown as Sampler).packs.pop?.groups[0]?.gradients[0];
        if (g) (g as Record<string, unknown>).css = `.x{background:${spare.value}}`;
      },
    ];
    for (const extra of extras) {
      const json = JSON.parse(samplerText) as Record<string, unknown>;
      extra(json);
      writeFileSync(join(src, SAMPLER_FILE), `${JSON.stringify(json, null, 2)}\n`);
      for (const cat of [null, catalog])
        expect(check(src, cat).join("\n")).toContain(
          `${join(src, SAMPLER_FILE)} holds fields it should not`,
        );
    }
    expect(check(src, null).join("\n")).toContain("packs.pop.groups[0].gradients[0].css");
    writeFileSync(join(src, SAMPLER_FILE), samplerText);

    const picks = JSON.parse(picksText) as Record<string, unknown>;
    picks.values = { [`pop/${spare.name}`]: spare.value };
    writeFileSync(join(src, PICKS_FILE), `${JSON.stringify(picks, null, 2)}\n`);
    for (const cat of [null, catalog])
      expect(check(src, cat)).toEqual([
        expect.stringContaining(`${join(src, PICKS_FILE)} holds fields it should not`),
      ]);
    // A build drops the extras and keeps the data.
    writeFileSync(
      join(src, SAMPLER_FILE),
      `${JSON.stringify({ ...JSON.parse(samplerText), extra: 1 })}\n`,
    );
    build(src, catalog);
    expect(readFileSync(join(src, PICKS_FILE), "utf8")).toBe(picksText);
    expect(readFileSync(join(src, SAMPLER_FILE), "utf8")).toBe(samplerText);
    expect(check(src, null)).toEqual([]);
    expect(check(src, catalog)).toEqual([]);
  });

  test("more than MAX_PER_GROUP in a group fails the build and the check", () => {
    const { catalog, src } = synthetic();
    const all = fakePack()[0]?.gradients ?? [];
    expect(all.length).toBe(MAX_PER_GROUP + 1);
    editPicks(src, (p) => {
      (p.packs.pop?.[0] as { ids: string[] }).ids = all.map((x) => `pop/${x.name}`);
    });
    const before = readFileSync(join(src, SAMPLER_FILE), "utf8");
    expect(() => build(src, catalog)).toThrow(
      new RegExp(`pop: group "One" has 7 ids, more than the ${MAX_PER_GROUP}`),
    );
    expect(readFileSync(join(src, SAMPLER_FILE), "utf8")).toBe(before);
    editSampler(src, (s) => {
      (s.packs.pop?.groups[0] as { gradients: unknown[] }).gradients = all;
    });
    const problems = check(src).join("\n");
    expect(problems).toContain(`pop: group "One" has 7 ids`);
    expect(problems).toContain(`pop: group "One" holds 7 gradients`);
  });

  test("check names a sampled value that does not parse or whose kind is wrong", () => {
    const { src } = synthetic();
    let name = "";
    editSampler(src, (s) => {
      const g = s.packs.pop?.groups[0]?.gradients[0] as { name: string; value: string };
      name = g.name;
      g.value = "linear-gradient(red, bogus(1))";
    });
    expect(check(src).join("\n")).toContain(`pop/${name}: bad linear-gradient direction`);
    editSampler(src, (s) => {
      const g = s.packs.pop?.groups[0]?.gradients[0] as { value: string; kind: string };
      g.value = "linear-gradient(#ff0000, #0000ff)";
      g.kind = "radial";
    });
    expect(check(src).join("\n")).toContain(`pop/${name}: parsed as linear but`);
  });

  test("with the catalog, check also finds a sampler.json or license that no longer matches it", () => {
    const { catalog, src } = synthetic();
    const picked = readSampler(src).packs.pop?.groups[0]?.gradients[0] as { name: string };
    const json = join(catalog, catalogPaths("v2-pop-gradients").json);
    const tokens = readJson<{ gradient: Record<string, { $value: string }> }>(json);
    (tokens.gradient[picked.name] as { $value: string }).$value =
      "linear-gradient(#000000, #ffffff)";
    writeFileSync(json, JSON.stringify(tokens));
    writeFileSync(join(catalog, catalogPaths("v2-pop-gradients").license), "new terms\n");
    expect(check(src, null)).toEqual([]);
    const problems = check(src, catalog).join("\n");
    expect(problems).toContain(`${join(src, SAMPLER_FILE)} differs from the catalog`);
    expect(problems).toContain("differs from the catalog's license");
    build(src, catalog);
    expect(check(src, catalog)).toEqual([]);
  });

  test("a build with the catalog names every picked id the catalog lacks, and writes nothing", () => {
    const { catalog, src } = synthetic();
    const before = readFileSync(join(src, SAMPLER_FILE), "utf8");
    editPicks(src, (p) => {
      p.packs.pop?.[1]?.ids.push("pop/nope", "color/one-1");
    });
    expect(() => build(src, catalog)).toThrow(/color\/one-1 .*is not a gradient.*pop\/nope /);
    expect(readFileSync(join(src, SAMPLER_FILE), "utf8")).toBe(before);
  });

  test("picking a gradient a stylesheet groups but the JSON lacks fails, naming it", () => {
    const catalog = writeCatalog(join(scratch(), "catalog"), undefined, (short) =>
      short === "pop"
        ? "  /* ===== THREE GRADIENTS ===== */\n  --gradient-not-in-json: linear-gradient(90deg, #ff0000, #0000ff);"
        : "",
    );
    const { picks } = pickAll(2, catalog);
    expect(picks.packs.pop?.[2]?.ids).toEqual(["pop/not-in-json"]);
    expect(() => makeSampler(picks, readCatalog(catalog))).toThrow(
      /pop\/not-in-json \(group "Three"\) is not a gradient of V2 Pop Gradients/,
    );
  });

  test("the preview draws every pick with its CSS value and lists what a wider limit adds", () => {
    const catalog = writeCatalog(join(scratch(), "catalog"));
    const { picks, totals } = pickAll(2, catalog);
    const html = renderPreview(
      picks,
      totals,
      valuesOf(readCatalog(catalog)),
      pickAll(3, catalog).picks,
    );
    expect(html.startsWith("<!DOCTYPE html>")).toBe(true);
    expect(html).not.toMatch(/https?:|<script|<link|@import|url\(/);
    expect((html.match(/<h2>/g) ?? []).length).toBe(6);
    expect((html.match(/class="t"/g) ?? []).length).toBe(24);
    expect(html).toContain("Cut vs 3:");
    expect(html).toContain("background:linear-gradient(90deg, #");
  });
});

describe("finding the catalog", () => {
  test("--catalog wins, then $V2_GRADIENTS_CATALOG, then the default under the home folder", () => {
    const env = { [CATALOG_ENV]: "/from/env" };
    expect(catalogLocation("/from/flag", env, "/home/x")).toEqual({
      dir: "/from/flag",
      from: "--catalog",
    });
    expect(catalogLocation(undefined, env, "/home/x")).toEqual({
      dir: "/from/env",
      from: CATALOG_ENV,
    });
    expect(catalogLocation(undefined, {}, "/home/x")).toEqual({
      dir: defaultCatalog("/home/x"),
      from: "default",
    });
    expect(defaultCatalog("/home/x")).toBe(
      "/home/x/Developer/vanishs-vault/products/design-products/catalog",
    );
  });

  test("a missing catalog is an error that names all three ways; findCatalog returns null instead", () => {
    const empty = scratch();
    const env = { [CATALOG_ENV]: empty };
    let message = "";
    try {
      requireCatalog(undefined, env, "/nowhere");
    } catch (error) {
      message = (error as Error).message;
    }
    expect(message).toContain(`${empty} (from ${CATALOG_ENV}) is not a built V2 gradient catalog`);
    for (const way of [
      "--catalog <dir>",
      CATALOG_ENV,
      "~/Developer/vanishs-vault/products/design-products/catalog",
    ])
      expect(message).toContain(way);
    expect(() => requireCatalog(undefined, {}, "/nowhere")).toThrow(/no V2 gradient catalog at/);
    expect(findCatalog(undefined, env, "/nowhere")).toBeNull();
    expect(findCatalog(undefined, {}, "/nowhere")).toBeNull();
    expect(() => findCatalog(empty, {}, "/nowhere")).toThrow(/from --catalog/);
    const catalog = writeCatalog(join(scratch(), "catalog"));
    expect(findCatalog(undefined, { [CATALOG_ENV]: catalog }, "/nowhere")).toBe(catalog);
  });

  test("gradients:build without a catalog fails, says how to fix it and writes nothing; check passes without one", () => {
    const empty = scratch();
    const env = { ...process.env, [CATALOG_ENV]: empty };
    const script = join(import.meta.dir, "gradients.ts");
    const committed = () =>
      [PICKS_FILE, SAMPLER_FILE].map((name) => readFileSync(join(SOURCE_DIR, name), "utf8"));
    const before = committed();
    const run = Bun.spawnSync(["bun", script, "build"], { env });
    expect(run.exitCode).toBe(1);
    const err = run.stderr.toString();
    for (const way of ["--catalog <dir>", CATALOG_ENV, "~/Developer/vanishs-vault"])
      expect(err).toContain(way);
    expect(committed()).toEqual(before);
    const checked = Bun.spawnSync(["bun", script, "check"], { env });
    expect(checked.stdout.toString()).toContain("no catalog found, so checked without it");
    expect(checked.exitCode).toBe(0);
  });
});
