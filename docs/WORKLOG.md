# Work log

A running record of where the work stands, newest first, so a paused session (human or agent) can pick up without losing anything. Decisions are not recorded here: they live in [`decisions/`](decisions/README.md). Findings live in [`research/`](research/README.md).

## 2027-01-01

### Session 12: tooltips in presets, faults from the owner's test

- **Built: presets hold the tooltip settings** ([ADR-0217](decisions/ADR-0217-presets-hold-the-tooltip-look.md)). The owner has to use the old Full preset once and click Save over.
- **Fixed: lights on the Info Bar while it was switched off for the festive decorations.** They hung from the experience bar right above. A lower edge with an Info Bar close below now stays free, for weather too. `InfoBar.OnChange` also tells of a bar that leaves or changes its size.
- **Fixed: a round spell icon stood too far in from a leaning end.** It was placed by the corner of a square. Now it touches the end's border, whatever the shape of the end.
- **Fixed: the Presets example showed the 3D figure only down to its middle.** Its lower half was on the same frame level as the dark disc, which hid it in the game. Our sheet put a model before the disc then, so it looked right there. Now it puts it behind.
- **Fixed: the example ignored "Follow my talents".** The owner's frame had Astral, the circle of their talents, and the preset holds Bulwark. `Circles.Would` now says what the real frame would show.
- **Renamed, as the owner asked:** "Bring in a look" is "Import", "Copy as text" is "Copy export text". A search for the old words still finds them.
- **Built: icons on objects and a gold ! behind quests on tooltips** ([ADR-0218](decisions/ADR-0218-icons-on-objects-and-a-mark-for-quests.md)). The example says that a made-up creature has no 3D figure.
- **Built: War banner, Golden wings and Crystals** in place of Brush stroke, Engraved steel and Constellation, which the owner did not like ([ADR-0219](decisions/ADR-0219-three-photoreal-banners.md)). The ribbon is arched. Sheet: `bun scripts/banner-textures.ts sheet`. Four pictures, about 3 Higgsfield credits.
- **Fixed after a review:** the round spell icon goes by the end it stands at, not by the deeper one. No drop hangs over a whole Info Bar. The Presets example loads Lustre Circles when a look needs it.
- **Read again by two agents:** six findings, all fixed. The worst: the picture for Slash of Combat Text had gone with the old banners. A test now names every picture that Combat Text borrows from them.
- **Fixed: an error at login, "Can't measure restricted regions".** The check for an Info Bar below a frame asked where a nameplate's health bar is, and the game refuses that for everything on a nameplate. The error also stopped the weather or the decorations until the next /reload. `FrameArt.Rect` now asks `IsAnchoringRestricted` first, and nameplates are left out of that check. A refusal that still comes is reported, and no longer stops anything. The owner saw no rain on the frames in real rain; that error is the likely cause, not proven: what `/dui weather` says in rain is still unknown.
- **Built: a tour through the real settings pages in place of the welcome's pages** ([ADR-0221](decisions/ADR-0221-a-tour-instead-of-welcome-pages.md)). One small window asks first. A card beside the options then goes from page to page, and can be left at any point. Lightning Bug has its tour in its own window. The Overview page starts it. No screenshot goes into an AddOn any more. The one-page welcome of ADR-0220, built the same day, is gone. Sheets: `bun scripts/welcome-sheet.ts`.
- **The tour was read again by another agent:** seven findings, all fixed, each of the code faults with a test. The worst: something the player opened by hand threw away what was still due in that login, such as the window for a second new AddOn.
- **Taken out of Sundry: the riding set** ([ADR-0222](decisions/ADR-0222-the-riding-set-leaves-sundry.md)). The owner wants it in a later AddOn for the wardrobe; its design is in [wardrobe-addon.md](plan/wardrobe-addon.md). The page is now called Bags. Rows 912 to 917 are gone.
- **Sundry has a mascot of its own:** he unpacks a leather pouch. One of three results; the owner approved it.
- **All flight pictures painted again, and the four missing ones added** ([ADR-0223](decisions/ADR-0223-flight-pictures-painted-after-looking.md)). The owner found the first ones too inaccurate. We looked at each place from above and painted from our own descriptions, about 51 Higgsfield credits. Read again by four agents: four pictures were painted again for sea or a bridge that is not there, and stale texts were fixed. Zoram'gar was not to be seen at all, and six more camps only in part. Sheets: `bun scripts/flight-window-sheet.ts places` and `joins`.
- New test rows: 1209 to 1240 and 1246 to 1258.
- Next: the owner looks at the 58 flight pictures and says which are off. Then the owner tests rows 1246 to 1258 and 1209 to 1240, then 1142 to 1208, and takes the screenshots for the store pages, from the [shot list](plan/welcome-and-overlaps.md#shot-list).

### Session 11: a banner for achievements, a true example on Presets

- **Built, off at first:** a banner for each challenge the player completes, on the Banners and Scenes page ([ADR-0214](decisions/ADR-0214-a-banner-of-our-own-for-achievements.md), [the plan](plan/lustre.md)). Nothing of it was seen in the game.
- **Read again by two agents:** eight findings, all real and fixed. The worst: a pop-up of the game's that came up under the mouse would have stayed there unseen until the next `/reload`.
- **Not known:** whether Forever has challenges for exploring a whole zone, and what the game calls their group.
- **Built: the example on Presets is the player's own unit frame with the look** ([ADR-0215](decisions/ADR-0215-the-presets-example-is-the-players-own-frame.md)). Looks now also hold the bar textures of single frames and Stack looks. Two reviews: 15 faults, 14 fixed. One in part: a 3D look in the name of one frame's texture is lost, and the page says so.
- The owner has to use the old preset once and click Save over, so that it holds the new settings.
- **Fixed: a line in the owner's chat, again and again: "only Daylight UI's own functions can be hooked, not ApplyStyle".** For snow and garlands on Polestar's window, `FrameArt/Sources.lua` asked DaylightUI for a hook on Polestar's table. DaylightUI refuses tables that are not its own, and we asked again each time. It is now a post-hook of the game's own kind, set once. The test stub refuses such tables too, and no other hook of ours is refused.
- **Built: the new tooltips** ([ADR-0216](decisions/ADR-0216-the-tooltip-look-in-pieces.md), [the plan](plan/lustre-tooltips.md)). Read again by two agents: six findings, five confirmed and fixed. The sixth, a 3D portrait that may stay away on a second hover, is guarded against and needs the game. Sheet: `bun scripts/tooltip-card-sheet.ts`.
- Open: on pages that mix DaylightUI's rows with "Undo the last change", that row may take back an older click than the last change. Found on the Tooltips page, where it is gone. Not checked on the other pages.
- New test rows: 1142 to 1208.
- Next: see session 12.

### Session 10: three fixes from the owner's test

- **Fixed: an error when a shape is picked, and again at each login.** The tip of an incoming heal has a mask of its own and still wears that of its leaning edge when DaylightUI asks for the cut. Our cut at both ends made four masks, and the client allows three. `Shapes.lua` now counts first, and with room for one cuts only the end the heal runs toward. The test stub raises the client's error at a fourth mask.
- The sidebar lists the Overview first, then our pages by name, in Lustre and Sundry ([ADR-0213](decisions/ADR-0213-the-sidebar-lists-our-pages-by-name.md)).
- The owner saw no change on tooltips because DaylightUI's Tooltips module was off. The Tooltips page now says so and has a button that calls DaylightUI's own switch.
- The dot in DaylightUI's sidebar is the switch of a module, not a mark for changed settings. Our pages get none ([ADR-0196](decisions/ADR-0196-our-plugins-follow-daylightuis-conventions.md)).
- New test rows: 1137 to 1141.
- Next: the owner gets the new version, restarts the game and tests rows 1137 to 1141.

### Session 9: presets with a layout, borders on the shapes, the flight paintings

- **Fixed: an error the owner caught when stunned in a fight.** `BorderWidth.lua` compared how many anchors a piece has while the game kept that number secret. Now it waits for the end of the fight. The cast bar read its anchors the same way and is guarded too. A new spec fails with the old code.
- **Built, each read again by a second agent, nothing seen in the game:**
  - Presets: a step for the name and the kind, Full presets with the layout, delete with Undo ([ADR-0210](decisions/ADR-0210-own-presets-can-hold-the-layout.md)). The review fixed 14 faults, several of which could lose or half apply a layout.
  - Lustre's borders, weather and festive art on the end shapes ([ADR-0211](decisions/ADR-0211-our-borders-follow-the-end-shapes-in-pieces.md)). Sheets: `bun scripts/shape-border-sheet.ts`.
  - The pack Lustre Postcards with 54 paintings, 13.6 MiB ([ADR-0212](decisions/ADR-0212-lustre-postcards-as-built.md)). Without it, landscapes show.
  - The Color page's example for nameplate health leans, and the Borders page says when a nameplate border is too thin.
- **Still open: straight ends on the owner's enemy nameplates.** No fault of ours was found. Asked for: what DaylightUI's own nameplate settings say, and whether the ends lean with Daylight Default.
- New test rows: 1095 to 1136. Row 1060 was taken out.
- Next: the owner links the game again (Lustre Postcards is new), restarts it and tests "Newest" in `docs/next-test.md`, rows 1126, 1127 and 1095 to 1099 first.

### Session 8: the owner's first feedback on the new version

- **Probe 1 of the shapes is answered by the owner:** the end became round, so the game shows a new picture on DaylightUI's masks ([plan](plan/unit-shapes.md)). This is the only thing of this session seen in the game.
- **Built and reviewed, nothing committed:**
  - Sundry: a smaller thank-you card with a size slider, 30 messages and a window to edit them ([ADR-0207](decisions/ADR-0207-a-smaller-thank-you-card-and-a-window-for-its-messages.md)).
  - Presets: own looks keep the health, power and cast bar colors, and Reset page removes own looks ([ADR-0208](decisions/ADR-0208-own-looks-keep-the-bar-colors.md)).
  - Shapes: a page, unit frames and cast bars, 176 pictures ([ADR-0209](decisions/ADR-0209-how-the-end-shapes-are-built.md)). They were not in the game before, which is why the owner found none.
  - Tooltips: the example shows six kinds of card and follows the settings.
  - Borders: the example for Nameplates and its tiles were always drawn straight. They now have the ends set in DaylightUI.
- **The reviews fixed nine faults in the AddOns** and made one spec stricter. Last runs: Lustre 2282 and Sundry 244 specs passed. `bun run check` as a whole was not run.
- **Not proven:** why the owner saw straight nameplates. DaylightUI keeps plates of units you cannot attack straight, and at first leans only the right end. We found no fault of ours on enemy plates.
- **Left:** Lustre's border styles, weather and festive art on shaped ends (step 6); the Color page's example for nameplate health is still straight; the Borders page does not say when a nameplate border is too thin for our styles.
- New test rows: 1050 to 1094 in `docs/next-test.md`, with a short list at the top.
- Next: run `bun run check`, commit and push when the owner asks. Then the owner tests "New since this morning" in `docs/next-test.md`, row 1050 first, and answers questions 13 and 14 there. After that, step 6 of the shapes.

## 2026-12-31

### Session 7: the parts of the first release

- **Built, nothing committed or seen in the game:** Presets ([ADR-0187](decisions/ADR-0187-presets-are-lists-of-settings.md)), Tooltips (0188), Combat Text on the player (0189), LustreAPI (0190), Lightning Bug's pages (0191), the pictures of the frame shapes, and Lustre Probe (0192). Two reviews fixed nine faults.
- **Decided by the owner:** the cast bar by school (0182), the name Sundry (0183), LibForeverSpells for after the release (0184) under MIT (0185), and shape and border of the spell icon (0186, not built yet).
- **Sundry is built** with five of its eight helpers ([ADR-0194](decisions/ADR-0194-sundry-as-built.md)). Its review fixed seven faults. Sundry still has to be added to the agents, rules and skills in `.claude/`, which our sandbox does not let us write.
- **Frame ends:** the owner picks the left and the right end on their own ([ADR-0193](decisions/ADR-0193-an-end-for-each-side.md)).
- **The owner ran the quick checks of Lustre Probe:** all ten answered, nothing stands in the way ([research 43](research/43-answers-of-the-probe-addon.md)). Groups 2 to 5 are next.
- **The cast bar by school is built and reviewed** ([plan](plan/cast-schools.md)): 126 spells by name, a decoration for each of eight looks, Fel fire for warlocks. The review fixed six faults. Not seen in the game: rows 928 to 935. Left: its settings are not in `Presets/Rules.lua`, so whole looks do not change it.
- **The owner found the decorations too loud.** All eight are being drawn anew, small and sparse ([ADR-0195](decisions/ADR-0195-quiet-decorations-on-the-cast-bar.md)). We had read the reference's text but not looked at its pictures: look at them first next time.
- **The decorations wind around the bar and become photoreal** (the owner's wishes). Sources: `tools/cast-bar-art/`.
- **DaylightUI's conventions are listed** in [research 44](research/44-daylightui-conventions.md). The owner adopts them ([ADR-0196](decisions/ADR-0196-our-plugins-follow-daylightuis-conventions.md)); being built. The cast bar and portrait pages follow when their other builds are done.
- **Faults the owner found in 3D portraits that step out:** the lower half is missing in the game, and the examples on Portraits and Cast Bar lose the portrait. Being fixed.
- **Shape and border of the spell icon are built** (rows 939 to 943). The portraits that step out are fixed, not yet seen in the game ([ADR-0197](decisions/ADR-0197-how-the-two-halves-of-a-3d-portrait-are-laid.md), rows 936 to 938).
- **Designed, not built:** one window for the welcome, the news and the overlaps ([ADR-0198](decisions/ADR-0198-one-window-for-welcome-news-and-overlaps.md), [plan](plan/welcome-and-overlaps.md)). It waits for the work on DaylightUI's conventions, which changes the same files.
- **Being designed:** the flight journey and the arrival postcard, in `docs/plan/flights.md`.
- Overnight, built and reviewed: the cast bar's photoreal decorations (ADR-0195), DaylightUI's conventions on all pages (ADR-0196), the probe's tab "7 Thanks". The flight mockup is done (ADR-0199).
- Overnight, built and reviewed: Lightning Bug's copy dialog, Performance, CVars and Globals (ADR-0200 to ADR-0202); the review fixed 14 faults. Steps 9 and 11 wait for probes 1, 4 and 6. Looks also hold the cast bar by school, the spell icon, and all of a place's border.
- The nine class pictures for tooltips are drafts on `dist/sheets/tooltip-classes.png`. Nothing went into the AddOn; the owner looks first.
- Overnight, built, joined and reviewed: Ring and Pill (ADR-0203), borders on buff and debuff icons (ADR-0204), the welcome window in four AddOns (ADR-0205; 27 pictures missing, the news empty), Sundry's Thanks for a buff (ADR-0206). Three reviews of all of it together fixed 16 faults, two of them in the window's keyboard and its reload button. Nothing was seen in the game.
- Overnight, built and reviewed: flights, steps 4 to 8 (window, strip, creature, postcard, page). The review fixed ten faults (`/reload` in the air, a level-up at landing, Alt-Z, unlock mode, long names). 54 of 58 places show a landscape. Lustre Probe has the tabs "7 Thanks" and "8 Flight".
- The new test guide: `docs/next-test.md`, rows 839 to 1049.
- The owner asked (2026-12-31): when the running builds are done (cast bar decorations, DaylightUI's conventions, the flight mockup, the probe's Thanks tab), write a new `docs/next-test.md`, run every check, commit, push `feat/day-arc`, and prepare it to be linked into the game. Sundry has no link there yet.
- Next: finish the portrait fixes and the spell icon, run all checks, commit and push. Then the owner tests rows 850 to 943 and sends the report of Lustre Probe.

### Session 6: the owner's message after playing

- **The owner played with the second 13 points** and sent six things. The rest "looks fantastic". What he said, the cause, and what was done:
  - **Day and Night shows the night while it is day:** our own sunset slider was at 18:00. Sun and moon now follow the game's own signal ([ADR-0175](decisions/ADR-0175-day-and-night-follows-the-sky-of-the-game.md), [research 42](research/42-the-day-in-wow-forever.md)).
  - **The Arrows page lists guide AddOns that are not there:** it lists only loaded ones now ([ADR-0176](decisions/ADR-0176-the-arrows-page-lists-only-loaded-guides.md)).
  - **The minimap lies over the scenes:** an invisible frame counted as a window and sent the scene down ([ADR-0177](decisions/ADR-0177-raised-scenes-give-way-only-to-real-windows.md)). The cause is from source, not proven in the game.
  - **The fishing scene gets photoreal animation:** a float, splashes and a leaping trout ([ADR-0180](decisions/ADR-0180-the-lake-has-its-own-float-and-trout.md)).
  - **A larger spell icon on the cast bar** ([ADR-0178](decisions/ADR-0178-a-larger-spell-icon-on-the-cast-bar.md)) and **3D portraits that step out of their frame** ([ADR-0179](decisions/ADR-0179-3d-portraits-that-step-out-of-the-frame.md)).
- **Least certain:** whether the client cuts a 3D model at our frame. The stepping out depends on it.
- **All planned features are in the first release** ([ADR-0181](decisions/ADR-0181-what-the-first-release-holds.md)). Their plans are being written.
- **Pull requests:** number 4, the Info Bar, is merged. Numbers 2 and 3, from Dependabot, failed because it writes "Bump" with a capital. Their titles were corrected and both are merged. The title check lets Dependabot's own titles through, from this branch on. When `main` comes into this branch, set the version in the `$schema` line of `biome.json` to 2.6.12.
- The Release workflow fails on `main` until the release app is set up ([RELEASING.md](RELEASING.md)). That was expected.
- Next: the owner tests rows 839 to 853 ([next-test.md](next-test.md)). We build the features of the first release.

## 2026-12-30

### Session 5: tiles, three Info Bar items, Banners and Scenes

- **Built:** Lightning Bug's tiles ([ADR-0156](decisions/ADR-0156-lightning-bugs-tiles.md)), the Info Bar items Spec ([ADR-0157](decisions/ADR-0157-the-spec-item-and-one-bar-at-a-time.md)), Party XP and Activity ([ADR-0158](decisions/ADR-0158-what-players-share-party-xp-and-activity.md)), and Banners and Scenes ([ADR-0159](decisions/ADR-0159-banners-and-scenes.md)).
- **Fixed:** the Info Bar and DaylightUI's Data bar no longer show together when one is turned on in a fight.
- **Reviewed from three sides:** 26 faults found and fixed. The worst were messages that could still go out after sharing was turned off.
- **Not seen in the game:** rows 742 to 773 in [the test run](agents/in-game-test-run.md). Least certain: how the moving layers of the scenes look, whether Forever has guild news, and whether it tells the XP of group members.
- **Cast Bar page** ([ADR-0160](decisions/ADR-0160-the-cast-bar-page.md), [research 41](research/41-cast-bars-and-quartz.md)): top or bottom between the frames, and what DaylightUI lacks beside Quartz. Nine faults found in the review and fixed. Rows 774 to 785, the last one for a new chat line of Party XP.
- **Built after that:** the pack Lustre Circles with 17 circles and "Follow my talents" ([ADR-0161](decisions/ADR-0161-the-pack-as-built-and-circles-that-follow-the-talents.md)), 14 realistic bar textures ([ADR-0162](decisions/ADR-0162-realistic-gray-bar-textures.md)), weather and festive decorations ([ADR-0163](decisions/ADR-0163-weather-and-festive-decorations-on-one-layer.md)). Two reviews fixed 19 faults. Rows 786 to 804.
- **Least certain:** the scale of the weather's intensity, the calendar's holidays on Forever, the marker talents, and the frame rate with many decorated frames.
- **Open for the owner:** the look of the 17 circles, the bar textures, the weather and the decorations. Party XP shares with the group from the start, while the item is on a bar, and says so once. Which larger Quartz feature comes next, if any ([cast-bar.md](plan/cast-bar.md), "Later").
- **The owner played and sent 13 points.** All are built, and other agents read the changes again. What he said, the cause, and what was done:
  - **Day and Night is no real arch, and its border is not the picked one:** it stood in DaylightUI's rectangular border, which cannot bend. The border is now laid along the curve ([ADR-0164](decisions/ADR-0164-day-and-night-borders-follow-its-shape.md)).
  - **Cursor animations are too large and show slanted rings:** the sliders stopped too early, and the paths were drawn. Now they are smaller, and four looks circle in space ([ADR-0165](decisions/ADR-0165-cursor-looks-that-circle-in-space.md)).
  - **Spec and the stats belong together, with buttons:** one item now. The game's tooltip takes no mouse, so ours keeps it open and lays real buttons on it ([ADR-0166](decisions/ADR-0166-spec-and-character-in-one-item.md)).
  - **Banners turn gray when they play again:** we faded textures that have a gradient. **The scenes do not look real:** our layers lay on flat pictures. Now only frames are faded, and six photoreal scenes are the default ([ADR-0167](decisions/ADR-0167-photoreal-scenes-and-the-gradient-rule.md)).
  - **The lamps do not twinkle:** they were painted lit. **Meters, plugins, the guide and Day and Night have no snow:** we dressed only what DaylightUI tells plugins of. Now lamps go dark, and frames are found by their border ([ADR-0168](decisions/ADR-0168-weather-and-festive-find-frames-by-their-border.md)).
  - **The Cast Bar example does not look like his frames:** it was drawn from colored boxes. DaylightUI draws it now ([ADR-0169](decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md)).
  - **The gem looks stuck on the arrow:** it was a body on top. It now lies in a setting cut into the metal ([ADR-0170](decisions/ADR-0170-gems-set-into-the-tilted-arrow.md)).
  - **Bulwark does not turn:** one turn took twenty minutes. In every circle something bright now goes round in 100 seconds or less ([ADR-0171](decisions/ADR-0171-every-circle-is-seen-to-turn.md)).
  - **Words overlap on the options pages:** they started at a fixed place behind the name. `Kit.SwitchRow` measures the name now, and a spec opens every page at four widths.
  - **Lightning Bug's tiles need the color of their kind** ([ADR-0172](decisions/ADR-0172-lightning-bug-tiles-in-the-color-of-their-kind.md)), and **Polestar's current step gets moving sparks** as an option ([ADR-0173](decisions/ADR-0173-moving-sparks-round-the-current-step.md)).
- **Not proven, because nothing of it was seen in the game:** rows 805 to 837 in [the test run](agents/in-game-test-run.md). Least certain: gaps in the bent borders at some UI scales, the buttons in Spec's tooltip, our art on frames with spell buttons, what the scenes cost in frame rate, and that the gradient was the cause of the gray banners.
- **Left as it is:** DaylightUI's quest list has no snow while its box is off, as it is at first. Single buff buttons stay bare. The moving sparks are off at first.
- **After that round:** the red number of the Lightning Bug item could not be read. Numbers that warn now stand white on a red badge ([ADR-0174](decisions/ADR-0174-a-number-that-warns-stands-on-a-red-badge.md), row 838).

## 2026-12-29

### Session 4: Lightning Bug's colors, and two reviews

- **Lightning Bug's report has colors** for files, line numbers, names and values, and is plain while it is copied ([ADR-0144](decisions/ADR-0144-colors-in-lightning-bugs-report.md)). Not seen in the game: rows 688 and 689 in [the test run](agents/in-game-test-run.md).
- **Two other error viewers read**, and a plan for the next window ([research 37](research/37-other-error-viewers.md), [the plan](plan/lightning-bug.md)). Not started.
- **A new AddOn of small helpers:** the gaps that DaylightUI and its plugins leave, and a proposal ([research 38](research/38-quality-of-life-gaps.md)). Polestar's social switches stay out ([ADR-0145](decisions/ADR-0145-the-helpers-addon-repeats-nothing.md)). Not started, no name yet.
- Next: the owner tests with [the list](next-test.md), which covers the Info Bar, Day and Night and the fonts. Then the realistic gray bar textures.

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

**2026-12-30: the owner's 13 points and the Cursor page.** Everything before counts as tested and decided ([ADR-0154](decisions/ADR-0154-tested-and-decided-up-to-2026-12-30.md)). Each area was built by one agent and read again by another. Nothing of it has been seen in the game; the steps are in [next-test.md](next-test.md).

- **Lightning Bug** (ADR-0144, ADR-0146): colors in the report; heard again for problems known from earlier sessions and for each blocked function; Copy gives a finished report for GitHub, Discord or plain text.
- **Guide Tandem** (ADR-0151): Polestar's target list in our look, a clear mark of the current step, and "Who shows the way". Shortest Path Forever stays.
- **Lustre** (ADR-0147 to ADR-0150, ADR-0155): border width by size, borders on action buttons, Day and Night in the frames' border, sparks, direction and a narrow version of the circles, bars at any edge or free with names, "Prices from", and the Cursor page.
- **Planned only** (ADR-0152, ADR-0153): circles for each talent tree in an optional AddOn, and tooltips with class pictures.

Open for the owner:

- Before a release: the GitHub App, its variable and secret, and the branch rules with "Repository checks", "Lustre CI", "GuideTandem CI" and "LightningBug CI" ([RELEASING.md](RELEASING.md)).

- **Linking the game to this checkout**, because the old links point at the old one. In fish, from the root of the repository:

  ```fish
  set -x WOW_ADDONS "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
  bun run dev:link
  ```

- Next: the owner links the game to this checkout (`bun run dev:link`, above), installs Daylight Polestar, Daylight SPF and Shortest Path Forever again and leaves them and Addon Skins on for the first part of the test, restarts the game, and tests with `docs/lustre-quick-test.md` and `docs/guide-tandem-quick-test.md`.
