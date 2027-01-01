# V2 WoW AddOns

Four AddOns for World of Warcraft: Forever, developed together and released separately.

| AddOn | What it is | Status |
| --- | --- | --- |
| [Lustre](addons/Lustre/README.md) | A plugin for DaylightUI: bar textures, animations, V2 gradients for the accent, borders and bars, border styles, portrait rings, images and animated circles, arrows for the maps and for showing the way, and the V2 Color Palette beside the color picker | Early development: no release yet, in-game test under way |
| [Guide Tandem](addons/GuideTandem/README.md) | A plugin for DaylightUI and your guide AddOn: the guide in DaylightUI's look, and your quests as a second tab on its window. For Polestar, RestedXP, Guidelime, Zygor Guides and Azeroth Pilot Reloaded, one at a time. Shortest Path Forever can stand beside it | Early development: no release yet, in-game test under way |
| [Sundry](addons/Sundry/README.md) | A plugin for DaylightUI with small helpers for everyday things. Each one is off until you turn it on | Early development: being built, no release yet |
| [Lightning Bug](addons/!LightningBug/README.md) | An error catcher: a glowing bug button and a window with every Lua error, in plain words | Early development: no release yet, in-game test under way |

Each AddOn has its own version, changelog and releases (tags `Lustre/v…`, `GuideTandem/v…`, `Sundry/v…`, `LightningBug/v…`).

- **Lustre, Guide Tandem and Sundry need DaylightUI.** Guide Tandem does something once a guide AddOn it knows is on.
- **Lightning Bug needs nothing.** It takes DaylightUI's look when DaylightUI is there. It replaces BugGrabber, and offers to turn BugGrabber off when both are installed.

These AddOns are not made by, or connected with, Blizzard, DaylightUI or the guide AddOns they work with.

## Found a bug?

Open an issue with the **Bug report** form. If a Lua error came up, copy its text from Lightning Bug's window: that is the most useful part of a report.

## Working on the AddOns

You need Bun, LuaJIT, Lua 5.1 and luacheck. [CONTRIBUTING.md](CONTRIBUTING.md) says how to get them.

```fish
bun install
bun run check
```

`bun install` also turns on the Git hooks. `bun run check` runs everything CI runs. `bun run dev:link` puts the AddOns of your checkout into the game.

- [CONTRIBUTING.md](CONTRIBUTING.md): set-up, checks and the commit style.
- [docs/plan/BRIEF.md](docs/plan/BRIEF.md) and [docs/plan/PLAN.md](docs/plan/PLAN.md): goals and what comes next.
- [docs/decisions/](docs/decisions/README.md): every decision, as Architecture Decision Records.
- [docs/research/](docs/research/README.md): what we found out about the Forever client and the AddOns we work with, with sources.
- [docs/RELEASING.md](docs/RELEASING.md): how releases work.

## License

The code here is open to read, but it is not open source: all of our own work is All Rights Reserved ([ADR-0134](docs/decisions/ADR-0134-the-whole-repository-is-all-rights-reserved.md)).

| What | License |
| --- | --- |
| **Lustre**: `addons/Lustre/`, `tests/Lustre/`, `tools/lustre-art/`, `tools/lustre-arrows/` and the scripts only Lustre uses | All Rights Reserved, © 2026 DreamScape Visionery, LLC: [addons/Lustre/LICENSE](addons/Lustre/LICENSE) ([ADR-0111](docs/decisions/ADR-0111-lustre-is-all-rights-reserved.md)) |
| **Guide Tandem**: `addons/GuideTandem/`, `tests/GuideTandem/`, `tools/guide-tandem-art/`, `tests/stubs/polestar.lua`, `tests/stubs/quests.lua` | All Rights Reserved, © 2026 DreamScape Visionery, LLC: [addons/GuideTandem/LICENSE](addons/GuideTandem/LICENSE) ([ADR-0121](docs/decisions/ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md)) |
| **Sundry**: `addons/Sundry/`, `tests/Sundry/`, `tools/sundry-art/` | All Rights Reserved, © 2026 DreamScape Visionery, LLC: [addons/Sundry/LICENSE](addons/Sundry/LICENSE) ([ADR-0134](docs/decisions/ADR-0134-the-whole-repository-is-all-rights-reserved.md)) |
| **Lightning Bug**: `addons/!LightningBug/` without `Libs/`, `tests/LightningBug/`, `tools/lightning-bug-art/` | All Rights Reserved, © 2026 DreamScape Visionery, LLC: [its LICENSE](addons/!LightningBug/LICENSE) ([ADR-0114](docs/decisions/ADR-0114-lightning-bug-is-all-rights-reserved.md)) |
| **The Overview pages and store texts**: `tools/overview/`, `docs/store/`, `scripts/overview.ts` | All Rights Reserved, the same terms ([ADR-0128](docs/decisions/ADR-0128-an-overview-page-with-the-mascot.md)) |
| **V2 colors and gradients**: `addons/Lustre/Data/`, `addons/Lustre/Textures/metal/`, `tools/v2-palette/`, `tools/v2-gradients/` | © 2026 Vanish's Vault, under the licenses beside them ([ADR-0024](docs/decisions/ADR-0024-v2-palette-data-keeps-its-own-license.md), [ADR-0033](docs/decisions/ADR-0033-ship-a-sampler-of-the-v2-gradient-packs.md)) |
| **Third-party libraries**: `addons/!LightningBug/Libs/`, `tests/vendor/` | Their own: [docs/THIRD-PARTY.md](docs/THIRD-PARTY.md) |
| **Everything else**: the shared scripts, the other tools and tests, the docs | All Rights Reserved, © 2026 DreamScape Visionery, LLC: [LICENSE](LICENSE) |

You may install and use all four AddOns in the game for free.
