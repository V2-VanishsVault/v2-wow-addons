# ADR-0138: The game gives the basic profession data, Glowey's Recipes the rest

- **Status:** Accepted
- **Date:** 2026-12-29
- **Decided by:** Owner (use what we have at once, point to Glowey's Recipes for more); agent (how it is read, reversible)
- **Related:** ADR-0019, ADR-0137, [research 35](../research/35-info-bar-data.md)

## Context

The Professions tooltip should tell what still gives a skill point. The game tells that for recipes only after the profession window was opened, and not at all for gathering. A table of our own would have to be gathered and kept right. Glowey's Recipes has all of it, a public API, and a license that invites other AddOns to use what it offers in the game.

## Decision

- **Without it:** rank, cap, progress, and the recipes the game has shown us since login. One line says that Glowey's Recipes shows more.
- **With it:** known recipes, their skill steps and materials through `DaylightRecipes.API` (major 1), and gathering from the data it exports (`DaylightRecipesGatherData`, format 1).
- **Read only while the game runs.** None of its code, text, art or data goes into Lustre. Another major or format counts as not installed.
- **The gathering data loads on the first hover that needs it,** out of combat, and only when Glowey's Recipes is on.
- **One file names it:** `InfoBar/Recipes.lua`.
- **Lustre ships no gathering table.**

## Consequences

- The tooltip is short for players without Glowey's Recipes.
- Its data can change shape. The checks on major and format, and `ns.Try` round each call, keep that from breaking the bar.

## Alternatives considered

- **A table of our own for herbs, ores, skins and fish:** the plan until today. Much work for numbers another AddOn keeps right.
- **Putting its data in Lustre:** it is GPL-3.0 and Lustre is All Rights Reserved.
