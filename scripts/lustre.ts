#!/usr/bin/env bun
/**
 * Lustre's generated data (ADR-0103, ADR-0104, ADR-0106): the V2 palette as hex for the swatch panel,
 * the V2 gradients of Lustre's Color page, gradient palettes for DaylightUI's bars, and the arrows' metals
 * and gems (ADR-0113).
 *
 * The page puts a gradient on the accent or on a bar. The accent asks the most of a gradient (text is
 * written in it, glows show only its ends), so the rules here are the accent's, and the code below
 * calls each gradient an accent. What works there works on a bar.
 *
 *   bun run lustre:build    write addons/Lustre/Data/ (Palette.lua, Gradients.lua, ArrowColors.lua,
 *                             the licenses of the V2 data in them, and NOTICE.md)
 *   bun run check:lustre    fail when a file there is missing, stale or not ours
 *
 * It reads only the copies in tools/v2-palette and tools/v2-gradients, so it needs no catalog.
 *
 * The owner wants these vibrant and colorful (ADR-0104), so both halves are judged by chroma, how
 * colorful a color is in OKLab: 0 is gray, 0.25 is about as vivid as V2 gets.
 *
 * A DaylightUI gradient palette is a dark and a light color per key (HOSTILE, MANA, PALADIN...).
 * Which V2 family stands for which key is our own choice (GROUPS). "V2 Colors" uses that family's own
 * steps, both near its most vivid one. Every pack palette looks, for each key, for the most vivid
 * pair in one gradient of the pack whose light color still means the key; its dark color may turn
 * to a neighboring hue, which is what gives each pack its own character. A key the pack has nothing
 * for keeps its V2 Colors pair, and a pack that fills too few keys itself gets no palette, because it
 * would only be V2 Colors under another name.
 */
import {
  existsSync,
  mkdirSync,
  readdirSync,
  readFileSync,
  unlinkSync,
  writeFileSync,
} from "node:fs";
import { join, resolve } from "node:path";
import { type Lab, type Rgb, srgbToOklab } from "./color.ts";
import {
  fixPositions,
  SOURCE_DIR as GRADIENT_DIR,
  gameStops,
  licenseFile,
  PACKS,
  type Pack,
  parseGradient,
  type RawStop,
  rawLayers,
  readSampler,
  type Sampler,
  type Stop,
} from "./gradients.ts";
import {
  familyOrder,
  LICENSE_FILE,
  luaKey,
  SOURCE_DIR as PALETTE_DIR,
  readHexStylesheet,
  readPalette,
  STEPS,
} from "./palette.ts";

const ROOT = resolve(import.meta.dir, "..");
export const OUT_DIR = join(ROOT, "addons", "Lustre", "Data");

export type Pair = { lo: Rgb; hi: Rgb };
export type Accent = { key: string; pack: string; name: string; stops: Rgb[] };
export type GradientPalette = { id: string; label: string; set: Record<string, Pair> };

/** Pack names as the page and the menus show them, shorter than the packs' full names. */
const PACK_LABELS: Record<Pack["short"], string> = {
  color: "V2 Color Gradients",
  synthwave: "V2 Synthwave",
  cyberpunk: "V2 Cyberpunk",
  pastel: "V2 Pastel",
  pop: "V2 Pop",
  "rare-earth": "V2 Rare Earth",
};

// ---------------------------------------------------------------------------------------------
// Small helpers
// ---------------------------------------------------------------------------------------------

const lab = (c: Rgb): Lab => srgbToOklab(...c);
const distance = (a: Lab, b: Lab): number => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
const chroma = (c: Lab): number => Math.hypot(c[1], c[2]);
const hue = (c: Lab): number => (Math.atan2(c[2], c[1]) * 180) / Math.PI;
/** The angle between two hues, 0..180 degrees. */
const hueGap = (a: Lab, b: Lab): number => {
  const d = Math.abs(hue(a) - hue(b)) % 360;
  return d > 180 ? 360 - d : d;
};
const title = (name: string): string =>
  name
    .split("-")
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join(" ");

/** How far apart two pairs look: the mean OKLab distance of their dark and their light colors. */
export function pairDistance(a: Pair, b: Pair): number {
  return (distance(lab(a.lo), lab(b.lo)) + distance(lab(a.hi), lab(b.hi))) / 2;
}

/**
 * How close one pair's light color comes to the other's dark one, whichever way round is closer. Two
 * pairs can be far apart by pairDistance and still have one start in the color the other ends in.
 */
export function endsDistance(a: Pair, b: Pair): number {
  return Math.min(distance(lab(a.hi), lab(b.lo)), distance(lab(b.hi), lab(a.lo)));
}

// ---------------------------------------------------------------------------------------------
// Accents
// ---------------------------------------------------------------------------------------------

/**
 * The accents that ship, chosen by eye from a rendered preview among those that pass
 * accentProblems, without near twins. The vivid packs give most. V2 Pastel gives none: it is pale by
 * design, and not one of its gradients passes. V2 Color Gradients give none either: they are shades
 * of one hue, nearly all from pale to dark.
 */
