import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { decodePng } from "./png.ts";
import {
  cutPicture,
  ENTRIES,
  type Entry,
  type Feature,
  files,
  hide,
  nextPin,
  type Release,
  release,
  resize,
  windowLua,
  wordProblems,
  wordsLua,
} from "./welcome.ts";

const feature = (id: string, more: Partial<Feature> = {}): Feature => ({
  id,
  title: `Title ${id}`,
  text: "It does one thing.",
  page: "Made.page",
  best: true,
  ...more,
});
const entry = (features = [feature("a"), feature("b")]): Entry => ({
  addon: "Made",
  title: "Made",
  headline: "A headline.",
  features: [{ picture: "a-picture" }],
  welcome: { cover: "A cover.", stops: features },
});
const news = (number: number, version: string, kind: "new" | "changed" = "new"): Release => ({
  number,
  version,
  features: [{ kind, title: "A part", text: "It is there." }],
});

describe("the window's file", () => {
  test("is the same in all four AddOns, with the pinned number", () => {
    const windows = [...files()].filter(([path]) => path.endsWith("Window.lua"));
    expect(windows).toHaveLength(4);
    expect(new Set(windows.map(([, text]) => text)).size).toBe(1);
    const pin = resolve(import.meta.dir, "..", "tools", "overview", "welcome-version.json");
    const { number } = JSON.parse(readFileSync(pin, "utf8")) as { number: number };
    expect(windows[0]?.[1]).toContain(`"V2Welcome-1.0", ${number}\n`);
  });

  test("gets a higher number with each new text, and keeps it for the same one", () => {
    const first = nextPin("one", undefined);
    expect(first.number).toBe(1);
    expect(nextPin("one", first)).toBe(first);
    expect(nextPin("two", first).number).toBe(2);
    expect(() => windowLua("no such line", 1)).toThrow();
  });
});

describe("the words", () => {
  test("of our AddOns keep the rules", () => {
    expect(wordProblems()).toEqual([]);
    expect(ENTRIES.map((e) => e.addon).sort()).toEqual(
      ["!LightningBug", "GuideTandem", "Lustre", "Sundry"].sort(),
    );
  });

  test("have each stop with its page and its row, and no picture", () => {
    const lua = wordsLua(entry([feature("a", { try: "Try it.", key: "row:A" }), feature("b")]), []);
    expect(lua).toContain('try = "Try it."');
    expect(lua).toContain('key = "row:A"');
    expect(lua).not.toContain("picture");
  });

  test("have what changed before what is new, and leave quiet releases out", () => {
    const both: Release = {
      ...news(1, "0.2.0"),
      features: [
        { kind: "new", title: "Second", text: "New." },
        { kind: "changed", title: "First", text: "Changed." },
      ],
    };
    const lua = wordsLua(entry(), [both, { version: "0.3.0", quiet: "Only inside." }]);
    expect(lua.indexOf("First")).toBeLessThan(lua.indexOf("Second"));
    expect(lua).not.toContain("0.3.0");
  });

  test.each<[string, Entry, Release[]]>([
    ["long title", entry([feature("a", { title: "One two three four five" }), feature("b")]), []],
    ["two sentences", entry([feature("a", { text: "One. Two." }), feature("b")]), []],
    ["not ASCII", entry([feature("a", { text: "It is gr\u00fcn." }), feature("b")]), []],
    ["the same id twice", entry([feature("a"), feature("a")]), []],
    ["one stop alone", entry([feature("a")]), []],
    ["a stop without a page", entry([feature("a", { page: undefined }), feature("b")]), []],
    ["nine stops in the short tour", entry([..."abcdefghi"].map((id) => feature(id))), []],
    ["a number that goes back", entry(), [news(2, "0.2.0"), news(1, "0.3.0")]],
    ["a version that goes back", entry(), [news(1, "0.3.0"), news(2, "0.2.0")]],
    ["nothing in it", entry(), [{ version: "0.2.0" }]],
  ])("refuse: %s", (_, made, releases) => {
    expect(wordProblems([made], { Made: releases })).not.toEqual([]);
  });
});

describe("a release", () => {
  const looked = { "a-picture": { raw: "", cut: [0, 0, 0, 0] as const, looked: true } };
  const run = (version: string, releases: Release[], pictures: object = looked, has = true) =>
    release(entry(), version, releases, pictures as never, () => has);

  test("needs every picture, and somebody who looked at it", () => {
    expect(run("0.1.0", [])).toEqual([]);
    expect(run("0.1.0", [], looked, false)).toHaveLength(1);
    expect(run("0.1.0", [], {})).toHaveLength(1);
  });

  test("with something new needs an entry, and one with only fixes has none", () => {
    expect(run("0.2.0", [])).toHaveLength(1);
    expect(run("0.2.0", [news(1, "0.2.0")])).toEqual([]);
    expect(run("0.2.0", [{ version: "0.2.0", quiet: "Only inside." }])).toEqual([]);
    expect(run("0.2.1", [news(1, "0.2.0")])).toEqual([]);
    expect(run("0.2.1", [news(1, "0.2.1")])).not.toEqual([]);
    expect(run("0.2.0", [news(1, "0.2.0"), news(2, "0.3.0")])).toHaveLength(1);
  });
});

describe("the pictures", () => {
  const noise = (width: number, height: number) => {
    const rgba = new Uint8Array(width * height * 4);
    for (let i = 0; i < rgba.length; i++) rgba[i] = i % 4 === 3 ? 255 : (i * 7919) % 251;
    return { width, height, rgba };
  };

  test("a hidden part has one color for each block, and the rest stays", () => {
    const image = noise(60, 60);
    const before = image.rgba.slice();
    hide(image, [0, 0, 24, 24]);
    const at = (x: number, y: number): number[] => [
      ...image.rgba.slice((y * 60 + x) * 4, (y * 60 + x) * 4 + 4),
    ];
    expect(at(0, 0)).toEqual(at(23, 23));
    expect(image.rgba.slice(24 * 4, 60 * 4)).toEqual(before.slice(24 * 4, 60 * 4));
  });

  test("resizing keeps one color, and takes averages", () => {
    const image = { width: 2, height: 1, rgba: new Uint8Array([0, 0, 0, 255, 200, 100, 50, 255]) };
    expect([...resize(image, [0, 0, 2, 1], 1, 1).rgba]).toEqual([100, 50, 25, 255]);
  });

  test("a cut is twice as wide as high, and hides before it cuts", () => {
    const raw = noise(1300, 700);
    const large = decodePng(
      cutPicture(raw, {
        raw: "x.png",
        cut: [10, 10, 1200, 600],
        hide: [[0, 0, 1300, 700]],
        looked: false,
      }),
    );
    expect([large.width, large.height]).toEqual([1024, 512]);
    const greens = [...large.rgba].filter((_, i) => i % 4 === 1).slice(0, 2000);
    expect(Math.max(...greens) - Math.min(...greens)).toBeLessThan(40);
  });

  test("a cut of the wrong shape, too small or outside is refused", () => {
    const raw = noise(600, 300);
    for (const cut of [
      [0, 0, 600, 200],
      [0, 0, 400, 200],
      [100, 0, 600, 300],
    ] as const)
      expect(() => cutPicture(raw, { raw: "", cut: [...cut], looked: false })).toThrow();
  });

  test("the owner's screenshots are never committed", () => {
    const ignored = readFileSync(join(import.meta.dir, "..", ".gitignore"), "utf8");
    expect(ignored).toContain("tools/overview/raw/");
  });
});
