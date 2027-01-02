# Welcome, news and overlaps

One small window of ours with three uses: a welcome the first time an AddOn loads, the news after an update, and a question when another AddOn does the same work. Owner's wishes of 2026-12-31. **Status on 2027-01-01: built in all four AddOns, not seen in the game.** What differs from this plan is in [ADR-0205](../decisions/ADR-0205-the-welcome-window-as-built.md). The text below was written before the build: `Ask.lua` of Guide Tandem is gone. The 27 pictures are missing and the news is empty.

How to read it: what has no mark was read in code, ours or that of the installed AddOns. **[guess]** was not read. **[test]** was read, but only the game can prove it. Game functions were looked up with `bun run api` (build 1.60.1.71427).

**The welcome is a tour now ([ADR-0221](../decisions/ADR-0221-a-tour-instead-of-welcome-pages.md)).** A small window asks whether the player wants one, and a card then goes from settings page to settings page. So the pages of the welcome below were not kept, and no picture goes into an AddOn. The sentences live on in `tools/overview/overview.json` under `welcome.stops`. The parts on the news, the overlaps, the shared window and the saved tables still hold, and the shot list is for the store pages.

## What the owner decided

- A welcome in pages with two or three features each. The player can step through or leave at any time.
- Updates use the same window for what is new.
- A question about overlapping features, in our own style.
- A button or a switch beside each feature. The window stays closed for small fixes.
- **Pictures only in the welcome.** They rarely change. The news has words and buttons, and no picture files of its own, so that the AddOns do not grow with each release.

## The short version

| Question | Answer |
| --- | --- |
| Whose window? | Ours, for all four AddOns. Not DaylightUI's `AddInstaller` |
| How do four AddOns share one window? | Each ships the same file. LibStub, which is already there, picks the newest copy. No new global |
| How often? | The welcome once for the account. The news once for each release that has some |
| Does leaving count as seen? | Yes, for all welcomes and news that were waiting. One line in chat names what was not reached. A reload or logout in the middle does not count: it goes on at the same page |
| Overlaps | One last page for all AddOns. It opens by itself once for each overlap, then only a line in chat. Nothing changes before the click |
| Pictures | None in the AddOns. One for each feature of a store page |

### Where this differs from the first idea, and why

1. **Not every overlap becomes a question.** DaylightUI's own cursor ring and Data bar are already held off while ours run, and come back by themselves (ADR-0155, ADR-0157). A question would only add a click.
2. **No question whose best answer changes nothing.** Daylight Threat Plates, Waybound and BigWigs get a line on our settings page.
3. **Ours is not always picked in advance.** It is for something just turned on. For the rest the pick is what runs now, and ours is marked "suggested". Else one quick click would turn off what the player chose long ago.
4. **No live pieces in the window at first.** The switch shows the real thing on the screen behind the window, or a line says when it will be seen.

## Why not DaylightUI's setup guide

`me.AddInstaller` gives pages, Back and Next for free. It does not fit here:

- It dims the whole screen and takes the mouse, so a feature that was just turned on cannot be seen well or tried.
- X leaves only the current plugin. Three plugins mean three logins to get rid of it.
- It does not show if the player closed DaylightUI's own guide unfinished.
- Lightning Bug must work without DaylightUI.
- There is no way to add the overlap question with our safe reload.

The cost: we build the window ourselves, and a controller cannot step through it at first.

## What the player sees

### The window

720 wide and 560 high, in the game's units. The screen is at least 768 units high, so it fits. It stands in the middle, can be dragged by its head, and does not dim the screen. The game stays usable around it.

| Part | What is there |
| --- | --- |
| Head | The AddOn's icon and name, the page's title, and an X |
| Body | The pages below |
| Foot | "2 of 14", counted over all chapters, then Back and Next. On the last page Next reads Done |
| Foot of the news | Also, at the left of every page: the switch "Show what's new after updates" |
| Foot of the overlaps | Only Back, "Not now" and the button that applies. No Next and no Done, so nobody takes a pick for a saved answer |

- **Escape** does the same as X. All other keys go to the game.
- **Several AddOns are new:** they come as chapters, one after the other, in the order Lustre, Guide Tandem, Sundry, Lightning Bug. The foot has one more button: "Skip to Sundry".
- **The cover lists its pages,** and a click goes to one. Nobody has to step through all.
- **X closes all chapters,** and all count as seen. Chat names each one that was not reached, with its command: "Not seen yet: Lightning Bug (/lbug welcome)." Overlaps that were not shown yet are not lost: they come at the next login.
- **A button opens a settings page:** our window hides, because it would lie over the options. It comes back on the same page when the options close.
- **A fight starts:** the window hides, and comes back once. After a second fight it stays away, with one line in chat, and goes on at that page at the next login.

### A feature on a page

At the left its picture, 256 x 128. At the right its title, one sentence, and one control: a switch, or the button "Open settings".

- A switch acts at once. Under it stands a line when the result is not to be seen at once, such as "You will see it at your next cast." The tables below have these lines as "Note".
- Weather and Festive also play their preview of 20 seconds (`Weather.Preview`, `Festive.Preview`). It plays today's holiday, or Winter Veil when there is none.
- Festive: "on" is every value but `"never"`. Off and on again in the window keeps a holiday the player had picked.
- A switch whose feature cannot run now is not shown. The reason stands there instead, with "Open settings". Example: combat text while DaylightUI's own is off.
- **A missing picture leaves no hole:** the words take the whole width. The generated file names only pictures that exist, so the game never looks for one that is not there.

### The first login, step by step

