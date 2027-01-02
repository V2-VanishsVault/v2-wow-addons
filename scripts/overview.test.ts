import { expect, test } from "bun:test";
import { bleed, check, columns, files, lua, luaString, OVERVIEWS, store } from "./overview.ts";

test("the files on disk are what the script writes", () => {
  expect(check()).toEqual([]);
});

test("the check names a file that is stale or missing", () => {
  const [path] = [...files().keys()];
  expect(check(new Map([[path ?? "", "other words"]]))).toEqual([
    `${path} is stale: run bun run overview:build`,
  ]);
  expect(check(new Map([["/nowhere/a.md", ""]]))[0]).toContain("/nowhere/a.md is missing");
});

test("a Lua string escapes backslashes and quotes, and refuses what the game's fonts may lack", () => {
  expect(luaString('a\\b "c"')).toBe('"a\\\\b \\"c\\""');
  expect(() => luaString("café")).toThrow("not plain ASCII");
});

test("columns finds the last column that is not clear", () => {
  const rgba = new Uint8Array(4 * 4 * 4);
  rgba[(2 * 4 + 1) * 4 + 3] = 9;
  expect(columns(rgba, 4)).toBe(2);
  expect(() => columns(new Uint8Array(64), 4)).toThrow("empty");
});

test("bleed colors the clear neighbors and leaves them clear", () => {
  const rgba = new Uint8Array(3 * 3 * 4);
  rgba.set([200, 100, 50, 255], 4 * 4);
  bleed(rgba, 3, 1);
  expect([...rgba.slice(0, 4)]).toEqual([200, 100, 50, 0]);
  expect(rgba[4 * 4 + 3]).toBe(255);
});

test("a store page has every feature, and no picture that is not there", () => {
  for (const o of OVERVIEWS) {
    const text = store({ ...o, features: o.features.map((f) => ({ ...f, picture: "none" })) });
    for (const f of o.features) expect(text).toContain(`## ${f.title}\n\n${f.text}`);
    expect(text.match(/!\[/g)?.length).toBe(1);
  }
});

test("the page in the game lists the stops of the tour, and no picture", () => {
  const [o] = OVERVIEWS;
  if (!o) throw new Error("no Overview");
  const text = lua(o);
  expect(text).not.toContain("picture =");
  for (const stop of o.welcome?.stops ?? [])
    expect(text).toContain(`{ title = "${stop.title}", page = "${stop.page}"`);
});
