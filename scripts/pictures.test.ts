/**
 * Tests for Lustre's pictures: scripts/border-textures.ts, glass-textures.ts, metal-textures.ts,
 * ring-textures.ts, stud-textures.ts, ornament-textures.ts, and the pinned files (pinned-textures.ts).
 * Which ones ship, what each kind may hold, and that nothing is cut off or drawn over the portrait.
 * The bar textures have tests of their own (bar-textures.test.ts), and so has the Info Bar's art
 * (info-bar-art.test.ts).
 */
import { describe, expect, test } from "bun:test";
import { names as arrowNames } from "../tools/lustre-arrows/build.ts";
import {
  BORDER_PICTURES,
  BORDER_STYLES,
  RATIOS,
  RING_RATIOS,
  SHINE_REACH,
} from "./border-textures.ts";
import { GLASS_PICTURES } from "./glass-textures.ts";
import { around, METAL_FACES, METAL_PICTURES, metalTexts } from "./metal-textures.ts";
import { ORNAMENT_PICTURES, ORNAMENTS } from "./ornament-textures.ts";
import { isPinnedPath, PINNED, pinnedProblem } from "./pinned-textures.ts";
import { RING_PICTURES, RING_SHAPES, RING_STYLES, RING_WIDTHS } from "./ring-textures.ts";
import { STUD_MATERIALS, STUD_PICTURES, STUD_SHAPES } from "./stud-textures.ts";
import type { Picture } from "./texture-kit.ts";
import { PICTURES, pow2 } from "./textures.ts";

const SLOW = 120_000;
const find = (name: string): Picture => {
  const p = PICTURES.find((x) => x.name === name);
  if (!p) throw new Error(`no picture ${name}`);
  return p;
};
/** One pixel, red and alpha. */
const at = (p: Picture, x: number, y: number) => {
  const i = (y * p.width + x) * 4;
  const px = p.pixels();
  return { gray: px[i] ?? -1, alpha: px[i + 3] ?? -1 };
};

describe("the list", () => {
  test("holds the approved styles, and none that wait for another design", () => {
    expect([...BORDER_STYLES]).toEqual(["bezel", "neon", "double"]);
    expect([...RING_STYLES]).toEqual(["bevel", "twin", "rope", "gem"]);
    expect(ORNAMENTS.map((o) => o.id)).toEqual(["drake", "phoenix", "serpent", "briar", "crystal"]);
    // Three files a border and the gem that makes Bezel Jeweled.
    expect(BORDER_PICTURES.length).toBe(3 * 3 + 3 + 1);
    expect(RING_PICTURES.length).toBe(4 * 3 * 3);
    expect(ORNAMENT_PICTURES.length).toBe(5 * 3 * 2 + 2);
    expect(GLASS_PICTURES.length).toBe(11);
    // 23 materials in three finishes, and the brushing and two masks they share.
    expect(METAL_FACES.length).toBe(23 * 3);
    expect(METAL_PICTURES.length).toBe(23 * 3 + 3);
    // Three widths: a ring for each shape, and studs in five materials and two sizes for four shapes.
    expect(STUD_PICTURES.length).toBe(3 * (3 + 4 * 5 * 2));
    // Dropped by the owner: borders and rings with runes. The bar texture with runes is another thing.
    for (const p of [...PICTURES, ...PINNED])
      if (p.kind !== "bar") expect(p.name).not.toMatch(/rune|engraved/);
  });

  test("is in file-name order, no name twice", () => {
    const names = PICTURES.map((p) => p.name);
    expect(names).toEqual([...new Set(names)].sort());
    expect(names.length).toBe(76 + 3 + 11 + 72 + 129 + 14 + 4 + 4 + 6 + 170 + 1 + 11 + 2);
  });

  test("the names the Lua builds exist", () => {
    for (const style of BORDER_STYLES)
      for (const part of ["strip", "corner", "ring"]) find(`${style}-${part}`);
    for (const style of RING_STYLES)
      for (const shape of RING_SHAPES)
        for (const width of Object.keys(RING_WIDTHS)) find(`ring-${style}-${shape}-${width}`);
    for (const { id } of ORNAMENTS)
      for (const shape of RING_SHAPES)
        for (const layer of ["", "-shine"]) find(`ornament-${id}-${shape}${layer}`);
    // The drake at the corner of a tooltip.
    for (const layer of ["", "-shine"]) find(`ornament-drake-corner${layer}`);
    for (const width of Object.keys(RING_WIDTHS)) {
      for (const shape of RING_SHAPES) find(`ring-studbed-${shape}-${width}`);
      for (const shape of STUD_SHAPES)
        for (const material of STUD_MATERIALS)
          for (const small of ["", "-s"]) find(`studs-${material}-${shape}-${width}${small}`);
    }
    for (const part of ["strip", "corner", "body", "ring", "ringbody", "sheen", "glint"])
      find(`glass-${part}`);
    for (const i of [1, 2, 3, 4]) find(`glass-hole-${i}`);
    for (const name of ["brush", "disc", "hole"]) find(`metal-${name}`);
  });
});

