# ADR-0212: Lustre Postcards as built

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner (paintings instead of screenshots), agent (the pack)
- **Related:** adds to [ADR-0152](ADR-0152-one-optional-pack-for-the-circles-of-the-talent-trees.md) and [ADR-0161](ADR-0161-the-pack-as-built-and-circles-that-follow-the-talents.md); replaces the part of [ADR-0199](ADR-0199-flights-with-pictures-and-a-postcard.md) about drafts that ship in Lustre; [the plan](../plan/flights.md)

## Context

The owner cannot visit each flight point for a screenshot and likes the paintings better. 54 of 58 points have one now. Together they are 13.6 MiB, too much for Lustre itself.

## Decision

- **The pictures are an AddOn of their own, `LustrePostcards`,** data only. The four drafts left Lustre.
- **The pack names only the places.** Which part of a picture shows, and its dark color, stay in Lustre's `Flights/Places.lua`, so a correction needs no new pack.
- **It loads on demand:** when a flight begins, after a `/reload` in the air, or with the Flights page, and only while one of our looks is on. Never in a fight.
- **Without it landscapes show,** with rows of their own, so that they do not show mostly sky.
- **The sides of each picture fade into a pale haze,** so that two places melt into each other.
- **`AllowAddOnTableAccess` is allowed for this pack too,** for the reasons of ADR-0161.
- **The commit scope is `lcards`.**
- **The store text, README and THIRD-PARTY say that the paintings do not show the game:** they were made from words alone, with an AI tool.

## Consequences

- The player who wants the paintings installs one more AddOn.
- The originals in the repository are 24 MiB. The 50 new ones were packed again as WebP at quality 84.
- Rogmar, Farholde, Summit and Foothills are new in Forever. They show a landscape until somebody describes them.
- At the release `out = true` must be set in `Packs.lua`, and "LustrePostcards CI" added to the branch rules.

## Alternatives considered

- **Keep the pictures in Lustre.** About seven times our limit for art that not everybody uses.
- **Screenshots.** The owner cannot visit every place, and a mix of both would look uneven.
