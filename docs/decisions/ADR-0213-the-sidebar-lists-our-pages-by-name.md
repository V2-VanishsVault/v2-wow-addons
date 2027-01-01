# ADR-0213: The sidebar lists our pages by name

- **Status:** Accepted
- **Date:** 2027-01-01
- **Decided by:** Owner
- **Related:** [ADR-0103](ADR-0103-lustre-a-daylightui-plugin.md), [ADR-0196](ADR-0196-our-plugins-follow-daylightuis-conventions.md)

## Context

Lustre has 17 pages besides the Overview. They stood in the order they were built, so the player had to read the whole list to find one.

## Decision

In each of our plugins the Overview is the first page. All others follow by their names, A to Z.

Lustre and Sundry sort their pages when they register them. Guide Tandem has one page besides the Overview, so nothing changes there.

## Consequences

- A new page takes its place by itself. The order in the code says nothing.
- Presets is no longer near the top. The Overview and the search still lead to it.
- The ids of the pages stay, so every link to a page works as before.
