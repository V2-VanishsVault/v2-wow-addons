# RestedXP, Zygor and Guidelime as hosts for the quest list

Research note 34. Status: desk research, 2026-12-28. It asks if Guide Tandem can do for three more guide AddOns what it does for Polestar ([note 33](33-polestar-in-daylightuis-look.md), [ADR-0121](../decisions/ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md)): DaylightUI's look, and Guide and Quests tabs on the guide's window. Read: RestedXP Guides 4.11.48 (RXP) and Guidelime 6.027 (commit `8aeb4e5`) in their public repositories; for Zygor, first only what other AddOns and one public analysis say about version 1.6, and then the files of 1.6 as installed on this machine (section B). Also the installed DaylightUI_Skins 3.4, DaylightSPF 1.1.0 and Shortest Path Forever 1.61.3 (SPF). **Nothing in this note was run in the game.**

Tags:

- **prior art**: another AddOn's own code, read to learn, never copied.
- **documented**: the author's or shop's own page. Some pages were read through a summarizer.
- **second-hand**: somebody else's description of code we have not seen.
- **verified (local)**: a file on this machine.
- **unverified**: an inference to test.

All frame, field and function names of the three guides are **internal**: no author promises them. File names without a folder:

- RXP: `GuideWindow.lua`, `SettingsPanel.lua`, `RXPGuides.lua`, `Themes.lua`, `Timers.lua`, `ActiveItemFrame.lua`, `Targeting.lua`, `functions.lua` in `RXPGuides/`; "V2" is `RXPGuides/UI/V2/Core.lua`.
- Guidelime: `MainWindow.lua`, `ActionButtons.lua`, `Options.lua`, `Events.lua`, `Guidelime.lua` in `Guidelime/`.
- Zygor: names of files belong to the AddOn named beside them. They are listed under Sources.

## Summary

| | RestedXP | Zygor | Guidelime |
| --- | --- | --- | --- |
| Folder | `RXPGuides` | `ZygorGuidesViewerForever` | `Guidelime` |
| Runs on Forever | Yes, declared. prior art | Yes, since 2026-11-03. documented | Yes, own Forever `.toc`. prior art |
| Source we may read | Yes, whole | The installed files, to learn names and order; nothing is copied | Yes, whole |
| Price | Starter guides free, full guides paid | Elite subscription; a free sample may not cover Forever | Free |
| License | Unclear: CC BY-NC-SA 4.0 in the repository, All Rights Reserved on CurseForge | Treat as proprietary | All Rights Reserved |
| Host window | Two: `RXPFrame` (V1, the default) and `RXPV2GuideWindow.frame` (V2) | `ZygorGuidesViewerFrame` in `ZygorGuidesViewerFrameMaster` | `GuidelimeWindow` |
| Window comes late | V2 can | Yes, after login | Yes, about 2 s after login, or at first opening |
| Locked in combat | Probably not | Only while its secure action bar hangs on the window; its contents are free | **Probably yes** |
| Way to a look | DaylightUI already has a skin for it | A style table that inherits the player's | None. Paint it from outside |
| Biggest trap | Never hide `RXPFrame`; never change its size or place | Never hide the window; never hook `SetGuide` | The guide's parts come back at each redraw |
| Recommendation | Build, untested | Build, untested; no tabs on a window that is upside down | Build, untested |

- **All three can be done, and none can be called tested.** The page must say "Not tested yet" for each.
- **The host window itself is never hidden, in any of them.** Only the guide's contents are. Each has its own reason, below.
- **Each needs its own adapter.** They share no names, no theme system and no signal for "I was laid out again".
- **Ask `IsProtected()` at run time.** The three answers in the table are guesses, and Guide Tandem has to work with either answer.

## A. RestedXP Guides

### Facts

