# 44. The conventions of DaylightUI, and whether our plugins follow them

Read from the code of DaylightUI 3.5.3 on 2026-12-31 by four readers; a fifth checked each claim. Facts and places only, no code of theirs. Nothing was tried in the game. Line numbers of our own files move.

**Tags:** everything here is [code], read in the installed AddOn, unless it says otherwise.

## Reset arrow on a changed setting, for our own rows too

- **Ours:** partly. **Work:** medium.
- **The player sees:** A small round arrow stands left of a control while its value differs from the default. It lights up under the mouse, says "Reset", makes half a turn when clicked, and Undo can take the reset back.
- **Where:** `DaylightUI/Options/Widgets.lua:5181` (arrow), 5384-5387 (only for value rows), 5401-5402 (shown while changed and usable); `DaylightUI/Options/Registry.lua:671`, 682, 699, 713-1229 (Undo)
- **For a plugin:** Automatic for native toggle, slider, dropdown, color and gradient rows. For a custom row: draw our own. The button is public: API.IconButton (1.18) with his picture ui-reset.png. The Undo part has no public call. It works only through the internal DaylightUI.Options.Undo.Run(row.page, row.item, "reset", fn), where row.page and row.item are already set when build(row) runs.
- **Our plugins:** Native rows have it. Custom rows never do: about 45 uses of our row kit (`Lustre/PageKit.lua:80-125`, 154-182, 315-347, 410-467). Lightning Bug's settings have none (`!LightningBug/PageSettings.lua:90-116`).
- **Advice:** Do it, in two steps. First turn plain menus and switches into native rows (see the entry on native rows); they get the real arrow for free. Then, for rows that must stay custom (tiles, settings per bar or item), let the kit take two optional functions, changed() and reset(). Show the arrow only while changed() is true and the row is usable: left of the control, or right of the heading for tiles. Run reset inside Undo.Run, and plainly if that is missing, then API.RefreshOptions. It will look very close but not identical: tan at rest, accent color on hover, the tooltip after 0.3 s. The half turn needs our own small animation (me.Tween, 1.32). No arrow on "Settings for" pickers, since they are not settings. Also ask the author for a public call.

## A mark in the sidebar for "this page has changed settings"

- **Ours:** not for us. **Work:** small.
- **The player sees:** The dot in the sidebar is a module's on/off switch: filled in the accent color means on, a ring means off. It does not mark changed settings. DaylightUI has no such mark; the only sign of a change is the arrow on each row.
- **Where:** `DaylightUI/Options/Widgets.lua:6870-6950` (the dot); `DaylightUI/Options/Nav.lua:77-81`, 186, 842-936 (what a sidebar row can show); `DaylightUI/PatchNotes.lua`, about line 2905 (version 0.7.4 removed an orange dot beside changed settings and kept the arrow)
- **For a plugin:** Not possible with public calls. A plugin's sidebar entry has no dot, and its name is copied once at registration. Only internal code could add a mark. Counting changes is possible: API.SettingRows and API.IsDefault (1.26) for native rows, our own comparison for custom rows.
- **Our plugins:** None of our plugins has a mark or a count.
- **Advice:** Do not draw our own dot: it would look like his on/off switch and mean something else. The nearest honest option is one line at the top of our pages, such as "5 settings on this page are changed", next to his own Reset page button, and perhaps the same counts on our Overview pages. Suggest the mark to the author; if he adds it, all pages get it.

## Use his own rows for plain settings

- **Ours:** partly. **Work:** medium.
- **The player sees:** Every menu, switch and slider looks and reacts the same: arrow, Undo, tooltip, light under the mouse, sound and controller support.
- **Where:** `DaylightUI/Options/Widgets.lua:3888-3891` (toggle), 4822-4893 (dropdown), 5299-5402 (what every row gets)
- **For a plugin:** Automatic with row types toggle, slider, dropdown, color, button and text (API.md, row table).
- **Our plugins:** Lustre draws its own menus and switches where native rows could do: `CombatText/Page.lua:285-306`, 364; `Weather/Page.lua:229-252`; `DayArc/Page.lua:146-162`, 215; `Cursor/Page.lua:256-277`; `Banners/Page.lua:233-259`; `Festive/Page.lua:219`; `Tooltips/Page.lua:211-223`; `CastBar/Page.lua:431`. Sundry and Guide Tandem mostly use native rows.
- **Advice:** Convert these first. It is the biggest gain for the work, because it solves the arrow, Undo, hover, tooltip and controller at once. Keep custom rows only for tiles with pictures and for rows that edit a picked bar or item. Check each one: some menus do more than save one value, such as the place of a banner.

