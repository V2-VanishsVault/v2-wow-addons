import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join, normalize, relative } from "node:path";
import { ADDONS, type AddOn, findAddOn, SHARED_PATHS } from "./addons.ts";
import { isAffected } from "./affected.ts";
import { checkAddOn, licenseText, luaVersion, packageAddOn } from "./build.ts";
import { parseToc } from "./toc.ts";

const GOOD_TOC = [
  "## Interface: 16001",
  "## Title: Demo",
  "## Notes: A demo",
  "## Author: Someone",
  "## Category: Demo",
  "## IconTexture: Interface\\Icons\\INV_Misc_QuestionMark",
  "# x-release-please-start-version",
  "## Version: 0.1.0",
  "# x-release-please-end",
  "",
  "Core\\Version.lua",
  "Init.lua",
].join("\n");

function fixture(
  toc: string,
  versionLua = 'local VERSION = "0.1.0" -- x-release-please-version',
): { root: string; addon: AddOn } {
  const root = mkdtempSync(join(tmpdir(), "v2-wow-addons-build-"));
  const dir = join(root, "addons", "Demo");
  mkdirSync(join(dir, "Core"), { recursive: true });
  writeFileSync(join(dir, "Demo.toc"), toc);
  writeFileSync(join(dir, "Core", "Version.lua"), versionLua);
  writeFileSync(join(dir, "Init.lua"), "");
  writeFileSync(join(dir, "README.md"), "# Demo\n");
  writeFileSync(join(dir, "CHANGELOG.md"), "# Changelog\n");
  const addon: AddOn = {
    name: "Demo",
    dir: "addons/Demo",
    component: "Demo",
    scope: "demo",
    workflow: "demo.yml",
    check: "Demo CI",
  };
  return { root, addon };
}

describe("parseToc", () => {
  test("reads metadata, files and the version markers", () => {
    const toc = parseToc(GOOD_TOC);
    expect(toc.metadata.get("Interface")).toBe("16001");
    expect(toc.files).toEqual(["Core/Version.lua", "Init.lua"]);
    expect(toc.versionMarked).toBe(true);
  });
});

describe("checkAddOn", () => {
  test("passes a well-formed AddOn", () => {
    const { root, addon } = fixture(GOOD_TOC);
    expect(checkAddOn(addon, root)).toEqual([]);
  });

  test("reports a wrong Interface, a missing file and a version mismatch", () => {
    const toc = GOOD_TOC.replace("16001", "120001").replace("Init.lua", "Missing.lua");
    const { root, addon } = fixture(toc, 'local VERSION = "0.2.0" -- x-release-please-version');
    const problems = checkAddOn(addon, root).join("\n");
    expect(problems).toContain("Interface is 120001");
    expect(problems).toContain("missing file Missing.lua");
    expect(problems).toContain("Version.lua says 0.2.0");
  });

  test("requires the release-please markers around the version", () => {
    const toc = GOOD_TOC.replace("# x-release-please-start-version\n", "");
    const { root, addon } = fixture(toc);
    expect(checkAddOn(addon, root).join("\n")).toContain("x-release-please-start-version");
  });
});

describe("scripts and source files", () => {
  test("fail the check inside an AddOn, and so stop its package", () => {
    const { root, addon } = fixture(GOOD_TOC);
    const dir = join(root, addon.dir);
    mkdirSync(join(dir, "Textures"));
    for (const file of ["draw.ts", "Textures/fit.py", "Textures/art.svg", "Textures/art.webp"])
      writeFileSync(join(dir, file), "");
    expect(checkAddOn(addon, root)).toEqual(
      ["Textures/art.svg", "Textures/art.webp", "Textures/fit.py", "draw.ts"].map(
        (file) => `Demo: ${file} would ship; move it to scripts/ or tools/`,
      ),
    );
    expect(() => packageAddOn(addon, root)).toThrow("would ship");
  });

  test("pass when they are what the game reads, a license, or a development file that stays out", () => {
    const { root, addon } = fixture(GOOD_TOC);
    const dir = join(root, addon.dir);
    mkdirSync(join(dir, ".claude"));
    for (const file of ["bar.tga", "icon.png", "LICENSE", "a.ttf", "CLAUDE.md", ".claude/x.ts"])
      writeFileSync(join(dir, file), "");
    expect(checkAddOn(addon, root)).toEqual([]);
  });
});