- **Forever support is declared**: Interface 16001, files for game type `camelot`, a `forever` flavor in its release data. prior art, `RXPGuides.toc`, `release.json`. The free starter guides go to about level 22. prior art, `Guides/GuideList-forever.xml`.
- **It changes fast**: 20 releases from 2026-10-29 to 2026-12-28. The V2 window was rebuilt on 2026-11-18. documented, GitHub.
- **Its table is the global `RXP`**, with a remark that this is for debugging. prior art, `RXPGuides.lua:2403`.
- **Two windows.** V1 is what a player has who changed nothing: `enableV2Interface` is false. prior art, `SettingsPanel.lua:260`. Changing the switch reloads the UI. But `RXP.v2:IsEnabled()` reads the live setting, so a change of profile can give another answer before the reload. prior art, V2 `:1965-1969`.
- **DaylightUI 3.4 already skins it**, V1 and V2, by default (`addonSkins.rxp`). verified (local), `DaylightUI_Skins/Packs/Addons/RXPGuides.lua`. It was written for an older V2 and still looks for `title` and `subtitle` (`:227-228`), which are now `guideName`. So the guide's name in V2 probably keeps RXP's font. unverified.
- **Others change the same window**: RestedUI, EUI-RestedXP, FUI-RestedXP and BestedXP. documented for the first; the others from a search result only.

### The windows

| Part | V1 | V2 |
| --- | --- | --- |
| Host | `RXPFrame`, on `UIParent`, BACKGROUND, 235 by 125 | `RXPV2GuideWindow.frame`, no name, BACKGROUND, level 100, 265 wide |
| Header | `.GuideName`, reaches above the window | `.upperFrame`, `.guideNameFrame`, `.guideName` |
| Step list | `.BottomFrame` | `.guideSteps.frame` |
| Boxes of the current steps | `.CurrentStepFrame` | `RXP.v2.state.player[RXP.player.name].activeStepFrame.frame` |
| Footer | `.Footer` | `.footer`, a child of `.guideStepsFrame` |
| Timer bars | `.BarContainer` | On the footer |

prior art, `GuideWindow.lua:22-52`, `:443-446`, `:1431-1509`; V2 `:2757-3015`, `:3396-3411`. `GuideName` and `Footer` are created with the same global name, so use the fields.

- **The current steps stand outside the window**, above it unless the player changed `anchorOrientation`. V1 flips them at the edge of the screen and keeps the side in `CurrentStepFrame.anchor`; V2 does not flip. prior art, `SettingsPanel.lua:152`; `GuideWindow.lua:350-395`.
- **So the free side for our tabs is below by default.**
- In V1, with the boxes below and more than one timer, the timer bars stand above the header, where a row of tabs would go. prior art, `Timers.lua:15-35`.
- No secure template was found in either window. The secure buttons live in `RXPItemFrame` and `RXPTargetFrame`, on `UIParent`. prior art, `ActiveItemFrame.lua:165-200`; `Targeting.lua:863-892`. That the windows stay free in combat is unverified.

### What must not be done

- **Never hide `RXPFrame`, even when V2 is on.** Its `OnHide` runs the code for leaving the world and sets `RXP.isHidden`. Quest automation and many step functions then stop without a message. It also hides the V2 window. prior art, `GuideWindow.lua:184`; `RXPGuides.lua:723`, `:1438`; V2 `:2990-2994`.
- **Never change the size or anchor of the host.** RXP saves the places and sizes of its frames after a drag and at every logout and reload. Anything of ours would be stored in the player's profile. prior art, `RXPGuides.lua:1471`; `SettingsPanel.lua:4485-4565`.
- **Never call `SetStepListShown`** to switch tabs. It writes the profile. prior art, `SettingsPanel.lua:3865-3891`.
- Leave the item and target windows alone.

### Tabs