export const ACCENT_PICKS: Record<Pack["short"], readonly string[]> = {
  color: [],
  synthwave: [
    "penthouse-view",
    "corporate-tower",
    "coral-whirl-vortex",
    "nebula-glow",
    "coral-dream-burst",
    "aqua-prism-cascade",
    "citrus-flow-cascade",
    "neon-circuit",
    "retro-blast",
    "spectrum-analyzer",
    "dance-floor",
  ],
  cyberpunk: ["spin-fuchsia", "turquoise-flow"],
  pastel: [],
  pop: [
    "rainbow-path",
    "molten-core",
    "fire",
    "autumn-glow",
    "desert-dusk",
    "carnival",
    "spring-meadow",
    "misty-grove",
    "tropical-bay",
    "ocean-horizon",
    "ocean-dreams",
    "cyber-glow",
    "twilight-dreams",
    "neon-nights",
  ],
  "rare-earth": ["crown-citrine", "crown-azure", "celestial-amethyst"],
};

/**
 * An accent colors text on dark windows, so no stop may be darker than this (OKLab lightness). The
 * darkest that ship, the purple ends, reach 2.7 to 1 against a nearly black window. A limit that gave
 * all of them 3 to 1 would cost the rainbow and the deep purples.
 */
export const MIN_ACCENT_LIGHT = 0.5;
/** An end darker than that is cut off, but no more than this share of the gradient at each end. */
export const MAX_TRIM = 0.25;
/** Nor the middle darker than this: DaylightUI writes plain accent text in the middle color. */
export const MIN_ACCENT_MIDDLE = 0.52;
/** Nor any stop so light that it reads as plain white. */
export const MAX_ACCENT_LIGHT = 0.97;
/** The stops together are at least this colorful (mean OKLab chroma). */
export const MIN_ACCENT_CHROMA = 0.15;
/** And no single stop is grayer than this. */
export const MIN_STOP_CHROMA = 0.12;
/** The game mixes two stops in sRGB, which grays the middle of far-apart hues: not below this. */
export const MIN_MIX_CHROMA = 0.07;
/** DaylightUI draws glows, buttons and lines from the first and last stop only: they must differ. */
export const MIN_ACCENT_ENDS = 0.1;
/** Two accents at least this far apart, stop by stop, or one of them is no real choice. */
export const MIN_ACCENT_APART = 0.06;
/** How far three stops may stray from the gradient before five are spent. */
const RESAMPLE_ERROR = 0.03;

/** The gradient's color at t (0..1), mixed in sRGB as the game mixes it. */
function colorAt(
  stops: readonly { r: number; g: number; b: number; pos: number }[],
  t: number,
): Rgb {
  const first = stops[0] as Stop;
  if (t <= first.pos) return [first.r, first.g, first.b];
  for (let i = 1; i < stops.length; i++) {
    const a = stops[i - 1] as Stop;
    const b = stops[i] as Stop;
    if (t > b.pos) continue;
    const k = b.pos === a.pos ? 1 : (t - a.pos) / (b.pos - a.pos);
    return [a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k];
  }
  const last = stops[stops.length - 1] as Stop;
  return [last.r, last.g, last.b];
}

const evenStops = (colors: readonly Rgb[]) =>
  colors.map(([r, g, b], i) => ({ r, g, b, pos: i / (colors.length - 1) }));

const sameColor = (a: Rgb, b: Rgb): boolean =>
  a.every((v, i) => Math.abs(v - (b[i] as number)) < 1e-6);

/**
 * A color wheel ends on the color it starts with. An accent whose two ends are the same would draw
 * every glow and button flat, so the wheel is opened: its last stop goes, and the rest spread out.
 * `turn` starts it that many stops further round.
 */
export function openWheel(raw: readonly RawStop[], turn = 0): RawStop[] {
  const fixed = fixPositions([...raw]);
  const [first, last] = [fixed[0], fixed[fixed.length - 1]];
  if (!first || !last || fixed.length < 4 || !sameColor(first.color.rgb, last.color.rgb))
    return [...raw];
  const open = fixed.slice(0, -1);
  const start = open[turn]?.pos ?? 0;
  const turned = [...open.slice(turn), ...open.slice(0, turn)].map((s) => ({
    color: s.color,
    pos: (s.pos - start + 1) % 1,
  }));
  const end = turned[turned.length - 1]?.pos ?? 1;
  return turned.map((s) => ({ color: s.color, pos: s.pos / end }));
}

/**
 * Cuts off a dark end up to where text in it can be read, so the gradient keeps its own colors and
 * nothing is painted lighter. An end that stays dark for longer than MAX_TRIM is left as it is, and
 * accentProblems refuses it.
 */
export function trimDark(raw: readonly RawStop[]): RawStop[] {
  const fixed = fixPositions([...raw]);
  const stops = gameStops([...raw]);
  const readable = (t: number): boolean => lab(colorAt(stops, t))[0] >= MIN_ACCENT_LIGHT;
  const cut = (at: (step: number) => number): number => {
    for (let step = 0; step <= MAX_TRIM * 100; step++)
      if (readable(at(step / 100))) return step / 100;
    return 0;
  };
  const from = cut((t) => t);
  const to = 1 - cut((t) => 1 - t);
  if (from === 0 && to === 1) return [...raw];
  const legacy = fixed.every((s) => s.color.legacy);
  const end = (t: number, pos: number): RawStop => {
    const rgb = colorAt(stops, t);
    return { color: { lab: lab(rgb), rgb, a: 1, legacy }, pos };
  };
  return [
    end(from, 0),
    ...fixed
      .filter((s) => s.pos > from && s.pos < to)
      .map((s) => ({ color: s.color, pos: (s.pos - from) / (to - from) })),
    end(to, 1),
  ];
}

