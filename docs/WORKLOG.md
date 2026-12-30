# Work log

A running record of where the work stands, newest first, so a paused session (human or agent) can pick up without losing anything. Decisions are not recorded here: they live in [`decisions/`](decisions/README.md). Findings live in [`research/`](research/README.md).

## 2026-12-29

### Session 3: Day and Night

- **The line of the Info Bar's Clock is now Day and Night**, a part of Lustre with its own page and switch ([ADR-0143](decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md), [the plan](plan/day-arc.md)): four shapes, realistic skies and landscapes, a ring that can lie round the minimap. On the branch `feat/day-arc`, which starts from the Info Bar's.
- **Not seen in the game.** The rows are 678 to 687 in [the test run](agents/in-game-test-run.md).
- **Reviewed from three sides:** ten findings, all confirmed and fixed. The worst: a new size in a fight could overwrite the saved place.
- **New idea, planned only:** combat text with icons and new animations ([the plan](plan/lustre.md), [research 36](research/36-combat-text.md)).
- Next: the owner tests with [the list](next-test.md), which covers the Info Bar, Day and Night and the fonts. Then the realistic gray bar textures.

### Session 2: the Info Bar

- **The Info Bar is built inside Lustre**, in `addons/Lustre/InfoBar/`: up to 4 bars, 5 sections each, 16 kinds of items with tooltips, dragging on the bar and on its page. Brief and file list: [the plan](plan/info-bar.md). Facts behind it: [research 35](research/35-info-bar-data.md).
- **Decisions:** how it is laid out ([ADR-0137](decisions/ADR-0137-how-the-info-bar-is-laid-out.md)), professions ([ADR-0138](decisions/ADR-0138-gloweys-recipes-gives-the-profession-details.md)), its art ([ADR-0139](decisions/ADR-0139-the-info-bars-art-and-its-budget.md), [ADR-0141](decisions/ADR-0141-realistic-looks-for-the-info-bar.md)), helper AddOns ([ADR-0140](decisions/ADR-0140-helper-addons-fill-what-the-game-does-not-tell.md)). The Announcer is no AddOn of its own ([ADR-0142](decisions/ADR-0142-the-announcer-is-lustres-banners.md)).
- **Realistic looks:** 13, from AI-made pictures in `tools/info-bar-art/`. Nine second pictures were near copies of the first and were made again.
- **Reviewed from four sides** (the brief, safety in a fight, the data, the frames): 21 findings confirmed by a second look, then fixed.
- **Planned, not started:** realistic gray bar textures; weather, festive decorations, banners and scenes ([the plan](plan/lustre.md)); graphs and author contacts for Lightning Bug ([PLAN.md](plan/PLAN.md)).
- **Nothing of it has been seen in the game.** Least certain: whether the game loads our BLP files, which currencies and event tokens it knows, and what it hides in a fight. The rows are 642 to 677 in [the test run](agents/in-game-test-run.md).
- Next: the owner restarts the game with this branch and tests the Info Bar (rows 642 to 677) and the fonts (638 to 641).

### Session 1: this repository

- **This repository is new** ([ADR-0133](decisions/ADR-0133-a-repository-of-their-own-for-the-three-addons.md)). Lustre, Guide Tandem and Lightning Bug came over from the owner's earlier monorepo, with their generators, tests, art, prompts, scripts, workflows and agent set-up. The Git history starts here. The records keep their numbers, so the index has gaps.
- **The whole repository is All Rights Reserved** ([ADR-0134](decisions/ADR-0134-the-whole-repository-is-all-rights-reserved.md)); before, the shared scripts and docs were MIT.
- **Lustre has fonts** ([ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md)): 20 families, 34 files, 5.4 MiB, in DaylightUI's font menus as "Lustre Outfit" and so on. Not seen in the game yet.
- **Fewer paid gradients in the repository** ([ADR-0136](decisions/ADR-0136-only-the-gradients-lustre-uses.md)): the 129 Lustre uses, not 668. What Lustre ships did not change.
- The plan and the brief are written again for these three AddOns ([PLAN.md](plan/PLAN.md), [BRIEF.md](plan/BRIEF.md)).
- **What works, by the headless tests only:** all three AddOns. The owner has seen Lustre's bar textures in the game (2026-12-28, [ADR-0110](decisions/ADR-0110-flat-and-3d-bar-textures.md)); the rest waits for the game.

Open checks in the game, carried over. The rows are in [the test run](agents/in-game-test-run.md):

- **Lustre:** [the quick test](lustre-quick-test.md). In the test run: tilted arrows (rows 619 to 624), borders for small icons, other addons and the minimap (625 to 629), the Overview page (630), the shine over the border (634 to 637), the fonts (638 to 641).
- **Guide Tandem:** [the quick test](guide-tandem-quick-test.md). In the test run: rows 538 to 618, with the question which plugin to use (609 to 618). RestedXP, Guidelime, Zygor Guides and Azeroth Pilot Reloaded were never tried with it.
- **Lightning Bug:** the button's menu (297 to 305), Copy and Escape (309 to 314), the broker entry with XIV_Databar Continued (324 to 329), the minimap button (330 to 338), the About page (631), the new icon and button (632, 633).
- **Not sure until seen:** whether the world map's own arrow comes back without a `/reload`, and how much of the minimap's own arrow shows from under ours.

Open for the owner:

- Should Lustre's page warn about red, orange and pink in a circle's own colors too?

- Rings and circles run a gradient from top to bottom, borders from left to right. Should they match?

- Before a release: the GitHub App, its variable and secret, and the branch rules with "Repository checks", "Lustre CI", "GuideTandem CI" and "LightningBug CI" ([RELEASING.md](RELEASING.md)).

- **Linking the game to this checkout**, because the old links point at the old one. In fish, from the root of the repository:

  ```fish
  set -x WOW_ADDONS "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
  bun run dev:link
  ```

- Next: the owner links the game to this checkout (`bun run dev:link`, above), installs Daylight Polestar, Daylight SPF and Shortest Path Forever again and leaves them and Addon Skins on for the first part of the test, restarts the game, and tests with `docs/lustre-quick-test.md` and `docs/guide-tandem-quick-test.md`.
