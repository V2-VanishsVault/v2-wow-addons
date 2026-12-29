# Work log

A running record of where the work stands, newest first, so a paused session (human or agent) can pick up without losing anything. Decisions are not recorded here: they live in [`decisions/`](decisions/README.md). Findings live in [`research/`](research/README.md).

## 2026-12-29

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

- The list of what goes on the Info Bar ([ADR-0112](decisions/ADR-0112-the-info-bar-is-a-part-of-lustre.md)).

- Before a release: the GitHub App, its variable and secret, and the branch rules with "Repository checks", "Lustre CI", "GuideTandem CI" and "LightningBug CI" ([RELEASING.md](RELEASING.md)).

- **Linking the game to this checkout**, because the old links point at the old one. In fish, from the root of the repository:

  ```fish
  set -x WOW_ADDONS "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
  bun run dev:link
  ```

- Next: the owner links the game to this checkout (`bun run dev:link`, above), installs Daylight Polestar, Daylight SPF and Shortest Path Forever again and leaves them and Addon Skins on for the first part of the test, restarts the game, and tests with `docs/lustre-quick-test.md` and `docs/guide-tandem-quick-test.md`.