/**
 * The grayest color on the straight way from the first stop to the last. DaylightUI's glows, buttons
 * and lines go that way, past none of the stops between, and so do our glow styles.
 */
export function endsMixChroma(stops: readonly Rgb[]): number {
  const ends = evenStops([stops[0] as Rgb, stops[stops.length - 1] as Rgb]);
  let least = Number.POSITIVE_INFINITY;
  for (let i = 0; i <= 16; i++) least = Math.min(least, chroma(lab(colorAt(ends, i / 16))));
  return least;
}

/**
 * The gradient as 3 or 5 evenly spread colors: DaylightUI draws a filled bar in quarters, where
 * exactly those two counts keep every stop. Three when they stay close to it. Of five, each takes the
 * gradient's own stop when one lies in its quarter, because a color mixed halfway between two hues
 * is a grayer one, and a rainbow sampled at even points would be made of such mixes only.
 */
export function resample(raw: readonly RawStop[]): Rgb[] {
  const stops = gameStops([...raw]);
  const three = [0, 0.5, 1].map((t) => colorAt(stops, t));
  const even = evenStops(three);
  let worst = 0;
  for (let i = 0; i <= 32; i++)
    worst = Math.max(worst, distance(lab(colorAt(stops, i / 32)), lab(colorAt(even, i / 32))));
  if (worst <= RESAMPLE_ERROR) return three;
  const own = fixPositions([...raw]);
  return [0, 1, 2, 3, 4].map((i) => {
    const t = i / 4;
    const near = own
      .filter((s) => Math.abs(s.pos - t) < 1 / 8)
      .sort(
        (a, b) =>
          // Rounded, so that two stops as near as each other are decided by their chroma.
          Number((Math.abs(a.pos - t) - Math.abs(b.pos - t)).toFixed(3)) ||
          chroma(lab(b.color.rgb)) - chroma(lab(a.color.rgb)),
      )[0];
    return near ? near.color.rgb : colorAt(stops, t);
  });
}

/**
 * A jewel's facets repeat a few shades of one hue all the way around. An accent takes them once:
 * the darkest that still works for text, the most colorful between, and the lightest.
 */
export function facets(raw: readonly RawStop[]): Rgb[] {
  const colors = raw
    .map((s) => s.color.rgb)
    .filter((c) => lab(c)[0] >= MIN_ACCENT_LIGHT)
    .sort((a, b) => lab(a)[0] - lab(b)[0]);
  const [lo, hi] = [colors[0], colors[colors.length - 1]];
  if (!lo || !hi) return [];
  const light = (lab(lo)[0] + lab(hi)[0]) / 2;
  const between = colors
    .filter((c) => !sameColor(c, lo) && !sameColor(c, hi) && Math.abs(lab(c)[0] - light) < 0.05)
    .sort((a, b) => chroma(lab(b)) - chroma(lab(a)))[0];
  return [lo, between ?? colorAt(evenStops([lo, hi]), 0.5), hi];
}

/** Why a color row does not work as an accent; empty when it does. */
export function accentProblems(stops: readonly Rgb[]): string[] {
  if (stops.length < 3 || stops.length > 5) return [`${stops.length} stops, not 3 to 5`];
  const labs = stops.map(lab);
  const problems: string[] = [];
  if (labs.some((c) => c[0] < MIN_ACCENT_LIGHT)) problems.push("a stop is too dark for text");
  if (labs.some((c) => c[0] > MAX_ACCENT_LIGHT)) problems.push("a stop is almost white");
  if (lab(colorAt(evenStops(stops), 0.5))[0] < MIN_ACCENT_MIDDLE)
    problems.push("the middle is too dark for text");
  if (labs.reduce((sum, c) => sum + chroma(c), 0) / labs.length < MIN_ACCENT_CHROMA)
    problems.push("not colorful enough");
  if (labs.some((c) => chroma(c) < MIN_STOP_CHROMA)) problems.push("a stop is gray or washed out");
  const mixes = stops.slice(1).map((c, i) => colorAt(evenStops([stops[i] as Rgb, c]), 0.5));
  if (mixes.some((c) => chroma(lab(c)) < MIN_MIX_CHROMA)) problems.push("two stops mix to gray");
  if (distance(labs[0] as Lab, labs[labs.length - 1] as Lab) < MIN_ACCENT_ENDS)
    problems.push("the two ends look alike");
  if (endsMixChroma(stops) < MIN_MIX_CHROMA) problems.push("the two ends mix to gray");
  return problems;
}

/**
 * The mean distance of two accents, compared at five even points. The nearer way round counts: the
 * same colors from right to left are no second choice either.
 */
export function accentDistance(a: readonly Rgb[], b: readonly Rgb[]): number {
  const mean = (x: readonly Rgb[], y: readonly Rgb[]): number => {
    const [p, q] = [evenStops(x), evenStops(y)];
    let sum = 0;
    for (let i = 0; i < 5; i++) sum += distance(lab(colorAt(p, i / 4)), lab(colorAt(q, i / 4)));
    return sum / 5;
  };
  return Math.min(mean(a, b), mean([...a].reverse(), b));
}

const packGradients = (sampler: Sampler, short: string) =>
  (sampler.packs[short]?.groups ?? []).flatMap((group) => group.gradients);

