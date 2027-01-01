# Third-party code, data and assets

We use common community libraries instead of building our own, and everything else players run is our own work ([ADR-0092](decisions/ADR-0092-use-common-community-libraries.md), which superseded [ADR-0021](decisions/ADR-0021-build-our-own-unless-noted.md)); visual elements stay our own unless a common library offers more ([ADR-0093](decisions/ADR-0093-visual-elements-stay-our-own-unless-a-library-offers-more.md)). This page lists every exception and every file under a license other than the repository's MIT license. Add a row in the same change as the ADR that approves it.

## Noted exceptions (third-party code)

Only Lightning Bug ships third-party code: four common libraries for its broker entry and its minimap button. Each sits in `addons/!LightningBug/Libs/`, unmodified, with its license or a `NOTICE.md` beside it. Linters and formatters skip `Libs/`. Where upstream ships no license file, the `NOTICE.md` says what upstream states. Lustre, Guide Tandem and Sundry ship none.

| What | Where | License | Approved by | Source |
| --- | --- | --- | --- | --- |
| LibStub | `addons/!LightningBug/Libs/LibStub/` | Public domain (`NOTICE.txt` beside it) | [ADR-0021](decisions/ADR-0021-build-our-own-unless-noted.md), [ADR-0100](decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md) | <https://www.wowace.com/projects/libstub> |
| CallbackHandler-1.0, minor 8 (Ace3 Development Team) | `addons/!LightningBug/Libs/CallbackHandler-1.0/` | BSD-style (`LICENSE.txt` beside it) | [ADR-0028](decisions/ADR-0028-embed-libsharedmedia-callbackhandler-and-libdatabroker.md), [ADR-0100](decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md) | <https://www.wowace.com/projects/callbackhandler> |
| LibDataBroker-1.1, minor 4 (tekkub) | `addons/!LightningBug/Libs/LibDataBroker-1.1/` | None stated upstream; embedded by owner decision (`NOTICE.md` beside it) | [ADR-0028](decisions/ADR-0028-embed-libsharedmedia-callbackhandler-and-libdatabroker.md), [ADR-0100](decisions/ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md) | <https://github.com/tekkub/libdatabroker-1-1> |
| LibDBIcon-1.0, v12.1.2, minor 57 (Funkeh; maintainer nebula169): `LibDBIcon-1.0.lua` and `lib.xml` only | `addons/!LightningBug/Libs/LibDBIcon-1.0/` | Disputed: the CurseForge and WowAce project pages say "Ace3 Style BSD"; the release's `.toc` says "All Rights Reserved"; no license file. The owner treats the BSD statement as the one that applies; a release check (`NOTICE.md` beside it) | [ADR-0091](decisions/ADR-0091-embed-libdbicon-for-the-minimap-button.md), [ADR-0102](decisions/ADR-0102-lightning-bug-gets-a-minimap-button.md) | <https://www.curseforge.com/wow/addons/libdbicon-1-0> (file 9278071) |

### For the tests only

These copies are in `tests/vendor/`. The fake DaylightUI of the specs loads them, because the real DaylightUI ships them. No player ever gets them from us.

| What | Where | License | Source |
| --- | --- | --- | --- |
| LibStub | `tests/vendor/LibStub/` | Public domain (`NOTICE.txt` beside it) | <https://www.wowace.com/projects/libstub> |
| CallbackHandler-1.0, minor 8 | `tests/vendor/CallbackHandler-1.0/` | BSD-style (`LICENSE.txt` beside it) | <https://www.wowace.com/projects/callbackhandler> |
| LibSharedMedia-3.0, 3.0-189, minor 12000005 (Elkano) | `tests/vendor/LibSharedMedia-3.0/` | LGPL-2.1, as stated in the file header (`LICENSE.txt` and `NOTICE.md` beside it) | <https://www.curseforge.com/wow/addons/libsharedmedia-3-0> |

## Data under its own license

