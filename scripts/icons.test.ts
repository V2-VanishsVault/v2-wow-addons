/**
 * Tests for scripts/icons.ts (the AddOn-list icons) and for every AddOn's "## IconTexture": it
 * must point at our own file inside the AddOn, never at Blizzard art such as the question mark.
 */
import { describe, expect, test } from "bun:test";
import { existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { ADDONS } from "./addons.ts";
import { ART_SIZE, LIT } from "./firefly.ts";
import {
  build,
  check,
  crc32,
  encodePng,
  files,
  ICONS,
  iconPath,
  SIZE,
  STORE_SIZE,
} from "./icons.ts";
import { parseToc } from "./toc.ts";

const ROOT = resolve(import.meta.dir, "..");

describe("icons", () => {
  test("crc32 matches the PNG reference value", () => {
    expect(crc32(new TextEncoder().encode("IEND"))).toBe(0xae426082);
  });

  test("each icon is a 64-pixel RGBA PNG, transparent in the corners, opaque in the middle", () => {
    for (const icon of ICONS) {
      const rgba = icon.draw(SIZE);
      const png = encodePng(rgba);
      expect(png.subarray(1, 4).toString("latin1")).toBe("PNG");
      expect(png.readUInt32BE(16)).toBe(64);
      expect(png.readUInt32BE(20)).toBe(64);
      expect(png[25]).toBe(6);
      expect(rgba[3]).toBe(0);
      expect(rgba[((SIZE / 2) * SIZE + SIZE / 2) * 4 + 3]).toBe(255);
    }
  });

  test("each icon leaves a transparent margin, so filtering never reaches the edge", () => {
    for (const icon of ICONS) {
      const rgba = icon.draw(SIZE);
      for (let i = 0; i < SIZE; i++) {
        for (const [x, y] of [
          [i, 0],
          [i, SIZE - 1],
          [0, i],
          [SIZE - 1, i],
        ] as const) {
          expect(rgba[(y * SIZE + x) * 4 + 3]).toBe(0);
        }
      }
    }
  });

  test("every AddOn has an icon", () => {
    expect(ICONS.map((icon) => icon.addon).sort()).toEqual(ADDONS.map((a) => a.name).sort());
  });

  test("Lustre is a 64-pixel tile whose gem runs from orange at the top to blue at the tip (ADR-0130)", () => {
    const icon = ICONS.find((i) => i.addon === "Lustre");
    if (!icon) throw new Error("no Lustre icon");
    const rgba = icon.draw(SIZE);
    const at = (x: number, y: number) => [...rgba.subarray((y * 64 + x) * 4, (y * 64 + x) * 4 + 4)];
    const [r = 0, , b = 0] = at(31, 24);
    expect(r).toBeGreaterThan(b);
    const [r2 = 0, , b2 = 0] = at(31, 50);
    expect(b2).toBeGreaterThan(r2);
    expect(at(8, 8)[3]).toBe(255); // inside the tile, outside a disc
  });

  test("Guide Tandem is the same tile with an arrow, orange at its tip and blue at its wings (ADR-0131)", () => {
    const icon = ICONS.find((i) => i.addon === "GuideTandem");
    if (!icon) throw new Error("no Guide Tandem icon");
    const rgba = icon.draw(SIZE);
    const at = (x: number, y: number) => [...rgba.subarray((y * 64 + x) * 4, (y * 64 + x) * 4 + 4)];
    const [r = 0, , b = 0] = at(31, 14);
    expect(r).toBeGreaterThan(b + 50);
    for (const x of [13, 50]) {
      const [red = 0, , blue = 0] = at(x, 54);
      expect(blue).toBeGreaterThan(red + 50);
    }
    // The notch between the wings, and the tile inside its corner, are the dark tile.
    for (const [x, y] of [
      [32, 56],
      [8, 8],
    ] as const) {
      expect(Math.max(...at(x, y).slice(0, 3))).toBeLessThan(40);
      expect(at(x, y)[3]).toBe(255);
    }
  });

  test("Sundry is the same tile with a pouch, orange at its frill and blue at its bottom (ADR-0183)", () => {
    const icon = ICONS.find((i) => i.addon === "Sundry");
    if (!icon) throw new Error("no Sundry icon");
    const rgba = icon.draw(SIZE);
    const at = (x: number, y: number) => [...rgba.subarray((y * 64 + x) * 4, (y * 64 + x) * 4 + 4)];
    const [r = 0, , b = 0] = at(32, 14);
    expect(r).toBeGreaterThan(b + 50);
    const [r2 = 0, , b2 = 0] = at(32, 46);
    expect(b2).toBeGreaterThan(r2 + 50);
    expect(Math.max(...at(8, 20).slice(0, 3))).toBeLessThan(40); // beside the neck: the dark tile
  });

  test("Lightning Bug is a bug with a glowing yellow abdomen, light around it and no tile", () => {
    const icon = ICONS.find((i) => i.addon === "!LightningBug");
    if (!icon) throw new Error("no Lightning Bug icon");
    const rgba = icon.draw(SIZE);
    const at = (x: number, y: number) => [...rgba.subarray((y * 64 + x) * 4, (y * 64 + x) * 4 + 4)];
    const spot = (v: number) => Math.floor((v * 64) / ART_SIZE);
    const [r = 0, g = 0, b = 0, a = 0] = at(spot(LIT.x + 20), spot(LIT.y - 20)); // the abdomen
    expect(a).toBe(255);
    expect(Math.min(r, g)).toBeGreaterThan(200);
    expect(Math.min(r, g)).toBeGreaterThan(b);
    const light = at(spot(LIT.x), 56)[3] ?? 0; // below the bug: light you can see through
    expect(light).toBeGreaterThan(30);
    expect(light).toBeLessThan(255);
    expect(at(2, 32)[3]).toBe(0); // clear at the side
    const store = files().find((f) => f.path.endsWith("LightningBug-icon.png"));
    expect(store?.png.readUInt32BE(16)).toBe(STORE_SIZE);
  });

  test("the button puts its light where the abdomen is", () => {
    const lua = readFileSync(join(ROOT, "addons", "!LightningBug", "Button.lua"), "utf8");
    const [, x, y] = /local LIT_X, LIT_Y = ([-\d.]+), ([-\d.]+)/.exec(lua) ?? [];
    expect(Number(x)).toBeCloseTo(LIT.x / ART_SIZE - 0.5, 2);
    expect(Number(y)).toBeCloseTo(0.5 - LIT.y / ART_SIZE, 2);
  });

  test("drawing is deterministic and the icons differ", () => {
    const [a, b] = ICONS;
    if (!a || !b) throw new Error("expected two icons");
    expect(encodePng(a.draw(SIZE)).equals(encodePng(a.draw(SIZE)))).toBe(true);
    expect(encodePng(a.draw(SIZE)).equals(encodePng(b.draw(SIZE)))).toBe(false);
  });

  test("check reports missing and stale icons, and passes after build", () => {
    const root = mkdtempSync(join(tmpdir(), "icons-"));
    try {
      expect(check(root).length).toBe(files(root).length);
      build(root);
      expect(check(root)).toEqual([]);
      writeFileSync(iconPath(ICONS[0] as (typeof ICONS)[number], root), "x");
      expect(check(root)).toHaveLength(1);
    } finally {
      rmSync(root, { recursive: true, force: true });
    }
  });

  test("the committed icons are fresh", () => {
    expect(check()).toEqual([]);
  });
});

describe("## IconTexture", () => {
  for (const addon of ADDONS) {
    test(`${addon.name} points at its own icon file`, () => {
      const toc = parseToc(readFileSync(join(ROOT, addon.dir, `${addon.name}.toc`), "utf8"));
      const icon = toc.metadata.get("IconTexture") ?? "";
      const prefix = `Interface\\AddOns\\${addon.name}\\`;
      expect(icon.startsWith(prefix)).toBe(true);
      const file = join(ROOT, addon.dir, ...icon.slice(prefix.length).split("\\"));
      expect(existsSync(file)).toBe(true);
    });
  }
});