/** One gradient as accent colors. Throws when it is not one opaque gradient. */
export function accentStops(value: string, short: Pack["short"]): Rgb[] {
  const layers = rawLayers(value);
  const raw = layers[0];
  if (!raw || layers.length !== 1 || raw.some((s) => s.color.a < 1))
    throw new Error("not one opaque gradient");
  if (short === "rare-earth") return facets(raw);
  // A wheel has no first color of its own, so it may start at any stop. Of the turns that pass, the one
  // with the most vivid ends: glows and buttons show nothing else of it.
  const turns = raw.map((_, turn) => resample(trimDark(openWheel(raw, turn))));
  const vivid = (stops: readonly Rgb[]): number =>
    chroma(lab(stops[0] as Rgb)) +
    chroma(lab(stops[stops.length - 1] as Rgb)) +
    endsMixChroma(stops);
  const passing = turns.filter((stops) => accentProblems(stops).length === 0);
  return passing.sort((a, b) => vivid(b) - vivid(a))[0] ?? (turns[0] as Rgb[]);
}

export function accents(sampler: Sampler): Accent[] {
  const out: Accent[] = [];
  for (const { short } of PACKS) {
    for (const name of ACCENT_PICKS[short]) {
      const source = packGradients(sampler, short).find((g) => g.name === name);
      if (!source) throw new Error(`accents: ${short} has no gradient "${name}"`);
      const stops = accentStops(source.value, short);
      const problems = accentProblems(stops);
      if (problems.length > 0) throw new Error(`accents: ${short}/${name}: ${problems.join("; ")}`);
      out.push({ key: `${short}-${name}`, pack: PACK_LABELS[short], name: title(name), stops });
    }
  }
  return out;
}

// ---------------------------------------------------------------------------------------------
// Gradient palettes
// ---------------------------------------------------------------------------------------------

type Family = { family: string; lo: string; hi: string };
/** The least endsDistance in the groups where a glance must not mistake one key for another. */
export const MIN_ENDS_APART = 0.09;
const f = (family: string, lo = "40", hi = "60"): Family => ({ family, lo, hi });

/**
 * Our choice of V2 family for every DaylightUI key, by the group its options page shows it in.
 * `apart` is the least pairDistance between two keys of the group, so a glance still tells them
 * apart: highest where confusing two costs a wipe (threat, casts, who is hostile), 0 where the keys
 * are one scale and neighbors are meant to be alike. `ends` is the least endsDistance, so that a
 * warning bar does not start in the light red of "attacking you".
 */
export const GROUPS: readonly {
  name: string;
  apart: number;
  ends?: number;
  keys: Record<string, Family>;
}[] = [
  {
    name: "class",
    apart: 0.045,
    keys: {
      WARRIOR: f("mahogany", "45", "55"),
      PALADIN: f("pink", "45", "70"),
      HUNTER: f("lime"),
      ROGUE: f("gold"),
      PRIEST: f("neutral", "50", "90"),
      SHAMAN: f("azure", "40", "55"),
      MAGE: f("sky", "40", "65"),
      WARLOCK: f("violet", "45", "65"),
      DRUID: f("pumpkin", "40", "55"),
      DEATHKNIGHT: f("crimson", "30", "50"),
      DEMONHUNTER: f("fuchsia"),
      MONK: f("meadow"),
      EVOKER: f("teal", "35", "55"),
    },
  },
  {
    name: "reaction",
    apart: 0.1,
    ends: MIN_ENDS_APART,
    keys: {
      FRIENDLY: f("forest"),
      NEUTRAL: f("amber", "40", "65"),
      HOSTILE: f("strawberry"),
      TAPPED: f("neutral", "20", "50"),
      FALLBACK: f("slate", "40", "80"),
    },
  },
  {
    name: "power",
    apart: 0.1,
    keys: {
      MANA: f("azure"),
      RAGE: f("strawberry"),
      ENERGY: f("gold"),
      FOCUS: f("pumpkin"),
    },
  },
  {
    name: "cast",
    apart: 0.1,
    ends: MIN_ENDS_APART,
    keys: {
      CAST: f("amber", "40", "65"),
      CHANNEL: f("forest"),
      CAST_INTERRUPTED: f("strawberry"),
      CAST_WAIT: f("azure"),
      CAST_LOCKED: f("neutral", "20", "50"),
      CAST_SHIELDED: f("slate", "40", "80"),
    },
  },
  {
    name: "threat",
    apart: 0.1,
    ends: MIN_ENDS_APART,
    keys: {
      THREAT_ON: f("strawberry", "35", "50"),
      THREAT_WARN: f("pumpkin", "45", "65"),
      THREAT_LOST: f("gold", "40", "65"),
      THREAT_OFFTANK: f("teal"),
    },
  },
  {
    name: "swing",
    apart: 0.045,
    keys: {
      SWING_MAIN: f("amber", "40", "65"),
      SWING_OFF: f("pumpkin"),
      SWING_RANGED: f("lime"),
      SWING_QUEUED: f("scarlet", "35", "55"),
      SWING_CLEAVE: f("meadow"),
    },
  },
  {
    name: "combo",
    apart: 0,
    keys: {
      COMBO: f("amber", "40", "65"),
      COMBO_1: f("lime"),
      COMBO_2: f("gold"),
      COMBO_3: f("amber"),
      COMBO_4: f("pumpkin"),
      COMBO_5: f("strawberry"),
    },
  },
  {
    name: "timer",
    apart: 0.045,
    keys: {
      TIMER_BREATH: f("sky"),
      TIMER_EXHAUSTION: f("amber", "40", "65"),
      TIMER_FEIGNDEATH: f("pumpkin"),
      TIMER_DEATH: f("strawberry"),
      BG_ALLIANCE: f("azure", "40", "55"),
      BG_HORDE: f("crimson", "30", "50"),
    },
  },
  {
    name: "reputation",
    apart: 0.045,
    keys: {
      REP_1: f("crimson", "30", "50"),
      REP_2: f("strawberry"),
      REP_3: f("pumpkin"),
      REP_4: f("gold"),
      REP_5: f("lime"),
      REP_6: f("meadow"),
      REP_7: f("sky"),
      REP_8: f("purple"),
    },
  },
];