| What | Where | License | Decided by |
| --- | --- | --- | --- |
| V2 Color Palette: 572 colors, © 2026 Vanish's Vault | `addons/Lustre/Data/` (generated) and `tools/v2-palette/` (source copies and the HEX test fixture) | V2's own license, in `LICENSE.md` beside the data, with a `NOTICE.md`; not the repository's | [ADR-0023](decisions/ADR-0023-colors-from-the-v2-palette-with-themes-from-any-family.md), [ADR-0024](decisions/ADR-0024-v2-palette-data-keeps-its-own-license.md) |
| V2 gradient packs: the 129 of 2,183 gradients that Lustre uses, © Vanish's Vault | `addons/Lustre/Data/Gradients.lua` (generated: gradients and gradient palettes made from them), `addons/Lustre/Data/ArrowColors.lua` (generated: 23 metal and gem colors of the Rare Earth pack, and white), `addons/Lustre/Textures/metal/` (generated: 69 metal and gem faces of the Rare Earth pack, and their colors) and `tools/v2-gradients/` (`picks.json`, `sampler.json` and the license copies) | Each pack's Standard Commercial License, in `LICENSE.<pack>.md` beside the data, with a `NOTICE.md`; not the repository's | [ADR-0033](decisions/ADR-0033-ship-a-sampler-of-the-v2-gradient-packs.md), [ADR-0037](decisions/ADR-0037-keep-the-full-v2-gradient-packs-out-of-the-repository.md) |
| Schools of the players' spells, checked against DaylightAurora 1.2.0, © 2026 Crystilac | `tools/spell-sources/daylight-aurora/` (an unmodified copy), facts from it in `addons/Lustre/CastBar/Schools.lua` | MIT (`LICENSE` beside the copy) | [ADR-0184](decisions/ADR-0184-a-spell-library-for-everyone.md) |
| Cast times and channels of the players' spells, checked against [Talents Forever](https://talentsforever.com) | Facts in `addons/Lustre/CastBar/Schools.lua` | [CC BY 4.0](https://talentsforever.com/terms), credit with a link | [ADR-0184](decisions/ADR-0184-a-spell-library-for-everyone.md) |

The V2 palette and gradient packs are the owner's own products, so they are not exceptions to ADR-0021; they are listed here only because of their licenses.

## Fonts

Lustre ships these files unmodified, each family with its license and a `NOTICE.md` that names the version and the hash. `bun run check:fonts` checks them.