1. For Quests hide two things: the step list and the boxes of the current steps. In V2 hide `guideSteps.frame`, not `guideStepsFrame`, or the footer goes too.
2. RXP shows them again by itself: V1 at most list and step changes, V2 at each refresh and while the resize corner is dragged. prior art, `GuideWindow.lua:1259-1271`, `:2149-2385`; V2 `:2618-2690`, `:3025-3034`. Hook `OnShow` on the hidden frames themselves. Hooks on methods alone miss some ways.
3. Lay the list over the body. It may reach past the edge of the window, since the window's height is not ours to change.
4. Go back to Guide when the resize corner is pressed.
5. For Guide show what we hid, then let RXP lay itself out: `RXP.v2:UpdateGuideWindow()` and `SetActiveStepsFrameAnchor()`, or in V1 `BottomFrame.UpdateFrame()`, `CurrentStepFrame.UpdateText()` and `RXPFrame.SetStepFrameAnchor()`. Do not show what RXP had hidden itself.

In V1, RXP sets the window's height at the same moment as it shows the hidden list again. So the window can change size while Quests is up, by RXP's own doing. prior art.

Hidden step boxes have a price: the confirmations for the hearthstone and the spirit healer run in their `OnUpdate`, so they would wait until Guide is back. prior art, `functions.lua:2729-2736`, `:2973-2980`; the delay is unverified. Alpha 0 is no way out, as unseen boxes can still be clicked.

### Look

**No second skin.** Point to DaylightUI's own switch and style only our tabs. RXP has a theme table (`RXP:RegisterTheme`, `UpdateTheme`; prior art, `Themes.lua:178-325`), but using it means changing `activeTheme` in the player's profile, and it does nothing while `enableThemeLiveReload` is off. A theme without a `displayName` would be listed under RXP Blue's name. Keep this for a player who has no DaylightUI_Skins and asks for it, if ever.

### Conflicts

| AddOn | What it does | What we do |
| --- | --- | --- |
| DaylightSPF | Puts the V2 window into DaylightUI's quest tracker while DaylightUI's Quests module is on. V1 is left alone. verified (local), `DaylightSPF/RestedXPTracker.lua` | No tabs on V2 |
| RestedUI | Replaces the guide window. documented | Stand aside |
| EUI-RestedXP, FUI-RestedXP, BestedXP | Restyle the window. Folder names not confirmed | Stand aside once the names are known |

RXP does not touch the game's quest tracker, but it does choose the focused quest (`RXPGuides.lua:898`), so DaylightUI's list may jump. prior art.

### Recommendation

**Build, marked as not tested.** Both windows, since V1 is the default. Tabs only; the look is DaylightUI's. Keep one mode for the session, and if the answer of `IsEnabled()` changes, leave RXP alone until the reload.

## B. Zygor Guides

### How we know

First we knew only what the public files of other AddOns and one public analysis say. On 2026-12-28 version 1.6 (Interface 16001) was installed on this machine, and its files were read. What stands under The window, Look, Tabs and What must not be done was read there: verified (local), unless a line says otherwise. File names are in `ZygorGuidesViewerForever/`. No code, art or text was taken. The file with the license keys was not opened.

### Facts

- Released for Forever on 2026-11-03, installed by Zygor's own client. The newest Forever build we found is 1.6.37790, of 2026-12-04. documented.
- An Elite subscription is asked for: 15 USD a month or 40 USD a quarter. A free Basic account has sample guides, but no page says that Forever is among them. documented.
- The terms are strict about copying and changing Zygor's code, and say nothing of other AddOns. documented. This is a reading, not legal advice.
- No public API and no official word on skins was found.

### The window

