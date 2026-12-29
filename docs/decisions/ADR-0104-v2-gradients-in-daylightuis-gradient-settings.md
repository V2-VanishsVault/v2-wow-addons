# ADR-0104: V2 gradients in DaylightUI's gradient settings

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (hook our gradients into DaylightUI's gradient settings; they must be vibrant and colorful); agent (which gradients, the palettes, the guarded internal call; reversible)
- **Related:** ADR-0033, ADR-0037, ADR-0103, [ADR-0106](ADR-0106-a-gradients-page-that-applies-v2-gradients.md) (how the player picks a gradient), [research 28](../research/28-daylightui-as-a-host-for-plugins.md)

## Context

DaylightUI has two gradient settings. The accent takes up to five colors and has a public plugin call. The bar gradients are pairs, a dark and a light color for each class, power, cast and so on, and a palette swaps the whole set. Adding a palette works through `DaylightUI.Gradients.RegisterPalette`, which is not a promised call. DaylightUI's guide allows internals and warns that updates may break them. An earlier decision for the owner's older plugins was never to rely on internals.

## Decision

- We will add a small set of V2 gradients for the accent and the bars: 30, chosen for vivid colors and then by eye, without near twins. Pop gives 14, Synthwave 11, Rare Earth 3 jewels and Cyberpunk 2. V2 Pastel gives none, because it is pale by design, and V2 Color Gradients give none, because they are shades of one hue.
- How they are offered is ADR-0106: on a page of ours, not in the Accent color menu, as our first version did.
- The rules for them are the accent's, which asks the most of a gradient. The build refuses one with a gray, washed-out or too dark stop, one whose neighbors mix to gray, and one whose two ends look alike or mix to gray, because DaylightUI draws glows, buttons and lines from the ends alone. It keeps a gradient's own stops where it can, and cuts off a dark end instead of lightening it. A color wheel is opened, so it does not end where it starts, and starts where its ends are most vivid, and a jewel gives its shades once, from dark to light.
- We will add gradient palettes: "V2 Colors", and one for each gradient pack that has fitting colors of its own for at least half of DaylightUI's keys: Color Gradients, Synthwave, Pop and Rare Earth. Cyberpunk and Pastel have too few, and would be "V2 Colors" under another name.
- "V2 Colors" takes steps close to each family's most vivid one. A pack palette takes the most vivid pair that keeps the key's meaning: the light color keeps the key's hue, and the dark one may turn to a neighboring hue, such as purple to blue for mana. From orange to yellow-green it turns less, because warning and neutral lie close to hostile there. Hostile stays red, friendly green, neutral yellow, mana blue. Neutral and casts are held closer to yellow than other warm keys, no reaction color may meet the "about to switch" threat color, and no warm color may be dull enough to read as brown or khaki.
- `RegisterPalette` is the one DaylightUI internal we call. It sits in one file, is checked before use, and runs in `pcall`. If an update removes it, the palettes disappear and everything else keeps working.
- We never write into the player's own colors on DaylightUI's Gradients page. A custom gradient is only changed by the player's click on our page (ADR-0106).
- We will switch to a public call when DaylightUI has one.

## Consequences

- With a palette, a bar shows two colors of a gradient, not all of them. A gradient applied from our page shows all of its colors, up to five.
- Each DaylightUI update needs a look at the palettes.

## Alternatives considered

- **For each key, the pack's pair closest to "V2 Colors":** our first version. It threw away what makes each pack different, and the owner found the result dull.
- **The same number of gradients from every pack:** also our first version. It filled a third of the list with pale and metallic ones.
- **`me.SetSetting` for every pair:** public, but it overwrites colors the player chose.
- **`me.Override`:** public and not saved, but it locks the player's gradient rows while it is on.
- **Waiting for a public call:** no risk, but no bar palettes until then.
- **All 668 sampler gradients:** far too many to choose from.
