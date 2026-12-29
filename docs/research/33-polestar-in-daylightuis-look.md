# Polestar in DaylightUI's look, with the quest tracker as a second tab

Research note 33. Status: desk research, 2026-12-28. Read from the installed Polestar 0.5.1, DaylightUI 3.4 (API 1.33), DaylightUI_Quests 3.4, DaylightPolestar 1.1.13, DaylightAddonSkins 1.26.0, DaylightSPF 1.1.0 and Shortest Path Forever 1.61.3 (SPF), and from the pinned Blizzard source. Nothing in this note was run in the game.

Tags: **prior art** (another AddOn's own guide or code, read to learn, never copied), **verified (local)** (the pinned Forever source or this machine), **unverified** (an inference to test). Each call is marked **public** (promised by its author) or **internal** (may change in any update). File names without a folder:

- `SkinApi.lua`, `SkinCheck.lua`, `Theme.lua`: `Polestar/Theme/`. `Init.lua`: `Polestar/Core/`.
- `GuideFrame*.lua`, `NameTargets.lua`, `RowItems.lua`, `DungeonTracker.lua`: `Polestar/UI/`. `Buttons.lua`: `Polestar/QoL/`.
- `API.lua`, `API.md`, `Style.lua`, `Movers.lua`, `Fade.lua`: `DaylightUI/`.
- `Tracker.lua`, `Items.lua`, `Scroll.lua`, `Blizzard.lua`, `Defaults.lua`: `DaylightUI_Quests/`.

## Summary

- **The look is mostly public.** Polestar takes a whole skin from another AddOn and asks it for fresh colors at every repaint. DaylightUI gives its colors, font, accent and borders through its API. prior art, `SkinApi.lua:163`, `Theme.lua:959`; `API.lua:1669-1816`.
- **The two tabs need internals of both.** Neither AddOn offers a way to put something in the other's window. Each internal below has a fallback. prior art.
- **DaylightUI's quest list can be shown, hidden, moved and resized in combat**, as far as the code shows. Its secure item buttons are separate, on `UIParent`, never anchored to it. prior art, `Items.lua:1-7`, `:34-52`; must be confirmed with `IsProtected()` in the game.
- **So the tabs switch at any time.** Only the item buttons wait for the end of a fight. prior art; unverified.
- **Lay the list over the window. Do not reparent it, do not hide its holder, and do not anchor anything secure to Polestar's window.** DaylightUI watches for the first two. prior art, `Blizzard.lua:127-157`.
- **Leave the game's own tracker alone.** Its item buttons use a protected call from ordinary buttons, so our taint there could stop quest items from working. verified (local), `Blizzard_ObjectiveTrackerShared.lua:94`.
- **One dock at a time.** DaylightPolestar and one setting of DaylightAddonSkins move the same window. Ours must stand aside and say why. prior art.

## A. The look

### What a skin may hold

`Polestar.Theme.RegisterSkin(id, spec)` returns ok and a message. Public, `SkinApi.lua:163`. An unknown field refuses the whole skin (`SkinCheck.lua:270`).

| Field | What it takes | Use for us |
| --- | --- | --- |
| `api`, `name`, `addon`, `author`, `version`, `desc` | Who made it. Name to 40 letters, description to 200 | Yes. `SkinCheck.lua:191`, `:203` |
| `base` | `polestar`, `halo`, `hearth`, `forever`, `blizzard` or `classic` | `polestar`. `SkinCheck.lua:520` |
| `scheme` | A registered color scheme, only with base `polestar` | Not needed. `SkinCheck.lua:524` |
| `tokens` | Fixed colors by name | Safe starting values only |
| `resolve` | A function, asked at every palette build. Returns tokens and a font | **The live link to DaylightUI.** `Theme.lua:943-990` |
| `font`, `fontSizes`, `textShadow` | A font key or `{ regular, medium, semibold }` paths; sizes 6 to 40; `{ x, y, alpha }` | Font through `resolve`. `SkinCheck.lua:360`, `:536`, `:548` |
| `paint` | A function per surface: `window`, `guide`, `toast`, `panel`, `sidebar`, `inset`, `button`, `dropdown`, `tile`, `editbox`, `checkbox`, `tab`, `close`, `scrollbar` | Yes. `SkinApi.lua:36` |
| `hooks` | A function per drawn part, such as `guideTab`, `guideTitle`, `guideRow`, `guideLayout`, `card`, `toast`, `actionButton`, `arrow` | `guideTab` and `guideProgress` at most. `SkinApi.lua:55` |
| `shadow` | `{ size, drop, alpha, color }` or `false` | `false` when DaylightUI's shell draws one. `SkinCheck.lua:398` |
| `variants`, `defaultVariant` | Versions of one skin | Not needed: DaylightUI is the setting |
| `preset` | Settings a player may apply with a button. Never `ui.skin` | Not needed. `SkinCheck.lua:218` |
| `onApply`, `onLeave` | Run when the skin comes and goes | Hide our pieces in `onLeave`. `Theme.lua:3660` |
| `icons`, `media`, `mapIcons`, `arrow`, `arrowFx`, `artTint`, `strict` | Pictures and small choices | Leave out |

`RegisterScheme(id, spec)` (public, `SkinApi.lua:155`) is colors only: nine needed tokens (`bg`, `panel`, `panelAlt`, `sidebar`, `footer`, `sky`, `text`, `textDim`, `textMuted`) and six optional ones. prior art, `SkinCheck.lua:32`. It has no `resolve`, so it cannot follow DaylightUI while playing. Use a skin.

### Where each thing comes from

| Wish | DaylightUI | Goes into |
| --- | --- | --- |
| Accent | `API.Accent()`, public, `API.lua:1788` | token `accent` |
| Gradient accent | `API.PaintAccent(tex)`, public, `API.lua:1760` | Drawn by our painters. Tokens are single colors |
| Far end of the gradient | `Style.AccentPair()`, **internal**, `Style.lua:1040` | token `accent2`. Fallback: the accent |
| Backgrounds | `API.CardColors()`, public, `API.lua:1780` | `bg`, `panel`, `panelAlt`, `sidebar`, `footer`, `sky` |
| Player's window tint and opacity | `Style.BackColor(scope)`, `Style.WindowBack(scope)`, **internal**, `Style.lua:505-538` | Only needed if we fill ourselves. `API.Skin` applies them already |
| Text | `API.Colors()`, public, `API.lua:1791` | `text`, `textDim`, `textMuted` |
| Font | `API.Font()`, public, `API.lua:1800` | second answer of `resolve`, `{ regular = path }` |
| Border, band, shadow | `API.Skin(frame, opts)`, public, `API.lua:1669` | Our painters for `window`, `guide`, `toast` |
| Our tabs | `API.Tab`, `API.TabLook`, public, `API.lua:1743-1744` | Our own strip |

Rules for the painter:

- It is called as `fn(frame, base, kit)`. `base` draws the house look, `kit.store(frame)` keeps pieces that go when the skin goes. prior art, `Theme.lua:3456-3477`, `:3569-3612`.
- Put DaylightUI's shell on **a child frame of ours**, not on Polestar's frame. Leaving the skin then means hiding our child. DaylightUI has no public call to take a shell off again (`Style.HideShell` is internal, `Style.lua:1434`).
- Honor `frame.psBare`: super compact has no window ground. prior art, `Theme.lua:3553`.
- Painters and hooks run under Polestar's own pcall. The first error turns the skin off until a reload and says so in chat. It does **not** reach `geterrorhandler()`. prior art, `Theme.lua:3498-3515`, `:3592`. So our functions must catch and report their own errors, then let `base` draw.

### Repainting

`Polestar.Theme.Refresh()` rebuilds the palette, asks `resolve` again and repaints every window. Public by use, though its page in the reference was not checked; `Theme.lua:3875`. Fallback if missing: colors follow after a reload.

- Listen to DaylightUI's `StyleChanged` (public, `API.On`, `API.lua:128`; fired in `DaylightUI/Core.lua:1130`).
- A color slider fires often. Join calls into one per frame at most, and one more when it stops.
- Refresh only while our skin is the one in use (`Theme.SkinId()`, `Theme.lua:730`).

### What Polestar refuses or changes

- A color must be four plain numbers from 0 to 1, or `#rrggbb`. A bad color from `resolve` fails the skin for the session. `SkinCheck.lua:43`; `Theme.lua:966-988`. Clamp and check first. None of these are secret values.
- Contrast is kept: 7 for text, 4.5 for the dimmer texts. `Theme.lua:305`. For a skin, the colors are moved until they read, not refused (`keepLegible`, `Theme.lua:1015`). So a very bright or colored DaylightUI background may show darker in Polestar.
- An id is taken once. No second registration in a session. `SkinCheck.lua:183`. Everything live must come from `resolve`.
- The player's own Polestar choices win over ours: accent, class accent, border color and size, background opacity, font, shadow strength, arrow colors. `Theme.lua:1021-1056`, `:1420-1442`, `:3550-3563`. That is right. Do not write over them; say it on our page.
- Polestar keeps its own fonts for Korean, Japanese and Chinese only when the skin does not force one. DaylightPolestar broke this once. prior art, its changelog 1.1.9. On those clients send no font.

### When to register, and the player's choice

- Our `.toc` needs `Dependencies: DaylightUI, Polestar`. Register while our files load. If the player's saved skin is ours, Polestar shows it at that moment. prior art, `SkinCheck.lua:635-642`. DaylightUI may not have the player's colors yet, so refresh once at its `Login`.
- Check first: `Polestar.Theme`, `RegisterSkin`, `API_VERSION >= 2`, `HasCapability` (`SkinApi.lua:32`, `:122`). All public.
- The choice is the setting `ui.skin`, in Polestar's profile. `Polestar.Get` and `Polestar.Set` are plain functions of its global (`Init.lua:1125`, `:1193`), internal but widely used.
- **Registering changes nothing by itself.** The skin appears in Polestar's own skin menu. Our page offers a switch "Use DaylightUI's look in Polestar". On click only: save the old `ui.skin`, set ours. Off: put the old one back, but only if ours is still chosen. If the player picks another skin in Polestar, forget the saved one and show our switch as off.
- If our AddOn is removed, the saved name stays and Polestar uses another look (`Theme.lua:730`). Nothing is lost.
- The line `X-Polestar-Skin` in a `.toc` is for AddOns that load on demand (`SkinApi.lua:500`). Not for us.

### Which windows follow

All that Polestar paints through `Theme.Skin`: guide window, settings, skin menu, tips, party panel, flight timer, dungeon tracker, level-up card and small notices. The guide window uses `paint.guide`, the light ones `paint.toast`. prior art, `Theme.lua:3482`, `:3614`; `ClassToast.lua:85`; `PartyPanel.lua:165`.

The arrow follows only in color. Do not set the `arrow` hook: Lustre's `NavArrows.lua` already lays our arrows on Polestar's (ADR-0113). verified (local).

## B. Polestar's window

`PolestarGuideFrame` (global name; everything below it is internal) is an ordinary frame on Polestar's own layer frame, strata MEDIUM. `GuideFrame.lua:4274-4290`. Its table is `Polestar.UI.GuideFrame`, called `GF` here (`GuideFrame.lua:90`).

| Part or behavior | Where | Note |
| --- | --- | --- |
| Strip of open guides (28), navigator (34), body, progress bar (26) | `GF.parts.strip`, `.nav`, `.view`, `.foot`, `GuideFrame.lua:4946` | Same frames through `Theme.GuideParts()`, public, `SkinApi.lua:438` |
| Every relayout | `GF.Layout()`, `GuideFrameLayout.lua:880-1197` | Runs in combat too. Shows and hides the parts, sets `F`'s height at `GuideFrame.lua:1621` |
| Order | strip, navigator, body, progress bar; or upside down with the bars at the bottom | `placeBars`, `GuideFrameLayout.lua:655-741` |
| Width | `ui.width`, 340 to start | `GuideFrameWindow.lua:124` |
| Height | fits the content up to a cap, or fixed | `ui.heightMode`, `ui.maxHeight`; `GF.CapHeight`, `GuideFrameLayout.lua:572` |
| Position | `ui.pos`, `ui.growUp` | `GuideFrameWindow.lua:91` |
| Shown or not | `GF.ApplyVisibility()`: on, not paused, not hidden by a rule | `GuideFrameWindow.lua:51`. Works in combat |
| Rules that hide | combat (option), **dungeon, raid and PvP (on by default)**, flight (option) | `GuideFrameWindow.lua:30-47` |
| Fade | `GF.ApplyAlpha()`: opacity, combat, mouse away | `GuideFrameWindow.lua:22`, `:73` |
| Compact, super compact | `ui.compact`, `ui.minimal`. Super compact has no strip, no navigator, no ground | `GuideFrameWindow.lua:131`; `GuideFrameLayout.lua:880` |
| Action buttons docked under it | `qol.buttonDock`, off to start | `Buttons.lua:574-690` |

`GUIDE_WINDOW_PLACED` is sent only when the action buttons are docked (`GuideFrameLayout.lua:770`), so it cannot tell us where the window is.

### Best place for the two tabs

**A small row of our own on top of the window, outside its frame**, with two `API.Tab` buttons, Guide and Quests.

- Polestar's own strip holds open guides, up to six, and is redrawn at every render (`GuideFrameTabs.lua:231`). A false guide in it would fight Polestar. Keep it for guides.
- Inside the window we would have to push the strip, navigator and body down at every layout, in both orders.
- Outside, nothing of Polestar's moves. The row takes the window's width, scale and alpha.
- With `growUp`, or when the top of the screen is near, the row goes under the window.
- Polestar's level-up card sits on the window's edge. A frame field, `psTopReach`, tells it how far things reach above (`SkinApi.lua:448`; `ClassToast.lua:699`). It is meant for tab styles, so the best mix of the two is unverified.
- Super compact: hide the row and show the guide only, unless the player turned the row on there. The quest list then goes back to its own place.

### What hides while Quests is up

Hide two frames: `GF.parts.view` (the body) and `GF.parts.foot`. Keep the strip and the navigator: one of its buttons closes the window, and a guide tab clicked there should bring up our Guide tab.

- **Hide, not alpha 0.** Polestar lays secure buttons over guide rows. They ask whether their row is *visible* and only check alpha on the whole window (`NameTargets.lua:106-112`; also `RowItems.lua:187`). With alpha they would stay clickable, unseen, over our quests. With `Hide` Polestar takes them away itself after `NameTargets.Refresh()`. In combat its name buttons are hidden anyway by a secure rule (`NameTargets.lua:51-53`).
- Polestar never shows or hides the body itself (no such call found), so ours stays. It does set the progress bar again at every layout (`GuideFrameLayout.lua:1144`), so hide it again after `GF.Layout`.
- `hooksecurefunc(GF, "Layout", fn)`: Polestar calls it through the table (for example `GuideFrame.lua:4132`), so the hook is reached. It cannot be removed, so set it only when the option is first turned on, and let it do nothing after it goes off. DaylightAddonSkins uses the same hook. prior art, `PolestarDock.lua:376`.
- In the same hook set the window's height: bars plus the quest list, up to `GF.CapHeight()`. Then keep Polestar's `GF.PlaceGrip` and `GF.DockFollow` in step. The window is not protected, so this is allowed in combat.
- The public hook `guideLayout` can ask for room too (`GuideFrameLayout.lua:1138`), but only for the skin in use and not when a layout has its own. Use it as the fallback, not the main way.
- Going back to Guide: show both frames, call `GF.Layout()`.

## C. The quest tracker

### How DaylightUI builds it

| Frame | What | Protected? |
| --- | --- | --- |
| `Tracker.holder`, global `DaylightUIQuestTracker` | The handle, 226 by 160, on `UIParent`, strata LOW. `Tracker.lua:19`, `:1442-1467` | No |
| `Tracker.view`, `.content`, `.box`, `.controls` | List, its contents, its background, All / This zone | No |
| `Items.holder`, global `DaylightUIQuestItems` | Holds the item buttons, all over the screen, on `UIParent`. `Items.lua:34-38` | **Yes** |
| Item buttons | `SecureActionButtonTemplate`, placed by screen coordinates beside the list. `Items.lua:51`, `:253-290` | **Yes** |

- The public way to the holder is `API.GetFrame("questtracker")`, `API.lua:1309`. The rest is `DaylightUI:GetModule("Quests").ns.Tracker`, internal but open to plugins (`API.md:658-702`).
- Position: mover `quests.tracker`. By default the info panel hangs it under the minimap. `Tracker.lua:1478`; `DaylightUI_InfoPanel/Tracker.lua:192-245`.
- Width: the minimap's (`matchMap`) or `width`. Height: the content up to `maxHeight`, 560, then it scrolls. `Defaults.lua:16-18`; `Tracker.lua:135`, `:526`.
- Shown or hidden: `Tracker.Follow()`, only after combat, from `Tracker.Wanted()`, the dungeon setting and pet battles. `Tracker.lua:1316`, `:1397-1440`.
- Alpha: fade area `Quests.tracker`. `Tracker.lua:1487`.

### What combat allows

A frame is locked in combat when it is secure, holds a secure child, or a secure frame is anchored to it. None of that is true for the list. For the item buttons, these are blocked: show, hide, move, size, scale, strata, level, parent and mouse. `SetAlpha` is allowed. verified (local), `SimpleFrameAPIDocumentation.lua:1134`, `:687`, `:1539`; `SimpleScriptRegionAPIDocumentation.lua:73`, `:653`; `SimpleScriptRegionResizingAPIDocumentation.lua:124-175`.

Controller mode gives the list secure key actions (`Tracker.lua:1370-1393`). Whether that locks the holder is unverified. So ask `holder:IsProtected()` before each move in combat, and wait if it says yes.

### Three ways to switch tabs in combat

| Way | List | Item buttons | Cost |
| --- | --- | --- | --- |
| **Switch the list, leave the buttons** (recommended) | At once | Stay as they were when the fight began, until it ends | Buttons may show beside the Guide tab. They sit outside the window, left or right of the list, and still work |
| Alpha 0 on the buttons | At once | Unseen but still clickable | A click on nothing uses an item. **Do not do this** |
| A secure handler or state driver on `DaylightUIQuestItems` | At once | At once too | Our tab must itself be a secure button, placed by screen coordinates. It writes to DaylightUI's secure frame. More to go wrong; maybe later |
| Wait for the end of the fight | Late | Late | Safest, and annoying |

The other half: opening Quests in a fight that began on Guide shows the list without item buttons. To avoid that, offer **"Keep quest items beside the window on both tabs"**, on by default. The buttons then never change with the tab. Only the list hides. That they keep their places while the list is hidden follows from `Items.Follow`, which asks `IsShown`, not `IsVisible` (`Items.lua:264`); unverified in the game.

While item buttons show in combat, do not move the list. Keep the top of the body where it is, and with `growUp` keep the window's height until the fight ends. DaylightUI holds its own layout for the same reason (`Tracker.lua:599-618`; `Layout.lua:484`).

### Hiding and placing the list

- **Hide `Tracker.view` and `.controls`; never the holder.** DaylightUI's check reports a holder that is hidden or has another parent, and undoes it. It does not look at the view. `Blizzard.lua:143-155`.
- The controls come up by themselves when the mouse is over the list's place, checked ten times a second (`Tracker.Hovered`, `Tracker.lua:1265-1307`). While Guide is up, stop that with `me.Wrap(Tracker, "Hovered", ...)`. `me.Wrap` is public (`API.lua:4489`), the function is internal. Without it, All / This zone would appear over the guide.
- The box is shown again at each height change if its setting is on (`Tracker.lua:514`), so hold that setting off, below.
- A second way, out of combat only: `me.Wrap(Tracker, "Wanted", ...)` with `Tracker.Follow()`. DaylightUI then fades out list and buttons itself. Use it if hiding the view goes wrong.
- **Hold the mover:** `DaylightUI.Movers.Suspend("quests.tracker", true)`, internal, `Movers.lua:185`. It keeps the saved place and puts the list back there on `false`. The public `me.SuspendMover` is for a plugin's own movers only (`API.lua:3099`). Fallback: place the holder again at each `FramePlaced("quests.tracker")` (public event, `API.md:1913`).
- **Settings while docked:** `me.Override("Quests", { matchMap = false, width = n, maxHeight = n, box = false, growUp = false })`, public, `API.lua:3200`. Never saved as the player's; put back when we let go and after a crash. If the player changes one, theirs wins, so ours must cope with any value. Do it when docking, out of combat, not at each switch.
- **Place by screen coordinates**, not by anchoring to Polestar's window. If anything secure is ever hung on the list, an anchor would lock Polestar's window in combat. Polestar gives the same reason for its own buttons (`Buttons.lua:136-149`). Divide by the effective scales of both.
- Follow the window from: `GF.Layout`, `GF.ApplyPosition` and `GF.ApplyVisibility` (post-hooks), its `OnSizeChanged`, `OnShow` and `OnHide` (`HookScript`), and an `OnUpdate` only while it is dragged.
- Strata: raise the holder from LOW to MEDIUM and its level above the window's body; back to LOW after. `Items.holder` stays LOW and lies outside the window.
- Alpha: `DaylightUI.Fade.Hold("Quests.tracker", true)`, internal, `Fade.lua:1117`, while docked, and give the list the window's alpha. Fallback: `me.Override("Quests", "fade.mode", "never")`, which DaylightUI calls Always (`Fade.lua:1773`). If the window sits at the left edge of the screen, turn `itemSide` to right the same way.

### The game's own tracker

`ObjectiveTrackerFrame` belongs to Edit Mode and to the frame that stacks things on the right (`Blizzard_ObjectiveTracker.xml`). It shows, hides and sizes itself (`Blizzard_ObjectiveTrackerContainer.lua:65-132`, `:207-228`). Its item buttons are ordinary buttons that call a protected function on click (`Blizzard_ObjectiveTrackerShared.lua:94`). Our code in that path could give "action blocked" on quest items. verified (local); the effect is unverified.

**Do not support it as a tab.** If DaylightUI's tracker is off, the Quests tab is off, with one line: "Turn on DaylightUI's quest tracker to use this tab." The look still works alone. Same for Questie, !KalielsTracker and EllesmereUI's tracker, to which DaylightUI gives way.

## D. What the tabs do by themselves

| Event | Default | Option |
| --- | --- | --- |
| Log in, reload | The tab that was open last | Always Guide, always Quests |
| New quest | Stay. A small dot on Quests | Open Quests |
| Objective progress, quest ready | Stay. The same dot | Open Quests for some seconds, then back |
| Clicked a guide in Polestar's strip | Guide | none |
| Started a fight | Stay | none |
| Entered a dungeon, raid or battleground | Polestar hides its window there. **The quest list goes back to its own DaylightUI place** | Keep the window and open Quests |
| Scenario | Stay. Polestar has no rule for it (`GuideFrameWindow.lua:524`) | Open Quests |
| Polestar hidden, paused, in flight or off | The quest list goes back to its own place | Hide the list too |
| Unlock mode in DaylightUI | List stays in the window, no handle shown | none |

- **Never switch in a fight by itself.** A click that lands on something new is worse than a missed dot.
- The rule that matters most: *when the window goes, the quest list must not go with it.* In combat the list can return at once if it is not protected; its item buttons follow after the fight.
- Use `QUEST_ACCEPTED`, and compare plain progress numbers from the list DaylightUI already made (`FrameStyled` with `"questrow"`, public, `API.md:510`). Do not read the quest log again.
- Polestar also shows a dungeon tracker of its own inside its window, or floating when the window is hidden (`DungeonTracker.lua:380-393`, `:572-600`). It belongs to Guide. Leave it.
- DaylightUI's dungeon setting `instances` still applies to the list (`Defaults.lua:38`).

## E. Conflicts

| AddOn | What it does | How to notice | What we do and say |
| --- | --- | --- | --- |
| DaylightPolestar | Reparents Polestar's window into the quest tracker and hides list parts by hand. `Guide.lua:280`, `:932`; `Tracker.lua:48-68` | `C_AddOns.IsAddOnLoaded("DaylightPolestar")`; for its switch, `GetParent()` of the window is not `PolestarUIParent` | No tabs. "Valixx's Polestar already puts the guide on the quest tracker. Turn that off to use tabs here." The look may stay |
| DaylightAddonSkins, dock | Setting `look.Polestar.dock`: off, under or replace. Moves and scales the window, holds it there. `Packs/PolestarDock.lua:356-460` | AddOn loaded and `API.GetSetting("DaylightAddonSkins", "look.Polestar.dock")` not off; or the window is anchored to something that is not `UIParent` or Polestar's layer | No tabs. "Glowey's Addon Skins docks Polestar. Set its dock to Off to use tabs here." |
| DaylightAddonSkins, look | Changes the inside of Polestar's house skin. `Packs/Polestar.lua` | AddOn loaded | Not a hard conflict: its look shows in the house skin, ours in ours. But our `base` drawing may come out changed, so draw whole windows ourselves. unverified |
| DaylightSPF | Puts its journey window on the quest list and pushes the list down. Wraps `Tracker.Anchor`, `Scroll.Set` and `Layout.WouldMoveItems`. `Tracker.lua:899-1010` | `C_AddOns.IsAddOnLoaded("DaylightSPF")` and `DaylightUISPFJourneyTracker` is shown | Its window hangs on the same handle, so it would come into our window, over other frames. First version: no Quests tab while a journey shows. "Daylight SPF's journey is on the quest list. The list stays where it is while a journey shows." |
| SPF alone | Own arrow, own block in the game's tracker (`UI/Tracker.lua:725`) | Global `ShortestPathForever` | No conflict with the tabs. Two arrows may show; only mention it |
| Another quest tracker | DaylightUI's tracker is off | `Tracker.Wanted()` is false or `holder` is missing | See C: no Quests tab |

Check at login, after a loading screen and when our switch is turned on. Say it once in chat and always on our page. Never turn another AddOn's setting off ourselves. That option path of DaylightAddonSkins was read from its code, not tried.

### What went wrong in DaylightPolestar

From its changelog and code, as a list to test against. prior art, `CHANGELOG.md`, versions 1.1.3 to 1.1.13.

- Action buttons were parked, skinned or hidden wrongly, and their saved places lost. **Do not touch Polestar's buttons.**
- With the list off, its scroll bar, item buttons and All / This zone stayed on the screen.
- An empty strip stayed under the progress bar for buttons that sat elsewhere.
- Compact and super compact had to be switched off while docked.
- Guide text went blank after a login or a font change.
- Chinese and Korean names lost their font.
- After a reload the docked layout was gone.
- Long guide titles were cut off.
- With two open guides the strip was missing.
- A missing guide window was not handled at first.
- The journey row showed twice with DaylightSPF.
- Work was done too often.

Most of these come from rebuilding Polestar's window inside another frame. Keeping it whole and moving only the quest list avoids them.

## F. Recommended design

One plugin with two switches that work alone: **Look** and **Tabs**. Off means no hooks and no frames. Name open; the title ends in "(DaylightUI Plugin)" (note 28). `Dependencies: DaylightUI, Polestar`; `OptionalDeps: DaylightUI_Quests, DaylightPolestar, DaylightSPF, DaylightAddonSkins`.

### Look

1. At load: `Theme.RegisterSkin(id, { api = 2, base = "polestar", tokens, resolve, paint, shadow = false, onLeave })`.
2. On our switch: save `ui.skin`, `Polestar.Set("ui.skin", id)`.
3. On `StyleChanged` and `Login`: one joined `Theme.Refresh()`.

### Tabs

Dock, out of combat:

1. Check for conflicts, the window, the list, and each internal below.
2. `me.Override("Quests", ...)`; `Movers.Suspend(..., true)`; `Fade.Hold(..., true)`; strata.
3. Post-hook `GF.Layout`, `GF.ApplyPosition`, `GF.ApplyVisibility`. Wrap `Tracker.Hovered`. After `Tracker.SetHeight` (`me.Hook`), size the window again while Quests is up.
4. Show our row and the last tab.

| Tab | Steps |
| --- | --- |
| Quests | hide body and foot; `NameTargets.Refresh()`; place holder; show view; size window |
| Guide | hide view and controls; show body; `GF.Layout()` sets foot and height |

Undock (window gone, conflict, switch off), in this order: show view, body and foot; unhook `Hovered`; strata; `Fade.Hold(false)`; `API.Off(override)`; `Movers.Suspend(false)`, which puts the list back; `GF.Layout()`. `Movers.Suspend(false)` waits for the end of a fight (`Movers.lua:356-368`). In a fight, if the holder is not protected, place it at its last own spot ourselves; the mover then confirms it.

### Internals and fallbacks

| Internal | Where | If it is gone |
| --- | --- | --- |
| `Polestar.Set`, `Polestar.Get` | `Init.lua:1125`, `:1193` | The player picks our skin in Polestar's menu |
| `Style.AccentPair` | `Style.lua:1040` | One accent color |
| `PolestarGuideFrame`, `Polestar.UI.GuideFrame` | `GuideFrame.lua:90`, `:4274` | No tabs; say so once |
| `GF.parts.view`, `.foot` | `GuideFrame.lua:4946` | `Theme.GuideParts()` (public); else no tabs |
| `GF.Layout` as a table function | `GuideFrameLayout.lua:880` | Public `guideLayout` hook while our skin is on; else no tabs |
| `GF.CapHeight`, `GF.PlaceGrip`, `GF.DockFollow` | `GuideFrameLayout.lua:572-775` | Cap from `ui.maxHeight`; skip the others |
| `GF.ApplyPosition`, `GF.ApplyVisibility` | `GuideFrameWindow.lua:51`, `:91` | `OnShow`, `OnHide` and an `OnUpdate` at 0.1 s while docked |
| `Polestar.UI.NameTargets.Refresh` | `NameTargets.lua:144` | `GF.Layout()` calls it |
| `Tracker.view`, `.controls` | `Tracker.lua:1467`, `:1225` | `me.Wrap(Tracker, "Wanted")` and `Tracker.Follow()`; else no Quests tab |
| `Tracker.Hovered` | `Tracker.lua:1265` | Setting `filterRow` on through `me.Override`: the hover controls then never show |
| `Tracker.SetHeight` | `Tracker.lua:526` | `OnSizeChanged` of the view |
| `Movers.Suspend` | `Movers.lua:185` | Place again on `FramePlaced` |
| `Fade.Hold` | `Fade.lua:1117` | `me.Override("Quests", "fade.mode", "never")` |
| `Tracker.contentHeight` for the window's height | `Tracker.lua:527` | `view:GetHeight()` |

Every fallback that takes a feature away goes to `geterrorhandler()` once, and one line to the player.

## Added after the review (2026-12-28)

Read in Polestar 0.5.1 and DaylightUI_Quests 3.4, for ADR-0121.

- **Profiles** (`Core/Profiles.lua`): the settings in use are `PolestarDB.settings`, the others `PolestarDB.profiles[name]`. A switch puts the table in use away as it is, then fires `SETTING_CHANGED` with an empty path and `PROFILES_CHANGED`. New and Copy copy the whole table and may fire only the second.
- **Tab styles** (`UI/TabStyles/TabStyles.lua`): `guideWindow.tabStyle` is `underline`, `switcher`, `edge`, `strip` or `stripRight`. Only `underline` uses `parts.strip`. `GF.TabStyleFrames()` gives the frames of the others, with their buttons in `.tabs`, made when first drawn. The switcher is a menu.
- **A picked guide** ends in `Engine.SelectTab`, `OpenTab`, `SetGuide` or `StartNext`. `SelectTab` does nothing for the guide that is open. `TABS_CHANGED` and `GUIDE_CHANGED` come at each step too, so they are no sign of a pick.
- **Controls** (`Theme/House.lua`, `Theme/Theme.lua`): `Theme.Skin(frame, kind)` with button, dropdown, tile, editbox, checkbox, tab, scrollbar, panel, sidebar, inset and close. A skin's `paint` may have one function for each. A main button and a warning are colored again after the painter, through `psSkin.bg` and `psBorder`, so a painter must use the kit's fill and border.
- **Item buttons** (`DaylightUI_Quests/Items.lua:267`): `Items.GAP` (10) stands between the list and the button, in the screen's units: the list's scale does not change it. The setting `itemSide` puts them left or right.
- **The list glides** (`DaylightUI_Quests/Tracker.lua`, `Tracker.SetHeight`): after a change in the quest log the view gets its new height over 0.2 seconds. `SetHeight` itself runs once, at the start. What stands at the list's edge must follow the view's `OnSizeChanged`.
- **The list fades away** (`Tracker.Follow`): `Tracker.going` is set and DaylightUI holds the fade under its own key, `Quests.tracker`. It ends that hold when the list comes back. Ending it earlier paints the list at once.
- **Fights:** by the owner's decision the tabs do not switch in one, whatever the game allows (ADR-0122). Sections C and F were written before that.
- **DaylightAddonSkins** docks Polestar only while its setting `Polestar` is not false and DaylightUI's module Skins is on. The dock setting stays saved when they are off.

## Only the game can tell

1. In combat: `IsProtected()` on `DaylightUIQuestTracker`, `Tracker.view` and `PolestarGuideFrame`, with a quest item in the list, with and without controller mode.
2. Switching tabs, dragging and resizing the window in combat: no "action blocked".
3. Item buttons: do they stay in place and work with the list hidden, and after a switch in combat?
4. Polestar's name buttons are gone from the quest list after a switch, and back on Guide.
5. Whether setting the height after `GF.Layout` flickers or starts a second layout.
6. Our row together with the level-up card, tab styles, `growUp` and bars at the bottom.
7. Whether the list draws above the window after a click on either.
8. The list's own animations and scrolling at the window's width, with different UI scales.
9. How close the look comes with a light DaylightUI tint, since Polestar darkens it to keep text readable.
10. A gradient accent on borders, tabs and the progress bar.
11. Text after login and after a font change; Korean and Chinese.
12. DaylightAddonSkins with its Polestar look on, and our skin chosen.
13. DaylightSPF starting a journey while the Quests tab is open.
14. Entering and leaving a dungeon, a flight, a pet battle, `/reload` in combat, and changing the DaylightUI or Polestar profile while docked.
15. DaylightUI's options page for the tracker: does it say that our AddOn holds those settings?

Use easy enemies for the combat steps; Forever has no training dummies.