/**
 * Keys of different groups that must not be taken for each other either, held to MIN_ENDS_APART: a
 * neutral nameplate and an "about to switch" warning can both be on screen, on bars of one size.
 */
export const ACROSS: readonly (readonly [string, string])[] = [
  ["NEUTRAL", "THREAT_WARN"],
  ["HOSTILE", "THREAT_WARN"],
  ["FRIENDLY", "THREAT_WARN"],
];
/** Keys that mean plain yellow: their dark color turns hardly at all, as it would read as orange. */
export const YELLOW_KEYS: readonly string[] = ["NEUTRAL", "CAST"];
export const MAX_YELLOW_HUE_GAP = 12;
/** And their light color is at least this light (OKLab): a darker yellow is mustard. */
export const MIN_YELLOW_LIGHT = 0.82;

/** The light color is at least this much lighter than the dark one (OKLab lightness). */
export const MIN_STEP = 0.12;
/** A pack's light color further than this from the key's own hue no longer means the key (degrees). */
export const MAX_HUE_GAP = 20;
/** Its dark color may turn this far to a neighboring hue: magenta to red, indigo to blue. */
export const MAX_DARK_HUE_GAP = 50;
/**
 * From red to yellow a small turn is another meaning (hostile, warning, neutral), so a warm key's
 * dark color turns at most this far.
 */
export const MAX_WARM_HUE_GAP = 28;
/** The middle of the pair, which also colors the empty part of a bar, turns no further than this. */
export const MAX_MIDDLE_HUE_GAP = 35;
/** A pack's light color stays this close to the key's own lightness, so a gray never turns black. */
export const MAX_LIGHT_GAP = 0.14;
/** Its dark color is at most this much darker than the key's own: dark, not black. */
export const MAX_DARKER = 0.08;
/** Below this chroma a color is a gray and has no hue to speak of. */
export const GRAY_CHROMA = 0.055;
/** Every end of a colored pair keeps at least this share of the chroma of the V2 Colors end. */
export const MIN_CHROMA_SHARE = 0.85;
/**
 * And no end from orange to yellow-green is grayer than this, whatever the V2 Colors end is: there a
 * dull color reads as brown, olive or khaki. Cyan has no such floor, as no screen shows a vivid one.
 */
export const MIN_WARM_CHROMA = 0.13;

/** True for a brown, olive or khaki. */
const muddy = (c: Rgb): boolean => !isGray(c) && warm(c) && chroma(lab(c)) < MIN_WARM_CHROMA;

/** What bars show between the two ends: the pair's middle, mixed in sRGB as the game mixes it. */
const middle = (pair: Pair): Rgb => pair.lo.map((v, i) => (v + (pair.hi[i] as number)) / 2) as Rgb;
/** Orange to yellow-green. Red itself may turn: its other side is magenta, which no key means. */
const warm = (c: Rgb): boolean => hue(lab(c)) > 35 && hue(lab(c)) < 125;
const isGray = (c: Rgb): boolean => chroma(lab(c)) < GRAY_CHROMA;

/**
 * True when a pair keeps the meaning of the one it stands in for: gray for gray, or colors as vivid
 * whose light end has the same hue and whose dark end and middle have not turned too far from it. With
 * the key's name, a key that means plain yellow is held to that more strictly.
 */
export function keepsMeaning(pair: Pair, wanted: Pair, key?: string): boolean {
  if (isGray(wanted.hi)) return isGray(pair.lo) && isGray(pair.hi);
  if (muddy(pair.lo) || muddy(pair.hi)) return false;
  const yellow = key !== undefined && YELLOW_KEYS.includes(key);
  if (yellow && lab(pair.hi)[0] < MIN_YELLOW_LIGHT) return false;
  const usual = warm(wanted.lo) ? MAX_WARM_HUE_GAP : MAX_DARK_HUE_GAP;
  const near = (a: Rgb, b: Rgb, gap: number): boolean =>
    chroma(lab(a)) >= chroma(lab(b)) * MIN_CHROMA_SHARE && hueGap(lab(a), lab(b)) <= gap;
  return (
    near(pair.hi, wanted.hi, MAX_HUE_GAP) &&
    near(pair.lo, wanted.lo, yellow ? MAX_YELLOW_HUE_GAP : usual) &&
    near(middle(pair), middle(wanted), MAX_MIDDLE_HUE_GAP)
  );
}

/**
 * How good a pair that keeps the meaning looks: colorful, with some travel between its hues, and not
 * drifting from the key's own hue and lightness. A gray pair is only judged by how close it is.
 */