## Undo button and Ctrl+Z

- **Ours:** partly. **Work:** medium.
- **The player sees:** An Undo button in the window's head and Ctrl+Z take back the last change, up to 20 steps. The row that changed is shown and flashes.
- **Where:** `DaylightUI/Options/Registry.lua:713-1229`; `DaylightUI/Options/Panel.lua:237-242`, 445-461, 801-840, 866-915
- **For a plugin:** Automatic for native rows. me.Set, me.SetSetting and me.ResetSetting called from our own button are not recorded, and there is no public call for it. Internal route: Options.Undo.Run(row.page, row.item, "button", fn).
- **Our plugins:** Lustre's tiles and menus save with me.Set and have their own one-step Undo row (`Lustre/LookEdits.lua:58-171`). After a tile click, Ctrl+Z therefore takes back an older, different change. Guide Tandem's "Your guide" is left out on purpose (`Page.lua:74-94`).
- **Advice:** Put our saves (page.Save and page.Around) inside Undo.Run, guarded so they still work without it. Then his Undo takes back the click the player just made. This fixes a real surprise, not only a look. Keep our Undo row until it is tested in game.

## Reset page resets everything on the page

- **Ours:** partly. **Work:** small.
- **The player sees:** One "Reset page" button, clicked twice, puts the whole page back. Undo takes it back as one step.
- **Where:** `DaylightUI/Options/Panel.lua:225-235`, 1007; `DaylightUI/Options/Registry.lua:441-447`, 704-710
- **For a plugin:** Automatic for native rows. Custom rows need the page field resetAll, which works for plugin pages but is not in API.md.
- **Our plugins:** 14 Lustre pages have resetAll (`Lustre/Core/Plugin.lua:527-812`). The Color page does not (543-578), so its gradients stay. Sundry's invite words are not reset (`Sundry/Invite.lua:146-155`). Lightning Bug has no reset button (`!LightningBug/PageSettings.lua:90-116`).
- **Advice:** Add the invite words to Sundry's reset and a reset button to Lightning Bug. On the Color page, either reset the gradients too or say on the page that they stay; that is the owner's choice, because they are DaylightUI's own colors. A reset that quietly skips things breaks trust.

## Main switch on the card's title line

- **Ours:** partly. **Work:** large.
- **The player sees:** A feature's on/off switch sits on the title line of its card. When it is off, the card's settings are out of the way.
- **Where:** `DaylightUI/Options/Widgets.lua:5410-5573`
- **For a plugin:** Public field switch, only on cards of our own pages. Cards added with AddOptionsGroup cannot have it.
- **Our plugins:** Sundry does it (`Sundry/Page.lua:32-66`). Guide Tandem's Tabs card uses a plain row (`GuideTandem/Page.lua:181-208`). Lustre builds its cards with AddOptionsGroup (`Lustre/PageKit.lua:294-310`) and uses plain rows.
- **Advice:** Change Guide Tandem now; it is small. Lustre would need its pages registered in another way, so do that only together with tabs or another rebuild.

## Row feel: light under the mouse, whole row clickable, explanation in a tooltip

- **Ours:** partly. **Work:** small.
- **The player sees:** A row lights up faintly under the mouse and shows its explanation as a tooltip. A switch flips from a click anywhere on its row.
- **Where:** `DaylightUI/Options/Widgets.lua:5307-5320` (light and tooltip, not for custom and text rows), 3888-3891 (click)
- **For a plugin:** Automatic for native rows. Custom rows draw it themselves. API.md says the explanation stands under the row; the code shows a tooltip.
- **Our plugins:** Lustre's switch row reacts only on the switch itself, has no light, and prints its explanation in the row (`PageKit.lua:315-347`). Sundry's invite words row has no light.
- **Advice:** Put the light, the tooltip and the full-row click into our kit once, so that all custom rows get them. Keep words in the row only when they explain why something cannot be used.

