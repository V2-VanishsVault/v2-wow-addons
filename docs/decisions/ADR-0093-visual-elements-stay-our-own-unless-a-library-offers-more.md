# ADR-0093: Visual elements stay our own unless a common library offers more

- **Status:** Accepted
- **Date:** 2026-12-21
- **Decided by:** Owner (the rule); agent (what counts as a visual element and what "offers more" means)
- **Related:** [ADR-0092](ADR-0092-use-common-community-libraries.md) (amended)

## Context

ADR-0092 made common community libraries the default over building our own. Right after, the owner narrowed it on 2026-12-21: for elements like glows and animations we should still make our own, unless a common library provides more than ours and has an acceptable license.

Our glows, animations and textures follow the player's colors and gradients. A generic library would bring its own colors, timing and art, and would not follow those.

## Decision

We will keep building visual elements ourselves. A common library replaces or joins one of ours only when it offers more than ours does and passes ADR-0092's license and source conditions.

- **Visual elements** are anything a player sees as part of the look or the motion: glows, animations and their durations and easing, bar effects, textures, shapes and masks, borders, arrows and icons.
- **"Offers more"** means something concrete that ours lacks: a feature, coverage of frames or cases ours does not reach, or measurably better performance. Being common is not enough by itself here.
- **The comparison goes in an ADR** before we adopt the library, and says how the library will follow the player's colors. If it cannot follow them, that cost is stated there.
- **Everything else follows ADR-0092 unchanged.** Plumbing has no look of its own, and common libraries stay the default for it: registries (LibSharedMedia), launchers and minimap buttons (LibDataBroker, LibDBIcon), callbacks, configuration, serialization and the like.

## Consequences

- One consistent look across everything we draw.
- We keep the work of building and maintaining our own visual pieces.
- An area with a strong common library (for example glows) gets a fair comparison when it next changes, not an automatic switch.

## Alternatives considered

- **ADR-0092 as written, for everything:** less to build, but common visual libraries would bring looks and motion that ignore the player's colors. The owner chose to keep the look our own.
- **Never use a visual library:** simpler, but it would rule out a library that really does more than ours. The owner kept that door open.