describe("luaVersion", () => {
  test("reads the marked VERSION", () => {
    expect(luaVersion('local VERSION = "1.4.2" -- x-release-please-version')).toBe("1.4.2");
    expect(luaVersion('local VERSION = "1.4.2"')).toBeNull();
  });
});

describe("licenseText", () => {
  test("is the repository's license alone when the AddOn has no notices", () => {
    const { root, addon } = fixture(GOOD_TOC);
    writeFileSync(join(root, "LICENSE"), "Repository license\n");
    expect(licenseText(addon, root)).toBe("Repository license\n");
  });

  test("starts with the AddOn's own license when it has one", () => {
    const { root, addon } = fixture(GOOD_TOC);
    writeFileSync(join(root, "LICENSE"), "Repository license\n");
    const dir = join(root, "addons", "Demo");
    writeFileSync(join(dir, "LICENSE"), "All rights reserved.\n");
    expect(licenseText(addon, root)).toBe("All rights reserved.\n");
    mkdirSync(join(dir, "Data"));
    writeFileSync(join(dir, "Data", "NOTICE.md"), "notice");
    const text = licenseText(addon, root);
    expect(text.startsWith("All rights reserved.\n")).toBe(true);
    expect(text).toContain("- Data/NOTICE.md\n");
    expect(text).not.toContain("Repository license");
    expect(text).not.toContain("\n- LICENSE");
  });

  test("lists every license or notice file in the AddOn's folders, skipping development files", () => {
    const { root, addon } = fixture(GOOD_TOC);
    writeFileSync(join(root, "LICENSE"), "Repository license\n");
    const dir = join(root, "addons", "Demo");
    mkdirSync(join(dir, "Palettes", "V2"), { recursive: true });
    mkdirSync(join(dir, "Libs", "LibStub"), { recursive: true });
    mkdirSync(join(dir, ".claude"), { recursive: true });
    writeFileSync(join(dir, "Palettes", "V2", "NOTICE.md"), "notice");
    writeFileSync(join(dir, "Libs", "LibStub", "NOTICE.txt"), "notice");
    writeFileSync(join(dir, "Palettes", "V2", "LICENSE.md"), "license");
    mkdirSync(join(dir, "Libs", "Foo"), { recursive: true });
    writeFileSync(join(dir, "Libs", "Foo", "LICENSE"), "license");
    writeFileSync(join(dir, ".claude", "NOTICE.md"), "never shipped");
    const text = licenseText(addon, root);
    expect(text.startsWith("Repository license\n")).toBe(true);
    expect(text).toContain(
      "Each file listed\nbelow is the license or notice for the files in its own folder:",
    );
    expect(text).toContain(
      "- Libs/Foo/LICENSE\n- Libs/LibStub/NOTICE.txt\n- Palettes/V2/LICENSE.md\n- Palettes/V2/NOTICE.md\n",
    );
    expect(text).not.toContain(".claude");
    expect(text).not.toContain("\n- LICENSE");
  });
});

