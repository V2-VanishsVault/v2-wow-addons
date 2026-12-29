#!/usr/bin/env bun
/**
 * The V2 Color Palette: reads the copies in tools/v2-palette, checks them, and refreshes them from the
 * owner's V2 checkout (ADR-0023, ADR-0024).
 *
 *   bun run check:palette      fail when a copy is missing or invalid, or the folder has no license or
 *                              notice
 *   bun run palette:sync --tokens <path to @v2/tokens> --product <path to the built V2 product>
 *                              refresh the copies in tools/v2-palette; then run bun run lustre:build
 *
 * tools/v2-palette holds V2's own files, copied unchanged: the palette tokens (DTCG JSON, OKLCH), the
 * HEX stylesheet (the hex values Lustre ships, and V2's family display order) and V2's LICENSE.md.
 * They carry V2's own license, not this repository's. scripts/lustre.ts reads them with the functions here and writes
 * the Lua: addons/Lustre/Data/Palette.lua.
 *
 * Nothing here knows where the V2 repository lives: sync takes both paths as arguments.
 * `--from` is accepted as another name for `--tokens`.
 */
import {
  copyFileSync,
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readFileSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";

const ROOT = resolve(import.meta.dir, "..");
export const SOURCE_DIR = join(ROOT, "tools", "v2-palette");

export const PALETTE_FILE = "palette.tokens.json";
export const HEX_FILE = "v2-color-palette-hex.css";
export const LICENSE_FILE = "LICENSE.md";
export const NOTICE_FILE = "NOTICE.md";

/** The 19 steps of every family, darkest first. */
export const STEPS = [
  "05",
  "10",
  "15",
  "20",
  "25",
  "30",
  "35",
  "40",
  "45",
  "50",
  "55",
  "60",
  "65",
  "70",
  "75",
  "80",
  "85",
  "90",
  "95",
] as const;

export type Oklch = [number, number, number];

type Json = Record<string, unknown>;

function readJson(path: string): Json {
  return JSON.parse(readFileSync(path, "utf8")) as Json;
}

function isOklchToken(value: unknown): value is { $value: { components: Oklch } } {
  const token = value as { $value?: { colorSpace?: string; components?: unknown } } | undefined;
  return (
    token?.$value?.colorSpace === "oklch" &&
    Array.isArray(token.$value.components) &&
    token.$value.components.length === 3 &&
    token.$value.components.every((n) => typeof n === "number" && Number.isFinite(n))
  );
}

/** Every family of palette.tokens.json with its 19 steps, plus white and black. */
export function readPalette(dir: string): {
  families: Map<string, Map<string, Oklch>>;
  white: Oklch;
  black: Oklch;
} {
  const color = readJson(join(dir, PALETTE_FILE)).color as Json | undefined;
  if (!color) throw new Error(`${PALETTE_FILE}: no "color" group`);
  const families = new Map<string, Map<string, Oklch>>();
  let white: Oklch | undefined;
  let black: Oklch | undefined;
  for (const [name, group] of Object.entries(color)) {
    if (name.startsWith("$")) continue;
    if (name === "white" || name === "black") {
      if (!isOklchToken(group)) throw new Error(`${PALETTE_FILE}: ${name} is not an OKLCH token`);
      if (name === "white") white = group.$value.components;
      else black = group.$value.components;
      continue;
    }
    if (!/^[a-z]+$/.test(name))
      throw new Error(`${PALETTE_FILE}: unexpected family name "${name}"`);
    const steps = new Map<string, Oklch>();
    for (const [step, token] of Object.entries(group as Json)) {
      if (step.startsWith("$")) continue;
      if (!(STEPS as readonly string[]).includes(step)) {
        throw new Error(`${PALETTE_FILE}: ${name} has an unexpected step "${step}"`);
      }
      if (!isOklchToken(token)) throw new Error(`${PALETTE_FILE}: ${name}-${step} is not OKLCH`);
      steps.set(step, token.$value.components);
    }
    for (const step of STEPS) {
      if (!steps.has(step)) throw new Error(`${PALETTE_FILE}: ${name} lacks step ${step}`);
    }
    families.set(name, steps);
  }
  if (!white || !black) throw new Error(`${PALETTE_FILE}: white or black is missing`);
  return { families, white, black };
}

/** Name -> "#rrggbb" for every color in V2's HEX stylesheet, in the stylesheet's order. */
export function readHexStylesheet(dir: string): Map<string, string> {
  const css = readFileSync(join(dir, HEX_FILE), "utf8");
  const colors = new Map<string, string>();
  for (const match of css.matchAll(/--([a-z]+(?:-\d\d)?):\s*#([0-9a-fA-F]{3}|[0-9a-fA-F]{6});/g)) {
    let hex = (match[2] as string).toLowerCase();
    if (hex.length === 3) hex = [...hex].map((c) => c + c).join("");
    colors.set(match[1] as string, `#${hex}`);
  }
  return colors;
}

/**
 * V2's family display order. V2's HEX stylesheet lists the families in that order (V2 builds it
 * from its PALETTE_FAMILY_ORDER), so it is read from there rather than copied by hand.
 */
export function familyOrder(dir: string, families: Iterable<string>): string[] {
  const order: string[] = [];
  for (const name of readHexStylesheet(dir).keys()) {
    const family = /^([a-z]+)-\d\d$/.exec(name)?.[1];
    if (family && !order.includes(family)) order.push(family);
  }
  const known = new Set(families);
  const listed = new Set(order);
  for (const family of known) {
    if (!listed.has(family)) throw new Error(`${HEX_FILE} does not list the family "${family}"`);
  }
  for (const family of listed) {
    if (!known.has(family))
      throw new Error(`${HEX_FILE} lists "${family}", which ${PALETTE_FILE} lacks`);
  }
  return order;
}

/** Why V2's own files in `dir` cannot be used together; undefined when they can. */
function dataProblem(dir: string): string | undefined {
  try {
    const { families } = readPalette(dir);
    const hex = readHexStylesheet(dir);
    const order = familyOrder(dir, families.keys());
    const names = order.flatMap((family) => STEPS.map((step) => `${family}-${step}`));
    const lacking = [...names, "white", "black"].filter((name) => !hex.has(name));
    return lacking.length > 0 ? `${HEX_FILE} lacks ${lacking.join(", ")}` : undefined;
  } catch (error) {
    return (error as Error).message;
  }
}

/** Every way tools/v2-palette is wrong; empty when it is fine. */
export function check(dir: string = SOURCE_DIR): string[] {
  const problems: string[] = [];
  const invalid = dataProblem(dir);
  if (invalid) problems.push(`palette: the files in ${dir} are invalid: ${invalid}`);
  if (!existsSync(join(dir, LICENSE_FILE)))
    problems.push(
      `palette: ${dir} has no ${LICENSE_FILE}; run bun run palette:sync --product <dir>`,
    );
  if (!existsSync(join(dir, NOTICE_FILE))) problems.push(`palette: ${dir} has no ${NOTICE_FILE}`);
  return problems;
}

// Lua 5.1's reserved words: valid identifiers by the pattern, but not as bare table keys.
const LUA_KEYWORDS = new Set([
  "and",
  "break",
  "do",
  "else",
  "elseif",
  "end",
  "false",
  "for",
  "function",
  "if",
  "in",
  "local",
  "nil",
  "not",
  "or",
  "repeat",
  "return",
  "then",
  "true",
  "until",
  "while",
]);

/** A table key: bare when Lua allows it, else `["..."]` with quotes and backslashes escaped. */
export function luaKey(key: string): string {
  return /^[A-Za-z_][A-Za-z0-9_]*$/.test(key) && !LUA_KEYWORDS.has(key)
    ? key
    : `[${luaString(key)}]`;
}

function luaString(value: string): string {
  return `"${value.replace(/\\/g, "\\\\").replace(/"/g, '\\"')}"`;
}

/** The first existing path among the candidates, or an error naming what was looked for. */
function findFile(base: string, candidates: string[]): string {
  for (const candidate of candidates) {
    const path = join(base, candidate);
    if (existsSync(path)) return path;
  }
  throw new Error(`none of ${candidates.join(", ")} exists under ${base}`);
}

/**
 * Copies V2's files into `dest`: the palette tokens from the @v2/tokens package (its folder, or its
 * src folder) and the license and HEX stylesheet from the built V2 Color Palette product folder.
 * The new files are first put together with the current ones in a scratch folder and checked
 * there: when they are not valid together, nothing in `dest` changes. Returns the files it copied.
 */
export function sync(
  options: { tokens?: string; product?: string },
  dest: string = SOURCE_DIR,
): string[] {
  const staging = mkdtempSync(join(tmpdir(), "v2-palette-sync-"));
  try {
    if (existsSync(dest)) cpSync(dest, staging, { recursive: true });
    const copied = stage(options, staging);
    const problem =
      dataProblem(staging) ??
      (existsSync(join(staging, LICENSE_FILE)) ? undefined : `there is no ${LICENSE_FILE}`);
    if (problem) {
      let hint = "";
      if (!options.product && (problem.includes(HEX_FILE) || problem.includes(LICENSE_FILE))) {
        hint = ". Pass --product too: the HEX stylesheet and LICENSE.md come from the V2 product";
      } else if (!options.tokens) {
        hint = ". Pass --tokens too: palette.tokens.json comes from @v2/tokens";
      }
      throw new Error(`the new files are not valid, so nothing was copied: ${problem}${hint}`);
    }
    mkdirSync(dest, { recursive: true });
    for (const name of copied) copyFileSync(join(staging, name), join(dest, name));
    return copied;
  } finally {
    rmSync(staging, { recursive: true, force: true });
  }
}

/** Copies the files `options` name into `dir`. Returns their names. */
function stage(options: { tokens?: string; product?: string }, dir: string): string[] {
  const copied: string[] = [];
  const copy = (from: string, name: string) => {
    copyFileSync(from, join(dir, name));
    copied.push(name);
  };
  if (options.tokens) {
    const base = resolve(options.tokens);
    copy(findFile(base, [`src/color/${PALETTE_FILE}`, `color/${PALETTE_FILE}`]), PALETTE_FILE);
  }
  if (options.product) {
    const base = resolve(options.product);
    copy(findFile(base, [LICENSE_FILE]), LICENSE_FILE);
    copy(findFile(base, [`stylesheets/${HEX_FILE}`, HEX_FILE]), HEX_FILE);
  }
  return copied;
}

/** Reads `--name value` pairs. */
export function parseArgs(args: readonly string[]): Map<string, string> {
  const out = new Map<string, string>();
  for (let i = 0; i < args.length; i++) {
    const arg = args[i] as string;
    if (!arg.startsWith("--")) throw new Error(`unexpected argument "${arg}"`);
    const value = args[i + 1];
    if (value === undefined || value.startsWith("--")) throw new Error(`${arg} needs a value`);
    out.set(arg.slice(2), value);
    i++;
  }
  return out;
}

if (import.meta.main) {
  const [command, ...rest] = process.argv.slice(2);
  try {
    switch (command) {
      case "check": {
        const problems = check();
        for (const problem of problems) console.error(problem);
        if (problems.length > 0) process.exit(1);
        console.log("palette check: OK");
        break;
      }
      case "sync": {
        const args = parseArgs(rest);
        const tokens = args.get("tokens") ?? args.get("from");
        const product = args.get("product");
        for (const key of args.keys()) {
          if (!["tokens", "from", "product"].includes(key))
            throw new Error(`unknown option --${key}`);
        }
        if (!tokens && !product) {
          throw new Error(
            "pass --tokens <path to @v2/tokens> and/or --product <path to the V2 product>",
          );
        }
        for (const file of sync({ tokens, product })) console.log(`palette: copied ${file}`);
        console.log("palette: now run bun run lustre:build to write Lustre's Palette.lua");
        break;
      }
      default:
        console.error("usage: bun scripts/palette.ts check | sync --tokens <dir> --product <dir>");
        process.exit(1);
    }
  } catch (error) {
    console.error(`palette: ${(error as Error).message}`);
    process.exit(1);
  }
}
