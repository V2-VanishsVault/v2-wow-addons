# ADR-0199: Flights with pictures, and a postcard on landing

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the idea, both ideas together, the line "now passing over", a picture for each point, the postcard like the banners), agent (sizes, takeover, defaults)

## Context

The flight timer of DaylightUI is a bar with a time. The owner wants something fantastic in its place. The whole design, with what was read and what is a guess, is in [docs/plan/flights.md](../plan/flights.md).

## Decision

1. Lustre gets a page "Flights" with a window of our own. Pictures of the points flown over scroll past in the order of the route, and a flapping gryphon moves along the line.
2. On landing the window opens into a postcard of the place. Only one greeting shows.
3. DaylightUI keeps counting. Its timer is made invisible while ours shows, and given back at the end and after an error. Both looks start on DaylightUI's own, and then nothing of ours exists.
4. The window starts at 340 x 124. The full postcard comes once a day for each place, then a short one.
5. The feature is built before its pictures are final. A point without a picture shows a landscape. The four pictures of the mockup stand in for their places as drafts and are replaced before the release.
6. The 58 final pictures go into an optional pack, so that Lustre stays small.
7. The creature is stepped by our own code, not by a FlipBook. The points of a flight are saved per character while it lasts, for a `/reload` in the air.
8. We take DaylightUI's timer over only while it is shown: a saved flight alone may be an old one. The postcard has files of its own, because it opens out of the flight window.
9. The zone banner is kept quiet through `Banners.Quiet`, on every flight with the small line, but not after an early landing is asked or after a login in the air.
10. Polestar's timer is changed only by a click of the player, and a row sets it back.

Points 4 and 6 are recommendations the owner has not answered yet.

## Consequences

- The route comes from internals of DaylightUI. If one is missing, its own timer stays and our page says so.
- The pictures need screenshots from the owner, and an agreed style, before the other ones are made.
- Whether slow movement is smooth, and whether the route can be read, only the game can show.