- `ZGV` and `ZygorGuidesViewer` are the same global table. `ZGV.Frame` is the window. It hangs on `ZGV.MasterFrame`, its parent, which holds the place, by its upper left corner, or by the lower left one with `resizeup`. Only the window has the scale.
- It starts in a coroutine after login. `initialized` is set true at the very end; the window is there long before, in the state `loading`. `ZygorGuidesViewer.lua`.
- `Frame.Border` holds the background, the title bar, the guide tabs, the one toolbar and the steps. `Frame.Controls` names the same frames once more; there is no second toolbar. The progress bar is a child of the window itself. So is `ThinFlash`, the blink around it, which Zygor shows and never hides again.
- **Each drawing ends in `Frame:ShowSpecialState`.** `ZGV:UpdateFrame` shows the toolbar and the steps, `ZGV:ResizeFrame` gives the window the height its steps need, and then this function shows the parts of the state: `normal`, `select` (no guide) or `loading`. That goes on in a fight. With a guide and no step it raises an error, and a step with `score` is the question at a guide's end. `Skins/Default/ViewerFrame.lua`.
- `ZGV:ResizeFrame` asks `DefaultStateButton` if it is shown, and the steps' own frames, not whether they can be seen.
- `Frame:ApplySkin` runs at each change of size too, and gives the step number a font that its file took at load. It ends in a drawing.
- **`fullheight` is written only** where the player sets a fixed height or shows all steps, `Skins/Default/ViewerFrame.lua`. In all other cases a change of font saves nothing.
- With `resizeup` the title, guide tabs and toolbar are at the foot, and the steps grow from the top.
- The action bar, `ZGV.ActionBar.Frame`, is secure, a child of `UIParent`, and stands 5 pixels over the window while `snapped`. Zygor places it on the screen, but while the player drags it, it is anchored to the window. Until its next `SavePosition` the window counts as protected. In a fight Zygor waits with it.

### What must not be done

- **Never hide the window or bring its own alpha under 0.1.** Zygor completes steps only while the window is visible and at least that opaque, and hiding saves the viewer as closed (`enable_viewer`).
- **Never hook `SetGuide`, `FocusStep` or anything else that runs at the start.** Zygor starts in a coroutine that yields there, and a hook stopped it from starting in another AddOn. prior art, MelloUI `Guides.lua:2415-2421`. Its own files hook `StartSizing` and `StopMovingOrSizing` of the window the way we do.
- Do not move the master frame, and write nothing in its profile.

### Look

ZygorForgeSkin shows a clean way: a style table of ours that inherits from the player's (`ZGV.CurrentSkinStyle`), then `Frame:ApplySkin()` and the message `SKIN_UPDATED`. The way back is to set the old table and do the same. Nothing goes into the profile. prior art. A style's `GetProp` reads by index, so what we leave out comes from the player's.

- Out of combat only. On the way back do nothing if the table is no longer ours.
- Take a new base when the player picks another Zygor style, and guard against our own message.
- Fonts are `ZGV.Font` and `ZGV.FontBold`. The guide tabs copy the font when made, and the step number gets its copy at each `ApplySkin`, so both need it set directly.
- The progress bar gets its color from what it counts, not from the style.
- The fills of steps and lines do not follow the style table. Their colors carry meaning, so keep them. prior art, KstyleUI, AzeriteUI.
- Messages come through `ZGV:AddMessageHandler`: `SKIN_UPDATED`, `ZGV_STEP_CHANGED`, `ZGV_GUIDE_LOADED`, `ZGV_FRAME_VISIBILITY`. A handler gets the table, the message and its values. `RemoveMessageHandler` exists, but a removal during a message skips the next handler, and an error in one is not kept from the others. Register once, let each ask first if we are on, and catch our own errors. When the style changes the message comes before the drawing. `ZGV_GUIDE_LOADED` brings the guide's title, before the first step is set, and also when Zygor goes on by itself.

### Tabs

Built, and not tried in the game.

1. The row stands over the window, on top of the action bar while that is snapped there. With `resizeup` there are no tabs.
2. For Quests hide `Toolbar`, `Scroll`, `ProgressBar` and `ThinFlash`, and make `DefaultStateButton` see-through. Keep `Border`, the title and the guide tabs.
3. After each `ShowSpecialState` hide them again. To bring them back call it: it shows just what belongs to the state.
4. Ask `IsProtected()` of each part first. The window's children stay free while the window is locked.