1. The loading screen goes. We wait for a quiet moment (see "When it shows").
2. For each new AddOn its cover, then its feature pages.
3. Only if more than one guide runs and none is picked: "Which guide do you use?". It stands before the overlaps, because its answer decides which parts of Addon Skins matter.
4. Only if it is needed, last, for all AddOns together: "Overlaps with other AddOns".
5. Done. If an answer needs a reload, the button says so, and that click does it.

### After an update

The same window with the title "New in Lustre 0.3". Up to three features on a page, newest release first, **without pictures**. Each has a switch or "Open settings", where the page shows a live example. Releases the player skipped are shown together, four pages at most. Then a line names the release notes for the rest.

Each entry is marked "New" or "Changed". Changed ones come first in their release, and say how to get the old way back if there is one.

### Opening it again

| Where | What |
| --- | --- |
| The Overview page of Lustre, Guide Tandem and Sundry | Buttons "Welcome", "What's new" and "Overlaps with other AddOns", and the switch for the news |
| `/dui lustre welcome`, also `news` and `overlaps`; the same after `/dui tandem` and `/dui sundry` | That AddOn's welcome or news, or the one overlaps page |
| Lightning Bug | Buttons on About, the switch on Settings, and `/lbug welcome`, `/lbug news` and `/lbug overlaps` |

These words need no new command: ours exist, and DaylightUI hands them the rest of the line. `/dui welcome` is DaylightUI's own, and `/dui overlaps` belongs to Glowey's plugins.

## All pages of the first welcome

Final words, for the owner to change. Titles have four words at most, and each feature has one sentence.

### Lustre: 7 pages

#### Lustre, page 1, cover

Mascot: the jeweler.

> **Give your DaylightUI some shine.**
> 15 features on 5 pages. Almost everything is off until you turn it on. Close this whenever you like. Type /dui lustre welcome to see it again.

#### Lustre, page 2, Looks and colors

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| Presets | Ten complete looks change colors, bars, borders and portraits with one click. | Open `Lustre.presets` | `lustre-presets` |
| Gradients | Put one of 30 gradients on DaylightUI's main color, your borders and your bars. | Open `Lustre.main` | `lustre-gradients` |
| Bar textures | Pick one of 51 textures for your bars, and add a 3D look such as Glass or Tube. | Open `Lustre.textures` | `lustre-bars` |

#### Lustre, page 3, Frames

| Title | Sentence | Control | Picture | Note |
| --- | --- | --- | --- | --- |
| Borders | Six border styles, with a separate choice for windows, frames, nameplates, action buttons and the minimap. | Open `Lustre.borders` | `lustre-borders` | - |
| Portraits | Put a ring, a picture or a turning circle round your portrait. | Open `Lustre.portraits` | `lustre-portraits` | - |
| Tooltip pictures | The tooltip of a player shows the class, and that of an elite shows a dragon. | Switch `tooltips.on` | `lustre-tooltips` | Point at a player or an elite to see it. |

#### Lustre, page 4, Bars and numbers

| Title | Sentence | Control | Picture | Note |
| --- | --- | --- | --- | --- |
| Info Bar | Up to four bars show your gold, bags, durability, the time and more. | Switch `infoBar.on` | `lustre-info-bar` | It takes the place of DaylightUI's Data bar. Turn it off and that bar comes back. |
| Cast bar | Your cast bar takes the color of the spell's school, with small decorations. | Switch `castSchool.on` | `lustre-cast-bar` | You will see it at your next cast. |
| Combat text | The numbers of hits on you get an icon, and critical hits get an animation. | Switch `combatText.you.on` | `lustre-combat-text` | You will see it in your next fight. |

#### Lustre, page 5, Finding your way

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| Cursor | A small light circles the mouse pointer, so you find it again. | Switch `cursor.around.on` | `lustre-cursor` |
| Arrows | Your arrow on the map and the arrow of your guide get a shape, a metal and a gem. | Open `Lustre.arrows` | `lustre-arrows` |
| Day and Night | Sun and moon cross a small sky, at the same time as in the game. | Switch `dayArc.on` | `lustre-day-and-night` |

#### Lustre, pages 6 and 7, On the road, Weather and holidays

| Title | Sentence | Control | Picture | Note |
| --- | --- | --- | --- | --- |
| Flights | Pictures of the places you fly over pass by in a small window while you travel. | Switch `flights.look`: `"standard"` or `"daylight"` | `lustre-flights` | You will see it on your next flight. |
| Banners and scenes | Realistic scenes play while you fish, craft or sit at a campfire, and banners can have new styles. | Open `Lustre.banners` | `lustre-scenes` | The scenes are on from the start. |
| Weather | When it snows or rains outside, it also does on your frames. | Switch `weather.on` | `lustre-weather` | After the preview you will see it when it rains or snows. |
| Festive decorations | Garlands and lights hang on your frames during eight holidays. | Switch `festive.mode`: `"real"` or `"never"` | `lustre-festive` | After the preview you will see them during the next holiday. |

### Guide Tandem: 3 pages

#### Guide Tandem, page 1, cover

Mascot: the pathfinder.

> **Your guide and your quests, side by side.**
> 4 features on 2 pages. Type /dui tandem welcome to see this again.

Without a guide AddOn only this cover shows, with one more line: "No guide AddOn is running. Turn on Polestar, RestedXP, Guidelime, Zygor Guides or Azeroth Pilot Reloaded in the AddOn list." The other pages come by themselves at the first login with a guide.

#### Guide Tandem, page 2, One window

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| Two tabs | Your guide is on one tab, and your quest list is on the other. | Switch `dock` (on at the start) | `tandem-tabs` |
| The same look | The guide's window takes the colors, font and border of DaylightUI. | Open `GuideTandem.main` | `tandem-look` |