## Picture tiles: soft hover, his check mark, click sound

- **Ours:** partly. **Work:** small.
- **The player sees:** Choices change color softly under the mouse, the chosen one is clearly marked in the accent color, and a click is heard.
- **Where:** `DaylightUI/Options/Widgets.lua:1909-2005` (hover, press and sound on icon buttons); `DaylightUI/Motion.lua:10` (speeds)
- **For a plugin:** Draw our own, with public parts: API.Icon and API.Light (1.18), me.Tween (1.32). His icon picture ui-check.png is a file name, not a promise.
- **Our plugins:** Lustre's tiles are square, change color at once, make no sound and use the game's check mark (`PageKit.lua:369-401`).
- **Advice:** Change the one function that makes the tiles: eased color, his check mark, the sound. It shows on almost every Lustre page, so a small change goes far.

## Soft click sounds

- **Ours:** partly. **Work:** small.
- **The player sees:** Buttons and switches make a soft click, which follows the player's sound choice.
- **Where:** `DaylightUI/Sound.lua:28-44` (kinds), 459-477 (turns the game's menu click into the soft one)
- **For a plugin:** Automatic for his buttons and rows. For our own, call the game's PlaySound with SOUNDKIT.IG_MAINMENU_OPTION; he replaces it. No public sound call was found.
- **Our plugins:** Nothing of ours plays this sound: not Lustre's tiles and not the Info Bar's small buttons (`Lustre/InfoBar/Page.lua:445-468`).
- **Advice:** Add the game's click to our own tiles and buttons. One line each, and the player's choice is respected.

## A second click to confirm

- **Ours:** partly. **Work:** small.
- **The player sees:** A button that loses something asks for a second click. Its text turns amber and goes back after 3 seconds, and a fast double click does not count.
- **Where:** `DaylightUI/Options/Widgets.lua:3650-3720`, 5102; an example that says what stays: DaylightUI_Chat/`Hub.lua:139-142`
- **For a plugin:** confirm on a button row works in the code but is not in API.md. In our own windows, draw it ourselves.
- **Our plugins:** Lustre uses confirm once (`Currency.lua:461-466`). Presets has its own without time limit, guard or color (`Presets/Page.lua:270-286`, 390-403). Sundry waits 5 s (`Trades.lua:327-341`), Lightning Bug 4 s (`PageBugs.lua:110-130`). Lightning Bug's "Clear all" works at one click (`PageBugs.lua:899-909`).
- **Advice:** Use the same rules everywhere: 3 seconds, a short guard, amber text. Give Lightning Bug's Clear all a second click with words that pinned ones stay. It protects against real loss.

## Tabs on long pages

- **Ours:** misses. **Work:** medium.
- **The player sees:** A long page is split into tabs at the top, so the player scrolls less.
- **Where:** `DaylightUI/Options/Widgets.lua:6001-6023`; `DaylightUI/Options/Panel.lua:952-984`, 1011-1025
- **For a plugin:** Public field tab on cards of our own pages. It is removed from AddOptionsGroup cards, which join the tab of the card before them (`DaylightUI/API.lua:1947`).
- **Our plugins:** No plugin of ours uses tabs. Info Bar, Cursor and Cast Bar are long single pages in Lustre.
- **Advice:** Try it on the Info Bar page first (Bars and items, Settings, More AddOns). If it feels right, do Cursor and Cast Bar. Decide together with the title-line switch, since both depend on how Lustre adds its cards.

## Search finds a setting, jumps to it and flashes it

- **Ours:** partly. **Work:** small.
- **The player sees:** Typing in the search line finds settings by name and by related words. A click opens the page at that row, which flashes.
- **Where:** `DaylightUI/Options/Results.lua:69-72`, 220; `DaylightUI/Options/Widgets.lua:6206-6220`; `DaylightUI/Options/Panel.lua:1563-1627`
- **For a plugin:** Public field search for extra words. The jump uses the row's key. Native AddOptionsGroup rows lose their key (`DaylightUI/API.lua:1913-1919`), so a click opens the page without scrolling. A custom row keeps a key if it has one, which API.md does not mention.
- **Our plugins:** Lustre gives search words but its kit passes no key (`PageKit.lua:80-125`). Sundry's switches and menus, and Guide Tandem's rows apart from its Overview, have no search words.
- **Advice:** Add search words to Sundry and Guide Tandem, and a key to Lustre's custom rows. Tell the author about the lost key on native rows.

## Plugin color in the sidebar

- **Ours:** partly. **Work:** small.
- **The player sees:** Each plugin has its own small diamond in its color beside its name.
- **Where:** `DaylightUI/Options/Plugins.lua:287-293`; DaylightUI/API.md, from line 2130
- **For a plugin:** Public field color in RegisterPlugin. Without it, a shade is given by load order.
- **Our plugins:** Lustre, Guide Tandem and Sundry give no color (`Core/Plugin.lua:15` in each), so a color can change when another plugin is installed.
- **Advice:** Choose one fixed color per plugin from the V2 colors. One line each, seen every time the window opens.

## Movers: a Settings button that goes to the right setting

- **Ours:** partly. **Work:** small.
- **The player sees:** In unlock mode each handle can be dragged, resized with the wheel and reset with a right-click. Its settings button opens the page at the right row.
- **Where:** `DaylightUI/Movers.lua:1186-1262`, 1367-1398; `DaylightUI/API.lua:2026-2044`
- **For a plugin:** Public: RegisterMover options page, setting and scope (1.22).
- **Our plugins:** Lustre's three movers give no setting (`DayArc/Arc.lua:148`, `InfoBar/Bars.lua:334-336`, `InfoBar/Activity/Card.lua:151`).
- **Advice:** Add setting = "infoBar.on" to the Info Bar's movers; that row is native (`InfoBar/Page.lua:1333-1340`). Day and Night needs a native "Show it" switch first.

## Fade settings in the same words, and the piece shows while its page is open

- **Ours:** partly. **Work:** small.
- **The player sees:** Everything that can fade has the same rows in the same order: Opacity, Visible, Faded opacity, Show on mouseover, Delay. While its page is open, the faded piece shows itself.
- **Where:** `DaylightUI/Fade.lua:295-310`, 790-793, 1773-1830
- **For a plugin:** API.RegisterFade is public. Its field page, which shows the piece while that page is open, works in the code but is not in API.md.
- **Our plugins:** Day and Night and the Info Bar use other words, such as "How visible when faded" (`DayArc/Page.lua:285-307`, `InfoBar/Page.lua:1047-1082`). Neither gives page (`Arc.lua:153-160`, `Bars.lua:341-348`), so our pages warn that the piece may not be seen now (`DayArc/Page.lua:53-54`, `InfoBar/Page.lua:181`).
- **Advice:** Use his words and order, and pass page. Then the player sees what is being changed, and the warning can go.

## Windows fade in and out, with a sound

- **Ours:** misses. **Work:** medium.
- **The player sees:** His windows rise and fade in with a quiet sound, and fade out when closed.
- **Where:** `DaylightUI/Motion.lua:410-445`; `DaylightUI/Windows/Feel.lua:17-25`
- **For a plugin:** The window helper is internal. Public parts: API.Fade, and Pop, SlideIn and Tween (1.32). No public call was found for the window sounds.
- **Our plugins:** The Activity window appears and goes at once and silently (`Lustre/InfoBar/Activity/Window.lua:424`, 438). Lightning Bug's window does the same (`!LightningBug/Window.lua:877`, 907). No AddOn of ours uses the public fade calls.
- **Advice:** Fade both windows in and out with the public calls, and skip it when the player has motion off. Lightning Bug must still open at once without DaylightUI, and a failed fade must never hide an error window.

## Short line under the page title

- **Ours:** partly. **Work:** small.
- **The player sees:** Under a page's title stands one short line. If it is too long it is cut, and the rest shows under the mouse.
- **Where:** `DaylightUI/Options/Panel.lua:196-214`
- **For a plugin:** Public page field desc.
- **Our plugins:** Many Lustre pages have two or three sentences, for example Info Bar, Day and Night, Cursor and Cast Bar (`Lustre/Core/Plugin.lua:687`, 706, 725, 799).
- **Advice:** Put the most useful sentence first and keep it short. Move the rest into the page. It is text only.

## Dropdown menus

- **Ours:** partly. **Work:** small.
- **The player sees:** A flat box with a small arrow. A second click closes the list, and a name that is cut off shows in full under the mouse.
- **Where:** `DaylightUI/Options/Widgets.lua:4822-4893`
- **For a plugin:** Automatic for native dropdown rows. Otherwise draw our own.
- **Our plugins:** Lustre's own menu is a standard button with an arrow. It has no tooltip for a cut name and does not close on a second click (`PageKit.lua:154-182`).
- **Advice:** Most of these menus should become native. For the rest, add the tooltip and the second click to the kit.

## Units on slider numbers

- **Ours:** partly. **Work:** small.
- **The player sees:** Numbers show what they mean: %, px, x, s or yd.
- **Where:** `DaylightUI/Options/Widgets.lua:3724-3744`; `DaylightUI/Options/Registry.lua:65`
- **For a plugin:** Public field unit with px, % and x. The units s, c and yd work in the code but are not in API.md.
- **Our plugins:** Missing on Turning speed (`Lustre/PortraitPage.lua:1111-1121`), widths, text size and delay of Day and Night (`DayArc/Page.lua:258-307`), the Info Bar's delay (`InfoBar/Page.lua:1075-1082`), most Cursor sliders (`Cursor/Page.lua:447-509`) and Combat Text (`CombatText/Page.lua:271-283`).
- **Advice:** Add px to sizes, x to speeds and s to seconds. First check that an unknown unit does no harm. Small work, clearer numbers on many pages.

## Rows that cannot be used are dimmed as a whole

- **Ours:** partly. **Work:** small.
- **The player sees:** A setting that does nothing right now is faint, with its name, and cannot be clicked. Its reset arrow is hidden.
- **Where:** `DaylightUI/Options/Widgets.lua:5389-5402`
- **For a plugin:** Automatic for native rows with the public field disabled.
- **Our plugins:** Lustre's own rows dim only the switch or the tiles, to 0.4 instead of 0.35, while the name stays bright (`PageKit.lua:315-347`, 410-467).
- **Advice:** Dim the whole row in the kit, except a line that says why it is off.

## One picture for one action

- **Ours:** partly. **Work:** small.
- **The player sees:** Close, reset, search, bug and check always have the same small pictures, tan at rest and in the accent color under the mouse, with a tooltip.
- **Where:** `DaylightUI/Options/Widgets.lua:1909-2005`; an example of use: `DaylightUI/Options/Nav.lua:584`
- **For a plugin:** Public: API.IconButton and API.Icon (1.18).
- **Our plugins:** None of our AddOns uses API.IconButton. The Info Bar page has its own small buttons, which change only their opacity (`Lustre/InfoBar/Page.lua:445-468`).
- **Advice:** Use API.IconButton on the Info Bar page and in the Activity window. Less code of ours and the right look at once.

## One highlighted main button

- **Ours:** partly. **Work:** small.
- **The player sees:** In a window, the one button the player most likely wants stands out. The others are plain.
- **Where:** DaylightUI/API.md (API.MainButton, 1.8)
- **For a plugin:** Public: API.MainButton (1.8).
- **Our plugins:** Only Lightning Bug uses it (`!LightningBug/Look.lua:383`). "Say grats" on the Activity card is a plain button (`Lustre/InfoBar/Activity/Card.lua:132`).
- **Advice:** Use it for "Say grats" and at most one button per window.

## Live sample on top of the page

- **Ours:** follows. **Work:** small.
- **The player sees:** Pages about looks show a live sample that changes with every setting.
- **Where:** `DaylightUI/Options/Registry.lua:391-419`; `DaylightUI/Options/SampleStrip.lua:940`
- **For a plugin:** Public page field sample (1.22) with frame, Refresh and hint.
- **Our plugins:** Lustre has a shared helper for it (`PageKit.lua:213-288`). Sundry and Guide Tandem change no looks that need one.
- **Advice:** Nothing to do. Keep using the helper for new pages.

## Samples in test mode

- **Ours:** misses. **Work:** small.
- **The player sees:** With /dui test or unlock mode on, parts show sample content. A small box lets the player hide each part.
- **Where:** `DaylightUI/TestBox.lua:1-20`; DaylightUI/API.md, about line 2086
- **For a plugin:** Public: RegisterTestPart, and me.IsPreviewing(key) (1.7).
- **Our plugins:** None of our plugins registers a test part. It matters most for Lustre's Activity card, which normally shows only when something happens.
- **Advice:** Add it for the Activity card, so the player can place it without waiting for an event.

## Motion switch

- **Ours:** partly. **Work:** small.
- **The player sees:** One switch turns off all movement. Everything then jumps straight to its end state.
- **Where:** `DaylightUI/Motion.lua:1-17`
- **For a plugin:** Public: API.MotionOn (1.7) and API.Speed. The public animation calls follow it.
- **Our plugins:** The glow of Lightning Bug's button pulses without asking (`!LightningBug/Button.lua:264-277`, 432).
- **Advice:** Ask API.MotionOn before the pulse when DaylightUI is there, and show a steady glow instead.

## Text colors by meaning, and words for empty lists

- **Ours:** partly. **Work:** small.
- **The player sees:** White for titles and values, soft white for sentences, tan for labels, dim for what is not available; green, amber and red only for a state. An empty list says so in tan.
- **Where:** `DaylightUI/Style.lua:247-253` (sizes), 656-672 (colors); `DaylightUI/Mail/LedgerPage.lua:223`
- **For a plugin:** Public: API.Colors, and API.Text with size names.
- **Our plugins:** Mostly followed: Sundry's "No trades yet." is tan (`Trades.lua:357-359`). Sundry's trade tooltip (`Trades.lua:254-267`) and Guide Tandem's "locked" tooltip (`Tabs.lua:29-35`) use no roles.
- **Advice:** Color those two tooltips by the same roles.

## Chat lines start with the AddOn's name in color

- **Ours:** partly. **Work:** small.
- **The player sees:** A message in chat shows at once who speaks: a colored name, a colon, then the text.
- **Where:** `DaylightUI/Core.lua:127-131`
- **For a plugin:** Draw our own; it is one line.
- **Our plugins:** Lustre (`Core/Plugin.lua:976-978`), Guide Tandem (`Core/Plugin.lua:97-99`) and Sundry (`Core/Plugin.lua:114-116`) print a plain name with a colon. Lightning Bug prints a gold name without a colon (`Slash.lua:7-9`).
- **Advice:** Give all four a colored name and a colon, in the same color as the plugin's diamond.

## Tooltips say what a click does, and why it waits in combat

- **Ours:** partly. **Work:** small.
- **The player sees:** The last tooltip line says what a click does. In a fight it says that it works after combat.
- **Where:** DaylightUI_InfoPanel/`DataTexts.lua:571-572`, 592
- **For a plugin:** Draw our own. For data texts made with me.AddDataText (1.6), tip.Hint is public.
- **Our plugins:** Lustre's Info Bar items drop the click line in a fight without a word (the items' `Location.lua:223-225`, `Clock.lua:77-79`, `Bags.lua:270-272`).
- **Advice:** Keep the line and add "(after combat)". Otherwise the player thinks the click is broken.

