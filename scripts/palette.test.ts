/**
 * Tests for scripts/palette.ts: the copies of V2's files, the family order, the check, Lua keys, sync
 * and the argument parser. scripts/lustre.test.ts tests the Lua made from them.
 */
import { afterEach, describe, expect, test } from "bun:test";
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import {
  check,
  familyOrder,
  HEX_FILE,
  LICENSE_FILE,
  luaKey,
  NOTICE_FILE,
  PALETTE_FILE,
  parseArgs,
  readPalette,
  SOURCE_DIR,
  STEPS,
  sync,
} from "./palette.ts";

type Json = Record<string, unknown>;
const readJson = (path: string): Json => JSON.parse(readFileSync(path, "utf8")) as Json;

let temp = "";
afterEach(() => {
  if (temp) rmSync(temp, { recursive: true, force: true });
  temp = "";
});

/** A copy of tools/v2-palette to change freely. */
function copy(): string {
  temp = mkdtempSync(join(tmpdir(), "palette-test-"));
  const source = join(temp, "source");
  cpSync(SOURCE_DIR, source, { recursive: true });
  return source;
}

/** Applies `edit` to the color group of the palette JSON at `path`. */
function editPalette(path: string, edit: (color: Json) => void): void {
  const palette = readJson(path);
  edit(palette.color as Json);
  writeFileSync(path, JSON.stringify(palette));
}

describe("V2's files", () => {
  test("hold exactly the families of V2's palette JSON, in V2's display order", () => {
    const color = readJson(join(SOURCE_DIR, PALETTE_FILE)).color as Json;
    const jsonFamilies = Object.keys(color)
      .filter((key) => !key.startsWith("$") && key !== "white" && key !== "black")
      .sort();
    const { families } = readPalette(SOURCE_DIR);
    const order = familyOrder(SOURCE_DIR, families.keys());
    expect([...order].sort()).toEqual(jsonFamilies);
    expect(order.length).toBe(30);
    expect(order[0]).toBe("crimson");
    expect(order.at(-1)).toBe("neutral");
    for (const steps of families.values()) expect(steps.size).toBe(STEPS.length);
  });
});

describe("luaKey", () => {
  test("quotes Lua keywords and escapes quotes and backslashes", () => {
    expect(luaKey("fast")).toBe("fast");
    expect(luaKey("repeat")).toBe('["repeat"]');
    expect(luaKey("end")).toBe('["end"]');
    expect(luaKey("2xl")).toBe('["2xl"]');
    expect(luaKey('a"b\\c')).toBe('["a\\"b\\\\c"]');
  });
});

describe("check", () => {
  test("passes on the repository's files", () => {
    expect(check()).toEqual([]);
  });

  test("reports invalid tokens instead of crashing", () => {
    const source = copy();
    editPalette(join(source, PALETTE_FILE), (color) => {
      delete (color.azure as Json)["50"];
    });
    expect(check(source).join("\n")).toContain("are invalid: palette.tokens.json: azure lacks");
    writeFileSync(join(source, PALETTE_FILE), "{");
    expect(check(source).join("\n")).toContain("are invalid");
    rmSync(join(source, PALETTE_FILE));
    expect(check(source).join("\n")).toContain("are invalid");
  });

  test("names a family or a color that only one of the two files has", () => {
    const source = copy();
    editPalette(join(source, PALETTE_FILE), (color) => {
      color.zinc = color.azure;
    });
    expect(check(source).join("\n")).toContain('does not list the family "zinc"');
    cpSync(join(SOURCE_DIR, PALETTE_FILE), join(source, PALETTE_FILE));
    const hexPath = join(source, HEX_FILE);
    writeFileSync(hexPath, readFileSync(hexPath, "utf8").replace("--azure-50:", "--other:"));
    expect(check(source).join("\n")).toContain(`${HEX_FILE} lacks azure-50`);
  });

  test("reports a missing license and a missing notice", () => {
    const source = copy();
    rmSync(join(source, LICENSE_FILE));
    rmSync(join(source, NOTICE_FILE));
    expect(check(source)).toEqual([
      expect.stringContaining(`has no ${LICENSE_FILE}`),
      expect.stringContaining(`has no ${NOTICE_FILE}`),
    ]);
  });
});

describe("sync", () => {
  test("copies V2's files from a tokens package and a product folder, or nothing at all", () => {
    temp = mkdtempSync(join(tmpdir(), "palette-sync-"));
    const tokens = join(temp, "tokens");
    const product = join(temp, "product");
    const dest = join(temp, "dest");
    const palettePath = join(tokens, "src", "color", PALETTE_FILE);
    mkdirSync(join(tokens, "src", "color"), { recursive: true });
    mkdirSync(join(product, "stylesheets"), { recursive: true });
    cpSync(join(SOURCE_DIR, PALETTE_FILE), palettePath);
    cpSync(join(SOURCE_DIR, LICENSE_FILE), join(product, LICENSE_FILE));
    cpSync(join(SOURCE_DIR, HEX_FILE), join(product, "stylesheets", HEX_FILE));

    // Either half alone does not make a palette when the folder is still empty.
    expect(() => sync({ tokens }, dest)).toThrow("Pass --product too");
    expect(() => sync({ product }, dest)).toThrow("Pass --tokens too");

    const files = [PALETTE_FILE, LICENSE_FILE, HEX_FILE];
    expect(sync({ tokens, product }, dest).sort()).toEqual([...files].sort());
    for (const file of files)
      expect(readFileSync(join(dest, file), "utf8")).toBe(
        readFileSync(join(SOURCE_DIR, file), "utf8"),
      );
    expect(sync({ tokens }, dest)).toEqual([PALETTE_FILE]);
    expect(() => sync({ tokens: join(temp, "nowhere") }, dest)).toThrow("none of");

    // New tokens that do not go with the current files change nothing in dest.
    const before = readFileSync(join(dest, PALETTE_FILE), "utf8");
    editPalette(palettePath, (color) => {
      color.zinc = color.azure;
    });
    expect(() => sync({ tokens }, dest)).toThrow("nothing was copied");
    expect(() => sync({ tokens }, dest)).toThrow("Pass --product too");
    expect(readFileSync(join(dest, PALETTE_FILE), "utf8")).toBe(before);
  });
});

describe("parsing", () => {
  test("command-line options", () => {
    expect(parseArgs(["--tokens", "a", "--product", "b"])).toEqual(
      new Map([
        ["tokens", "a"],
        ["product", "b"],
      ]),
    );
    expect(() => parseArgs(["--tokens"])).toThrow("needs a value");
    expect(() => parseArgs(["--tokens", "--product"])).toThrow("needs a value");
    expect(() => parseArgs(["tokens"])).toThrow("unexpected argument");
  });
});