#### Guide Tandem, page 3, Your guide

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| Five guides | It works with Polestar, RestedXP, Guidelime, Zygor Guides and Azeroth Pilot Reloaded, one at a time. | Open `GuideTandem.main` | `tandem-guides` |
| In a fight | Your guide and your quest counts go on, and the tabs are locked until the fight is over. | None | `tandem-fight` |

Until a guide is tested in the game, its name carries "not tested yet" on the settings page and in the question which guide, as now.

### Sundry: 4 pages

#### Sundry, page 1, cover

Mascot: he unpacks a small leather bag.

> **Small things that should just work.**
> 5 helpers on 2 pages. Each one is off until you turn it on. Type /dui sundry welcome to see this again.

#### Sundry, page 2, Bags

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| Macros that keep up | Macros for food, drink, potions and bandages always use the best you carry. | Open `Sundry.bags` | `sundry-macros` |

It needs something from the player first, a place on the action bar. So it has a button and no switch.

#### Sundry, pages 3 and 4, People you meet, Worth keeping

| Title | Sentence | Control | Picture | Note |
| --- | --- | --- | --- | --- |
| Thanks for a buff | A small card shows who gave you a buff, and you thank them with an emote, a whisper or a buff back. | Open `Sundry.players` | `sundry-thanks` | - |
| Invite by whisper | A friend or guild member who whispers you "inv" is invited to your group. | Switch | `sundry-invite` | It answers the next whisper. |
| Trade log | Your last 200 trades stay in a list on your computer. | Switch | `sundry-trades` | Your next trade is the first in the list. |
| Level pictures | The game takes a screenshot each time you gain a level. | Switch | `sundry-level` | The next one comes with your next level. |

The three helpers that wait for a probe are not named, as Sundry's rules say.

### Lightning Bug: 2 pages

#### Lightning Bug, page 1, cover

Mascot: with the lightning bugs.

> **Catch the bug. Keep playing.**
> A small bug lights up when an AddOn breaks. Type /lbug welcome to see this again.

While BugGrabber or another AddOn blocks it, the second line is: "It cannot catch errors yet, because BugGrabber does that work now." If we can turn that one off, then also: "The last page asks which one you want."

#### Lightning Bug, page 2, When something breaks

| Title | Sentence | Control | Picture |
| --- | --- | --- | --- |
| The bug button | It lights up when an AddOn has an error, and waits until you click it. | Button "Try it": what `/lbug test` does | `lbug-button` |
| What went wrong | The window says which AddOn has the error and what it means. | Button "Open": its own window. Ours makes room, and comes back when that closes | `lbug-window` |
| A report to send | One click selects a report for the author, without your character and realm names. | None | `lbug-report` |

"Try it" is hidden while it is blocked, because a test cannot arrive then. Without DaylightUI the window has the plain look of Lightning Bug's own window.

## Overlaps

### The page

Rows stand under the name of the other AddOn. With two or more rows it has one button above them: "Use Lustre for all of these".

```text
Daylight Fishing
  Fishing scene                                      now: Daylight Fishing
  Daylight Fishing hides the water picture, and Lustre's scene is drawn there.
  ( Lustre, suggested )  ( Daylight Fishing )
  Lustre's scene stays hidden.

[ Back ]                                  [ Not now ]  [ Keep it this way ]
```

The last line of a row belongs to the picked side, and changes with it. The button counts what differs from now: "Keep it this way", "Change 2", or "Change 2 and reload".

### The rules

1. Only features of ours that are on are asked about, or that the player has just turned on in this window.
2. **Picked in advance is what runs now,** and ours is marked "suggested". Ours is picked only for a feature just turned on, or when our AddOn is new in this login. Rule 5 has the one exception. Nothing changes before the click.
3. What a side does stands under the row, before the click. That includes how far it goes: this character, all characters that share these DaylightUI settings, or all characters.
4. **The window opens by itself once for each overlap,** for the whole account. After "Not now", X or Escape on this page there is one line in chat at each login, never after a `/reload`, until the player answers. This changes ADR-0124, which asks at every login.
5. **Another character** with an open row gets only that line in chat. The row then says "On your other characters: Lustre", and that side is picked.
6. Two tests for each row. `Due`: both act now. It decides whether to ask. `Present`: the other AddOn is installed, and it runs or we turned it off. It decides what the page lists, so an answered row stays and can be changed.
7. An answer is forgotten only when the other AddOn is no longer installed. If the player turns the other one on again after "ours", the row is open again, with the line in chat.
8. `Due` needs a value that **is** true. `API.GetSetting` gives nil when a module is off or a name has changed, and nil is not "on".
9. After the click each change is read back. That proves that it is saved, not that it works: where there is a hold or an AddOn's state to look at, we look at that too.
10. If one change fails, its row says what to do by hand, and that click does not reload. If other changes need a reload, the button then reads "Reload for the rest".
11. We save the old value of each setting we change. Picking "theirs" later writes only those back, unless the player has changed them since.
12. If we cannot switch the other one off, the row has no choice. It says where the switch is, and has the button "Understood". That counts as an answer.

A feature turned on later, on its own settings page, brings the question after the options are closed. That page has only the rows that are new.

**How we write:** with `me.SetSetting`, DaylightUI's public call. It checks the value and says why it refuses ("locked", "hidden", "no row" and others). All settings in the table have a row, and none of those rows asks for a reload itself. Only Addon Skins has no rows, so there `DUI:Set` stays (ADR-0124). Lustre's `CLAUDE.md` allows writes only in two files (ADR-0106, ADR-0109), so the new ADR must add `Welcome/Overlaps.lua` by name.