export function pairScore(pair: Pair, wanted: Pair): number {
  if (isGray(wanted.hi)) return -pairDistance(pair, wanted);
  const [lo, hi, own] = [lab(pair.lo), lab(pair.hi), lab(wanted.hi)];
  return (
    (chroma(lo) + chroma(hi) + chroma(lab(middle(pair)))) / 3 +
    0.08 * (Math.min(hueGap(lo, hi), MAX_DARK_HUE_GAP) / MAX_DARK_HUE_GAP) -
    0.06 * (hueGap(hi, own) / MAX_HUE_GAP) -
    0.2 * Math.abs(hi[0] - own[0])
  );
}

export function v2Colors(hex: Map<string, string>): GradientPalette {
  const color = (family: string, step: string): Rgb => {
    const value = hex.get(`${family}-${step}`);
    if (!value) throw new Error(`gradient palettes: V2 has no color ${family}-${step}`);
    return [1, 3, 5].map((i) => Number.parseInt(value.slice(i, i + 2), 16) / 255) as Rgb;
  };
  const set: Record<string, Pair> = {};
  for (const group of GROUPS)
    for (const [key, { family, lo, hi }] of Object.entries(group.keys))
      set[key] = { lo: color(family, lo), hi: color(family, hi) };
  return { id: "lustre-v2", label: "V2 Colors", set };
}

/** Why two keys of a group could be mistaken for each other; undefined when they could not. */
function tooAlike(group: (typeof GROUPS)[number], a: Pair, b: Pair): string | undefined {
  const apart = pairDistance(a, b);
  if (apart < group.apart) return `look alike (${apart.toFixed(3)})`;
  const ends = endsDistance(a, b);
  if (ends < (group.ends ?? 0)) return `meet: one ends where the other starts (${ends.toFixed(3)})`;
  return undefined;
}

/** The keys of other groups that `key` must stay clear of. */
const across = (key: string): string[] =>
  ACROSS.flatMap(([a, b]) => (a === key ? [b] : b === key ? [a] : []));

/** One pack's palette, and the keys that kept the V2 Colors pair because the pack has no match. */
export function packPalette(
  sampler: Sampler,
  short: Pack["short"],
  base: GradientPalette,
): { palette: GradientPalette; kept: string[] } {
  // Every dark-to-light pair of opaque stops of one layer, with the gradient it comes from. The
  // stops as the game draws them, so a color halfway along a gradient counts too, if it is vivid.
  const pairs = packGradients(sampler, short).flatMap((source) =>
    parseGradient(source.value).layers.flatMap((layer) => {
      const colors = layer.stops.filter((s) => s.a >= 1).map((s): Rgb => [s.r, s.g, s.b]);
      const labs = colors.map(lab);
      return colors.flatMap((lo, i) =>
        colors.flatMap((hi, j) => {
          const [a, b] = [labs[i] as Lab, labs[j] as Lab];
          return b[0] - a[0] >= MIN_STEP ? [{ name: source.name, lo, hi, a, b }] : [];
        }),
      );
    }),
  );

  const set: Record<string, Pair> = { ...base.set };
  const kept: string[] = [];
  for (const group of GROUPS) {
    const used = new Set<string>();
    const keys = Object.keys(group.keys);
    for (const key of keys) {
      const wanted = base.set[key] as Pair;
      const [lo, hi] = [lab(wanted.lo), lab(wanted.hi)];
      // Against every other key as it stands now, found or not yet, so that a key which later keeps
      // its V2 Colors pair cannot collide with one already found.
      const others = keys.filter((k) => k !== key);
      let best: (typeof pairs)[number] | undefined;
      let bestScore = Number.NEGATIVE_INFINITY;
      for (const pair of pairs) {
        if (used.has(pair.name) || !keepsMeaning(pair, wanted, key)) continue;
        const score = pairScore(pair, wanted);
        if (score <= bestScore) continue;
        if (Math.abs(pair.b[0] - hi[0]) > MAX_LIGHT_GAP || lo[0] - pair.a[0] > MAX_DARKER) continue;
        if (others.some((k) => tooAlike(group, pair, set[k] as Pair))) continue;
        if (across(key).some((k) => endsDistance(pair, set[k] as Pair) < MIN_ENDS_APART)) continue;
        best = pair;
        bestScore = score;
      }
      if (best) {
        used.add(best.name);
        set[key] = { lo: best.lo, hi: best.hi };
      } else kept.push(key);
    }
  }
  return {
    palette: { id: `lustre-${short}`, label: PACK_LABELS[short], set },
    kept,
  };
}

/** Every reason why a palette is not usable; empty when it is. */
export function paletteProblems(palette: GradientPalette): string[] {
  const problems: string[] = [];
  for (const group of GROUPS) {
    const keys = Object.keys(group.keys);
    keys.forEach((key, i) => {
      const pair = palette.set[key];
      if (!pair) {
        problems.push(`${palette.id}: ${key} is missing`);
        return;
      }
      if (lab(pair.hi)[0] - lab(pair.lo)[0] < MIN_STEP)
        problems.push(`${palette.id}: ${key} does not go from dark to light`);
      if (muddy(pair.lo) || muddy(pair.hi)) problems.push(`${palette.id}: ${key} is muddy`);
      for (const other of keys.slice(i + 1)) {
        const second = palette.set[other];
        const alike = second && tooAlike(group, pair, second);
        if (alike) problems.push(`${palette.id}: ${key} and ${other} ${alike}`);
      }
    });
  }
  for (const [a, b] of ACROSS) {
    const [first, second] = [palette.set[a], palette.set[b]];
    if (first && second && endsDistance(first, second) < MIN_ENDS_APART)
      problems.push(`${palette.id}: ${a} and ${b} meet: one ends where the other starts`);
  }
  return problems;
}

