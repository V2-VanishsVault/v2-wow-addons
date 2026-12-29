# ADR-0103: Lustre, a plugin for DaylightUI

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (back to DaylightUI, the new AddOn, its name and home, the naming rule); agent (requiring DaylightUI; reversible)
- **Related:** ADR-0011, ADR-0019, ADR-0024, ADR-0048, ADR-0104, ADR-0105, [research 28](../research/28-daylightui-as-a-host-for-plugins.md), [plan](../plan/lustre.md)

## Context

The owner plays with DaylightUI again and wants an AddOn that adds new textures, animations and V2 Color Palette swatches beside the color picker. Lightning Bug continues. The texture generator, palette data, tests and release tooling are in this repository.

DaylightUI's license lets anyone make plugins, if the title ends in "(DaylightUI Plugin)", everything in the plugin is free, no DaylightUI code or art is included, and the plugin needs DaylightUI to run.

## Decision

- We will build `addons/Lustre/`, titled "Lustre (DaylightUI Plugin)", with commit scope `lustre`.
- Our DaylightUI plugins do not use "Vault" or "Daylight" in their names. DaylightUI makes every title end in "(DaylightUI Plugin)", so the name before it need not say so again. The same goes for what they add to its menus: a bar texture is "Lustre Fire", without "Bar", because a bar is the only place it fits.
- It requires DaylightUI (`## Dependencies`).
- It uses DaylightUI's public plugin API. The one exception is in ADR-0104.
- It stays free, in every part.
- The V2 palette and gradient data in it keep V2's own licenses, with the license files beside the data (ADR-0024, ADR-0033).

## Consequences

- The textures and swatches need DaylightUI, although both could work without it.
- Until 2026-12-27 this AddOn was called Daylight Vault (`addons/DaylightVault/`), and its textures "Vault Bar <Name>". It was never released under that name, so nothing carries picks over: a texture, palette or setting saved under it goes back to its default.
- A DaylightUI update can change what we build on. Public calls are promised to keep working.

## Alternatives considered

- **Optional DaylightUI:** textures and swatches would work alone, but DaylightUI's license describes plugins as needing it.
- **A new repository:** cleaner to name, but it would copy the generators, palette data and release setup. (Done two days later, with everything the AddOns need: [ADR-0133](ADR-0133-a-repository-of-their-own-for-the-three-addons.md).)