## Controller support in the options

- **Ours:** partly. **Work:** medium.
- **The player sees:** A controller moves from row to row, and Y resets the chosen one.
- **Where:** `DaylightUI/Options/Widgets.lua:1733`; `DaylightUI/Options/Panel.lua:1301-1307`
- **For a plugin:** Automatic for native rows. By the code, a custom row is no stop for the controller, and no public call was found to change that.
- **Our plugins:** Lustre's custom rows are skipped as rows.
- **Advice:** No separate work. Every row that becomes native solves it there. Tiles remain open.

## Windows remember their place; a right-click resets it

- **Ours:** partly. **Work:** small.
- **The player sees:** A window is dragged by its head and opens there again. A right-click on the head puts it back.
- **Where:** `DaylightUI/Windows/Frame.lua:812-882`
- **For a plugin:** The helper is internal, so draw our own.
- **Our plugins:** Lightning Bug saves its place and resets it with a right-click on the corner grip (`!LightningBug/Window.lua:534-567`). Lustre's Activity window has a saved place (`InfoBar/Activity/Window.lua:289-290`); no right-click reset was seen there.
- **Advice:** Let a right-click on the head reset both windows, and say so in the tooltip.

## Question box

- **Ours:** partly. **Work:** small.
- **The player sees:** Important questions come in one kind of box with a clear Yes and No. Escape closes it, and Enter answers Yes.
- **Where:** `DaylightUI/Options/Widgets.lua:7075-7130`, 7308-7315
- **For a plugin:** Internal (W.Ask). Draw our own with public buttons.
- **Our plugins:** Guide Tandem has its own box, where Escape means later (`GuideTandem/Ask.lua:182-192`).
- **Advice:** Keep ours and add a close X that does the same as Escape. Do not depend on the internal box.

