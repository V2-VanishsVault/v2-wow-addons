/**
 * Tests for scripts/fonts.ts: the TrueType reader on tiny fonts built here (no third-party file),
 * catalog generation, NOTICE.md, licence and budget checks, unlisted and variable fonts, and the
 * fetch's all-or-nothing hash check. The real files are checked by `bun run check:fonts`.
 */
import { afterEach, describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { deflateRawSync } from "node:zlib";
import {
  build,
  catalog,
  check,
  type FontEntry,
  fetchAll,
  fontPath,
  hasCyrillic,
  licenceFromNames,
  type Manifest,
  measure,
  notice,
  pin,
  readFont,
  readManifest,
  sha256,
  unzipMember,
  validateManifest,
} from "./fonts.ts";

// ---------------------------------------------------------------------------------------------
// A tiny sfnt writer for fixtures

type FixtureOptions = {
  names?: Record<number, string>;
  xHeight?: number;
  weight?: number;
  /** Code point -> advance width. Glyph ids are assigned in order from 1. */
  glyphs?: Record<number, number>;
  variable?: boolean;
};

function be16(n: number): number[] {
  return [(n >> 8) & 0xff, n & 0xff];
}
function be32(n: number): number[] {
  return [(n >>> 24) & 0xff, (n >>> 16) & 0xff, (n >>> 8) & 0xff, n & 0xff];
}
function utf16(s: string): number[] {
  const out: number[] = [];
  for (const ch of s) out.push(...be16(ch.charCodeAt(0)));
  return out;
}

function nameTable(names: Record<number, string>): number[] {
  const ids = Object.keys(names)
    .map(Number)
    .sort((a, b) => a - b);
  const strings: number[] = [];
  const records: number[] = [];
  for (const id of ids) {
    const bytes = utf16(names[id] ?? "");
    records.push(
      ...be16(3),
      ...be16(1),
      ...be16(0x409),
      ...be16(id),
      ...be16(bytes.length),
      ...be16(strings.length),
    );
    strings.push(...bytes);
  }
  return [...be16(0), ...be16(ids.length), ...be16(6 + records.length), ...records, ...strings];
}

/** cmap format 12 with one group per code point. */
function cmapTable(cps: number[]): number[] {
  const groups = cps.flatMap((cp, i) => [...be32(cp), ...be32(cp), ...be32(i + 1)]);
  const sub = [
    ...be16(12),
    ...be16(0),
    ...be32(16 + groups.length),
    ...be32(0),
    ...be32(cps.length),
    ...groups,
  ];
  return [...be16(0), ...be16(1), ...be16(3), ...be16(10), ...be32(12), ...sub];
}

export function fixtureFont(opts: FixtureOptions = {}): Uint8Array {
  const names = opts.names ?? {
    1: "Fixture",
    5: "Version 1.000",
    13: "This Font Software is licensed under the SIL Open Font License, Version 1.1.",
    14: "https://openfontlicense.org",
  };
  const digits = Object.fromEntries(Array.from({ length: 10 }, (_, i) => [0x30 + i, 500]));
  const glyphs = opts.glyphs ?? { ...digits, 120: 480 };
  const cps = Object.keys(glyphs)
    .map(Number)
    .sort((a, b) => a - b);
  const head = new Array(54).fill(0);
  head.splice(18, 2, ...be16(1000));
  const hhea = new Array(36).fill(0);
  hhea.splice(34, 2, ...be16(cps.length + 1));
  const hmtx = [
    ...be16(0),
    ...be16(0),
    ...cps.flatMap((cp) => [...be16(glyphs[cp] ?? 0), ...be16(0)]),
  ];
  const os2 = new Array(96).fill(0);
  os2.splice(0, 2, ...be16(4));
  os2.splice(4, 2, ...be16(opts.weight ?? 400));
  os2.splice(86, 2, ...be16(Math.round((opts.xHeight ?? 0.5) * 1000)));
  const tables: [string, number[]][] = [
    ["OS/2", os2],
    ["cmap", cmapTable(cps)],
    ["head", head],
    ["hhea", hhea],
    ["hmtx", hmtx],
    ["name", nameTable(names)],
  ];
  if (opts.variable) tables.push(["fvar", new Array(16).fill(0)]);
  tables.sort((a, b) => (a[0] < b[0] ? -1 : 1));
  const headerLen = 12 + tables.length * 16;
  const out: number[] = [...be32(0x00010000), ...be16(tables.length), 0, 0, 0, 0, 0, 0];
  let offset = headerLen;
  const bodies: number[] = [];
  for (const [tag, data] of tables) {
    while (data.length % 4) data.push(0);
    out.push(
      ...[...tag].map((c) => c.charCodeAt(0)),
      ...be32(0),
      ...be32(offset),
      ...be32(data.length),
    );
    bodies.push(...data);
    offset += data.length;
  }
  return new Uint8Array([...out, ...bodies]);
}

// ---------------------------------------------------------------------------------------------
// A tiny zip writer for fixtures (local headers, central directory, end record; no zip64)

function le16(n: number): number[] {
  return [n & 0xff, (n >> 8) & 0xff];
}
function le32(n: number): number[] {
  return [n & 0xff, (n >>> 8) & 0xff, (n >>> 16) & 0xff, (n >>> 24) & 0xff];
}

/** A zip holding `members` (name -> bytes), deflated unless `stored`. CRC fields are left 0. */
export function fixtureZip(members: Record<string, Uint8Array>, stored = false): Uint8Array {
  const local: number[] = [];
  const central: number[] = [];
  let count = 0;
  for (const [name, bytes] of Object.entries(members)) {
    const data = stored ? bytes : new Uint8Array(deflateRawSync(bytes));
    const nameBytes = [...new TextEncoder().encode(name)];
    const method = stored ? 0 : 8;
    const offset = local.length;
    local.push(
      ...le32(0x04034b50),
      ...le16(20),
      ...le16(0),
      ...le16(method),
      ...le32(0),
      ...le32(0),
      ...le32(data.length),
      ...le32(bytes.length),
      ...le16(nameBytes.length),
      ...le16(0),
      ...nameBytes,
      ...data,
    );
    central.push(
      ...le32(0x02014b50),
      ...le16(20),
      ...le16(20),
      ...le16(0),
      ...le16(method),
      ...le32(0),
      ...le32(0),
      ...le32(data.length),
      ...le32(bytes.length),
      ...le16(nameBytes.length),
      ...le16(0),
      ...le16(0),
      ...le16(0),
      ...le16(0),
      ...le32(0),
      ...le32(offset),
      ...nameBytes,
    );
    count++;
  }
  const end = [
    ...le32(0x06054b50),
    ...le16(0),
    ...le16(0),
    ...le16(count),
    ...le16(count),
    ...le32(central.length),
    ...le32(local.length),
    ...le16(0),
  ];
  return new Uint8Array([...local, ...central, ...end]);
}

// ---------------------------------------------------------------------------------------------
// A small manifest in a temporary folder

const dirs: string[] = [];
afterEach(() => {
  for (const dir of dirs.splice(0)) rmSync(dir, { recursive: true, force: true });
});
function tempDir(): string {
  const root = mkdtempSync(join(tmpdir(), "fonts-"));
  dirs.push(root);
  return join(root, "Fonts");
}

const COMMIT = "0123456789abcdef0123456789abcdef01234567";
const raw = (path: string) => `https://raw.githubusercontent.com/foundry/family/${COMMIT}/${path}`;
const LICENCE_TEXT = new TextEncoder().encode("SIL OPEN FONT LICENSE Version 1.1\n");

function entry(over: Partial<FontEntry>, font: Uint8Array): FontEntry {
  return {
    key: "atkinson-next-regular",
    family: "atkinson-next",
    familyName: "Atkinson Hyperlegible Next",
    folder: "AtkinsonNext",
    name: "Lustre Atkinson Next",
    weight: 400,
    repository: "https://github.com/foundry/family",
    commit: COMMIT,
    url: raw("fonts/ttf/Next-Regular.ttf"),
    version: "Version 1.000",
    fetched: "2026-12-18",
    sha256: sha256(font),
    licence: "OFL-1.1",
    licenceUrl: raw("OFL.txt"),
    licenceFile: "OFL.txt",
    licenceSha256: sha256(LICENCE_TEXT),
    ...over,
  };
}

function setup() {
  const regular = fixtureFont({ xHeight: 0.5 });
  const bold = fixtureFont({ xHeight: 0.5, weight: 700 });
  const other = fixtureFont({ xHeight: 0.45 });
  const manifest: Manifest = {
    files: [
      entry({}, regular),
      entry(
        {
          key: "atkinson-next-bold",
          name: "Lustre Atkinson Next Bold",
          weight: 700,
          url: raw("fonts/ttf/Next-Bold.ttf"),
        },
        bold,
      ),
      entry(
        {
          key: "other-regular",
          family: "other",
          familyName: "Other",
          folder: "Other",
          name: "Lustre Other",
          url: raw("fonts/ttf/Other-Regular.ttf"),
        },
        other,
      ),
    ],
  };
  const served = new Map<string, Uint8Array>([
    [raw("fonts/ttf/Next-Regular.ttf"), regular],
    [raw("fonts/ttf/Next-Bold.ttf"), bold],
    [raw("fonts/ttf/Other-Regular.ttf"), other],
    [raw("OFL.txt"), LICENCE_TEXT],
  ]);
  const get = async (url: string) => {
    const b = served.get(url);
    if (!b) throw new Error(`404 ${url}`);
    return b;
  };
  return { manifest, served, get, dir: tempDir() };
}

async function fetched() {
  const s = setup();
  await fetchAll(s.manifest, s.get, s.dir);
  build(s.manifest, s.dir);
  return s;
}

const ZIP_URL = "https://github.com/foundry/code/releases/download/6.2/Code_v6.2.zip";
const rawCode = (path: string) =>
  `https://raw.githubusercontent.com/foundry/code/${COMMIT}/${path}`;

/** setup() plus a media family whose two files come from one release zip. */
function zipSetup() {
  const s = setup();
  const regular = fixtureFont({ xHeight: 0.5 });
  const bold = fixtureFont({ xHeight: 0.5, weight: 700 });
  const zip = fixtureZip({
    "ttf/": new Uint8Array(),
    "ttf/Code-Regular.ttf": regular,
    "ttf/Code-Bold.ttf": bold,
    "variable_ttf/Code-VF.ttf": fixtureFont({ variable: true }),
  });
  const base = (over: Partial<FontEntry>, font: Uint8Array) =>
    entry(
      {
        family: "code",
        familyName: "Code",
        folder: "Code",
        repository: "https://github.com/foundry/code",
        url: ZIP_URL,
        zipSha256: sha256(zip),
        licenceUrl: rawCode("LICENSE"),
        licenceFile: "LICENSE",
        ...over,
      },
      font,
    );
  s.manifest.files.push(
    base({ key: "code-regular", name: "Lustre Code", zipMember: "ttf/Code-Regular.ttf" }, regular),
    base(
      { key: "code-bold", name: "Lustre Code Bold", weight: 700, zipMember: "ttf/Code-Bold.ttf" },
      bold,
    ),
  );
  s.served.set(ZIP_URL, zip);
  s.served.set(rawCode("LICENSE"), LICENCE_TEXT);
  return { ...s, zip, regular, bold };
}

// ---------------------------------------------------------------------------------------------

describe("TrueType reader", () => {
  test("reads names, weight, x-height and the cmap", () => {
    const info = readFont(fixtureFont({ weight: 700, xHeight: 0.52 }));
    expect(info.names.get(5)).toBe("Version 1.000");
    expect(info.weightClass).toBe(700);
    expect(info.xHeight).toBeCloseTo(0.52, 5);
    expect(info.glyph(0x30)).toBe(1);
    expect(info.glyph(0x78)).toBe(11);
    expect(info.glyph(0x41)).toBe(0);
    expect(info.advance(11)).toBe(480);
    expect(info.variable).toBe(false);
  });

  test("finds an fvar table", () => {
    expect(readFont(fixtureFont({ variable: true })).variable).toBe(true);
  });

  test("refuses a file that is not a font", () => {
    expect(() => readFont(new TextEncoder().encode("<html>not found</html>"))).toThrow();
  });

  test("Cyrillic needs every Russian letter", () => {
    const all: Record<number, number> = { 1025: 1, 1105: 1 };
    for (let cp = 0x410; cp <= 0x44f; cp++) all[cp] = 1;
    expect(hasCyrillic(readFont(fixtureFont({ glyphs: all })))).toBe(true);
    delete all[0x451];
    expect(hasCyrillic(readFont(fixtureFont({ glyphs: all })))).toBe(false);
  });

  test("the licence comes from nameID 13 and 14", () => {
    expect(
      licenceFromNames(new Map([[13, "Licensed under the SIL Open Font License, Version 1.1"]])),
    ).toBe("OFL-1.1");
    expect(licenceFromNames(new Map([[14, "https://www.apache.org/licenses/LICENSE-2.0"]]))).toBe(
      "Apache-2.0",
    );
    expect(licenceFromNames(new Map([[13, "All rights reserved"]]))).toBeNull();
  });
});

describe("catalog", () => {
  test("lists every file by name, says which have Cyrillic, and wraps a long line", () => {
    const s = setup();
    const all = s.manifest.files.map((e) => measure(e, s.served.get(e.url) ?? new Uint8Array()));
    const lua = catalog(all);
    expect(lua).toContain('file = "AtkinsonNext\\\\Next-Regular.ttf"');
    expect(lua.match(/cyrillic = (true|false)/g)?.length).toBe(all.length);
    const first = all[0];
    if (!first) throw new Error("no fixture");
    const name = `Lustre ${"Long ".repeat(20)}`;
    const long = catalog([{ entry: { ...first.entry, name }, cyrillic: true }]);
    expect(long).toContain("    {\n        name = ");
    expect(long).toContain("        cyrillic = true,\n    },");
  });

  test("the generated Lua runs and fills ns.FontCatalog", async () => {
    const s = await fetched();
    const path = join(s.dir, "Catalog.lua");
    const code = `local ns = {} assert(loadfile(${JSON.stringify(path)}))("Lustre", ns) print(#ns.FontCatalog)`;
    const proc = Bun.spawnSync(["luajit", "-e", code]);
    expect(proc.stdout.toString().trim()).toBe(String(s.manifest.files.length));
  });
});

describe("manifest", () => {
  test("the real fonts.json is well formed and pinned: 20 families, 34 files", () => {
    const m = readManifest();
    expect(validateManifest(m)).toEqual([]);
    expect(m.files.length).toBe(34);
    expect(new Set(m.files.map((e) => e.family)).size).toBe(20);
    for (const e of m.files) {
      expect(e.sha256).toMatch(/^[0-9a-f]{64}$/);
      if (e.zipMember) expect(e.zipSha256).toMatch(/^[0-9a-f]{64}$/);
    }
  });

  test("refuses unpinned URLs and bad fields", () => {
    const s = setup();
    const [first] = s.manifest.files;
    if (!first) throw new Error("no entry");
    const bad = (over: Partial<FontEntry>) => validateManifest({ files: [{ ...first, ...over }] });
    expect(
      bad({ url: "https://raw.githubusercontent.com/foundry/family/main/X.ttf" }).join(),
    ).toContain("not pinned");
    expect(bad({ licence: "MIT" as never }).join()).toContain("licence");
    expect(bad({ licence: "Apache-2.0", licenceFile: "OFL.txt" }).join()).toContain("LICENSE.txt");
    expect(bad({ url: raw("fonts/X.otf") }).join()).toContain(".ttf");
  });

  test("a release-zip pin needs the family's own release URL, a .ttf member and its zip hash", () => {
    const s = zipSetup();
    expect(validateManifest(s.manifest)).toEqual([]);
    const code = s.manifest.files.find((e) => e.key === "code-regular");
    if (!code) throw new Error("no entry");
    const bad = (over: Partial<FontEntry>) => validateManifest({ files: [{ ...code, ...over }] });
    expect(
      bad({ url: "https://github.com/someone/else/releases/download/6.2/Code_v6.2.zip" }).join(),
    ).toContain("release asset of the entry's repository");
    expect(bad({ url: "https://example.com/Code_v6.2.zip" }).join()).toContain("release asset");
    expect(bad({ url: `${ZIP_URL.slice(0, -4)}.tar.gz` }).join()).toContain(".zip");
    expect(bad({ zipMember: "ttf/Code-Regular.otf" }).join()).toContain("zipMember");
    expect(bad({ zipMember: "../Code-Regular.ttf" }).join()).toContain("zipMember");
    expect(bad({ zipMember: "/ttf/Code-Regular.ttf" }).join()).toContain("zipMember");
    expect(bad({ zipSha256: undefined }).join()).toContain("zipSha256");
    // A zip field without a member is refused: the pin would be half a zip pin.
    const plain = s.manifest.files[0];
    if (!plain) throw new Error("no entry");
    expect(validateManifest({ files: [{ ...plain, zipSha256: "0".repeat(64) }] }).join()).toContain(
      "zipSha256 needs zipMember",
    );
  });

  test("licenceFile may be LICENSE, the name some repositories use", () => {
    const s = zipSetup();
    const code = s.manifest.files.find((e) => e.key === "code-regular");
    if (!code) throw new Error("no entry");
    expect(validateManifest({ files: [code] })).toEqual([]);
    expect(validateManifest({ files: [{ ...code, licenceFile: "COPYING" }] }).join()).toContain(
      "licenceFile",
    );
  });
});

describe("unzipMember", () => {
  test("extracts a deflated and a stored member byte for byte", () => {
    const font = fixtureFont({ xHeight: 0.47 });
    expect(unzipMember(fixtureZip({ "a/F.ttf": font }), "a/F.ttf")).toEqual(font);
    expect(unzipMember(fixtureZip({ "a/F.ttf": font }, true), "a/F.ttf")).toEqual(font);
  });

  test("refuses a missing member and a file that is not a zip", () => {
    const zip = fixtureZip({ "a/F.ttf": fixtureFont() });
    expect(() => unzipMember(zip, "a/G.ttf")).toThrow(/no member a\/G\.ttf/);
    expect(() => unzipMember(new TextEncoder().encode("<html>"), "a/F.ttf")).toThrow(/not a zip/);
  });
});

describe("fetch", () => {
  test("writes fonts, licence texts and NOTICE.md", async () => {
    const s = await fetched();
    const first = s.manifest.files[0];
    if (!first) throw new Error("no entry");
    expect(existsSync(fontPath(first, s.dir))).toBe(true);
    expect(existsSync(join(s.dir, "AtkinsonNext", "OFL.txt"))).toBe(true);
    const n = readFileSync(join(s.dir, "AtkinsonNext", "NOTICE.md"), "utf8");
    expect(n).toBe(notice(s.manifest.files.slice(0, 2)));
    expect(n).toContain("ADR-0135");
    expect(n).toContain(first.sha256);
  });

  test("a hash mismatch stops it and writes nothing", async () => {
    const s = setup();
    s.served.set(raw("fonts/ttf/Other-Regular.ttf"), fixtureFont({ xHeight: 0.4 }));
    await expect(fetchAll(s.manifest, s.get, s.dir)).rejects.toThrow(/does not match/);
    expect(existsSync(s.dir)).toBe(false);
  });

  test("an unpinned entry stops it", async () => {
    const s = setup();
    const m = { files: s.manifest.files.map((e, i) => (i === 0 ? { ...e, sha256: "" } : e)) };
    await expect(fetchAll(m, s.get, s.dir)).rejects.toThrow(/not pinned/);
  });

  test("a variable font is refused even with a matching hash", async () => {
    const s = setup();
    const v = fixtureFont({ variable: true });
    s.served.set(raw("fonts/ttf/Other-Regular.ttf"), v);
    const m = {
      files: s.manifest.files.map((e) =>
        e.key === "other-regular" ? { ...e, sha256: sha256(v) } : e,
      ),
    };
    await expect(fetchAll(m, s.get, s.dir)).rejects.toThrow(/variable font/);
  });

  test("a release-zip pin checks the zip's hash and the member's, then writes the member", async () => {
    const s = zipSetup();
    await fetchAll(s.manifest, s.get, s.dir);
    const code = s.manifest.files.find((e) => e.key === "code-bold");
    if (!code) throw new Error("no entry");
    expect(fontPath(code, s.dir)).toBe(join(s.dir, "Code", "Code-Bold.ttf"));
    expect(new Uint8Array(readFileSync(fontPath(code, s.dir)))).toEqual(s.bold);
    expect(existsSync(join(s.dir, "Code", "LICENSE"))).toBe(true);
    expect(existsSync(join(s.dir, "Code", "Code_v6.2.zip"))).toBe(false);
    const n = readFileSync(join(s.dir, "Code", "NOTICE.md"), "utf8");
    expect(n).toContain(ZIP_URL);
    expect(n).toContain(sha256(s.zip));
    expect(n).toContain("`ttf/Code-Regular.ttf`");
    build(s.manifest, s.dir);
    expect(check(s.manifest, s.dir)).toEqual([]);
  });

  test("a release zip that does not match its zipSha256 stops it and writes nothing", async () => {
    const s = zipSetup();
    s.served.set(ZIP_URL, fixtureZip({ "ttf/Code-Regular.ttf": s.regular }));
    await expect(fetchAll(s.manifest, s.get, s.dir)).rejects.toThrow(/zipSha256/);
    expect(existsSync(s.dir)).toBe(false);
  });

  test("a member that does not match its sha256 stops it and writes nothing", async () => {
    const s = zipSetup();
    const m = {
      files: s.manifest.files.map((e) =>
        e.key === "code-bold" ? { ...e, sha256: "0".repeat(64) } : e,
      ),
    };
    await expect(fetchAll(m, s.get, s.dir)).rejects.toThrow(/ttf\/Code-Bold\.ttf does not match/);
    expect(existsSync(s.dir)).toBe(false);
  });

  test("a release-zip entry without zipSha256 counts as not pinned", async () => {
    const s = zipSetup();
    const m = {
      files: s.manifest.files.map((e) => (e.key === "code-bold" ? { ...e, zipSha256: "" } : e)),
    };
    await expect(fetchAll(m, s.get, s.dir)).rejects.toThrow(/not pinned/);
  });

  test("pin fills the zip's hash and the member's", async () => {
    const s = zipSetup();
    const m = {
      files: s.manifest.files.map((e) => ({
        ...e,
        sha256: "",
        zipSha256: e.zipMember ? "" : undefined,
      })),
    };
    const pinned = await pin(m, s.get, "2026-01-02");
    const code = pinned.files.find((e) => e.key === "code-regular");
    expect(code?.zipSha256).toBe(sha256(s.zip));
    expect(code?.sha256).toBe(sha256(s.regular));
    expect(code?.version).toBe("Version 1.000");
    expect(pinned.files[0]?.zipSha256).toBeUndefined();
  });

  test("pin refuses a member that is a variable font", async () => {
    const s = zipSetup();
    const m = {
      files: s.manifest.files.map((e) =>
        e.key === "code-bold" ? { ...e, zipMember: "variable_ttf/Code-VF.ttf" } : e,
      ),
    };
    await expect(pin(m, s.get)).rejects.toThrow(/variable font/);
  });

  test("pin fills hashes and the version from the file", async () => {
    const s = setup();
    const m = {
      files: s.manifest.files.map((e) => ({
        ...e,
        sha256: "",
        licenceSha256: "",
        version: "",
        fetched: "",
      })),
    };
    const pinned = await pin(m, s.get, "2026-01-02");
    expect(pinned.files.map((e) => e.sha256)).toEqual(s.manifest.files.map((e) => e.sha256));
    expect(pinned.files[0]?.version).toBe("Version 1.000");
    expect(pinned.files[0]?.fetched).toBe("2026-01-02");
    expect(pinned.files[0]?.licenceSha256).toBe(sha256(LICENCE_TEXT));
  });
});

describe("check", () => {
  test("passes on a fresh fetch and build", async () => {
    const s = await fetched();
    expect(check(s.manifest, s.dir)).toEqual([]);
  });

  test("a changed font fails its hash", async () => {
    const s = await fetched();
    const first = s.manifest.files[0];
    if (!first) throw new Error("no entry");
    writeFileSync(fontPath(first, s.dir), fixtureFont({ xHeight: 0.6 }));
    expect(check(s.manifest, s.dir).join("\n")).toContain("does not match its sha256");
  });

  test("a name table that disagrees with fonts.json fails", async () => {
    const s = await fetched();
    const m = {
      files: s.manifest.files.map((e) =>
        e.family === "atkinson-next"
          ? { ...e, licence: "Apache-2.0" as const, licenceFile: "LICENSE.txt" }
          : e,
      ),
    };
    expect(check(m, s.dir).join("\n")).toContain("names licence OFL-1.1");
  });

  test("a font naming no licence fails", async () => {
    const s = await fetched();
    const font = fixtureFont({ names: { 5: "Version 1.000", 13: "All rights reserved" } });
    const first = s.manifest.files[0];
    if (!first) throw new Error("no entry");
    writeFileSync(fontPath(first, s.dir), font);
    const m = {
      files: s.manifest.files.map((e, i) => (i === 0 ? { ...e, sha256: sha256(font) } : e)),
    };
    expect(check(m, s.dir).join("\n")).toContain("names licence none");
  });

  test("a variable font fails", async () => {
    const s = await fetched();
    const font = fixtureFont({ variable: true });
    const first = s.manifest.files[0];
    if (!first) throw new Error("no entry");
    writeFileSync(fontPath(first, s.dir), font);
    const m = {
      files: s.manifest.files.map((e, i) => (i === 0 ? { ...e, sha256: sha256(font) } : e)),
    };
    expect(check(m, s.dir).join("\n")).toContain("variable font");
  });

  test("a missing licence file or NOTICE.md fails", async () => {
    const s = await fetched();
    rmSync(join(s.dir, "Other", "OFL.txt"));
    rmSync(join(s.dir, "AtkinsonNext", "NOTICE.md"));
    const problems = check(s.manifest, s.dir).join("\n");
    expect(problems).toContain("OFL.txt is missing");
    expect(problems).toContain("NOTICE.md is missing");
  });

  test("an Apache folder needs LICENSE.txt", async () => {
    const s = await fetched();
    const apache = fixtureFont({
      names: { 5: "Version 1.000", 14: "http://www.apache.org/licenses/LICENSE-2.0" },
    });
    const m: Manifest = {
      files: s.manifest.files.map((e) =>
        e.key === "other-regular"
          ? { ...e, licence: "Apache-2.0", licenceFile: "LICENSE.txt", sha256: sha256(apache) }
          : e,
      ),
    };
    const other = m.files[2];
    if (!other) throw new Error("no entry");
    writeFileSync(fontPath(other, s.dir), apache);
    const problems = check(m, s.dir).join("\n");
    expect(problems).toContain("no LICENSE.txt");
    writeFileSync(join(s.dir, "Other", "LICENSE.txt"), LICENCE_TEXT);
    expect(check(m, s.dir).join("\n")).not.toContain("no LICENSE.txt");
  });

  test("an unlisted font fails", async () => {
    const s = await fetched();
    mkdirSync(join(s.dir, "Stray"), { recursive: true });
    writeFileSync(join(s.dir, "Stray", "Stray.otf"), fixtureFont());
    expect(check(s.manifest, s.dir).join("\n")).toContain("Stray.otf is not listed");
  });

  test("the budget counts font files", async () => {
    const s = await fetched();
    const bytes = s.manifest.files.reduce((n, e) => n + (s.served.get(e.url)?.length ?? 0), 0);
    expect(check(s.manifest, s.dir, bytes)).toEqual([]);
    expect(check(s.manifest, s.dir, bytes - 1).join("\n")).toContain("over the");
  });

  test("a stale catalog fails", async () => {
    const s = await fetched();
    writeFileSync(join(s.dir, "Catalog.lua"), "-- old\n");
    expect(check(s.manifest, s.dir).join("\n")).toContain("Catalog.lua is stale");
  });

  test("a version that disagrees with the file fails", async () => {
    const s = await fetched();
    const m = {
      files: s.manifest.files.map((e, i) => (i === 0 ? { ...e, version: "Version 9.9" } : e)),
    };
    expect(check(m, s.dir).join("\n")).toContain('fonts.json says "Version 9.9"');
  });
});

describe("docs/THIRD-PARTY.md", () => {
  test("lists every font folder that ships, naming ADR-0135", () => {
    const doc = readFileSync(join(import.meta.dir, "..", "docs", "THIRD-PARTY.md"), "utf8");
    for (const e of readManifest().files) {
      const where = `addons/Lustre/Fonts/${e.folder}/`;
      const row = doc.split("\n").find((line) => line.includes(`\`${where}\``));
      expect(row, where).toBeDefined();
      expect(row).toContain("ADR-0135");
    }
  });
});