### In the first release

| Our feature | Other AddOn | When it is due | What "ours" does | Theirs |
| --- | --- | --- | --- | --- |
| Fishing scene | DaylightFishing | A scene setting of ours is in use, `Scenes.Works()`, the other's `hideWater` is true, and `QoL.fishScene` is true or held. Our scenes are on from the start, so the window asks only after the player changed one or has fished with both | `hideWater` off, for these DaylightUI settings [test] | Lustre's scene stays hidden |
| Level-up banner | DaylightAurora | Our style is not `"daylight"`, `Banners.Works`, Presence is `enabled` with `presenceLevelUp` on, and `Banners.HeldBy("level")` names a plugin | `presenceLevelUp` off [test] | Lustre's banner stays hidden |
| New zone banner | DaylightAurora | The same with `presenceZoneChange` and `presenceSubzoneChange`: with both on it holds the zone banner (`HeldBy("zone")`). With one on and `QoL.zoneTitle` true, both AddOns show a banner | Those of `presenceZoneChange` and `presenceSubzoneChange` that are on go off [test] | Lustre's banner stays hidden, or both show |
| Tooltip pictures | DaylightAurora | `tooltips.on`, `Tooltips.Status()` is `"aurora"`, and `tooltipEnabled` is true | `tooltipEnabled` off. Aurora then turns DaylightUI's tooltip on again, if it was Aurora that turned it off. We check its state before the reload. Reload in both directions [test] | No pictures |
| Guide Tandem's work | DaylightPolestar, DaylightSPF, ZygorForgeSkin, XpieUI_Zygor, KstyleUI_Skins, and three switches of DaylightAddonSkins | As today (`Core/Rivals.lua`) | As today: off for this character, or only the switch, then a reload | Guide Tandem stays away, for this character |
| Catching errors | BugGrabber, BugSack | `Replace.CanFix()` | As `/lbug replace`: both off for all characters, then a reload | Lightning Bug catches no Lua errors |

- **Why the holds matter:** Daylight Fishing and Aurora hold DaylightUI's own switch at false while they work. Without a look at who holds it, that reads like the player's choice. False and held by nobody is the player's choice, and then there is no row.
- **The hold goes away in some places,** such as dungeons. So a `Due` that turns false never deletes an answer.
- **The tooltip row says** that our pictures need DaylightUI's tooltip style "Rich".
- Aurora shows its own box about a reload when its tooltip is turned off. Our button reloads in the same click, so the box should only flash [test].
- **After "BugGrabber"** Lightning Bug writes no line in chat at login and shows no warning mark. Its Settings page keeps the sentence. In a login where the window will ask, there is no line either.

### Stays as it is

| Overlap | Why there is no question |
| --- | --- |
| DaylightUI's cursor ring, DaylightUI's Data bar | `me.Override` holds them off while ours run, unsaved. The page says so, and the welcome says it for the Data bar |
| DaylightThreatPlates on nameplates with our gradient | Its colors warn in a fight, and ours show otherwise [test]. So the best answer changes nothing. A line on the Color page names its two switches, "Color health bars" and "Color its health bar too" |
| Waybound_Map and our arrow on the world map | We cannot switch it, and that our arrow is unseen there is a **[guess]**. After a look in the game: a line on the Arrows page with `/wbmap blizz` |
| EUI-RestedXP and FUI-RestedXP | Lustre's arrow steps aside by itself |
| AddOns that replace a part of DaylightUI, such as Bartender4 or Plater | DaylightUI asks about them itself |
| PrettyTooltip | The Tooltips page names it. We do not know what else must be turned on again |

**One fault to fix on the way:** Sundry says "BigWigs can do this too" whenever BigWigs runs. Its word lists are empty at first, so the line is usually wrong. It should show only when a list has words. Reading them through BigWigs's own table is a **[guess]**. If that fails, the line goes.

### Left out of the first release

- **AddOns that are not installed here,** because we know neither their folder names nor their switches: Titan Panel, XIV_Databar, ChocolateBar, Forever Data Bar, Iko, Tessera, Quartz and its kin, Mage Castbar Recolor, MikScrollingBattleText, Skycoat, Big Debuffs, Naowh Forever, Leatrix Plus's invite, Polestar Tracker Dock. Each needs its download read first.
- **Slash commands, keys and moved frames,** which Glowey's check also looks for. Ours share no command with an installed AddOn, and set no keys. Watching frames costs the most and our overlaps are mostly looks.

## Guide Tandem's question moves in

ADR-0124 stays true. Only the window changes: `Ask.lua` becomes part of the shared one. Everything in this list needs a spec before `Ask.lua` is deleted:

- One row for all plugins in the way, not one for each. The owner asked for that. It fails or works as one.
- Until the player answers, Guide Tandem does nothing on those windows. That starts at login and does not wait for the window.
- It names each plugin and what it changes, and says what goes off and for whom before the click.
- Addon Skins is never turned off as a whole, and the row says that its switch counts for the whole profile.
- No "ours" without `DUI:Set` or without the character's GUID. Then the row says what to turn off and where.
- The change is read back. If one is still on, that click does not reload.
- The answer stays in `GuideTandemCharDB.theirs`, so nobody is asked twice after the update.
- "Not now" prints its line in chat. **Changed:** the next login only prints it again (rule 4).
- The button "Use Guide Tandem instead" on the page still opens the question, and in a fight after it.
- A part of Addon Skins is asked about once its guide is the one in use.
- **Changed:** the question which guide comes first. So one window and one reload are enough for a player with two guides and Addon Skins.
- The reload key: secure, seen by nobody, there only while the mouse is on our button, and gone before a fight locks it.