### Conflicts

Zygors - NativeUI and Tweaks, miniZygor, ZygorForgeSkin, XpieUI's Zygor part, KstyleUI's and AzeriteUI's Zygor skins, and MelloUI's guide option all change the same window. The last one to apply a style wins. Guide Tandem does nothing beside those it knows, and takes any other style as the player's own (ADR-0122).

Zygor's option `hidetracker` hides the game's quest tracker. second-hand. Its default, and what it does to DaylightUI's, are unknown.

### Recommendation

**Build, marked as not tested**: look and tabs. Check the type of every name, and leave Zygor alone if one is missing.

## C. Guidelime

### Facts

- Version 6.027 of 2026-12-07 has its own Forever `.toc`, Interface 16001, and **needs Questie**. prior art, `Guidelime-Camelot.toc`.
- It is maintained: 20 files on CurseForge in about eight weeks. Pull request 199, still open, would change how the window is redrawn. documented.
- No theme or skin API. The global `Guidelime` holds four functions; its inner table is reachable only in debug mode. prior art, `Guidelime.lua:345`.
- None of the installed DaylightUI or Polestar AddOns skins it. SPF reads and hides its arrow, `GuidelimeArrow`. verified (local), `ShortestPathForever/Core/Guidelime.lua`. Leave the arrow alone.
- A separate AddOn, Guidelime for Polestar, plays its guides in Polestar's window. Those players should be served by the Polestar side of Guide Tandem. documented; unverified.

### The window

- `GuidelimeWindow` and `GuidelimeOngoingWindow` are globals, but the frames have no name of their own: `GetName()` gives nothing. prior art, `MainWindow.lua:774-787`, `:819`.
- The window is made about 2 seconds after login if it was open last time, else when the player first opens it. There is no signal. While Questie is not ready it shows only a wait message. prior art, `Events.lua:68-78`; `MainWindow.lua:865-998`.
- To notice it: a short, limited check after login, a post-hook on `Guidelime.toggleMainFrame`, and a cheap look at a common event until it is there. The options page opens the window by a private function, so the hook alone is not enough.
- Parts are plain fields: `titleBox`, `titleLine`, `pinnedStepsFrame`, `searchBtn`, `searchBox`, `scrollFrame`, `sizeGrabber`, `lockBtn`, and later `steps`. prior art, `MainWindow.lua:792-944`.
- The height is the player's and does not follow the content. No tabs, no scale, no folded form, no rule that hides it. prior art, `Guidelime.lua:150-161`. That suits a list that scrolls.
- It sits at frame level 998, its lock and search buttons at 9999. A frame at a normal level would be behind it. prior art, `MainWindow.lua:784`, `:902`, `:922`.
- The scroll bar lies outside the right edge. prior art, `MainWindow.lua:934-950`.

**Its target and item buttons are secure children of the window.** prior art, `ActionButtons.lua:99`, `:378`. A frame with a secure child is locked in combat too (note 33, section C). So once the first button is made, the window can probably not be shown, hidden, moved or sized in a fight, by anyone. Its ordinary children, and the ongoing window, should stay free. unverified.

### Tabs

- **The steps in progress have a window of their own on the top edge** (`pinOngoingSteps` is `ABOVE` by default), just where our tabs would go. prior art, `Guidelime.lua:163`; `MainWindow.lua:699-749`. Put the row on top of that window while it shows, else on the main one. Decide on purpose what the row does when Quests hides it.
- With `MOVABLE` the ongoing window stands elsewhere. Leave it shown.
- For Quests hide `scrollFrame`, `titleBox`, `titleLine`, `pinnedStepsFrame`, the search parts and the ongoing window. Never the main window.
- **Guidelime shows its header, pinned steps and ongoing window again at each full redraw**, and that is often. prior art, `MainWindow.lua:527-772`; `Events.lua:98-101`. Post-hook `Show` on each and hide it again, with a guard against loops. Nothing shows `scrollFrame` again.
- For Guide, do not guess what should be seen. Remember Guidelime's own last wish for each frame from the hooks, without our own calls, and repeat it.
- Leave the target and item buttons where they are, on both tabs.
- Never move or size the window. Guidelime saves the place it reads from it. prior art, `MainWindow.lua:229-260`.