## Setup guide for a plugin

- **Ours:** misses. **Work:** medium.
- **The player sees:** After DaylightUI's own setup, each plugin can show a few pages once. They can be opened again from the Plugins page.
- **Where:** `DaylightUI/InstallerPlugins.lua:1-30`; DaylightUI/API.md:1225-1253
- **For a plugin:** Public: me.AddInstaller and me.ShowInstaller (1.10).
- **Our plugins:** None of our plugins has one.
- **Advice:** Worth it only for Lustre, where almost everything is off at first: one page to choose a look, one for the Info Bar. Owner decides, because it is one more window at login. Not for Sundry or Guide Tandem.

## Commands under /dui

- **Ours:** partly. **Work:** small.
- **The player sees:** One command, /dui, with a word for each part.
- **Where:** `DaylightUI/Core.lua:958-998`; `DaylightUI/API.lua:3937-3947`
- **For a plugin:** Public: me.RegisterCommand(word, fn, help). It refuses a word that is taken.
- **Our plugins:** Lustre has only /dui festive (`Festive.lua:297`) and /dui weather (`Weather.lua:438`).
- **Advice:** Add /dui lustre, /dui tandem and /dui sundry, each opening its page.

## NEW tag on fresh settings

- **Ours:** not for us. **Work:** small.
- **The player sees:** New settings carry a NEW tag for a while after an update.
- **Where:** `DaylightUI/Options/Widgets.lua:5341-5383`; `DaylightUI/Options/Registry.lua:1479-1503`
- **For a plugin:** Not usable by plugins as intended: the field since is compared with DaylightUI's version, not ours, and is not in API.md.
- **Our plugins:** Not used.
- **Advice:** Leave it. Our version numbers would give wrong tags. Could be suggested to the author.