describe("findAddOn and isAffected", () => {
  test("finds AddOns by name, component or scope", () => {
    expect(findAddOn("LightningBug")?.name).toBe("!LightningBug");
    expect(findAddOn("lbug")?.name).toBe("!LightningBug");
    expect(findAddOn("tandem")?.name).toBe("GuideTandem");
    expect(findAddOn("sundry")?.name).toBe("Sundry");
    expect(findAddOn("lustre")?.name).toBe("Lustre");
    expect(findAddOn("nope")).toBeUndefined();
  });

  const byName = (name: string) => ADDONS.find((a) => a.name === name) as AddOn;
  const lustre = byName("Lustre");
  const tandem = byName("GuideTandem");
  const sundry = byName("Sundry");
  const lbug = byName("!LightningBug");
  const circles = byName("LustreCircles");
  const postcards = byName("LustrePostcards");

  test("an AddOn is affected by its own files, its tests and shared paths only", () => {
    expect(isAffected(lustre, ["addons/Lustre/Core/Plugin.lua"])).toBe(true);
    expect(isAffected(lustre, ["tests/Lustre/load_spec.lua"])).toBe(true);
    expect(isAffected(lustre, [".github/workflows/lustre.yml"])).toBe(true);
    expect(isAffected(lustre, ["addons/!LightningBug/Init.lua", "docs/plan/PLAN.md"])).toBe(false);
    expect(isAffected(lustre, ["tools/forever-api/cli.ts"])).toBe(false);
    for (const file of ["scripts/build.ts", "tests/vendor/LibStub/LibStub.lua"])
      for (const addon of ADDONS) expect(isAffected(addon, [file])).toBe(true);
  });

  test("the sources of what an AddOn ships re-run its checks, and only its own", () => {
    const affected = (file: string) => ADDONS.filter((a) => isAffected(a, [file]));
    expect(affected("tools/v2-palette/palette.tokens.json")).toEqual([lustre]);
    expect(affected("scripts/border-textures.ts")).toEqual([lustre]);
    expect(affected("tools/guide-tandem-art/arrow.png")).toEqual([tandem]);
    expect(affected("tools/sundry-art/pouch.png")).toEqual([sundry]);
    expect(affected("tools/lightning-bug-art/firefly.png")).toEqual([lbug]);
    expect(affected(".github/ISSUE_TEMPLATE/bug.yml")).toEqual([lbug]);
    expect(affected("tools/bar-texture-art/build.ts")).toEqual([lustre]);
    // The specs of each load the other: Lustre reads the pack, and the pack is drawn by Lustre.
    expect(affected("addons/LustreCircles/Designs.lua")).toEqual([lustre, circles]);
    expect(affected("addons/LustrePostcards/Designs.lua")).toEqual([lustre, postcards]);
    expect(affected("addons/Lustre/Packs.lua")).toEqual([lustre, circles, postcards]);
    expect(affected("tools/overview/overview.json")).toEqual([...ADDONS]);
  });
});

describe("SHARED_PATHS and extraPaths", () => {
  const root = join(import.meta.dir, "..");

  test("name paths that exist", () => {
    const paths = [...SHARED_PATHS, ...ADDONS.flatMap((addon) => addon.extraPaths ?? [])];
    for (const path of paths) {
      expect({ path, exists: existsSync(join(root, path)) }).toEqual({ path, exists: true });
    }
  });

  test("list every local module a listed generator loads", () => {
    for (const addon of ADDONS) {
      const paths = [...SHARED_PATHS, ...(addon.extraPaths ?? [])];
      for (const path of (addon.extraPaths ?? []).filter((p) => p.endsWith(".ts"))) {
        const source = readFileSync(join(root, path), "utf8");
        for (const [, target] of source.matchAll(/from "(\.{1,2}\/[^"]+)"/g)) {
          const file = relative(root, normalize(join(root, dirname(path), target ?? "")));
          const listed = paths.some((p) => (p.endsWith("/") ? file.startsWith(p) : file === p));
          expect({ from: path, file, listed }).toEqual({ from: path, file, listed: true });
        }
      }
    }
  });

  test("list every local module and data file a shared script loads", () => {
    for (const path of SHARED_PATHS.filter((p) => p.startsWith("scripts/") && p.endsWith(".ts"))) {
      const source = readFileSync(join(root, path), "utf8");
      const loaded = [
        ...[...source.matchAll(/from "(\.{1,2}\/[^"]+)"/g)].map((m) => m[1]),
        ...[...source.matchAll(/join\(import\.meta\.dir, "([^"]+)"\)/g)].map((m) => `./${m[1]}`),
      ];
      for (const target of loaded) {
        const file = relative(root, normalize(join(root, dirname(path), target)));
        expect({ from: path, file, listed: SHARED_PATHS.includes(file) }).toEqual({
          from: path,
          file,
          listed: true,
        });
      }
    }
  });
});