describe("the pixels", () => {
  test(
    "fill power-of-two sides; only art has colors, highlights and masks are white",
    () => {
      for (const p of PICTURES) {
        const px = p.pixels();
        expect([pow2(p.width), pow2(p.height)]).toEqual([p.width, p.height]);
        expect(px.length).toBe(p.width * p.height * 4);
        let colored = 0;
        let notWhite = 0;
        let strongest = 0;
        for (let i = 0; i < px.length; i += 4) {
          if (px[i] !== px[i + 1] || px[i] !== px[i + 2]) colored++;
          if (px[i] !== 255) notWhite++;
          strongest = Math.max(strongest, px[i + 3] ?? 0);
        }
        if (p.kind !== "art")
          expect({ name: p.name, colored }).toEqual({ name: p.name, colored: 0 });
        if (p.kind === "highlight" || p.kind === "mask")
          expect({ name: p.name, notWhite }).toMatchObject({ notWhite: 0 });
        // The brushing is faint on purpose: it lies over a whole face of metal. So is the light of the 3D
        // looks: it lies over a whole bar. The square hole is all
        // clear: what cuts the glass is the white the game puts round a mask (CLAMPTOWHITE).
        if (p.name === "glass-hole-1") expect(strongest).toBe(0);
        else expect(strongest).toBeGreaterThan(/^(metal-brush|light-)/.test(p.name) ? 30 : 100);
      }
    },
    SLOW,
  );

  test("bezel is lit on the top edge's outer lip and shaded on the bottom's", () => {
    const strip = find("bezel-strip");
    expect(at(strip, 4, 0).gray).toBe(255);
    expect(at(strip, 4, 0).alpha).toBeGreaterThan(150);
    expect(at(strip, 12, 0).gray).toBe(0);
    expect(at(strip, 12, 0).alpha).toBeGreaterThan(100);
  });

  test("a neon tube is white in the middle and dark at both rims", () => {
    const strip = find("neon-strip");
    expect(at(strip, 4, 16).gray).toBe(255);
    for (const y of [0, 31]) expect(at(strip, 4, y).gray).toBe(0);
  });

  test("a double line has a dark groove between two clear lines", () => {
    const strip = find("double-strip");
    expect(at(strip, 4, 16)).toEqual({ gray: 0, alpha: 235 });
    for (const y of [0, 31]) expect(at(strip, 4, y).gray).toBe(255);
  });

  test("corner and ring cells follow the ratios, and rings do not touch their neighbor", () => {
    expect(find("bezel-corner").width).toBe(RATIOS.length * 16);
    const ring = find("bezel-ring");
    expect(ring.width).toBe(RING_RATIOS.length * 32);
    for (let cell = 0; cell < RING_RATIOS.length; cell++)
      for (let y = 0; y < ring.height; y++) expect(at(ring, cell * 32, y).alpha).toBe(0);
  });

  test("a portrait ring is solid, clear in its opening and at the image's edge", () => {
    for (const p of RING_PICTURES) {
      const half = p.width / 2;
      expect({ name: p.name, ...at(p, half, half) }).toMatchObject({ alpha: 0 });
      // The top of the band, on the middle line: 0.6 of the half canvas, or 0.886 of that.
      const outer = p.name.includes("-round-") ? 0.6 : 0.6 * 0.886;
      expect(at(p, half, Math.round(half * (1 - outer)) + 2).alpha).toBe(255);
      for (let i = 0; i < p.width; i++) {
        expect(at(p, i, 0).alpha + at(p, 0, i).alpha).toBe(0);
        expect(at(p, i, p.height - 1).alpha + at(p, p.width - 1, i).alpha).toBe(0);
      }
    }
  });

  test("the wider the ring, the smaller its opening", () => {
    const solid = (name: string) => {
      const px = find(name).pixels();
      let n = 0;
      for (let i = 3; i < px.length; i += 4) if ((px[i] ?? 0) > 127) n++;
      return n;
    };
    for (const style of RING_STYLES)
      for (const shape of RING_SHAPES) {
        const [thin, normal, thick] = ["thin", "normal", "thick"].map((w) =>
          solid(`ring-${style}-${shape}-${w}`),
        ) as [number, number, number];
        expect(thin).toBeLessThan(normal);
        expect(normal).toBeLessThan(thick);
      }
  });

  test(
    "a portrait image leaves the portrait free, is not cut off, and shines only where it is",
    () => {
      for (const { id } of ORNAMENTS)
        for (const shape of RING_SHAPES) {
          const base = find(`ornament-${id}-${shape}`);
          const shine = find(`ornament-${id}-${shape}-shine`).pixels();
          const px = base.pixels();
          const n = base.width;
          let edge = 0;
          for (let i = 0; i < n; i++)
            for (const k of [i, (n - 1) * n + i, i * n, i * n + n - 1])
              edge = Math.max(edge, px[k * 4 + 3] ?? 0);
          expect({ id, shape, edge }).toEqual({ id, shape, edge: 0 });
          // The ring fills 0.45 of the half image; 0.29 is inside every opening, the leaning side too.
          let inside = 0;
          let loose = 0;
          for (let k = 0; k < n * n; k++) {
            const r = Math.hypot((k % n) + 0.5 - n / 2, Math.floor(k / n) + 0.5 - n / 2) / (n / 2);
            if (r < 0.29) inside += px[k * 4 + 3] ?? 0;
            if ((shine[k * 4 + 3] ?? 0) > (px[k * 4 + 3] ?? 0)) loose++;
          }
          expect({ id, shape, inside, loose }).toEqual({ id, shape, inside: 0, loose: 0 });
        }
    },
    SLOW,
  );
});

