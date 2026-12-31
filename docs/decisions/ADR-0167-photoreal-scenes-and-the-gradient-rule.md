# ADR-0167: Photoreal scenes, and no fading of a texture with a gradient

- **Status:** Accepted
- **Date:** 2026-12-30
- **Decided by:** Owner (photoreal, livelier scenes; banners that keep their gradient); agent (the default, how a scene is taken over, budget; reversible, open to the owner's veto)
- **Amends:** [ADR-0159](ADR-0159-banners-and-scenes.md) (scenes have a look of their own; where the art is)
- **Related:** [Lustre plan](../plan/lustre.md)

## Context

Lustre's moving layers lay on DaylightUI's flat pictures, so the scenes could not look real. And the Silk ribbon, Engraved steel and Brush stroke banners turned gray when they played again. We fade a banner in, and it seems that the game drops a texture's gradient when its opacity changes. That fits what the owner saw. It is not measured.

## Decision

1. **Scenes have a look:** Photoreal or DaylightUI's own. Photoreal is the default, for everybody.
2. **Six scenes from AI-made photographs of ours,** moved by the AddOn: fishing, forge, brewing, workshop, sewing and the campfire.
3. **DaylightUI still decides** when a scene plays and how far it is. Its picture is made invisible, not hidden. Its bobber, counts and words stay. Its own picture comes back at the end, after an error and when a fight starts.
4. **If a part of DaylightUI we need is missing,** its own scene shows.
5. **The art has a budget of its own:** at most 4 MiB in `Textures/photo/`, outside the manifest. The originals, their texts and the script are in `tools/scene-art/`, pinned by hash.
6. **A texture with a gradient is never faded itself.** It gets a frame of its own, and only that frame is faded. `Kit.Across` refuses any other piece.
7. **The seven moving layers stay,** off at first, and go with both looks.
8. **No scene ends in a box.** Masks give each one a frayed or crumbling edge. The lake closes as a pool: water shows only where two ragged shapes meet, and both drift.
9. **Large glows are mixed in behind the objects,** not added, so they do not turn snow into a white hole. Only small lights close to a flame are added.

## Consequences

- "With nothing picked there is no hook" (ADR-0159) now holds for the scenes only with DaylightUI's look picked. The banners still start with DaylightUI's own.
- This leans on more parts of DaylightUI that it does not promise to keep. Preview the scenes after its updates.
- The Strength slider does not fade DaylightUI's bobber, counts and words.
- The water and the flames are nets of small textures. A net moves about 30 times a second, and the nets of a scene take turns. Sparks, steam, gears and the masks of the lake move in every frame of the game. What it all costs in frame rate is not measured.
- Not seen in the game.
