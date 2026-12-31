// The second half of the pack addons/LustreCircles/: the wild classes and the shadow priest. How a circle turns and is
// colored is data in addons/LustreCircles/Designs/Wild.lua.
import { deadeye } from "./deadeye.ts";
import { fangandclaw } from "./fangandclaw.ts";
import type { Drawn, Layer } from "./light.ts";
import { moonwheel } from "./moonwheel.ts";
import { snare } from "./snare.ts";
import { tidecaller } from "./tidecaller.ts";
import { hasNarrow, withNarrow } from "./tree-kit.ts";
import { umbra } from "./umbra.ts";
import { windfury } from "./windfury.ts";

/** Each circle by its id: draws all its layers, those of the narrow version too. */
export const DESIGNS_B: Readonly<Record<string, () => Drawn>> = {
  umbra: () => withNarrow(umbra()),
  moonwheel: () => withNarrow(moonwheel()),
  fangandclaw: () => withNarrow(fangandclaw()),
  deadeye: () => withNarrow(deadeye()),
  snare: () => withNarrow(snare()),
  windfury: () => withNarrow(windfury()),
  tidecaller: () => withNarrow(tidecaller()),
};

const drawn = new Map<string, Drawn>();
/** The layers of a circle, drawn when first asked for and then kept: all of its files come from one drawing. */
function layersOf(id: string): Drawn {
  const known = drawn.get(id);
  if (known) return known;
  const made = DESIGNS_B[id]?.();
  if (!made) throw new Error(`${id}: no such circle`);
  drawn.set(id, made);
  return made;
}

/** The arts of each circle, without those of its narrow version. */
const ARTS: Readonly<Record<string, string>> = {
  umbra:
    "corona corona-mid corona-small tendrils tendrils-mid tendrils-small rims rims-mid rims-small body halo veil spark wedge",
  moonwheel:
    "moons moons-mid moons-small sun sun-mid sun-small stars moons-bloom body halo spark wedge",
  fangandclaw:
    "claws claws-mid claws-small claws-tiny teeth teeth-mid teeth-small body claws-bloom halo veil spark wedge",
  deadeye:
    "lens lens-small scale scale-mid scale-small arrow arrow-mid arrow-small body arrow-bloom halo veil spark wedge",
  snare: "trap trap-mid trap-small rope rope-mid rope-small body trap-bloom halo spark wedge",
  windfury:
    "maces maces-mid maces-small bolts bolts-small bursts wind wind-mid wind-small body maces-bloom bolts-bloom halo veil spark wedge",
  tidecaller:
    "net net-small waves waves-mid waves-small shells shells-mid shells-small drops body water-body halo veil drop wedge",
};
/** Every file of the pack this half draws: its name without ".png" -> the picture. */
export const PACK_B: Readonly<Record<string, () => Layer>> = Object.fromEntries(
  Object.entries(ARTS).flatMap(([id, list]) => {
    const arts = list.split(" ");
    return [...arts, ...arts.filter(hasNarrow).map((art) => `narrow-${art}`)].map((art) => [
      `${id}-${art}`,
      () => {
        const layer = layersOf(id).get(art);
        if (!layer) throw new Error(`${id}-${art}: not drawn`);
        return layer;
      },
    ]);
  }),
);