describe("Brushed metal", () => {
  test("is the only set with V2 gradient colors, and its folder holds nothing else", () => {
    const inFolder = PICTURES.filter((p) => p.name.startsWith("metal/"));
    expect(inFolder.map((p) => p.name)).toEqual(METAL_FACES.map((m) => `metal/${m.key}`).sort());
    for (const p of inFolder) expect(p.kind).toBe("art");
    // What lies beside it is under Lustre's own license, so it may hold no color at all.
    for (const name of ["metal-brush", "metal-disc", "metal-hole"])
      expect(
        find(name)
          .pixels()
          .some((v, i, px) => i % 4 !== 3 && v !== px[i - (i % 4)]),
      ).toBe(false);
  });

  test("has a notice, the pack's license and the Lua data for every face", () => {
    const texts = metalTexts();
    expect([...texts.keys()]).toEqual([
      "metal/Metals.lua",
      "metal/NOTICE.md",
      "metal/LICENSE.v2-rare-earth-gradients.md",
    ]);
    expect(texts.get("metal/NOTICE.md")).toContain("**not** covered by Lustre's own license");
    const lua = texts.get("metal/Metals.lua") ?? "";
    for (const m of METAL_FACES) {
      expect(lua).toContain(`{ key = "${m.key}", label = "`);
      expect(lua).toContain(`["${m.key}"] = "${around(m).slice(0, 64)}"`);
      expect(around(m)).toMatch(/^[0-9a-f]{192}$/);
    }
    for (const line of lua.split("\n")) expect(line.length).toBeLessThanOrEqual(120);
  });
});

