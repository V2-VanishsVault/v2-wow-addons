# Lustre's packs

Art that a player adds to Lustre as an AddOn of its own. Decision: [ADR-0152](../decisions/ADR-0152-one-optional-pack-for-the-circles-of-the-talent-trees.md). Facts: [note 40](../research/40-media-packs-and-tooltips.md). Built on 2026-12-30, with the changes in [ADR-0161](../decisions/ADR-0161-the-pack-as-built-and-circles-that-follow-the-talents.md). Not out yet.

## What goes where

| Art | Size on disk | Where | Why |
| --- | --- | --- | --- |
| Twelve circles | 1.7 MiB | Lustre | Lustre works alone, saved choices stay |
| Seventeen new circles | about 2.1 MiB | `LustreCircles` | Extra, and can load late |
| 54 painted places of Flights | 13.6 MiB | `LustrePostcards`, built on 2027-01-01 ([flights.md](flights.md)) | Extra, and far above the limit |
| Info Bar looks | 1.65 MiB | Lustre | Below the limit of 2 MiB |
| Fonts | 5.5 MiB | Lustre | Needed at login; their names are saved in DaylightUI's settings |
| Bar textures, borders, rings | 3.9 MiB | Lustre | The same |
| Scenes of Day and Night | 0.8 MiB | Lustre | Small |
| Pictures of the tooltips | 0.6 MiB, planned | Lustre | Small |

If the new looks of the Info Bar pass 2 MiB together with the old ones, only the new ones go into a pack, `LustreInfoBar`.

## The pack

`addons/LustreCircles/`:

| File | What |
| --- | --- |
| `LustreCircles.toc` | `Title: Lustre Circles`, `LoadOnDemand: 1`, `Dependencies: Lustre`, `AllowAddOnTableAccess: 1`, `X-Lustre-Pack: circles`, `X-Lustre-Pack-Api: 1`, and the fields every `.toc` here needs |
| `Core/Version.lua` | As in the other AddOns |
| `Designs.lua` | The list below |
| `Textures/<id>-<art>.png` | The art |
| `Media/icon.png`, `README.md`, `CHANGELOG.md`, `LICENSE` | As in the other AddOns |

`Designs.lua` fills its private table and does nothing else:

| Field | What |
| --- | --- |
| `api` | 1. Raised only when an old Lustre could not draw the list |
| `kind` | `"circles"` |
| `folder` | `Interface\AddOns\LustreCircles\Textures\` |
| `designs` | Entries with the fields of `CircleDesigns.lua`, plus `tree` (1 to 3) |

The format is ours alone in version 1. It is not offered to other authors. That needs a decision of its own, with a promise of support.

## What Lustre does

New file `Packs.lua`, `ns.Packs`:

| Call | What |
| --- | --- |
| `Packs.State("circles")` | One of the states below |
| `Packs.Load("circles")` | Loads it out of combat; in a fight it waits for `PLAYER_REGEN_ENABLED` |
| `Packs.Link("circles")` | The link the box shows |

1. `State` asks `DoesAddOnExist`, `GetAddOnEnableState` and `GetAddOnMetadata(name, "X-Lustre-Pack-Api")`. This loads nothing.
2. `Load` calls `C_AddOns.LoadAddOn`, reads the list with `C_AddOns.GetAddOnLocalTable` and checks each entry: the types, a known class, at most 8 layers and 3 masks, an id that is not taken.
3. A bad entry is left out and reported through `ns.Report`. The rest work.
4. Good entries go behind Lustre's own in `Circles.STYLES`. So the first of a class stays the same, and with it what other players of that class get.
5. `Circles.lua` builds a path from the entry's `folder` when it has one.

It loads at login only when a picked circle is not in Lustre, or when "Follow my talents" needs one. Else it loads when the player opens the circles on the Portraits page.

## What the page shows

A card "More circles" on the Portraits page, below the circles:

| State | Text | Button |
| --- | --- | --- |
| Not installed | "17 more circles, so that every talent tree has its own. They are a separate download: Lustre Circles." | Show link |
| Installed, switched off | "Lustre Circles is installed but switched off." | Switch on |
| Pack too new | "Lustre Circles needs a newer Lustre." | Show link (Lustre's) |
| Pack too old | "This Lustre needs a newer Lustre Circles." | Show link |
| Error | "Lustre Circles could not be loaded." and the game's reason | Try again |
| Loaded | No card. Its circles stand among the others | |

- "Switch on" calls `C_AddOns.EnableAddOn` for this character and then loads it. If the game wants a reload first, the text says so.
- "Show link" opens a small box with the link in an `API.Input`, selected, and "Press Ctrl+C to copy the link, then open it in your browser. Restart the game after you install it." On a Mac it says Command+C. If the player types in it, the link comes back.
- Until the stores have a page, the link is the repository's list of releases.

## A saved choice whose pack is missing

- The id stays in `circles.<Class>.design`. Nothing overwrites it.
- `Circles.Picked` gives the id, `Circles.Shown` the circle that stands in: the first of the class in Lustre. Today an unknown id counts as "none", so this has to change first.
- A line under the example says: "Your circle Glacier is in Lustre Circles, which is not installed. Astral shows until then." The name comes from a short list of ids and labels in `Packs.lua`.
- "None" stays none.

## Build and release

- `scripts/addons.ts`: an entry `LustreCircles`, component `LustreCircles` (letters and digits only, or the publish job refuses the tag), scope `lcircles`, workflow `lustre-circles.yml`, check "LustreCircles CI", and as extra paths `scripts/circles/`, `scripts/pinned-textures.ts` and `scripts/pinned-textures.json`.
- `release-please-config.json` and `.release-please-manifest.json`: a package that starts at 0.0.0.
- `.github/workflows/lustre-circles.yml`, a copy of `lustre.yml`. The owner adds the check to the ruleset by hand.
- `scripts/pinned-textures.ts` gets a set `pack-circles` with its own folder. `scripts/textures.ts` gets a budget for it: 2.5 MiB.
- `scripts/icons.ts` and `tools/overview/overview.json`: an icon and a store page.
- A check: every id in `Packs.lua` is in `Designs.lua`, and none is in `CircleDesigns.lua`.
- The two release on their own. The order is Lustre first, then the pack, because the pack needs the reader.
- On CurseForge and Wago the owner lists Lustre as required on the pack's page, and the pack as optional on Lustre's.

## Players who have Lustre already

Nothing has been released, so only the owner's settings exist. No key changes and no file moves.

## Order

| Step | What | Files |
| --- | --- | --- |
| 1 | Probe of `GetAddOnLocalTable` | A test build only |
| 2 | A missing id is kept and something stands in | `Circles.lua`, `PortraitPage.lua`, `tests/Lustre/circles_spec.lua` |
| 3 | The reader | `Packs.lua`, `Lustre.toc`, `Circles.lua`, `tests/Lustre/packs_spec.lua`, the C_AddOns calls in `tests/stubs/wow.lua` |
| 4 | The card and the link box | `PortraitPage.lua` and its spec |
| 5 | The pack with its first three circles | `addons/LustreCircles/`, `tests/LustreCircles/`, `scripts/`, the workflow |
| 6 | The other fourteen, by class | The pack only |

Steps 2 to 4 are worth shipping only with step 5. The card must not appear before the pack can be downloaded.