/** The least share of keys a pack must fill with its own colors to get a palette. */
export const MIN_OWN_SHARE = 0.5;

export function gradientPalettes(sampler: Sampler, hex: Map<string, string>): GradientPalette[] {
  const base = v2Colors(hex);
  const keys = Object.keys(base.set).length;
  const packs = PACKS.map(({ short }) => packPalette(sampler, short, base))
    .filter(({ kept }) => 1 - kept.length / keys >= MIN_OWN_SHARE)
    .map(({ palette }) => palette);
  const all = [base, ...packs];
  const problems = all.flatMap(paletteProblems);
  if (problems.length > 0) throw new Error(problems.join("\n"));
  return all;
}

// ---------------------------------------------------------------------------------------------
// Lua output, written the way StyLua formats it
// ---------------------------------------------------------------------------------------------

const DO_NOT_EDIT =
  "-- Generated by `bun run lustre:build` from tools/v2-palette and tools/v2-gradients. Do not edit.";

const luaColor = (c: Rgb): string => `{ ${c.map((v) => String(Number(v.toFixed(3)))).join(", ")} }`;

export function renderPalette(): string {
  const { families } = readPalette(PALETTE_DIR);
  const hex = readHexStylesheet(PALETTE_DIR);
  const value = (name: string): string => {
    const found = hex.get(name);
    if (!found) throw new Error(`palette: V2 has no color ${name}`);
    return found.slice(1);
  };
  const order = familyOrder(PALETTE_DIR, families.keys());
  const list = (items: readonly string[]): string[] => items.map((s) => `            "${s}",`);
  return [
    "-- The V2 Color Palette as hex, for the swatch panel: families in V2's order, 19 steps from dark to light.",
    DO_NOT_EDIT,
    "--",
    "-- V2 Color Palette by Vanish's Vault. (c) 2026 Vanish's Vault. Licensed under LICENSE.md in this folder,",
    "-- not under Lustre's own license (ADR-0024). See NOTICE.md.",
    "local _, ns = ...",
    "",
    "ns.Palette = {",
    "    families = {",
    ...order.map((name) => `        { name = "${name}", label = "${title(name)}" },`),
    "    },",
    "    steps = {",
    ...STEPS.map((step) => `        "${step}",`),
    "    },",
    "    hex = {",
    ...order.flatMap((name) => [
      `        ${luaKey(name)} = {`,
      ...list(STEPS.map((step) => value(`${name}-${step}`))),
      "        },",
    ]),
    "    },",
    `    white = "${value("white")}",`,
    `    black = "${value("black")}",`,
    "}",
    "",
  ].join("\n");
}

export function renderGradients(
  accentList: readonly Accent[],
  palettes: readonly GradientPalette[],
): string {
  return [
    "-- V2 gradients for DaylightUI: the gradients of the Color page (evenly spread stops, at most five),",
    "-- and gradient palettes (a dark and a light color per DaylightUI key).",
    DO_NOT_EDIT,
    "--",
    "-- Colors from the V2 Color Palette and the V2 gradient packs by Vanish's Vault. (c) 2026 Vanish's Vault.",
    "-- Licensed under LICENSE.md and the LICENSE.<pack>.md files in this folder, not Lustre's (ADR-0024, ADR-0033).",
    "local _, ns = ...",
    "",
    "ns.GradientData = {",
    "    gradients = {",
    ...accentList.flatMap((accent) => [
      "        {",
      `            key = "${accent.key}",`,
      `            pack = "${accent.pack}",`,
      `            name = "${accent.name}",`,
      "            stops = {",
      ...accent.stops.map((c) => `                ${luaColor(c)},`),
      "            },",
      "        },",
    ]),
    "    },",
    "    palettes = {",
    ...palettes.flatMap((palette) => [
      "        {",
      `            id = "${palette.id}",`,
      `            label = "${palette.label}",`,
      "            set = {",
      ...Object.entries(palette.set).map(
        ([key, pair]) =>
          `                ${luaKey(key)} = { lo = ${luaColor(pair.lo)}, hi = ${luaColor(pair.hi)} },`,
      ),
      "            },",
      "        },",
    ]),
    "    },",
    "}",
    "",
  ].join("\n");
}

/** The packs whose colors are really in the data: only their licenses belong beside it. */
/**
 * The arrows' own colors (ADR-0113), as Display Vault had them: the V2 Rare Earth metals in their shade 20 and the
 * gems in their shade 10. Tungsten is left out: it is as dark as the black outline round an arrow.
 * So are Platinum and Aluminum: on one flat color they look like Silver (the owner's choice).
 */
export const ARROW_COLORS = {
  metals: [
    ["brass", "e8cd6c"],
    ["copper", "e89b80"],
    ["gold", "ffdf91"],
    ["iron", "bebec3"],
    ["lead", "828282"],
    ["silver", "ebebf0"],
    ["steel", "d2d2d7"],
    ["titanium", "dcdce1"],
  ],
  gems: [
    ["amber", "ffd764"],
    ["amethyst", "d2aaff"],
    ["aquamarine", "8cffdc"],
    ["azure", "3399ff"],
    ["citrine", "ffc832"],
    ["emerald", "96ffb4"],
    ["garnet", "b43c3c"],
    ["lapis-lazuli", "78b4f0"],
    ["opal", "fff0e6"],
    ["pearl", "ffffff"],
    ["ruby", "dc143c"],
    ["sapphire", "6496fa"],
    ["topaz", "fff096"],
    ["turquoise", "96fff0"],
  ],
} as const satisfies Record<string, readonly (readonly [string, string])[]>;