describe("Studs", () => {
  test("only the picked color's gray studs and the ring take a tint", () => {
    const kinds = { steel: "art", gold: "art", iron: "art", tint: "tinted", gloss: "highlight" };
    for (const p of STUD_PICTURES) {
      const material = STUD_MATERIALS.find((m) => p.name.startsWith(`studs-${m}-`));
      expect({ name: p.name, kind: p.kind }).toEqual({
        name: p.name,
        kind: material ? (kinds[material] as Picture["kind"]) : "tinted",
      });
    }
  });

  test("the right-hand angled studs are not the left ones mirrored: the light stays upper left", () => {
    const left = find("studs-steel-angled-normal");
    const right = find("studs-steel-angled-r-normal");
    const n = left.width;
    let moved = 0;
    let relit = 0;
    for (let y = 0; y < n; y++)
      for (let x = 0; x < n; x++) {
        const a = at(left, x, y);
        const b = at(right, n - 1 - x, y);
        if (a.alpha === 255 && b.alpha !== 255) moved++;
        if (a.alpha === 255 && b.alpha === 255 && Math.abs(a.gray - b.gray) > 40) relit++;
      }
    expect(moved).toBeLessThan(200); // the same places, but for the shadows
    expect(relit).toBeGreaterThan(200);
  });
});

describe("the pinned pictures", () => {
  test("are the approved files, none missing, with the kind their Lua needs", () => {
    expect(PINNED.flatMap((p) => pinnedProblem(p) ?? [])).toEqual([]);
    const real = PINNED.filter((p) => p.set === "real");
    expect(real.map((p) => p.name)).toEqual(
      ORNAMENTS.flatMap(({ id }) => RING_SHAPES.map((s) => `ornament-${id}-${s}-real`)).sort(),
    );
    for (const p of real) expect([p.kind, p.width, p.height]).toEqual(["art", 256, 256]);
    const circles = PINNED.filter((p) => p.set === "circles");
    for (const id of ["astral", "summoner", "moonscript"])
      expect(circles.filter((p) => p.kind === "mask").map((p) => p.name)).toContain(
        `circles/${id}-wedge`,
      );
    const arrows = PINNED.filter((p) => p.set === "arrows");
    expect(arrows.map((p) => p.name)).toEqual(arrowNames().map((name) => `arrows/${name}`));
    for (const p of arrows) {
      const size = p.name === "arrows/clear" ? 8 : /\/(cut|seat|spot)/.test(p.name) ? 128 : 256;
      const kind = /-(metal|gem)$/.test(p.name) ? "tinted" : "art";
      expect([p.name, p.kind, p.width, p.height]).toEqual([p.name, kind, size, size]);
    }
    for (const p of PINNED) expect(isPinnedPath(`${p.name}.png`)).toBe(true);
    for (const p of PICTURES) expect(isPinnedPath(`${p.name}.png`)).toBe(false);
  });

  test("a changed or missing file is a problem", () => {
    const p = PINNED[0];
    if (!p) throw new Error("nothing is pinned");
    expect(pinnedProblem({ ...p, sha256: "0" })).toContain("is not the approved file");
    expect(pinnedProblem({ ...p, name: "circles/none" })).toContain("is missing");
  });
});

describe("the shine's mask", () => {
  test("is a slanted line whose light ends where the Lua says", async () => {
    const lua = await Bun.file("addons/Lustre/Shine.lua").text();
    expect(Number(/^local REACH = ([\d.]+)/m.exec(lua)?.[1])).toBe(SHINE_REACH);
    const pixels = BORDER_PICTURES.find((p) => p.name === "shine-band")?.pixels();
    const alpha = (x: number, y: number) => pixels?.[(y * 128 + x) * 4 + 3] ?? -1;
    expect(alpha(127, 0)).toBeGreaterThan(250); // from the top right corner
    expect(alpha(0, 127)).toBeGreaterThan(250); // to the bottom left one
    let past = 0;
    for (let y = 0; y < 128; y++)
      for (let x = 0; x < 128; x++)
        if (Math.abs((x + y + 1) / 128 - 1) >= SHINE_REACH) past += alpha(x, y);
    expect(past).toBe(0);
  });
});