## Translated texts

- **Ours:** misses. **Work:** large.
- **The player sees:** The window speaks the player's language.
- **Where:** `DaylightUI/Locales/Locales.lua:32-34`, 97, 124-138
- **For a plugin:** His translation table is his own. We would need our own texts.
- **Our plugins:** All texts are English only, as far as seen.
- **Advice:** Not now. It is a lot of text that still changes often. Decide after the first public releases.

## Not certain

- Nothing was run in the game. Everything here comes from reading the code.
- Whether the internal Undo.Run works cleanly from our plugin: one click that saves both our settings and DaylightUI's as one step, the right words in the Undo tooltip, and the same during a fight.
- Whether a reset arrow made with API.IconButton looks close enough beside a real one (tan instead of dimmer, accent color instead of his gradient, later tooltip).
- Whether the click sound on our tiles is heard exactly once, and follows the player's sound choice.
- Whether a key on a custom row makes search scroll to it and flash it. The code says yes.
- Several things work in the code but are not in API.md and may change with any update: resetAll, confirm, since, page on a fade, key on a custom row, and the units s, c and yd.
- Whether the Info Bar and the Day and Night scene really show while their page is open once page is passed to RegisterFade.
- How tabs work out with Lustre's cards, which are added through AddOptionsGroup. This may need the pages to be registered differently.
- Whether a controller can reach the buttons inside our custom rows at all.
- Which dot the owner saw. The code shows only the on/off dot of a module, in the accent color, which can be blue. If a dot was seen that came and went with changed settings, a screenshot would help.
- Owner's choice: should Reset page on Lustre's Color page also put back DaylightUI's own colors?
- Not every Lustre page was checked row by row, so there may be more plain menus and sliders without a unit than listed.
- Our line numbers may have moved, because other agents are editing the same files. Some Info Bar item files are named without their full folder.
