# ADR-0121: Guide Tandem: a guide AddOn and the quest list in one window

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (a plugin that gives Polestar DaylightUI's style, and docks the quest tracker and the guide as two tabs on Polestar's window; the same day: the same for RestedXP, Zygor Guides and Guidelime, and then Azeroth Pilot Reloaded); agent (how, the defaults; reversible)
- **Amended by:** [ADR-0122](ADR-0122-tandem-locked-in-a-fight-and-alone-on-the-windows.md) (fights, other style AddOns, companions) and [ADR-0123](ADR-0123-guide-tandem-one-guide-and-shortest-path-forever-apart.md) (the name, one guide at a time, Azeroth Pilot Reloaded, companions apart). The text below is as amended
- **Related:** ADR-0011, ADR-0016, ADR-0103, ADR-0108, ADR-0111, ADR-0117; [research 33](../research/33-polestar-in-daylightuis-look.md), [research 34](../research/34-restedxp-zygor-and-guidelime-as-hosts.md)

## Context

Other AddOns put Polestar and DaylightUI's quest tracker together. They move Polestar's window into the tracker, or move and scale it from outside. The owner finds they do not do it well. Research 33 found why it goes wrong: a window in another AddOn's frame, two AddOns that place the same frame, and changes to quest item buttons, which the game protects in a fight.

Polestar has an official Skin API. It has none for more tabs. DaylightUI has public calls for its shell, tabs, colors and borrowed settings, but none to place its quest list.

Then the owner asked for more guide AddOns. Research 34 found that they share nothing: no names, no theme system, no sign that a window was laid out again. Some save the size and place of their window, some make it late, one may have secure buttons in it, and one is already styled by DaylightUI. We have run none of the three. Azeroth Pilot Reloaded came after them (ADR-0123).

## Decision

**A separate AddOn**, `addons/GuideTandem`, All Rights Reserved like Lustre.

**A core and one adapter for each guide AddOn.** The core has the tabs, the quest list, fights, saving, giving back and the page. It names no guide AddOn and reads none of its fields. An adapter (`Guides/<Guide>.lua`) finds the window, hides and shows what is in it, says where our row may stand, and has the look. Its contract is in the AddOn's CLAUDE.md.

- DaylightUI is the only dependency. The guide AddOns are optional: without one there is no hook and no frame, and the page says so. One that loads late is picked up then, through the game's own `EventUtil.ContinueOnAddOnLoaded`.
- **One guide is set up at a time**, with its look and the tabs. All others are left alone (ADR-0123).
- **A guide's look has a switch.** One that DaylightUI styles itself gets a line that points there. A guide can have a look only, or tabs only.
- **A window whose AddOn saves its size keeps it.** Then DaylightUI's panel lies under the list and may hang out of the window, never out of the screen.
- **An error stops one part of one guide.** The tabs do not jump to another guide by themselves, but the player can pick one.
- **A guide that nobody has tried in the game with Guide Tandem says "Not tested yet" on the page.** That is each of them now. One whose names are not the ones we know is left alone.

**The four we never ran.** All their names are internal and checked before use.

- **RestedXP: tabs only**, on its V1 and its V2 window. DaylightUI has a look for it, and the page points to that switch. For Quests its step list and the boxes of the current steps are hidden, never the window. The row stands on the side without those boxes. When a step waits for something RestedXP does only while it shows (a new home, the spirit healer), Guide opens by itself, and that is not remembered as the last tab.
- **Guidelime: look and tabs.** The shell lies behind its two windows. The window itself is probably locked in a fight, so it is never shown, hidden, moved or sized.
- **Zygor: look and tabs.** The look is a style table of ours that inherits from the player's own, set after Zygor has started. For Quests we hide the toolbar, the steps, the progress bar and the blink around the window, and keep the window, its title and its guide tabs. The big button of a window without a guide is only made see-through, since Zygor asks it for the window's height. Hooks come only after Zygor has started, and only on methods of its frames and its action bar table: its start gives way inside its own functions, and a hook there stops it. Zygor goes on to its next guide by itself, so a new guide opens Guide without becoming the last tab.
- **Zygor's question at a guide's end** opens Guide too. On Quests, what Zygor lays over its steps there (the faces to rate the guide, the buttons for the next one) is see-through and takes no clicks. It is not hidden, for the same reason as the big button. Its popup with the same question is left alone.
- **Azeroth Pilot Reloaded: look and tabs.** The look is painted on its panels from outside. It has a way to register a skin, but that changes all of its windows. For Quests the step, the optional quests and the list with the order of quests go away. The window's panel is never sized or hidden. With one of its modern themes, or another AddOn's skin, our look stays off and the page says so.
- **Zygor upside down: no tabs.** With its option `resizeup` the title and the guide tabs are at the foot, and our panel, which hangs from the top, would cover them. The page names the option. We write no setting of Zygor's, its height included: it saves a height only where the player has set a fixed one.
- **Another AddOn with a look for the same window.** Those we know stop Guide Tandem (ADR-0122). A style that comes from anywhere else is taken as the player's own new one. The folders of the restyles for RestedXP could not be confirmed, so only a changed parent is noticed there.

