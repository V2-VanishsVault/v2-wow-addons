# ADR-0159: Banners and Scenes gives DaylightUI's banners other looks and raises its scenes

- **Status:** Accepted; the look of the scenes is amended by [ADR-0167](ADR-0167-photoreal-scenes-and-the-gradient-rule.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (new styles and animations for the banners and scenes, the scenes above the bars); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Lustre plan](../plan/lustre.md), [ADR-0142](ADR-0142-the-announcer-is-lustres-banners.md) (why this is no AddOn of its own), [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md) (a plugin of DaylightUI)

## Context

DaylightUI shows a banner for a new level, a new zone and reputation, and plays scenes along the bottom for fishing, crafting and the campfire. It has no public call to change either. The scenes lie behind everything, so action bars and frames cover them.

## Decision

1. **DaylightUI keeps deciding** when a banner plays, in what order, where and for how long. Lustre changes only the look and the motion.
2. **Six styles for each banner:** Old scroll, Rune circle, Silk ribbon, Brush stroke, Engraved steel, Constellation. Each banner has its own style, color, size, speed and opacity. DaylightUI's own look is the default, and then we hook nothing.
3. **DaylightUI's banner is made invisible, not hidden.** Its timers and its order go on, and one call puts it back: at the end, after any error of ours, or by a timer.
4. **If a part of DaylightUI we need is missing, its own banner shows** and the page says so. The same goes for a plugin that already replaces the banners, such as DaylightAurora: the page names it.
5. **Colors that mean something stay:** a standing and a zone's PvP status keep DaylightUI's color, only lighter or darker where needed.
6. **Scenes have three heights:** behind everything (as now), above the bars, above all but windows. A strength slider goes with it.
7. **Seven moving layers for the scenes**, each off at first: mist, ripples, sparks, bubbles, steam, threads, embers.
8. **Last light, the shade at death, is never raised.** It would darken the whole interface.
9. **The art is ours,** drawn by `scripts/banner-textures.ts` into `Textures/banners/`, at most 0.5 MiB, outside the manifest.

## Consequences

- This leans on functions DaylightUI does not promise to keep. After an update of DaylightUI, preview the three banners once.
- An AddOn cannot ask which frame is a window. We take open top-level frames as the sign, so an unusual window can end up under a raised scene.
- The moving layers are tested only for when they show. How they look is judged in the game.
