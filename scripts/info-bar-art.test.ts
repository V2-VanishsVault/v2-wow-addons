/**
 * Tests for the Info Bar's art (ADR-0139, ADR-0141): icons are whole and not cut off, and the realistic looks as
 * shipped have no seam, do not repeat inside their loop, and let white words be read.
 */
import { describe, expect, test } from "bun:test";
import { createHash } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import { hash, LOOKS, OUT, SHIPPED } from "../tools/info-bar-art/build.ts";
import { decodeBlp } from "./blp.ts";
import { ICON_PICTURES } from "./info-bar-icons.ts";
import { LOOK_PICTURES } from "./info-bar-looks.ts";
import { GLYPHS } from "./info-bar-shapes.ts";
import type { Picture } from "./texture-kit.ts";

const SLOW = 120_000;

const linear = (v: number): number =>
  v / 255 <= 0.04045 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4;

describe("the icons", () => {
  test("each has a one-color drawing in both sizes, and no name comes twice", () => {
    const names = ICON_PICTURES.map((p) => p.name);
    expect(new Set(names).size).toBe(names.length);
    for (const { name } of GLYPHS)
      for (const size of [32, 64]) expect(names).toContain(`infobar/${name}-${size}`);
  });

  test(
    "none is cut off at the edge, and none is nearly empty or nearly full",
    () => {
      for (const p of ICON_PICTURES) {
        const px = p.pixels();
        let filled = 0;
        let rim = 0;
        for (let y = 0; y < p.height; y++)
          for (let x = 0; x < p.width; x++) {
            const a = px[(y * p.width + x) * 4 + 3] ?? 0;
            filled += a / 255;
            if (x === 0 || y === 0 || x === p.width - 1 || y === p.height - 1)
              rim = Math.max(rim, a);
          }
        const share = filled / (p.width * p.height);
        expect({ name: p.name, whole: rim < 200 }).toEqual({ name: p.name, whole: true });
        expect(share).toBeGreaterThan(0.12);
        expect(share).toBeLessThan(0.85);
      }
    },
    SLOW,
  );

  test(
    "no two one-color drawings are the same",
    () => {
      const hashes = ICON_PICTURES.filter((p) => p.kind === "light").map((p) =>
        createHash("sha256").update(p.pixels()).digest("hex"),
      );
      expect(new Set(hashes).size).toBe(hashes.length);
    },
    SLOW,
  );
});

describe("the looks", () => {
  type Look = { id: string; a: Uint8Array; b: Uint8Array };
  const read = (name: string) => decodeBlp(readFileSync(join(OUT, name)));
  const all: Look[] = Object.keys(LOOKS).map((id) => ({
    id,
    a: read(`look-${id}-a.blp`).rgba,
    b: read(`look-${id}-b.blp`).rgba,
  }));
  const [LONG, HIGH] = [2048, 64];

  test("are four materials and the nine classes, two files of 2048 x 64 each, as they were built", () => {
    expect(Object.keys(LOOKS)).toEqual([
      ...["rock", "metal", "wood", "glass"],
      ...["warrior", "paladin", "priest", "shaman", "druid", "rogue", "mage", "warlock", "hunter"],
    ]);
    const files = readdirSync(OUT).filter((name) => name.endsWith(".blp"));
    const now = Object.fromEntries(
      files.sort().map((name) => [name, hash(readFileSync(join(OUT, name)))]),
    );
    expect(now).toEqual(JSON.parse(readFileSync(SHIPPED, "utf8")));
    for (const name of files) {
      const { width, height } = read(name);
      expect([width, height]).toEqual([LONG, HIGH]);
    }
  });

  test("stay within their own budget of 1.7 MiB", () => {
    const bytes = Object.keys(LOOKS).length * 2 * 66_708;
    const real = readdirSync(OUT)
      .filter((name) => name.endsWith(".blp"))
      .reduce((sum, name) => sum + readFileSync(join(OUT, name)).length, 0);
    expect(real).toBe(bytes);
    expect(real).toBeLessThan(1.7 * 1024 * 1024);
  });

  test("a goes on in b, and b in a, without a seam", () => {
    const step = (p: Uint8Array, x: number, q: Uint8Array, z: number): number => {
      let sum = 0;
      for (let y = 0; y < HIGH; y++)
        for (let k = 0; k < 3; k++)
          sum += Math.abs((p[(y * LONG + x) * 4 + k] ?? 0) - (q[(y * LONG + z) * 4 + k] ?? 0));
      return sum / HIGH / 3;
    };
    for (const { id, a, b } of all) {
      let inner = 0;
      for (const px of [a, b])
        for (let x = 0; x < LONG - 1; x++) inner = Math.max(inner, step(px, x, px, x + 1));
      const seam = Math.max(step(a, LONG - 1, b, 0), step(b, LONG - 1, a, 0));
      expect({ id, ok: seam <= inner }).toEqual({ id, ok: true });
    }
  });

  test("no stretch comes twice in the loop", () => {
    // 64 stretches of 64 pixels, 16 x 16 points each. Two that are the same picture go up and down together (1 = the
    // same), however bright or calm they are.
    for (const { id, a, b } of all) {
      const parts = [a, b].flatMap((px) =>
        Array.from({ length: LONG / 64 }, (_, n) => {
          const v = Array.from({ length: 256 }, (_, i) => {
            const [x, y] = [n * 64 + (i % 16) * 4 + 1, Math.floor(i / 16) * 4 + 1];
            return px[(y * LONG + x) * 4 + 1] ?? 0;
          });
          const mean = v.reduce((sum, one) => sum + one, 0) / v.length;
          const long = Math.hypot(...v.map((one) => one - mean)) || 1;
          return v.map((one) => (one - mean) / long);
        }),
      );
      let most = 0;
      parts.forEach((p, i) => {
        for (const q of parts.slice(i + 1))
          most = Math.max(
            most,
            p.reduce((sum, v, k) => sum + v * (q[k] ?? 0), 0),
          );
      });
      expect({ id, same: most > 0.97 }).toEqual({ id, same: false });
    }
  });

  test("the middle is dark enough for white words: 4.5 to 1 on 97 of 100 pixels", () => {
    for (const { id, a, b } of all) {
      let low = 0;
      let count = 0;
      for (const px of [a, b])
        for (let i = 18 * LONG; i < 46 * LONG; i++) {
          const [r, g, bl] = [0, 1, 2].map((k) => linear(px[i * 4 + k] ?? 0)) as [
            number,
            number,
            number,
          ];
          count++;
          if (1.05 / (0.2126 * r + 0.7152 * g + 0.0722 * bl + 0.05) < 4.5) low++;
        }
      expect({ id, ok: low / count <= 0.03, share: low / count <= 0.03 ? 0 : low / count }).toEqual(
        {
          id,
          ok: true,
          share: 0,
        },
      );
    }
  });

  test("the sky is dark at both ends and bright at noon", () => {
    const sky = LOOK_PICTURES.find((p) => p.name === "infobar/sky") as Picture;
    const px = sky.pixels();
    const at = (x: number) => px[(8 * sky.width + x) * 4 + 2] ?? 0;
    expect(Math.max(at(1), at(510))).toBeLessThan(90);
    expect(at(256)).toBeGreaterThan(200);
  });
});