## When it shows

The order at a login, by seconds after it:

| Seconds | Who |
| --- | --- |
| 1 | DaylightUI's setup guide, or those of plugins |
| 2 | DaylightUI's What's new and its tour question, Daylight Autoloot's news |
| 3 | DaylightUI's question about overlaps |
| 3.8 | Daylight Autoloot's overlaps |
| 4 to 12 | Glowey's plugins |
| **5, or 14 with Glowey's** | **Ours.** Counted from the end of the loading screen |

- The global table `DaylightGuides` tells us that one of Glowey's plugins runs. We only read it, as `Ask.lua` does now.
- **A quiet moment:** we look once a second, and only while something is due. We do not show in a fight, behind a loading screen, in a dungeon or other instance, to a dead player, to one who has moved in the last three seconds (a flight path is fine), or while a vendor, quest, mail or bank window is open. After ten minutes without such a moment it waits for the next login.
- **Windows of others:** not while DaylightUI's setup or options are open, or a window on the list in `Ask.lua` is up, and not before six seconds have passed without one. DaylightUI looks again only every five seconds after its setup guide. The list also needs `DaylightAutolootGearPopup` and `DaylightAutolootGearSourceDialog`.
- Glowey's note and Autoloot's box can come later than the table says, because they try again. If one opens while ours is up, ours hides and comes back after it, on the same page.
- **One window for each login.** In it: welcomes, then news, then the questions.
- **If another AddOn already asked about overlaps in this login,** ours shows no questions. They wait for the next real login. A welcome or the news may still show.
- **After that check** nothing runs but one listener, `me.On("SettingChanged")`, for a feature turned on later. Only when a row has become due do we look whether the options are closed: DaylightUI has no event for that. Lightning Bug alone needs no listener.

## How the AddOns share one window

Each AddOn is released on its own and must work alone. So each ships the same file, and at login one copy has to lead. That is what **LibStub** is for: the common registry of AddOn libraries. DaylightUI ships it, so Lustre, Guide Tandem and Sundry always have it. Lightning Bug ships its own.

1. Each AddOn's `Welcome/Window.lua` calls `LibStub:NewLibrary("V2Welcome-1.0", number)`. An older copy than the one that is there stops at once. A newer one takes over the same table, with the offers made so far.
2. Each AddOn's `Welcome/Offer.lua` gets the leading copy with `LibStub("V2Welcome-1.0")` and gives its offer: its words, its switches, its overlaps, its saved table, and the full path of each picture in its own folder.
3. After the login the newest copy has all offers and makes one window.

- **No new global.** `LibStub` exists already. A spec checks that the file adds none.
- **The offer has a version,** apart from the library's number. A newer window must read every older offer. A spec keeps an offer of version 1 as it was first released, and never changes it.
- **After the window was made no copy takes over.** The file looks for the frame on the library's table **before** it calls `NewLibrary`, because the call itself raises the number. All our files load before the login, so this only guards against surprises.
- **The number rises by itself:** the build script raises it when the text of the file changes, and the check fails when they do not match.
- **Errors** (ADR-0117): each function of an offer runs through that AddOn's own `ns.Try`, or `Capture.Try` in Lightning Bug. An error in one chapter skips it, and the others still show.
- **The look comes with the offer:** each brings a kit that makes texts, buttons, switches and the frame, and the window calls nothing else. Our three plugins build theirs on DaylightUI's `API`. Lightning Bug brings `Look.Kit`, with or without DaylightUI: it also works with an older DaylightUI, where our plugins stay quiet (they need API 1.32 or 1.33, it needs 1.18). So only its `Look.lua` calls DaylightUI, as ADR-0105 says.

This is not for other authors. No document promises it.

## Files

### In the repository

| File | What it is |
| --- | --- |
| `tools/overview/overview.json` | Gets a part `welcome` for each AddOn, with the pages above. Its `features` also get Lustre's seven missing ones, for the Overview and the stores |
| `tools/overview/news.json` | New. All news, one list for each AddOn |
| `tools/overview/Welcome.lua` | New. The shared window, written by hand once |
| `tools/overview/pictures/` | The cut pictures, 1024 x 512 PNG. The store pages use them too |
| `tools/overview/pictures.json` | New. Where each picture was cut, what was made unreadable, the hashes, and who looked for names |
| `tools/overview/raw/` | New, in `.gitignore`. The whole screenshots stay on the owner's computer, because the repository is public |
| `scripts/welcome.ts` | New. `build`, `check`, `check --release <AddOn>`, `cut` |

### In each AddOn

| File | Made by |
| --- | --- |
| `Welcome/Window.lua` | `bun scripts/welcome.ts build`. The same bytes in all four |
| `Welcome/Words.lua` | The same command. Pages, news and the names of the pictures that exist |
| `Welcome/Offer.lua` | Hand. What a switch does, when it cannot, which page opens, whether the player is an old one |
| `Welcome/Overlaps.lua` | Hand. Lustre only. Guide Tandem's are in `Core/Rivals.lua`, Lightning Bug's in `Replace.lua` |
| `Media/welcome/<picture>.blp` | `bun scripts/welcome.ts cut` |

They load last, after the pages. An error in them never takes a feature away.

## Data formats

The welcome in `overview.json`:

```json
"welcome": {
  "cover": "15 features on 5 pages. Almost everything is off until you turn it on.",
  "pages": [
    {
      "title": "Frames",
      "features": [
        {
          "id": "tooltips",
          "title": "Tooltip pictures",
          "text": "The tooltip of a player shows the class, and that of an elite shows a dragon.",
          "picture": "lustre-tooltips",
          "page": "Lustre.tooltips",
          "switch": { "key": "tooltips.on", "on": true, "off": false },
          "note": "Point at a player or an elite to see it."
        }
      ]
    }
  ]
}
```