| Font | Where | License | Decided by | Source |
| --- | --- | --- | --- | --- |
| Almendra, Regular and Bold | `addons/Lustre/Fonts/Almendra/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| Atkinson Hyperlegible Mono, Regular and Bold | `addons/Lustre/Fonts/AtkinsonHyperlegibleMono/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/atkinson-hyperlegible-next-mono> |
| Caudex, Regular and Bold | `addons/Lustre/Fonts/Caudex/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| Cinzel, Bold | `addons/Lustre/Fonts/Cinzel/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/NDISCOVER/Cinzel> |
| Exo 2, Regular and Bold | `addons/Lustre/Fonts/Exo2/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/NDISCOVER/Exo-2.0> |
| Fira Code, Regular and Bold | `addons/Lustre/Fonts/FiraCode/` | OFL-1.1 (`LICENSE` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/tonsky/FiraCode> |
| Fondamento, Regular | `addons/Lustre/Fonts/Fondamento/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| IBM Plex Sans Condensed, Regular and Bold | `addons/Lustre/Fonts/IBMPlexSansCondensed/` | OFL-1.1 (`LICENSE.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/IBM/plex> |
| Jost, Regular and Bold | `addons/Lustre/Fonts/Jost/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/Jost> |
| Lexend, Regular | `addons/Lustre/Fonts/Lexend/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/lexend> |
| Metamorphous, Regular | `addons/Lustre/Fonts/Metamorphous/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| Outfit, Regular and Bold | `addons/Lustre/Fonts/Outfit/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/Outfit-Fonts> |
| Overpass, Regular and Bold | `addons/Lustre/Fonts/Overpass/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/RedHatOfficial/Overpass> |
| Oxanium, Bold | `addons/Lustre/Fonts/Oxanium/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/sevmeyer/oxanium> |
| Philosopher, Regular and Bold | `addons/Lustre/Fonts/Philosopher/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/philosopher> |
| Poppins, Regular and Bold | `addons/Lustre/Fonts/Poppins/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| Public Sans, Regular and Bold | `addons/Lustre/Fonts/PublicSans/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/uswds/public-sans> |
| Questrial, Regular | `addons/Lustre/Fonts/Questrial/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/google/fonts> |
| Source Sans 3, Regular and Bold | `addons/Lustre/Fonts/SourceSans3/` | OFL-1.1 (`LICENSE.md` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/adobe-fonts/source-sans> |
| Urbanist, Regular and Bold | `addons/Lustre/Fonts/Urbanist/` | OFL-1.1 (`OFL.txt` beside it) | [ADR-0135](decisions/ADR-0135-lustre-ships-open-licensed-fonts.md) | <https://github.com/googlefonts/Urbanist> |

## Assets

| What | Where | Origin |
| --- | --- | --- |
| Bug, glow ring and AddOn-list icon (PNG), buzz sound (OGG) | `addons/!LightningBug/Media/` | The owner's own `!BugVault` prototype (its scripts are in `tools/lightning-bug-art/`), under Lightning Bug's own license ([ADR-0114](decisions/ADR-0114-lightning-bug-is-all-rights-reserved.md)) |
| 14 of Lustre's 37 bar textures and the light of its six 3D looks | `scripts/bar-textures.ts` and `scripts/bar-lights.ts` (the drawing), `addons/Lustre/Textures/` (PNG) | The owner's own Display Vault AddOn (MIT there), drawn again by our script, under Lustre's own license here ([ADR-0110](decisions/ADR-0110-flat-and-3d-bar-textures.md), [ADR-0116](decisions/ADR-0116-3d-looks-as-light-over-the-bars.md)) |
| Lustre's realistic portrait images (`ornament-*-real.png`, 15 files) | `addons/Lustre/Textures/` | AI-made from our own drawings (`scripts/ornament-textures.ts`), then fitted to them (`tools/lustre-art/`: the originals, the prompts and the fitting); pinned by hash in `scripts/pinned-textures.json` ([ADR-0109](decisions/ADR-0109-borders-and-portraits-get-pages-of-their-own.md)) |
| The Info Bar's realistic looks (`infobar/look-*.blp`, 26 files) | `addons/Lustre/Textures/infobar/` | AI-made from texts of our own, cut into strips (`tools/info-bar-art/`: the originals, the texts and the script), under Lustre's own license; pinned by hash in `tools/info-bar-art/shipped.json` ([ADR-0141](decisions/ADR-0141-realistic-looks-for-the-info-bar.md)) |
| The scenes of Day and Night (`scenes/`, 10 files) | `addons/Lustre/Textures/scenes/` | AI-made from texts of our own, cut and bent by our script (`tools/day-arc-art/`: the originals, the texts and the script), under Lustre's own license; pinned by hash in `tools/day-arc-art/shipped.json` ([ADR-0143](decisions/ADR-0143-day-and-night-is-a-part-of-its-own.md)) |
| The photoreal scenes (`photo/`) | `addons/Lustre/Textures/photo/` | AI-made from texts of our own, cut out by our script (`tools/scene-art/`: the originals, the texts and the script), under Lustre's own license; pinned by hash in `tools/scene-art/shipped.json` ([ADR-0167](decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md)) |
| The creatures of Flights (`flight/gryphon.png`, `flight/windrider.png`) and its landscapes (`flight/land-*.blp`, from the scenes of Day and Night) | `addons/Lustre/Textures/flight/` | AI-made from texts of our own, cut by our script (`tools/flight-art/`: the originals, the texts and the script), under Lustre's own license; pinned by hash in `tools/flight-art/shipped.json` ([ADR-0199](decisions/ADR-0199-flights-with-pictures-and-a-postcard.md)) |
| The painted places of Lustre Postcards (54 files), and its AddOn-list icon, which shows one of them | `addons/LustrePostcards/Textures/`, `addons/LustrePostcards/Media/` | AI-made from texts of our own, cut, lit and softened by our script (`tools/flight-art/`, and `scripts/jewel.ts` for the icon), under the pack's own license; pinned by hash in `tools/flight-art/shipped-pack.json` ([ADR-0199](decisions/ADR-0199-flights-with-pictures-and-a-postcard.md)) |
| AddOn-list icons of Lustre and Guide Tandem (PNG) | `addons/Lustre/Media/`, `addons/GuideTandem/Media/` | AI-made colorless pictures of our own request (`tools/lustre-art/icon/`, `tools/guide-tandem-art/`), tinted by `scripts/jewel.ts`, each under its AddOn's own license ([ADR-0130](decisions/ADR-0130-lustres-icon-is-a-photorealistic-gem.md), [ADR-0131](decisions/ADR-0131-guide-tandems-icon-is-a-photorealistic-arrow.md)) |
| Sundry's AddOn-list icon (PNG) | `addons/Sundry/Media/` | Our own drawing, made by a script (`tools/sundry-art/draw.ts`) and tinted by `scripts/jewel.ts`, under Sundry's own license ([ADR-0134](decisions/ADR-0134-the-whole-repository-is-all-rights-reserved.md)) |
| Lustre's arrows (`arrows/`, 54 files) | `addons/Lustre/Textures/arrows/` | The owner's own Dream Arrows Classic art (confirmed 2026-12-28), as made by `tools/lustre-arrows/`. Ten of them, the cut stones, the settings and the soft spot, are drawn by that script alone ([ADR-0170](decisions/ADR-0170-gems-set-into-the-tilted-arrow.md)); pinned by hash in `scripts/pinned-textures.json` ([ADR-0113](decisions/ADR-0113-arrows-in-lustre.md)). The Lua is new and holds no code of pajminimaparrow, the MIT AddOn the first Dream Arrows began from |

Blizzard's UI source and API docs, used by `bun run api`, are downloaded into `.cache/` and never committed (ADR-0018).