### Look

- The background is an ordinary backdrop, set once and touched again only by the opacity slider. prior art, `MainWindow.lua:775-783`; `Options.lua:229-238`. So a shell of DaylightUI's on a child frame of ours, with the old backdrop at alpha 0, should hold without a timer.
- Way back: black at the player's `mainFrameAlpha`, and a white border unless that is 0.
- Step frames are made as needed, and made anew after a change of width or font. The only sign that a layout is over is the last `SetPoint` on `scrollFrame` (`:379`). It is a side effect, it also comes with the search, and it is silent while no guide is loaded.
- **Leave the step colors.** Blue behind a step means optional, green a search hit. prior art, `MainWindow.lua:315-325`, `:687-691`. Text colors are codes from the player's settings for the whole account. So the look can never be complete.

### Conflicts

Questie has a quest tracker of its own, and every Guidelime player has Questie. DaylightUI asks which one to use, and has a bridge for it. verified (local), `DaylightUI/InstallerSteps.lua:1114-1117`; `DaylightUI_Quests.toc:38`. The Quests tab needs DaylightUI's; with Questie's, say so.

No skin by another AddOn was found.

### Recommendation

**Build, marked as not tested**: look and tabs. It is free, open to read and simple, and the easiest of the three to try. Check the names again if pull request 199 is merged.

## D. What this means for the core

| Need | Why |
| --- | --- |
| The guide says which side its tabs go, and against which frame | Below for RXP by default, above the ongoing window for Guidelime, above for Zygor, and not at all with `resizeup` |
| The guide says if its height may change | Not RXP, not Guidelime. Zygor sets its own at each drawing |
| "Hidden by us" and "hidden by the guide" are two things | RXP and Guidelime hide parts of their own, Zygor by its options. Each must get back just what it had |
| Hide again when the guide shows a part, without loops | RXP and Guidelime do it, at different moments. Zygor may |
| The window may come late, or never | Zygor and Guidelime always, RXP with V2 |
| `IsProtected()` is asked for each frame, each time in combat | One of the three is probably locked, one only at times |
| The quest list is placed by screen coordinates | An anchor could lock a guide's window, as in note 33 |
| A guide may have a look, tabs, or both | RXP brings its look through DaylightUI |

## Only the game can tell

For all three, with a quest item in the list:

1. `IsProtected()` on the host and on each part we hide, in and out of combat.
2. Tabs changed in a fight: no "action blocked", and the guide's own buttons still work after it.
3. No flicker when a step, quest or guide changes while Quests is up.
4. The order of layers: guide, tabs, quest list, item buttons.
5. After switching off, and after a reload: nothing of ours left in the guide's settings, colors or fonts.

RestedXP:

1. Do steps complete, and quests get taken and handed in, while the step boxes are hidden?
2. How does DaylightUI 3.4's skin look on 4.11.48, above all the guide's name in V2?
3. A drag and a resize while Quests is up.

Zygor:

1. Do steps go on while Quests is up, in and out of a fight, also over a long time? By the code they do.
2. Does a part flash up when Zygor draws itself, before we hide it again in the same frame?
3. Is the window protected after a drag of the action bar or a reset of the window, and does Zygor still draw in a fight then?
4. Do our panel and the list stay over the steps after a click raised the window, and under Zygor's menus?
5. Does our row stand right on the action bar, at other scales too?

Guidelime:

1. Is the window locked once a target or item button was made, and are its ordinary children free?
2. Scroll place and step heights after coming back from Quests, since steps are laid out unseen.
3. DaylightUI's tracker, Questie's and Guidelime together, with each choice of tracker.