What follows is Polestar's adapter, unless it speaks of the list.

**The look is a skin through Polestar's Skin API.** Its resolver reads DaylightUI's colors and font each time Polestar asks. Its painters put DaylightUI's own shell (`API.Skin`) on a frame of ours, so a border style from any plugin, Lustre's too, comes along without code for it.

- Polestar's buttons, tick boxes, text boxes, tabs, scroll bars, panels and menus get our own light painters (`Guides/PolestarControls.lua`): DaylightUI's surface colors, an edge, a thin light line, and the accent under the mouse. `API.Skin` would make about 30 textures for each of hundreds of buttons. The drawing is ours, not a copy of DaylightUI's.
- The accent is the one Polestar shows. So an accent the player picked in Polestar stays, as their text colors do. The border and the background always come from DaylightUI.
- Picking the skin is Polestar's setting. We remember the player's own, and put it back when the switch goes off and at every logout. Polestar keeps each of its profiles apart, so a profile gets its own skin back the moment another one comes, and so does a copy of the one in use. One remembered skin is enough, because only the profile in use ever has ours. The setups the player saves in Polestar are cleaned with the profiles. So Polestar's saved file never holds a skin that needs us.
- An error in a control's painter goes to the error handler once. Then Polestar's own drawing stands in for all controls. The windows keep our look, and the other way round.
- Picking another skin in Polestar turns our switch off. So does a saved setup with another skin than the one the player had. A setup with that one, a reset and another profile leave the switch on.
- Clients in Korean, Chinese and Japanese keep Polestar's fonts.

**The guide's window stays whole, and only the quest list moves.** This holds for every guide. For the Quests tab we hide what is in the window (for Polestar its body and progress bar) and lay the list over that place.

- The list keeps its parent, `UIParent`. It is placed by screen coordinates and not anchored to the window. DaylightUI's own checks stay content, and the window cannot become protected through it.
- While it is there its holder is not clamped to the screen. The holder is higher than a short list, and the game would push it up over the window's bars.
- When it goes home in a fight it is fully visible. DaylightUI fades it again after the fight.
- Its width, height, background and direction are borrowed with `me.Override`, its mover with `Movers.Suspend`, its fade with `Fade.Hold`. All of it goes back outside a fight.
- The row with the two tabs is ours, on the outer edge of the window: over it, or under it when the window grows upward. It takes the other side when the screen ends too soon, and the game holds it on the screen when neither side has room.
- Polestar's own tabs of open guides stay as they are, in each of its styles. Picking a guide there, in a menu or in the guide list opens the Guide tab. Its messages cannot tell us that: they come at each step too. So we hook the buttons and the functions a pick ends in.
- The quest item buttons are placed by DaylightUI. They stay beside the window on both tabs. Guidelime and Azeroth Pilot Reloaded have buttons of their own in that column. So an adapter can say how far those stick out (`ItemRoom`), and we make DaylightUI's distance that much wider while the list is on the window, only outside a fight. The room beside the list is never more than their gap, on the side the player has them, so they do not lie on the window.

**In a fight** the tabs are locked and nothing of ours that the player asks for acts until it ends (a changed switch waits in DaylightUI itself), while the guide and the quest list go on with their updates (ADR-0122). Borrowing the list and giving it back always wait for the end.

**The list goes home** when the window is hidden, in super compact, when the switch goes off, and at the first error in the tabs.