The news. `kind` is `"new"` or `"changed"`, and `switch` and `note` may be there as in the welcome. `number` is a whole number that only goes up. It decides what was seen, because the version stays 0.0.0 in the owner's linked copy:

```json
{
  "Lustre": [
    {
      "number": 1,
      "version": "0.2.0",
      "features": [{ "kind": "new", "title": "Frame ends", "text": "Each end of a frame can have a shape of its own.", "page": "Lustre.borders" }]
    },
    { "version": "0.3.0", "quiet": "Only a new choice in one menu." }
  ]
}
```

An overlap in Lua:

```lua
{
    id = "fishing:DaylightFishing", -- never changes once shipped
    feature = "Fishing scene",
    rival = "Daylight Fishing",
    why = "Daylight Fishing hides the water picture, and Lustre's scene is drawn there.",
    Present = function() end, -- true while the page lists it
    Due = function() end, -- true while both act
    Ask = function() end, -- optional: false while the window must not open for it yet
    ours = { does = "Turns off ...", Use = function() end, Back = function(was) end, reload = false },
    theirs = { does = "Lustre's scene stays hidden." },
    where = "...", -- instead of ours and theirs, when we cannot switch it
}
```

`Use` returns true when all values read back as wanted, and a table of the old values of the keys it changed. Else false and the reason.

### Saved variables

| AddOn | Where | New? |
| --- | --- | --- |
| Lustre | `LustreWelcomeDB` | Yes |
| Guide Tandem | `GuideTandemWelcomeDB`; answers stay in `GuideTandemCharDB.theirs` | Yes |
| Sundry | `SundryWelcomeDB` | Yes |
| Lightning Bug | `LightningBugDB.welcome`; `Store.Load` leaves unknown parts alone | No |

What was seen is for the account:

```lua
LustreWelcomeDB = {
    form = 1,
    welcomed = false, -- true: seen, or not needed
    page = 3, -- where to go on
    seen = 3, -- the highest news number
    news = true, -- "Show what's new after updates"
    asked = { ["fishing:DaylightFishing"] = "ours" }, -- the window has shown it: the last answer, or true for none
}
```

**An answer is kept where the changed thing lives,** with the old values: `{ side = "ours", was = { hideWater = true } }`.

| What changes | Where the answer is |
| --- | --- |
| A DaylightUI setting | `overlaps` in Lustre's own settings, so in the same DaylightUI profile. Its default is an empty table, because DaylightUI takes defaults out when it saves |
| An AddOn off for this character | `GuideTandemCharDB` |
| BugGrabber off for all characters | `LightningBugDB.welcome` |

- **The table is written at the first load,** at our own `ADDON_LOADED`, with `welcomed = false`. Each Next saves the page, and so does every reload of ours. A reload, logout or crash goes on there. A crash can lose the last steps, because the game saves only at a reload or logout.
- **A new player:** no welcome table, and none of the older ones. When the welcome closes, `welcomed` is true and `seen` is the highest number there is. So news from before never shows.
- **Somebody who had the AddOn before this existed:** no welcome table, but an older one. `welcomed` becomes true without a window, and `seen` is 0, so the next news does show. The older ones are Lustre's three other tables, `GuideTandemCharDB` and `SundryCharDB`. We look in that same `ADDON_LOADED`, because our own code makes some of them on first use.
- **Lightning Bug** fills its table as soon as its file loads. So there an old player is `session` above 1 and no `welcome` part, read after `Store.Adopt` may have replaced the table. That is at `PLAYER_LOGIN`, not with the window: a reload in the first seconds would make a new player look like an old one. After `SAVED_VARIABLES_TOO_LARGE` nothing can be kept, so no welcome shows.
- **Not caught:** a tester who used none of Lustre's three tables, and a tester's other characters in Guide Tandem and Sundry. They see the welcome once. Nothing is released yet, so **this must be in the first release, 0.1.0.** If it is not, old players must also be known by any setting that differs from its default.
- **Guide Tandem without a guide:** `welcomed` stays false, and the window does not open for it before a guide runs.

## Pictures

### Size and format

| | |
| --- | --- |
| Shown | 256 x 128 units |
| File in the AddOn | 512 x 256 BLP with DXT1, by `scripts/blp.ts`: 66,708 bytes, whatever is on it |
| File in the repository | 1024 x 512 PNG. A smaller cut is allowed down to 512 x 256, and never made larger |
| Budget | Lustre 15 pictures, 1.1 MiB. Guide Tandem 4, 0.3 MiB. Sundry 5, 0.4 MiB. Lightning Bug 3, 0.25 MiB |

Why: the sides are powers of two, which every format of the game takes. A PNG would be three to five times as large on disk **[guess]** and eight times as large in the game's memory (4 bytes for each pixel, not half a byte). The game loads a picture only when its page opens.

Calculated, how many pixels of the screen a picture takes: 230 at 1080p and scale 0.64, 360 at 1080p and scale 1, 512 at 4K and scale 0.71. So 512 is enough. At 4K and scale 1 it is 720, a little soft.

DXT1 is weak on small text. So **no picture may need its words to be read.** Show a thing, large, not a whole page of settings.

A picture is replaced only when the feature looks clearly different. A feature that is new in a release gets one only if it gets a place in the welcome.

### The script

`bun scripts/welcome.ts cut` reads `pictures.json` and the raw files:

