# Overview pages: plan, copy and pictures

Status, 2026-12-28: the pages in the game are built ([ADR-0128](../decisions/ADR-0128-an-overview-page-with-the-mascot.md)) and not tried in the game yet. The store pages have their text and wait for pictures.

## The idea

The mascot presents each AddOn, feature by feature. The game has a tour of the real pages. The stores have the long text and the screenshots:

| Where | What it shows |
| --- | --- |
| In the game | The mascot, the first words, "Start the tour" and the names of the features, where a click opens the page ([ADR-0221](../decisions/ADR-0221-a-tour-instead-of-welcome-pages.md)). No screenshot, no movement |
| CurseForge and Wago | The mascot, the words, a screenshot or clip for each feature, and all of those in the gallery too |

The words are in `tools/overview/overview.json`. `bun run overview:build` writes the page in the game and `docs/store/<AddOn>.md` from it.

| AddOn | Where in the game | Mascot |
| --- | --- | --- |
| Lustre | First of its pages in DaylightUI's options | `mascot-jeweler`: at a workbench, looking at a diamond through an eyepiece |
| Guide Tandem | First of its pages in DaylightUI's options | `mascot-pathfinder`: a dotted path and an arrow rise from his glowing scroll |
| Sundry | First of its pages in DaylightUI's options | `mascot-pouch`: kneels and unpacks a leather pouch full of odd, useful things |
| Lightning Bug | Button "About" in its own window, or `/lbug about` | `mascot-lightning-bugs`: a glowing lightning bug on his hand, more flying round him |

The owner's own poses are in the `vanishs-vault` repository, `apps/web/public/mascot/`. The four here were made with an AI tool from three of them ([README](../../tools/overview/README.md)). `mascot-welcome` was the first choice, but its eyes are brown and the mascot's are blue. Not for the stores: `mascot-macbook` (Apple's logo) and `mascot-footer` (a postal service's emblem on the sleeve). More poses need the owner's OK: the tool costs money.

## What is possible where

| Place | Pictures | Movement |
| --- | --- | --- |
| In the game | Only the mascot | None |
| CurseForge | Yes, also in the gallery | YouTube videos can go in the carousel at the top of the project page. Whether a GIF is accepted: not found |
| Wago | Not found in its developer docs | Not found; look in the project form when the project is made |

- **CurseForge's rule on AI pictures:** a showcase picture made or changed with AI that may misrepresent the AddOn needs a visible disclaimer. So features are shown with real screenshots, and AI art is only for the mascot. Its avatar is 400 by 400 pixels, and not WebP.

Sources: [CurseForge moderation policies](https://support.curseforge.com/support/solutions/articles/9000197279), [CurseForge release notes, January 2025](https://blog.curseforge.com/curseforge-platform-release-notes-january), [CurseForge on project pages](https://blog.curseforge.com/how-to-create-the-best-project-page/), [Wago's developer docs](https://docs.wago.io/).

## The words

Read them in [Lustre](../store/Lustre.md), [Guide Tandem](../store/GuideTandem.md) and [Lightning Bug](../store/LightningBug.md). Before Guide Tandem's page goes on a store, each guide it names must have been tested in the game.

## Pictures and clips to take in the game

Only the owner can take these. Hide chat and names first. Take the pictures after the looks have passed the in-game test.

| AddOn | Pictures | Clips, 5 to 10 seconds |
| --- | --- | --- |
| Lustre | One screen before and after; one window per border style; bars with three 3D looks; an elite with a portrait image | A circle turning; the arrow while walking in a curve; clicking through gradients |
| Guide Tandem | A guide before and after; the Guide tab and the Quests tab; the window that asks which guide you use | Switching tabs; a quest count going up in a fight |
| Lightning Bug | The glowing bug; the window with one error from `/lbug test`; the report | The bug lighting up, a click, the window opening |

Every picture and clip also goes in the gallery.

The screenshots are the ones of the [shot list](welcome-and-overlaps.md#shot-list). `bun scripts/welcome.ts cut` puts each in `tools/overview/pictures/` for the store page. The links there point into this repository: on the store, upload the pictures and use its links.

## What is left

1. The owner reads the pages in the game and says what to change.
2. The owner takes the pictures and clips; we crop and place them.
3. The store pages, when the owner wants to publish.