Use easy enemies for the combat steps; Forever has no training dummies.

## Not found or not checked

- RestedXP: its own terms and prices (the pages refuse us); folder names and Forever state of the other restyles; whether its libraries, guide files or importer touch the quest tracker; whether its team would take a small official hook.
- Zygor: whether the free account covers Forever; names in builds after 1.6.
- Guidelime: any word from its author on skins or hooks; the license on its Wago page; the code in pull requests 199 to 201.

## Added while building (2026-12-28)

RestedXP 4.11.48 and Guidelime 6.027 were read again as installed on this machine. Still nothing was run in the game.

RestedXP:

- **Timer bars hang under the window too.** With the boxes above, in V1 and in V2, the first bar lies in the footer and each further one below it, so a second bar stands where our tabs go. `Timers.lua`, `SortTimers`. The bars come from LibCandyBar, with `UIParent` as their parent, so they lie over our list and do not have the window's scale.
- **A new home with hidden boxes:** RestedXP hides the game's own question and confirms from an `OnUpdate` of the step. With hidden boxes neither happens. `functions.lua:2729-2736`. So Guide Tandem opens Guide for such a step.
- **Drags and sizing** of both windows go through `StartMoving`, `StartSizing` and `StopMovingOrSizing` of the window's frame.
- **Hiding** is followed by post-hooks on `Show`, `Hide` and `SetShown` of the hidden parts, not on `OnShow` as proposed above: only the call tells what RestedXP itself wants of a part.
- **The V2 step list loses its scroll bar while Quests is up.** RestedXP shows the list and then fits the bar. We have hidden the list again by then, so the bar goes away, and without it the mouse wheel does nothing. After the Show for Guide we call the list's own `UpdateScrollbar` and `ScrollToActive`. verified (local), `UI/V2/Core.lua`, `SetSnapshot`, `MoveScroll`, `FixScroll`.
- **The V2 close button sticks out** 8 over the window's top edge. The row keeps clear of it. verified (local), the same file.
- **DaylightUI's skin misses some texts:** those of the current steps and the list rows in V1, the guide's name in V2, and the titles of the item and target windows. That belongs in DaylightUI. verified (local), `DaylightUI_Skins/Packs/Addons/RXPGuides.lua`.

Zygor 1.6, verified (local), `BugReport.lua`, `Guide.lua`, `ZygorGuidesViewer.lua`:

- **The end of a guide has frames of its own** in `ZGV.BugReport.GuideRating`: `GuideRatingViewer` with the faces and a text box, `NoRatingFrame` and `CancelledRatingFrame` with big buttons, and `ZygorPopupOn`. Each is made when first needed, as a child of `Border`, over the place of the steps. So hiding `Scroll` does not take them away.
- **Zygor asks which of them is visible** to give the window its height. So they may be see-through, but never hidden.
- **The faces can move to a popup** when the window is too low: `GuideRatingViewer` then gets `ZygorPopup` as its parent.

Azeroth Pilot Reloaded 7.10.0, a fifth guide the owner added later, verified (local), `APR-Core/ui/route/`:

- **It folds in an unusual order:** all of its work first, and `collapsed` last.
- **In a fight** it does not lay out its panels: `UpdatePanelHeight` and `RefreshSnappedFrames` do nothing.
- **Refreshes of the optional quests wait** while a step or the quest log is being drawn (`contentUpdateActive`, `questUpdateDepth`). They run at the end of it, so what we hid is shown or hidden once more then. `FillersFrame.lua`, `CurrentStepRows.lua`.
- **The list with the order of quests unfolds itself** when it is put under the window, with a click on its own button.
- **A registered skin** changes all of its windows, not only the guide's.

Guidelime:

- **Its target and item buttons are in the column of DaylightUI's quest item buttons,** with both at their defaults. They are 32 wide and reach 36 out of the window, or 54 on the right behind the scroll bar, which itself reaches about 15. verified (local), `ActionButtons.lua`, `MainWindow.lua`. DaylightUI's buttons go behind them.
- **A picked guide** is written to `GuidelimeDataChar.currentGuide` before the drawing. A reset of the same guide cannot be told from a drawing. verified (local), `Guides.lua`.
- **Pulling the ongoing steps away** writes `MOVABLE` after `StartMoving`, without a drawing. The option for the scroll bar moves the buttons without a drawing too. verified (local), `MainWindow.lua`, `Options.lua`.

Other restyles, looked up again:

- AzeriteUI's Zygor skin hooks `SetSkin` and sets no style table, so we do not see it. Its choice is in its own settings, out of our reach. prior art, `ZygorSkin.lua`.
- No public source was found for RestedUI, EUI-RestedXP and FUI-RestedXP, so their folder names stay unconfirmed. BestedXP calls itself a wrapper around RestedXP. documented, CurseForge, through a search.

## Sources

Read on 2026-12-28.

- RestedXP: [repository at v4.11.48](https://github.com/RestedXP/RXPGuides/tree/v4.11.48), [CurseForge](https://www.curseforge.com/wow/addons/restedxp-guide), [pull request 438](https://github.com/RestedXP/RXPGuides/pull/438) (the V2 rebuild), [RestedUI](https://www.curseforge.com/wow/addons/restedui).
- Zygor, official: [Forever release](https://zygorguides.com/blog/zygors-world-of-warcraft-forever-guides-are-now-available/), [build of 2026-12-04](https://zygorguides.com/blog/this-week-in-zygor-december-4th-2026/), [subscription](https://zygorguides.com/members/subscription), [terms](https://zygorguides.com/blog/zygor-guides-llc-terms-conditions/), [action buttons](https://zygorguides.com/support/manual/action-buttons).
- Zygor, through others: ZygorForgeSkin (`bhuddleston42/ZygorForgeSkin`, `Skin.lua`), KstyleUI (`korallis/KstyleUI`, `KstyleUI_Skins/Addons/Zygor.lua`), XpieUI (`xpie-29/XpieUI-Forever`, `XpieUI_Zygor/Zygor.lua`), MelloUI (`MelloCro/MelloUI`, `MelloUI_Route/Guides.lua`), AzeriteUI (`JuNNeZ/AzeriteUI5-JuNNeZ-Edition`, `Components/Misc/ZygorSkin.lua`), TouchPlay (`myi1/TouchPlay`, `addon/TouchPlay/Zygor.lua`), and the analysis `chechooxd/AzerothRoute` (`docs/`), all on GitHub. [NativeUI and Tweaks](https://www.curseforge.com/wow/addons/zygors-nativeui-and-tweaks) and [miniZygor](https://www.curseforge.com/wow/addons/minizygor): their pages only.
- Guidelime: [repository at 8aeb4e5](https://github.com/max-ri/Guidelime/tree/8aeb4e591a700e84faccdcf9e61805a087874dcc), [CurseForge](https://www.curseforge.com/wow/addons/guidelime), [Guidelime for Polestar](https://github.com/Kietvw/guidelime-polestar), [Questie](https://www.curseforge.com/wow/addons/questie).

## Verification

A second reader checked the claims on the three AddOns before this note was written. While writing it, these were read again at the source and hold:

- RestedXP: the `OnHide` script, saving at logout, the global `RXP`, the timer bars, V1 showing the list again and setting the height, the hearthstone's `OnUpdate`, and the defaults for `anchorOrientation`, `activeTheme`, `enableThemeLiveReload` and `enableV2Interface`.
- Guidelime: the Forever `.toc`, how the windows are made, the secure buttons as children, the `ABOVE` default and the debug-only table.
- Local: the old field names in DaylightUI's RestedXP skin, DaylightSPF's conditions, and DaylightUI's choice of tracker with Questie.

Zygor's names could not be checked at the source then. They were later, in the installed files (section B).