**Nothing opens on its own at the start.** A dot shows that something is new. A setting lets Quests open for a new quest, or for progress too. In a fight that waits for the end. It is not remembered as the last tab.

**The game's own tracker is not supported.** Its item buttons are protected, and our code near them can block them. The page asks for DaylightUI's tracker instead.

**We stay out while another AddOn has the same frames.** With one that is known to do the same work, Guide Tandem does nothing at all (ADR-0122). The tabs also stay away when any AddOn gave Polestar's or RestedXP's window another parent. The page says so, and chat says it once a session.

**Internals.** Each is checked before use.

| Internal | Used for | Without it |
| --- | --- | --- |
| `Polestar.Get`, `Set`, `On`, `Off` | Its settings | No look and no tabs; the page says so |
| `Polestar.UI.GuideFrame`: `frame`, `parts`, `Layout` | The window | No tabs; the page says so |
| `GuideFrame.CapHeight`, `Minimal` | Greatest height, super compact | Read from Polestar's settings |
| `Polestar.DB()`: `profiles`, `lookSnapshots`, `settings` | The player's skin back in the profiles not in use and in saved setups; telling a restored setup from another profile | Only the profile in use is looked after, and a restored setup leaves the switch on |
| `GuideFrame.TabStyleFrames`, `RenderTabStyle`; `Engine.SelectTab`, `OpenTab`, `SetGuide`, `StartNext` | A picked guide opens the Guide tab | A click on our own tab |
| `psSkin.box`, `psSkin.bar` of its tick boxes and tabs | Our colors on them | Polestar's drawing |
| `Items.GAP` | The room for the item buttons | 10 |
| `Items.GAP` and `Items.Follow` | The buttons further out, beside those of the guide. Never saved, and put back with the list | They stay in their own column |
| `GuideFrame.ApplyPosition`, `DragStart`, `DragStop` | The list follows a move | It follows at the next layout |
| `UI.NameTargets.Refresh` | Buttons over the guide | Left out |
| `UI.StepList`: `Toggle`, `On` | A click for the list of all steps opens Guide with that list | A click on our own tab |
| `DUI.Movers.Suspend`; the quest module's `Tracker.holder`, `view`, `SetHeight`, `Follow` | The list | No tabs; the page says so |
| `Tracker.ReportRows` | The dots and the number of quests in a fight | They come when the list's height changes, at the latest after the fight |
| Polestar's message `STEP_CHANGED` | A dot on Guide for another step | Only quest progress puts it there |
| `Tracker.Hovered`, `Tracker.contentHeight`, `Items.holder` | All and This zone, the list's height, the buttons' opacity | Left out, or the list's own height |
| `Tracker.going` | Whether DaylightUI is fading the list away | We end the fade early, and the list flashes |
| The size of `Tracker.view` (`OnSizeChanged`) | A companion under the list follows the glide to a new height | It follows at the next change |
| `DUI.Fade.Hold`, `DUI.Batch` | The list does not fade on its own, one redraw instead of two | Left out |
| `DUI.Style.AccentPair` | The far end of a gradient accent | One accent color |
| RestedXP: `RXP.settings`, `RXP.v2.IsEnabled`, `SortTimers`, `RXPFrame` with `GuideName`, `BottomFrame`, `CurrentStepFrame`; for V2 `v2.state` and `SetActiveStepsFrameAnchor` | The window, its parts and its layout | No tabs; the page says so |
| RestedXP: `BarContainer.bars`, `activeSteps` | Room for its timer bars, steps that wait | Left out |
| RestedXP V2: `guideSteps.UpdateScrollbar`, `guideSteps.ScrollToActive`, `closebutton` | The step list scrolls after Quests; the row clear of the button | Left out |
| Guidelime: `GuidelimeWindow` with its parts, `GuidelimeOngoingWindow`, `GuidelimeDataChar` (only read) | The look and the tabs | Left alone; the page says so |
| Guidelime: `showTargetButtons`, `showUseItemButtons`, `mainFrameShowScrollBar`, `currentGuide` in `GuidelimeDataChar` (only read) | Room for its buttons; a picked guide opens Guide | No extra room; a click on our own tab |
| Guidelime: `toggleMainFrame` | A window opened late | Found by an event |
| Zygor: `initialized`, `Frame` (`ApplySkin`, `Border`, `Controls`), `CurrentSkinStyle`, `SendMessage`, `AddMessageHandler` | Its look | No look; the page says so |
| Zygor: `Font`, `FontBold`, `Controls.StepNum.Step`, `Tabs.Pool` | DaylightUI's font | Zygor's own font there |
| Zygor: `MasterFrame`, `Frame.ShowSpecialState`, `Frame.ThinFlash`, and in `Frame.Controls` the `TabContainer`, `Toolbar`, `Scroll`, `ProgressBar` and `DefaultStateButton`; `resizeup` in `db.profile` (only read) | The tabs | No tabs; the page says so |
| Zygor: `BugReport.GuideRating` (`GuideRatingViewer`, `NoRatingFrame`, `CancelledRatingFrame`, `ZygorPopupOn`) | Its question at a guide's end out of the way on Quests | It lies under the quest list and can be clicked |
| Azeroth Pilot Reloaded: `CurrentStepScreenPanel`, `CurrentStepFrame_StepHolder`, `CurrentStepFrameHeader` with `MinimizeButton`; `APR.currentStep` (`UpdatePanelHeight`, `contentBackdrop`), `APR.fillersFrame`, `APR.RefreshSnappedFrames` | The tabs | No tabs; the page says so |
| Azeroth Pilot Reloaded: `SetPanelColor`, `ApplyTextStyle`, `RefreshTextAppearance`, `GetThemeStyle`, `GetSkinProviderName` | Its look, and whether it has another one | No look and the page says so; without the last one another AddOn's skin is not noticed |
| Zygor: `ActionBar` (`Frame`, `SavePosition`, `ToggleFrame`), `CurrentGuideName`, `CurrentStep`, `Frame.specialstate` | The row clear of its action bar; a new guide, step or question | Left out |
| Shortest Path Forever: `ForeverTrackerHost.IsAttached`, `IsAttachedToQuestTracker`; `ForeverTrackerCompanion` with `MarkDirty`; `ShortestPathForeverObjectiveTracker` | Its journey's place and look | Left alone; the page says so |
| Shortest Path Forever: `ForeverTrackerHost.IsLocked` | Going home from a locked column | Its own place may be ours until it lays out anew |
| Shortest Path Forever: `EndLayout`, `Header`, `usedBlocks` with `HeaderText`, `usedLines`, `SetStringText`; `scrollBar.Track.Thumb`; the game's `OBJECTIVE_TRACKER_COLOR` | Its look | No look and the page says so (`EndLayout`, `Header`, `usedBlocks`); the rest is left out |
| DaylightUI: `Items.SIZE`, setting `itemSide` | Room for the quest item buttons when the journey stands beside the list | 24, left |

