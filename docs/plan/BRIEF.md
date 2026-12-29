# Project brief

The owner's goals for this repository, restated so that every contributor, human or AI agent, works from the same ones. When a decision changes one of them, the record in [`../decisions/`](../decisions/README.md) wins and this brief gets a note that points to it.

Date of this brief: 2026-12-29. The first goals date from 2026-12-16, in an earlier project ([ADR-0133](../decisions/ADR-0133-a-repository-of-their-own-for-the-three-addons.md)).

## The platform

World of Warcraft: Forever, Interface `16001`: Classic content on the modern client. AddOns are written in Lua 5.1. Combat data is mostly **secret**: an AddOn may show it, but not read it. Nothing else is supported ([ADR-0004](../decisions/ADR-0004-target-wow-forever-only-with-a-client-seam.md)).

## The three AddOns

### Lustre

A plugin for DaylightUI, a UI suite by another author. It adds looks: textures, gradients, borders, portraits, arrows, animations.

- Every part has its own page with a live example. A player sees what a click does, and can take it back with one click.
- Nothing changes until the player picks something.
- It uses the V2 colors and gradients, the owner's own design products.
- It stays free, in every part, as DaylightUI's license asks.

### Guide Tandem

A plugin for DaylightUI and the player's guide AddOn. The guide gets DaylightUI's look, and the quests stand on the same window as a second tab. The AddOn is not made for one guide: it works with several, one at a time.

- It never fights with another plugin over the same window. It asks the player which one to use ([ADR-0124](../decisions/ADR-0124-a-question-which-plugin-to-use.md)).

### Lightning Bug

Catches the Lua errors of every AddOn and shows them in plain words, behind a glowing bug button that can be moved and locked. It replaces BugGrabber and BugSack.

- It must work when everything else is broken. So it needs no other AddOn, and catches errors before it loads any library.
- Later: how much time each AddOn takes, and a **Divide and Conquer** mode that turns AddOns on and off to find the one that causes a problem.

## How we work

- Each AddOn is checked, tagged and released on its own ([ADR-0011](../decisions/ADR-0011-monorepo-layout-and-per-addon-releases.md)).
- Research first, then a plan, then the code. Findings go in [`../research/`](../research/README.md).
- Every decision, the owner's or an agent's, is an Architecture Decision Record in [`../decisions/`](../decisions/README.md).
- Everything that makes what ships is in the repository: scripts, art, prompts.
- Common community libraries before our own plumbing; the looks are our own ([ADR-0092](../decisions/ADR-0092-use-common-community-libraries.md), [ADR-0093](../decisions/ADR-0093-visual-elements-stay-our-own-unless-a-library-offers-more.md)).
- Tooling: Bun, husky hooks written in Bun TypeScript, lint-staged, rumdl for Markdown, Biome, Conventional Commits.
- Document as you go: work can be paused at any time.

## How the owner wants to work

- They are fluent in JavaScript, HTML and CSS, not in Lua. When they use a term that is wrong for Lua or WoW, say so and teach the right term.
- If something is not doable, say so and explain why. If an idea is not best practice, or there is a much better way, say so with the details of why.
- Ask when something is unclear.
