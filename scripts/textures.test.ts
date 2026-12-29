/**
 * Tests for scripts/textures.ts: TGA and PNG encoding, power-of-two sizes, the planning check and the
 * budget, determinism, seams, the white-fill rule and its bar exemption, the shapes of key textures, the
 * building blocks, the manifest and the staleness check.
 */
import { afterEach, describe, expect, test } from "bun:test";
import {
  cpSync,
  existsSync,
  mkdtempSync,
  readFileSync,
  rmSync,
  statSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { LIGHTS } from "./bar-textures.ts";
import { PINNED } from "./pinned-textures.ts";
import { decodePng, encodePng, packPng } from "./png.ts";
import { sdSegment } from "./texture-kit.ts";
import {
  BUDGET,
  build,
  check,
  decodeTga,
  encodeTga,
  fbm,
  hash2,
  MANIFEST_FILE,
  manifest,
  OUT_DIR,
  outputs,
  PICTURES,
  plan,
  pow2,
  render,
  ridged,
  seamProblems,
  TEXTURES,
  type Texture,
  valueNoise,
  voronoi,
  warp,
} from "./textures.ts";

const byName = (name: string) => {
  const t = TEXTURES.find((x) => x.name === name);
  if (!t) throw new Error(`no texture ${name}`);
  return t;
};
const rendered = new Map<string, Uint8Array>();
const pixels = (name: string): Uint8Array => {
  let px = rendered.get(name);
  if (!px) {
    px = render(byName(name));
    rendered.set(name, px);
  }
  return px;
};
const alphaAt = (name: string, x: number, y: number): number => {
  const t = byName(name);
  return pixels(name)[(y * t.width + x) * 4 + 3] ?? -1;
};

// Tests that compare every file take seconds, and longer on a CI runner. The pictures add about 15 s on a
// fast Mac (once per run: the drawings are kept), so these tests get two minutes.
const DRAWS_EVERY_TEXTURE = 120_000;

const dirs: string[] = [];
afterEach(() => {
  for (const dir of dirs.splice(0)) rmSync(dir, { recursive: true, force: true });
});
/** A copy of the folder Lustre ships, to break. */
function copyOfFolder(): string {
  const dir = mkdtempSync(join(tmpdir(), "lustre-textures-"));
  dirs.push(dir);
  cpSync(OUT_DIR, dir, { recursive: true });
  return dir;
}

// The names are part of Lustre: its Lua asks for them, and the bars' names are saved in players' profiles.
const BARS = [
  "arcane",
  "carbon",
  "fire",
  "flat",
  "gloss",
  "holy",
  "honeycomb",
  "liquid",
  "marble",
  "matte",
  "plate",
  "shadow",
  "soft",
  "stripes",
  "wood",
];
const EFFECTS = [
  "flow-noise",
  "flow-noise-wide",
  "forked-arc",
  "fx-bloom-sheet",
  "glow-core",
  "halo",
  "ice-veins",
  "light-net",
  "ridged-noise",
  "rime",
  "sheen-band",
  "smoke",
  "soft-radial",
  "spark-field",
  "starburst",
  "streak",
  "stripes-wide",
  "twinkle",
  "wave-edge",
];

describe("TGA", () => {
  test("writes an 18-byte header for uncompressed 32-bit BGRA, bottom-left origin", () => {
    const rgba = new Uint8Array([10, 20, 30, 40, 50, 60, 70, 80]);
    const bytes = encodeTga(2, 1, rgba);
    expect(bytes.length).toBe(18 + 8);
    expect(bytes[2]).toBe(2);
    expect([bytes[12], bytes[13], bytes[14], bytes[15]]).toEqual([2, 0, 1, 0]);
    expect(bytes[16]).toBe(32);
    expect(bytes[17]).toBe(8);
    expect(Array.from(bytes.slice(18, 22))).toEqual([30, 20, 10, 40]);
  });

  test("stores rows bottom-up and reads back what it wrote", () => {
    const t = byName("gloss");
    const rgba = render(t);
    const decoded = decodeTga(encodeTga(t.width, t.height, rgba));
    expect(decoded.width).toBe(t.width);
    expect(decoded.height).toBe(t.height);
    expect(Array.from(decoded.rgba)).toEqual(Array.from(rgba));
    const bytes = encodeTga(t.width, t.height, rgba);
    expect(bytes[21]).toBe(rgba[(t.height - 1) * t.width * 4 + 3]);
  });

  test("refuses sizes that are not powers of two", () => {
    expect(() => encodeTga(3, 4, new Uint8Array(48))).toThrow("power of two");
  });
});

describe("PNG", () => {
  test("our writer round-trips RGBA pixels with valid chunks", () => {
    const rgba = new Uint8Array(4 * 4 * 4).map((_, i) => (i * 37) & 0xff);
    const png = encodePng(4, 4, rgba);
    expect(Array.from(png.slice(0, 8))).toEqual([137, 80, 78, 71, 13, 10, 26, 10]);
    expect(String.fromCharCode(...png.slice(12, 16))).toBe("IHDR");
    const back = decodePng(png);
    expect([back.width, back.height]).toEqual([4, 4]);
    expect(Array.from(back.rgba)).toEqual(Array.from(rgba));
  });

  test("a corrupted chunk is refused", () => {
    const png = encodePng(2, 2, new Uint8Array(16).fill(255));
    png[20] = (png[20] ?? 0) ^ 0xff;
    expect(() => decodePng(png)).toThrow("CRC");
  });

  test("a packed PNG holds the same pixels in fewer bytes: RGB when opaque, else RGBA", () => {
    const w = 32;
    const rgba = new Uint8Array(w * w * 4).map((_, i) =>
      i % 4 === 3 ? 255 : ((i >> 2) % w) * 5 + (i % 4),
    );
    const opaque = packPng(w, w, rgba);
    expect(opaque[25]).toBe(2);
    expect(decodePng(opaque)).toEqual({ width: w, height: w, rgba });
    expect(opaque.length).toBeLessThan(encodePng(w, w, rgba).length);
    // One clear texel, and its color must survive: the game filters color and alpha apart.
    rgba[7] = 0;
    const clear = packPng(w, w, rgba);
    expect(clear[25]).toBe(6);
    expect(decodePng(clear).rgba).toEqual(rgba);
  });
});

describe("the planning check (ADR-0048)", () => {
  test("15 bar textures and what the animations draw with, 1,144,420 bytes of TGA in 5.98 MiB", () => {
    const named = (bars: boolean) =>
      TEXTURES.filter((t) => (t.kind === "bar") === bars).map((t) => t.name);
    expect(named(true)).toEqual(BARS);
    expect(named(false)).toEqual(EFFECTS);
    expect(BUDGET).toBe(6_270_484);
    expect(plan()).toEqual({ bytes: 1_144_420, problems: [] });
  });

  test("an over-budget plan fails before anything is drawn", () => {
    let drawn = 0;
    const huge: Texture = {
      name: "huge",
      width: 2048,
      height: 1024,
      kind: "fill",
      lsm: [],
      alpha: () => {
        drawn++;
        return 1;
      },
    };
    const list = [...TEXTURES, huge];
    expect(plan(list).problems[0]).toContain("over the budget");
    expect(() => outputs(list)).toThrow("nothing was drawn");
    expect(drawn).toBe(0);
  });

  test("two files never fight for one name: not two textures, nor a texture and a picture", () => {
    for (const name of ["fire", "bar-smoke", "satin", "light-tube", "gem"]) {
      const list = [...TEXTURES, { ...byName("fire"), name }];
      expect(plan(list).problems).toEqual([`textures: two textures named ${name}`]);
      expect(() => outputs(list)).toThrow(name);
    }
  });
});

describe("the texture set", () => {
  test("every texture has power-of-two sides", () => {
    for (const t of TEXTURES) {
      expect(pow2(t.width)).toBe(t.width);
      expect(pow2(t.height)).toBe(t.height);
    }
  });

  test(
    "output is deterministic",
    () => {
      for (const t of TEXTURES) expect(Array.from(render(t))).toEqual(Array.from(pixels(t.name)));
      expect(manifest()).toBe(manifest());
    },
    DRAWS_EVERY_TEXTURE,
  );

  test("every kind but bar is white; only alpha carries the shape", () => {
    for (const t of TEXTURES.filter((x) => x.kind !== "bar")) {
      const rgba = pixels(t.name);
      for (let i = 0; i < rgba.length; i += 4) {
        if (rgba[i] !== 255 || rgba[i + 1] !== 255 || rgba[i + 2] !== 255) {
          throw new Error(`${t.name} is not white at texel ${i / 4}`);
        }
      }
    }
  });

  test("bar textures are opaque gray, tile and suit a statusbar", () => {
    for (const name of BARS) {
      const t = byName(name);
      expect(t.lsm).toEqual(["statusbar"]);
      expect(t.tile).toBeTruthy();
      const rgba = pixels(name);
      let min = 255;
      for (let i = 0; i < rgba.length; i += 4) {
        expect(rgba[i + 3]).toBe(255);
        expect(rgba[i]).toBe(rgba[i + 1] ?? -1);
        expect(rgba[i]).toBe(rgba[i + 2] ?? -1);
        min = Math.min(min, rgba[i] ?? 0);
      }
      // Tinted by multiply, so never near black.
      expect(min).toBeGreaterThan(60);
    }
    expect(pixels("flat").every((v) => v === 255)).toBe(true);
  });

  test("a small tile ships as whole repeats on 256 x 32", () => {
    for (const [name, width, height] of [
      ["carbon", 16, 16],
      ["honeycomb", 64, 32],
      ["stripes", 32, 32],
    ] as const) {
      const strip = byName(name);
      expect([strip.width, strip.height]).toEqual([256, 32]);
      expect([256 % width, 32 % height]).toEqual([0, 0]);
      const px = pixels(name);
      const wrong = px.filter((v, i) => {
        const x = (i >> 2) % 256;
        const y = i >> 10;
        return v !== px[((y % height) * 256 + (x % width)) * 4 + (i % 4)];
      });
      expect({ name, wrong: wrong.length }).toEqual({ name, wrong: 0 });
    }
  });

  test("every tiling texture has no seam along the axes it tiles", () => {
    expect(TEXTURES.flatMap((t) => seamProblems(t, pixels(t.name)))).toEqual([]);
    for (const name of ["flow-noise", "flow-noise-wide", "smoke", "light-net", "spark-field"])
      expect(byName(name).tile).toBeTruthy();
  });

  test("the seam check catches a texture that does not wrap", () => {
    const n = fbm(4, 4, 4, 1);
    const broken: Texture = {
      name: "broken",
      width: 64,
      height: 64,
      kind: "fill",
      tile: true,
      point: true,
      lsm: [],
      // Sampled over 1.37 periods, so the right edge does not meet the left one.
      alpha: (x, y) => n((x / 64) * 1.37, (y / 64) * 1.37),
    };
    expect(seamProblems(broken).length).toBeGreaterThan(0);
    expect(seamProblems({ ...broken, tile: false })).toEqual([]);
  });

  test("gloss is bright at the top and drops at the middle", () => {
    const gray = (y: number) => pixels("gloss")[(y * 8 + 4) * 4] ?? -1;
    expect(gray(0)).toBeGreaterThan(245);
    expect(gray(30)).toBeGreaterThan(gray(33) + 20);
  });

  test("soft-radial is opaque in the centre and clear in the corners", () => {
    expect(alphaAt("soft-radial", 64, 64)).toBe(255);
    expect(alphaAt("soft-radial", 0, 0)).toBe(0);
    expect(alphaAt("soft-radial", 64, 32)).toBeLessThan(alphaAt("soft-radial", 64, 60));
  });

  test("the sprites have the shapes their effects need", () => {
    // Glows: bright centre, clear corners.
    for (const name of ["glow-core", "twinkle"]) {
      const t = byName(name);
      expect(alphaAt(name, t.width / 2, t.height / 2)).toBeGreaterThan(150);
      expect(alphaAt(name, 0, 0)).toBe(0);
    }
    // sheen-band: a band across the middle.
    expect(alphaAt("sheen-band", 32, 4)).toBeGreaterThan(200);
    expect(alphaAt("sheen-band", 0, 4)).toBe(0);
  });

  test("the flipbook sheet uses 32-texel cells and leaves unused cells clear", () => {
    const t = byName("fx-bloom-sheet");
    expect(t.sheet).toEqual({ cell: 32, frames: 24 });
    expect((t.width / 32) * (t.height / 32)).toBeGreaterThanOrEqual(24);
    expect(manifest()).toContain(
      '["fx-bloom-sheet"] = { width = 256, height = 128, kind = "highlight", cell = 32, frames = 24',
    );
    // The last row (cells 24 to 31) is empty.
    for (let y = 96; y < 128; y++)
      for (let x = 0; x < 256; x++) expect(alphaAt(t.name, x, y)).toBe(0);
    // Each cell's border texels are clear, so cells never bleed into each other.
    for (let i = 0; i < 256; i++) expect(alphaAt(t.name, i, i % 2 === 0 ? 0 : 31)).toBe(0);
    expect(alphaAt(t.name, 6 * 32 + 16, 16)).toBeGreaterThan(50);
  });
});

describe("building blocks", () => {
  const near = (a: number, b: number) => expect(Math.abs(a - b)).toBeLessThan(1e-9);

  test("hash2 is deterministic and in 0..1", () => {
    expect(hash2(3, 4, 5)).toBe(hash2(3, 4, 5));
    expect(hash2(3, 4, 5)).not.toBe(hash2(4, 3, 5));
    for (let i = 0; i < 100; i++) {
      const h = hash2(i, i * 7, 9);
      expect(h).toBeGreaterThanOrEqual(0);
      expect(h).toBeLessThan(1);
    }
  });

  test("value noise, fbm and ridged wrap with period 1 in u and v", () => {
    for (const f of [valueNoise(4, 2, 1), fbm(4, 4, 2, 2), ridged(4, 2, 4, 3)]) {
      for (const [u, v] of [
        [0.13, 0.71],
        [0.5, 0.02],
        [0.99, 0.33],
      ] as const) {
        near(f(u, v), f(u + 1, v));
        near(f(u, v), f(u, v + 1));
        expect(f(u, v)).toBeGreaterThanOrEqual(0);
        expect(f(u, v)).toBeLessThanOrEqual(1);
      }
    }
  });

  test("periodic Voronoi wraps, and f1 <= f2", () => {
    const cells = voronoi(6, 3, 4);
    for (const [u, v] of [
      [0.01, 0.5],
      [0.99, 0.01],
      [0.4, 0.6],
    ] as const) {
      const a = cells(u, v);
      const b = cells(u + 1, v - 1);
      near(a.f1, b.f1);
      near(a.f2, b.f2);
      expect(a.f1).toBeLessThanOrEqual(a.f2);
    }
  });

  test("warp keeps a periodic field periodic", () => {
    const n = fbm(3, 4, 4, 5);
    const w = warp(n, 0.3, fbm(2, 2, 2, 6), fbm(2, 2, 2, 7));
    near(w(0.2, 0.3), w(1.2, 1.3));
  });

  test("the distance to a segment", () => {
    expect(sdSegment(1, 1, 0, 0, 2, 0)).toBe(1);
    expect(sdSegment(3, 0, 0, 0, 2, 0)).toBe(1);
  });
});

describe("the manifest and check", () => {
  test("the manifest lists every texture once, with size, kind and ext", () => {
    const lua = manifest();
    // Entries are one line, or a block when one line would pass 120 columns (as StyLua does).
    const entries = new Map<string, string>();
    const lines = lua.split("\n");
    for (let i = 0; i < lines.length; i++) {
      const one = /^ {4}\["([^"]+)"\] = \{ (.*) \},$/.exec(lines[i] ?? "");
      const open = /^ {4}\["([^"]+)"\] = \{$/.exec(lines[i] ?? "");
      if (one) entries.set(one[1] ?? "", one[2] ?? "");
      else if (open) {
        const fields: string[] = [];
        while (lines[++i] !== "    },") fields.push((lines[i] ?? "").trim().replace(/,$/, ""));
        entries.set(open[1] ?? "", fields.join(", "));
      }
    }
    const pictures = [...PICTURES, ...PINNED];
    expect(entries.size).toBe(TEXTURES.length + pictures.length);
    expect([...entries.keys()]).toEqual([...entries.keys()].sort());
    for (const p of pictures)
      expect(entries.get(p.name)).toBe(
        [
          `width = ${p.width}, height = ${p.height}, kind = "${p.kind}"`,
          ...("tile" in p && p.tile ? ["tile = true"] : []),
          ...(p.kind === "bar" ? ['lsm = { "statusbar" }'] : []),
          ...(LIGHTS.includes(p.name) ? ["lit = true"] : []),
          'ext = "png"',
        ].join(", "),
      );
    for (const t of TEXTURES) {
      const fields = entries.get(t.name) ?? "";
      expect(
        fields.startsWith(`width = ${t.width}, height = ${t.height}, kind = "${t.kind}"`),
      ).toBe(true);
      expect(fields).toContain('ext = "tga"');
      expect(fields.includes("lit = true")).toBe(t.kind === "bar" && LIGHTS.includes(t.name));
    }
    expect(lua).toContain("ns.TextureManifest = {");
    for (const line of lines) expect(line.length).toBeLessThanOrEqual(120);
  });

  test("the checked-in files are current", () => expect(check()).toEqual([]), DRAWS_EVERY_TEXTURE);

  test(
    "the budget counts the pictures too, drawn and pinned",
    () => {
      const bytes = [
        ...TEXTURES.map((t) => `${t.name}.tga`),
        ...[...PICTURES, ...PINNED].map((p) => `${p.name}.png`),
      ].reduce((sum, name) => sum + statSync(join(OUT_DIR, name)).size, 0);
      expect(bytes).toBeLessThanOrEqual(BUDGET);
      expect(BUDGET - bytes).toBeLessThan(100 * 1024); // a small margin, so that growth is noticed
      expect(check(OUT_DIR, bytes)).toEqual([]);
      expect(check(OUT_DIR, bytes - 1)).toEqual([
        `textures: the files are ${bytes} bytes, over the budget of ${bytes - 1}`,
      ]);
    },
    DRAWS_EVERY_TEXTURE,
  );

  test(
    "check reports a texture file the list no longer has, and build removes it, but never a pinned one",
    () => {
      const dir = copyOfFolder();
      const files = [
        MANIFEST_FILE,
        ...TEXTURES.map((t) => `${t.name}.tga`),
        ...[...PICTURES, ...PINNED].map((p) => `${p.name}.png`),
      ];
      const data = new Map(files.map((f) => [f, new Uint8Array(readFileSync(join(OUT_DIR, f)))]));
      writeFileSync(join(dir, "frost.tga"), new Uint8Array(18));
      writeFileSync(join(dir, "circles", "new.png"), new Uint8Array(18));
      writeFileSync(join(dir, "NOTES.txt"), "kept\n");
      const unlisted = `textures: ${join(dir, "circles", "new.png")} is not in scripts/pinned-textures.json; add it with bun scripts/pinned-textures.ts add, or delete it`;
      expect(check(dir).sort()).toEqual([
        unlisted,
        `textures: ${join(dir, "frost.tga")} is no longer generated; run bun run textures:build`,
      ]);
      const { removed, files: written } = build(dir, data);
      expect(written.length).toBe(files.length);
      expect(removed).toEqual([join(dir, "frost.tga")]);
      expect(existsSync(join(dir, "frost.tga"))).toBe(false);
      expect(existsSync(join(dir, "NOTES.txt"))).toBe(true);
      expect(check(dir)).toEqual([unlisted]);
    },
    DRAWS_EVERY_TEXTURE,
  );

  test(
    "check reports missing and stale files, and compares a PNG by its pixels",
    () => {
      const empty = mkdtempSync(join(tmpdir(), "lustre-textures-none-"));
      dirs.push(empty);
      // Every texture and picture, the manifest, and the three texts of metal/.
      expect(check(empty).length).toBe(TEXTURES.length + PICTURES.length + PINNED.length + 1 + 3);

      const dir = copyOfFolder();
      const stale = (name: string) =>
        `textures: ${join(dir, name)} is stale; run bun run textures:build`;
      const original = readFileSync(join(dir, "light-tube.png"));
      const { width, height, rgba } = decodePng(new Uint8Array(original));
      // The same pixels compressed differently still pass; different pixels do not.
      const repacked = encodePng(width, height, rgba, 0);
      expect(repacked.length).not.toBe(original.length);
      writeFileSync(join(dir, "light-tube.png"), repacked);
      expect(check(dir)).toEqual([]);
      const changed = new Uint8Array(rgba);
      changed[3] = (changed[3] ?? 0) ^ 0x40;
      writeFileSync(join(dir, "light-tube.png"), encodePng(width, height, changed));
      writeFileSync(join(dir, "flat.tga"), new Uint8Array(18));
      writeFileSync(join(dir, MANIFEST_FILE), "-- changed\n");
      expect(check(dir)).toEqual(["flat.tga", "light-tube.png", MANIFEST_FILE].map(stale));
    },
    DRAWS_EVERY_TEXTURE,
  );
});
