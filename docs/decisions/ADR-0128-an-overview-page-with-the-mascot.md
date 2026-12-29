# ADR-0128: An Overview page with the mascot, one text for the game and the stores

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (the pages, the mascot, the landing-page style, only the mascot as a picture in the game, the same text for the stores), agent (how, the poses, where it stands; reversible)
- **Related:** [ADR-0105](ADR-0105-lightning-bugs-window-takes-daylightuis-look.md), [ADR-0111](ADR-0111-lustre-is-all-rights-reserved.md), [plan](../plan/overview-pages.md)

## Context

The owner wants a fun Overview page in Lustre, Guide Tandem and Lightning Bug. Their mascot, a ninja, presents what the AddOn does, feature by feature, like a product's landing page. CurseForge and Wago get the same text, with pictures and clips of the results. In the game the owner expects a much quieter page: the mascot is most likely its only picture.

## Decision

- **One text.** `tools/overview/overview.json` holds the words. `bun scripts/overview.ts build` writes each AddOn's `Overview.lua` and `docs/store/<component>.md`. `bun run check:overview` fails when one is stale.
- **In the game: the mascot and words, nothing else.** No live examples and no movement. He stands at the left, the words beside him, or below him on a narrow page.
- **Lustre and Guide Tandem:** the first page in DaylightUI's options, before the pages with settings. Page ids stay as they were, so links to them still work.
- **Lightning Bug:** a button "About" at the top of its own window, and `/lbug about`. The owner chose "About" there: it fits a window better than "Overview". The window always opens on the errors. It works with and without DaylightUI.
- **On the stores:** a feature also shows its picture, once that file is in `tools/overview/pictures/`.
- **The art** is the owner's mascot, always with blue eyes. The owner asked for three new poses, made with an AI tool from the owner's own: in Lustre a jeweler looks at a diamond through an eyepiece, in Guide Tandem a dotted path and an arrow rise from his scroll, in Lightning Bug he holds a glowing lightning bug with more flying round him. The three pictures are in `tools/overview/art/`. The game gets a square PNG of 512 texels, in `Media/`, so outside the budget of Lustre's textures.
- An error in `Overview.lua` never takes the rest away: without that file the pages with settings and the error window work as before.

## Consequences

- A change of the text is one edit and one command.
- Each of the three downloads grows by about 0.2 MB. The game loads the picture only when the page or window is built.
- The drawing code is copied into each AddOn by the script, because each AddOn must work alone.
- `bun scripts/overview.ts mascot` needs ImageMagick. It runs only when the art changes.

## Alternatives considered

- **Pictures and live examples in the game too.** The owner does not want them there. The other pages already show each look live.
- **Lightning Bug's page in DaylightUI's options.** Lightning Bug also works without DaylightUI.
- **The text written by hand in three places.** It would drift apart.
