# ADR-0180: The fishing scene has its own float, splashes and trout

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (photoreal animation for fishing); agent (what happens, the budget)
- **Related:** [ADR-0167](ADR-0167-photoreal-scenes-and-the-gradient-rule.md)

## Context

The lake was photoreal, but DaylightUI's drawn bobber floated on it and a catch was a few drops.

## Decision

- **Our own float** falls in at each cast, rides the waves, is nibbled at now and then, and goes under at the catch. DaylightUI's bobber is hidden on the lake only.
- **At a catch a brown trout leaps** out of a splash, bends, drips and dives in again. While you wait, its shadow passes below the float.
- **Four AI-made pictures more** (float, trout, two splashes), pinned with their texts in `tools/scene-art/`. The budget of `Textures/photo/` rises from 4 to 4.25 MiB.

## Consequences

- The nibbles are decoration. They do not tell when a fish bites: the scene knows only the cast and the catch.
- With Motion effects off, the float lies still and nothing leaps.
- The trout is always a trout, whatever was caught.