1. Cuts the rectangle, which must be 2 to 1.
2. Makes the listed rectangles unreadable with large blocks: names, chat, realm.
3. Writes the PNG without any of the file's extra data, then the BLP.
4. Saves the hash of both. `check` compares them, the sizes and the budgets.

No script can tell whether a name is left. So each picture has a field `looked`, and the cut sets it to false. Somebody looks at the finished picture and sets it to true. The release check wants true.

Without the raw file the cut cannot be made again. The PNG in the repository is then the source, and the BLP can always be made from it.

### What fails a release

`bun run check` warns about missing pictures, because they come last. `check --release <AddOn>` fails when:

- a feature on a welcome page has no picture, or one that nobody looked at
- a release that ends in `.0` has no news entry of that version. `"quiet"` with a reason is an entry. The very first release, 0.1.0, needs none
- a release of fixes has a news entry
- an entry is for a later version than the one being released

It never asks for pictures in the news, and refuses a picture that only the news would use. It runs in the AddOn's workflow when the branch starts with `release-please--`, and again in `_publish.yml` before the upload.

The words must be on `main` before that, because release-please writes its own branch again each time. The next number is known then: a feature raises the middle number.

### Movement

| Feature | Is a live piece worth it? |
| --- | --- |
| Cursor, Day and Night, Info Bar, weather, decorations | No. The switch shows the real one at once, or its preview |
| Turning circles | Cheap enough: a few textures and the game's own animation, no work in each frame. But a picture shows enough, and the Portraits page has the live one. Later, if the owner misses it |
| Fishing scene, banners | No. They are made for the whole screen |
| Cast bar, combat text | No. They need a cast or a hit, and the settings page plays an example |

## Shot list

Pictures for the store pages, in eight scenes. Before the start:

- Largest window of the game, highest settings. UI scale about 1, so that things are large.
- Hide the chat. Turn off names over heads in the game's options, your own too. Nobody else in sight.
- Take whole screenshots as PNG with Command, Shift and 3. We cut them.
- Keep the thing and some quiet ground around it, at least twice as wide as high.
- Put each file in `tools/overview/raw/` under the name in the table.

**Scene 1: a quiet spot on grass, by day, out of a fight.** DaylightUI with the look "Molten Forge".

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-borders` | Borders: Jeweled for frames | Your unit frame and two action buttons, close |
| `lustre-portraits` | Portraits: one of the circles | Your portrait, large, with the whole circle |
| `lustre-circles` | Portraits: a class circle | The circle turning behind your portrait, close. |
| `lustre-bars` | Textures: Tube. Target a beast | Your health bar and the target's |
| `lustre-info-bar` | Info Bar | The half of the bar with gold, bags and time. No character name |
| `lustre-day-and-night` | Day and Night: arch, forest | The whole arch with the sun high |
| `lustre-cursor` | Cursor: Around and Trail | The pointer over grass, with its light and a curved trail. If the pointer is missing in the file, that is fine |
| `lustre-tooltips` | Tooltips. Point at an elite | The card with the dragon |

**Scene 2: the same spot, options open.**

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-presets` | Page Presets | The example at the top and the first row of tiles |
| `lustre-gradients` | Page Color | The bar of the example and two rows of gradients |

**Scene 3: the same spot, previews.** The pages Weather and Festive have a preview.

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-weather` | Weather: snow | A frame with snow on its upper edge |
| `lustre-festive` | Festive: Winter Veil | A frame with garland and lit lamps |

**Scene 4: a fight with an easy beast.**

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-cast-bar` | Cast Bar: Look by school | The bar in the middle of a fire or frost spell |
| `lustre-combat-text` | Combat Text: on you | Two or three numbers with icons |