## Consequences

- One window for the guide and the quests, in one look.
- An update of a guide AddOn or DaylightUI can take the tabs away until we follow. The look depends far less on that.
- Hooks on a guide's window stay until a reload. They do nothing while the list is not on it. With the switch off from the start there are none.
- While the list is on the window, DaylightUI shows its width, height and background as held by us.
- Item buttons for quests show beside the Guide tab too.
- Another guide AddOn is one more file and its fake for the specs. The core is proven with a made-up guide that differs from Polestar in every point of the contract.
- Everything here is tested against our own fakes only, Polestar's part too. Whether the game calls the list protected in a fight can only be seen in the game. The page says "Not tested yet" for every guide until a person has tried it.
- On a Zygor window that is upside down there are no tabs.

## Alternatives considered

- **An AddOn for each guide.** Two of them would fight over the one quest list, and each would hold a copy of the core.
- **Go to the next guide after an error.** The quest list would jump to a window the player did not pick.
- **Move Polestar's window into the quest tracker.** DaylightPolestar does this. It loses Polestar's own moving, sizing and hiding.
- **Give the list Polestar's window as its parent.** DaylightUI checks for this and undoes it, and in a fight it may be blocked.
- **Draw our own quest list.** Much work to end with a second one beside DaylightUI's, without its settings and plugins.
- **Put the tabs in Polestar's strip of guides.** That strip belongs to Polestar, is laid out again all the time and is not there in compact with one guide.
- **Hide the item buttons on the Guide tab.** Not possible in a fight, and unseen buttons can still be clicked.
- **A part of Lustre.** Lustre does not need a guide AddOn, and its players may not have one.
