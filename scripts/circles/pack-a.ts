// The ten circles of addons/LustreCircles/Designs/Martial.lua: every picture by its file name, "<id>-<art>", with what
// draws it. A circle is drawn whole at the first of its pictures and kept. The narrow versions are here too.
import { aegis } from "./aegis.ts";
import { bloodrage } from "./bloodrage.ts";
import { bulwark } from "./bulwark.ts";
import { cinderfall } from "./cinderfall.ts";
import { concord } from "./concord.ts";
import { glacier } from "./glacier.ts";
import type { Drawn, Layer } from "./light.ts";
import { HALF } from "./martial-kit.ts";
import { press } from "./narrow.ts";
import { nightfall } from "./nightfall.ts";
import { pyre } from "./pyre.ts";
import { riposte } from "./riposte.ts";
import { verdict } from "./verdict.ts";

/** The canvas's width in portrait radii, the same for all ten; also in Martial.lua. */
export const PACK_A_SIZE = 2 * HALF;

const LIT = (name: string) => [name, `${name}-mid`, `${name}-small`];
const BODY = (name: string) => [`${name}-body`, `${name}-body-small`];
const DESIGNS: Record<string, { draw: () => Drawn; art: string[] }> = {
  pyre: {
    draw: pyre,
    art: [
      ...LIT("flames"),
      ...BODY("flames"),
      "flames-glow",
      ...LIT("beast"),
      ...BODY("beast"),
      ...["embers", "halo", "wedge", "veil", "ember"],
    ],
  },
  glacier: {
    draw: glacier,
    art: [
      ...LIT("crystal"),
      ...BODY("crystal"),
      "crystal-glow",
      ...LIT("splinters"),
      ...BODY("splinters"),
      ...["flakes", "halo", "wedge", "spark"],
    ],
  },
  cinderfall: {
    draw: cinderfall,
    art: [
      ...["disk", "disk-small"],
      ...BODY("disk"),
      ...LIT("cracks"),
      "cracks-glow",
      ...LIT("claws"),
      ...BODY("claws"),
      ...["ash", "halo", "wedge", "veil", "ember"],
    ],
  },
  bloodrage: {
    draw: bloodrage,
    art: [
      ...LIT("axes"),
      ...BODY("axes"),
      "axes-glow",
      ...LIT("slashes"),
      ...BODY("slashes"),
      ...["slashes-glow", "pulse", "wedge", "spark"],
    ],
  },
  bulwark: {
    draw: bulwark,
    art: [
      ...LIT("shield"),
      ...BODY("shield"),
      ...["shield-glow", "halo", "ward", "wedge", "spark"],
    ],
  },
  riposte: {
    draw: riposte,
    art: [
      ...LIT("sabre"),
      ...BODY("sabre"),
      ...LIT("parry"),
      ...BODY("parry"),
      ...["coin", "coin-small"],
      ...BODY("coin"),
      ...["halo", "wedge", "spark"],
    ],
  },
  nightfall: {
    draw: nightfall,
    art: [
      ...LIT("hood"),
      ...BODY("hood"),
      "hood-glow",
      ...LIT("knives"),
      ...BODY("knives"),
      ...["knives-glow", "prints", "smoke", "wedge", "veil", "spark"],
    ],
  },
  aegis: {
    draw: aegis,
    art: [
      ...LIT("plates"),
      ...BODY("plates"),
      ...["plates-glow", "seams", "seams-small", "seams-glow"],
      ...["halo", "rays", "wedge", "spark"],
    ],
  },
  verdict: {
    draw: verdict,
    art: [
      ...LIT("hammers"),
      ...BODY("hammers"),
      "hammers-glow",
      ...LIT("balance"),
      ...BODY("balance"),
      ...["rays", "strike", "halo", "wedge", "spark"],
    ],
  },
  concord: {
    draw: concord,
    art: [
      ...LIT("rings"),
      ...BODY("rings"),
      "rings-glow",
      ...LIT("quills"),
      ...BODY("quills"),
      ...["quills-glow", "orbit", "halo", "wedge", "spark"],
    ],
  },
};
export const PACK_A_IDS = Object.keys(DESIGNS);

const kept = new Map<string, Drawn>();
function drawn(id: string): Drawn {
  let one = kept.get(id);
  if (!one) {
    one = DESIGNS[id].draw();
    kept.set(id, one);
  }
  return one;
}
/** Has no narrow version of its own: the soft masks and the spark serve both, and the middle cut is not used. */
const wideOnly = (art: string) => /^(wedge|veil|strike|spark|ember)$|-mid$/.test(art);
/** As narrowed() in narrow.ts does it, with this pack's one size. */
function narrow(id: string, art: string): Layer {
  const full = drawn(id).get(art) as Layer;
  const glow = /glow|halo|smoke|pulse/.test(art);
  const n = Math.min(full.size, art.endsWith("-small") ? 128 : 256);
  const out = press(full, PACK_A_SIZE, n, glow || /body/.test(art) ? 1 : 1.1);
  const steps = glow ? 40 : /body/.test(art) ? 12 : 16;
  out.alpha.forEach((a, i) => {
    // Nothing in the outermost pixels, or an edge would show where the game draws no mask.
    const x = i % n;
    const y = Math.floor(i / n);
    const edge = x === 0 || y === 0 || x === n - 1 || y === n - 1;
    out.alpha[i] = edge ? 0 : Math.round((Math.round((a / 255) * steps) / steps) * 255);
  });
  return out;
}

export const PACK_A: Record<string, () => Layer> = {};
for (const [id, { art }] of Object.entries(DESIGNS))
  for (const one of art) {
    PACK_A[`${id}-${one}`] = () => {
      const layer = drawn(id).get(one);
      if (!layer) throw new Error(`${id}: does not draw ${one}`);
      return layer;
    };
    if (!wideOnly(one)) PACK_A[`${id}-narrow-${one}`] = () => narrow(id, one);
  }
/** What a circle draws, to compare with the names above. */
export const drawnNames = (id: string) => [...drawn(id).keys()].map((art) => `${id}-${art}`);
