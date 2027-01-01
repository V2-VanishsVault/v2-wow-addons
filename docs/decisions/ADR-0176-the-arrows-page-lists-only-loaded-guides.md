# ADR-0176: The Arrows page lists only the guide AddOns that are loaded

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (the wish); agent (what happens with saved choices)
- **Related:** [ADR-0113](ADR-0113-arrows-in-lustre.md), [ADR-0126](ADR-0126-arrows-that-show-the-way-lie-tilted.md)

## Context

The page listed the arrows of five guide AddOns, whether the player had them or not.

## Decision

- **A guide's arrow is on the page only while its AddOn is loaded for this character.** That goes for the menu, the switches, the hints and the sizes. The minimap, the world map and DaylightUI's own arrow always stay.
- **Nothing is forgotten.** The choices for an absent guide stay saved, also through Reset page, and return with it.
- **With no guide loaded, one line names the five** that Lustre can restyle.
- A loaded guide whose arrow Lustre cannot dress keeps its row, grayed out, with the reason.

## Consequences

- A guide is known by its folder name. A copy in another folder is not seen.
- While "Settings for" is on one other arrow, a search for a guide's name finds nothing on this page: DaylightUI reads search words once and skips hidden rows.