function renderArrowColors(): string {
  const lines = [
    "-- The metal and gem colors of the arrows: 8 metals and 14 gems of the V2 Rare Earth Gradients.",
    "-- Generated by `bun run lustre:build` from ARROW_COLORS in scripts/lustre.ts. Do not edit.",
    "--",
    "-- Colors from the V2 Rare Earth Gradients by Vanish's Vault. (c) 2026 Vanish's Vault. Licensed under",
    "-- LICENSE.v2-rare-earth-gradients.md in this folder, not under Lustre's own license. See NOTICE.md.",
    "local _, ns = ...",
    "",
    "ns.ArrowColors = {",
  ];
  for (const [kind, colors] of Object.entries(ARROW_COLORS)) {
    lines.push(`    ${kind} = {`);
    for (const [key, hex] of colors)
      lines.push(`        { key = "${key}", label = "${title(key)}", hex = "${hex}" },`);
    lines.push("    },");
  }
  return [...lines, "}", ""].join("\n");
}

function usedPacks(palettes: readonly GradientPalette[]): Pack[] {
  return PACKS.filter(
    ({ short }) =>
      ACCENT_PICKS[short].length > 0 || palettes.some((p) => p.id === `lustre-${short}`),
  );
}

const notice = (packs: readonly Pack[]): string => `# Notice: V2 colors and gradients

The three Lua files in this folder hold colors by **Vanish's Vault**, © 2026 Vanish's Vault:

- \`Palette.lua\`: the V2 Color Palette, its families, steps and color values. Licensed under [LICENSE.md](LICENSE.md).
- \`Gradients.lua\`: colors taken from ${Object.values(ACCENT_PICKS).flat().length} gradients of the V2 gradient packs, and gradient palettes made from colors of the V2 Color Palette and those packs. Licensed under [LICENSE.md](LICENSE.md) and each pack's own license:
${packs.map((p) => `  - ${p.label}: [${licenseFile(p.pack)}](${licenseFile(p.pack)})`).join("\n")}
- \`ArrowColors.lua\`: 23 colors of the V2 Rare Earth Gradients, and white, for the metal and the gem of the arrows. Licensed under [LICENSE.v2-rare-earth-gradients.md](LICENSE.v2-rare-earth-gradients.md).

They are **not** covered by Lustre's own license (ADR-0024, ADR-0033, ADR-0111). The license files are the licenses; nothing here replaces them.

The rest of Lustre is All Rights Reserved (its \`LICENSE\` file), including the code that uses this data, the textures, and our choice of which V2 color stands for which DaylightUI key. No color was taken from DaylightUI.

Every file in this folder is written by \`bun run lustre:build\` in the v2-wow-addons repository. Do not edit them by hand.
`;

/** Every file of Data/ and its content. */
export function outputs(): Map<string, string> {
  const sampler = readSampler();
  const hex = readHexStylesheet(PALETTE_DIR);
  const palettes = gradientPalettes(sampler, hex);
  const packs = usedPacks(palettes);
  const out = new Map<string, string>([
    ["Palette.lua", renderPalette()],
    ["Gradients.lua", renderGradients(accents(sampler), palettes)],
    ["ArrowColors.lua", renderArrowColors()],
    ["LICENSE.md", readFileSync(join(PALETTE_DIR, LICENSE_FILE), "utf8")],
    ["NOTICE.md", notice(packs)],
  ]);
  for (const { pack } of packs)
    out.set(licenseFile(pack), readFileSync(join(GRADIENT_DIR, licenseFile(pack)), "utf8"));
  return out;
}

/** The files in Data/ that this script does not write: the folder is generated whole. */
function leftovers(dir: string, expected: Map<string, string>): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir)
    .filter((name) => !name.startsWith(".") && !expected.has(name))
    .sort()
    .map((name) => join(dir, name));
}

export function build(dir: string = OUT_DIR): string[] {
  const expected = outputs();
  mkdirSync(dir, { recursive: true });
  for (const [name, content] of expected) writeFileSync(join(dir, name), content);
  for (const path of leftovers(dir, expected)) unlinkSync(path);
  return [...expected.keys()].map((name) => join(dir, name));
}

/** Every way Data/ differs from what build would write; empty when current. */
export function check(dir: string = OUT_DIR): string[] {
  const expected = outputs();
  const problems: string[] = [];
  for (const [name, content] of expected) {
    const path = join(dir, name);
    if (!existsSync(path)) problems.push(`lustre: ${path} is missing; run bun run lustre:build`);
    else if (readFileSync(path, "utf8") !== content)
      problems.push(`lustre: ${path} is stale; run bun run lustre:build`);
  }
  for (const path of leftovers(dir, expected))
    problems.push(`lustre: ${path} is not generated; run bun run lustre:build`);
  return problems;
}

if (import.meta.main) {
  const [command] = process.argv.slice(2);
  if (command === "build") for (const path of build()) console.log(`lustre: wrote ${path}`);
  else if (command === "check") {
    const problems = check();
    for (const problem of problems) console.error(problem);
    if (problems.length > 0) process.exit(1);
    console.log("lustre check: OK");
  } else {
    console.error("usage: bun scripts/lustre.ts build | check");
    process.exit(1);
  }
}