**Scene 5: a lake, by day.**

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-scenes` | Banners and Scenes: Photoreal, then fish | The water with the float |

**Scene 6: on the way with a guide.** Polestar or RestedXP, three open quests.

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `lustre-flights` | Flights: Standard or Large, on a flight | The whole flight window, with its picture and the line. After the new paintings are in |
| `lustre-arrows` | Arrows: one for the guide, tilted | The arrow, large, over the ground |
| `tandem-look` | Match DaylightUI's look | The guide's window, tab Guide |
| `tandem-tabs` | Tabs | The same window, tab Quests, both tabs to be seen |
| `tandem-fight` | The same, in a fight | The tabs with their lock, and a quest count |
| `tandem-guides` | Two guides on, none picked | The question which guide, or the menu "Your guide" open |

**Scene 7: the small ones, in a town without players.**

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `sundry-macros` | Macros, dragged to the bar | The five macros on action buttons |
| `sundry-trades` | Trade log, after two trades with a friend who agrees | The list. We make the names unreadable |
| `sundry-thanks` | Thanks for a buff: the example on the page | The card, large. No player's name |
| `sundry-level` | The preview of the level banner | You with the banner above |
| `lbug-button` | `/lbug test` | The glowing bug |
| `lbug-window` | The same | The window with the one test error |
| `lbug-performance` | Page Performance | The table with its graph. |
| `lbug-globals` | Page Globals | The list. |
| `lbug-report` | The same | The report with the text selected |

**Scene 8: the two packs.** Lustre Circles and Lustre Postcards turned on. The first three at the spot of scene 1, by day. The last three after the new paintings are in.

| Name | Switch on | Must be in it |
| --- | --- | --- |
| `circles-trees` | Portraits: the list of circles open | Several circles of the pack, large enough to tell apart |
| `circles-follow` | Portraits: Follow my talents | The switch turned on, and your portrait with the circle of your tree |
| `circles-pick` | Portraits: a circle of another class, in your gradient | Your portrait, large, with the whole circle |
| `postcards-window` | Flights: Large, on a flight | The flight window while two places glide past. Another place than in `lustre-flights` |
| `postcards-landing` | Welcome on landing: Postcard. Type `/dui landing` | The whole postcard with the name of the place |
| `postcards-places` | The same, at a place known for one thing | The whole postcard, close. Another place than in `postcards-landing` |

Take them after the looks have passed the tests, or some must be taken twice.

## Tests

One list of checks for the window runs in the specs of all four AddOns, from `tests/lib/`. Each AddOn adds its own.

| What | The spec proves |
| --- | --- |
| Who sees what | New, old, updated, skipped two releases, news turned off, changed character |
| Leaving | X, Escape and Done count as seen for all chapters, and chat names those not reached. After a reload or logout in the middle it goes on at the same page |
| Four AddOns | One window. An older and a newer copy, in both orders. One with an error is skipped |
| Waiting | Loading screen, first and second fight, movement, flight path, instance, each window on the list, a question of another AddOn in this login, options open and closed again, the same page after it |
| Nothing due | After the login check no frame and no timer, and only the one listener |
| Overlaps | Each row: on, off, held, module off, each side, back with the old values, failure, "Not now" then `/reload` then login, another character, other AddOn off, gone, back again |
| Reload | One click, one reload. None in a click where a change failed, then "Reload for the rest". The key is gone in a fight |
| ADR-0124 | The list above, each line |
| Words | Titles of four words at most, one sentence, plain ASCII, two or three features on a page |
| Switches and links | Each key has a default, each page exists, no default was changed |
| The script | Pins, sizes, budgets, a missing picture, every rule of the release check |

**In the game,** as new rows of the test run: the window at UI scales 0.64 and 1, a BLP picture, text that wraps, each overlap row with the real AddOn, Escape, and a login with Glowey's plugins and Autoloot. **Not installed on the owner's computer:** DaylightPolestar, DaylightSPF, ZygorForgeSkin, XpieUI_Zygor, KstyleUI_Skins, DaylightAddonSkins, BugGrabber and BugSack. Either they are installed for the test, or the test run says "not tried in the game" for these rows. They stay in, because that code ships already.

To see the welcome again the owner uses the buttons. Two more things need the real case: a new account, and an update.

## Steps to build

Other builds are changing the AddOns now. Steps 1 to 3 touch almost nothing of theirs.

1. **Decisions.** Two ADRs: the window, its pictures and LibStub (amends ADR-0128), and overlaps for each feature (amends ADR-0124, ADR-0022, and the writing rule of ADR-0106 and ADR-0109).
2. **Words and script.** `overview.json`, `news.json`, `scripts/welcome.ts` with its tests, `package.json`, `.gitignore`. Lustre's seven missing features for the stores close an open point of `PLAN.md`.
3. **The window.** `tools/overview/Welcome.lua` and its shared checks in `tests/lib/`, with a made-up offer.
4. **Sundry,** the smallest: `Welcome/`, `Sundry.toc`, the buttons in `Page.lua` and in `tools/overview/Page.lua`, the BigWigs line in `Invite.lua`.
5. **A look in the game** at Sundry's welcome, without pictures. Change the window now, not later.
6. **Lustre:** `Welcome/` with `Offer.lua` and `Overlaps.lua`, `Lustre.toc`.
7. **Guide Tandem:** first the specs of the ADR-0124 list, then `Core/Rivals.lua`, `Core/Guides.lua` and `Page.lua` give rows. `Ask.lua` goes last.
8. **Lightning Bug:** `Welcome/`, `Replace.lua`, `Slash.lua`, `Window.lua`, `PageSettings.lua`. `Replace.Run` turns off and reloads in one function, and ADR-0124 says the game refuses `C_UI.Reload`. So split it: the first half turns off, for the secure button's PreClick, and leaves `Capture.expectReload` alone. Outside the window `/lbug replace` runs that half and asks for `/reload`.
9. **Pictures:** the owner takes them, we cut and look at them.
10. **The release check** in the five workflows, `CLAUDE.md`, the README of `tools/overview/`, and the `release-addon` skill. The owner must allow changes in `.claude/`.

`.luacheckrc` needs the three new saved tables. `scripts/addons.ts` needs the new paths, so that a change of the window runs the checks of all four AddOns. Lustre Circles has no window: it shows nothing of its own.

## What is not certain

- Whether a setting we change acts at once in DaylightFishing and Aurora. Their code listens for it, but nobody has tried.
- Whether the game shows our BLP files. The Info Bar's looks use the same writer.
- What the window does when a loading screen comes in the middle.
- The names of the windows we wait for are promised by nobody. If one changes, two windows can lie over each other.

## Questions for the owner

1. **May "Not now" stop the window from opening again by itself?** Answered on 2026-12-31: yes. One line in chat stands at each login until the player answers ([ADR-0198](../decisions/ADR-0198-one-window-for-welcome-news-and-overlaps.md)).
2. **May the pick in advance be what runs now, for features in use for a long time?** I recommend yes, with ours marked "suggested".
3. **Should Lustre's welcome show all 15 features on 5 pages?** I recommend yes: you asked for each feature, the cover lists the pages to click, and X ends it at any time. The shorter way is the nine that change the most.
4. **Are the words above right?** They are new for all four AddOns. I recommend to read them once in the game at step 5, and change them then.
5. **Does Guide Tandem keep one question for all plugins in the way?** You decided that on 28 December, and this request reads as one for each feature. I recommend to keep one: two plugins cannot share one window.
6. **Does Sundry get a mascot of its own before the release?** The tool costs money. I recommend to keep the borrowed jeweler for now.
