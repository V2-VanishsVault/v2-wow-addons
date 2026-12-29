# ADR-0112: The Info Bar is a part of Lustre with one switch

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (our own bar, inside Lustre, one Enable switch at the top of its page, DaylightUI's styling with own options, a way to see each change); agent (off at the start, the preview; reversible)
- **Related:** ADR-0103, ADR-0111, [research 32](../research/32-info-bars.md)

## Context

The owner wants an info bar with many more visual options than DaylightUI's Data bar, and ties to other plugins. Research 32 found that DaylightUI's bar cannot be changed that far, so we build our own. It also advised a separate plugin, because the bar runs all the time and would be about as large as Lustre. The owner prefers it inside Lustre: it replaces a built-in part of DaylightUI, as Lustre's other looks do.

## Decision

- **It lives in Lustre's own AddOn folder**, like Color, Borders and Portraits. No plugin or folder of its own.
- **It has its own page in Lustre's options, with an Enable switch at the top.** It is off until the player turns it on.
- **Off means nothing runs:** no frame, no event, no timer, no hold on DaylightUI's bar. The switch works at once, without a reload.
- **It takes DaylightUI's styling by default** (font, colors, border, corners, shadow, bar texture). Each group has an "own" switch, as DaylightUI's elements do. Off means it follows DaylightUI, also when that changes later.
- **The real bar is the preview.** Every change shows on it at once. While the bar is off, or hidden by its fade settings, the page shows an example bar with the same drawing code.
- **While our bar is on, DaylightUI's Data bar is held off** through its public API, and given back afterwards.
- **No LibDataBroker** (owner: most other AddOns only use it for a button that opens their settings). The data comes from three places:
  1. The game's own functions and events, for our own blocks.
  2. DaylightUI's data texts (gold, bags, durability, time and more), and those of its plugins, as guests in a block (`me.AddDataPanel`). They need its Info Panel module.
  3. Named AddOns we tie into, each through its own functions, type-checked. Lightning Bug is ours and gives us its count directly.
- **The license is Lustre's** (ADR-0111).

## Consequences

- An AddOn that offers its data only through LibDataBroker can still be shown: DaylightUI reads such texts itself, and a guest block can hold one.
- Players without the bar load its code too. That costs a little memory and login time, no work while playing.
- What goes on the bar is decided when the owner has sent their list.

## Alternatives considered

- **Reading LibDataBroker ourselves:** one more library in Lustre, mostly for buttons that open settings.
- **A separate plugin:** cleaner to find and update, but the owner wants one Lustre.
- **A second AddOn folder in the same download:** its code would not load for players who do not want it, but it looks like a second plugin in the AddOns list. The owner wants one.
- **Only an example on the page:** it can't show size and place on the screen.
