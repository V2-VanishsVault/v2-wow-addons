# Guide Tandem

A free plugin for DaylightUI and your guide AddOn. It gives the guide the look of your DaylightUI, and puts your quests on the guide's window as a second tab.

Status: early development (0.x).

## What you need

- DaylightUI, version 3.4 or later (plugin API 1.33).
- A guide AddOn from the list below. Without one, this AddOn does nothing.
- DaylightUI's quest tracker, turned on, for the Quests tab.

## Guide AddOns

| Guide AddOn | The look | The tabs | Tested in the game |
| --- | --- | --- | --- |
| Polestar, version 0.5 or later (Skin API 2) | Yes | Yes | Not yet |
| RestedXP, version 4.11 | From DaylightUI itself | Yes, on both of its windows | Not yet |
| Guidelime, version 6 | Yes | Yes | Not yet |
| Zygor Guides, version 1.6 for WoW: Forever | Yes | Yes, but not on a window flipped upside down | Not yet |
| Azeroth Pilot Reloaded, version 7.10 | Yes | Yes | Not yet |

Nobody has tried any of them in the game with this AddOn yet. The options page says "Not tested yet" until somebody has. If a guide AddOn is not the one we know, it is left alone, and the page says so.

**It works with one guide at a time.** If one of these guide AddOns is on, that is the one, and you are not asked. If more are on, a small window asks once which one you use. The others are left alone. "Not now", Escape or the X leaves them all alone until your next login. Your pick is remembered for each character, and you can change it in the options. If the guide you picked is not on and only one other is, that one stands in, and your pick is kept.

**Shortest Path Forever** is no guide, so it does not count here. It has two switches of its own that work with any guide and without one, and one more with Polestar. They are written for version 1.61, checked against 1.62 and not tested in the game yet either.

## What it does

**The look.** Polestar's windows use your DaylightUI colors, accent, font, border, shadow and background. The buttons, tick boxes, text boxes, tabs, scroll bars and menus follow too. So does the list of targets under the window; what you set for those buttons in Polestar stays. They change when you change those in DaylightUI. If you picked your own accent or text colors in Polestar, those stay. The border and the background come from DaylightUI. If another plugin adds a border style to DaylightUI, Polestar's windows get it too.

The other guide AddOns differ:

- **RestedXP:** DaylightUI has a look for it already, so we add none. Its switch is in DaylightUI's options, under Game window skins, Other addons. It covers most of RestedXP; some texts keep RestedXP's own font.
- **Guidelime:** its window and the window with the ongoing steps. The colors of words and the blue and green behind steps have a meaning, so they stay. Guidelime's options for the text size and the background opacity keep working.
- **Zygor Guides:** its guide window. Its menus, its arrow, the colors of its steps and of its progress bar stay as they are. Your Zygor style stays picked and comes back with the switch.
- **Azeroth Pilot Reloaded:** the window with the current step, the optional quests, the list with the order of quests, the timer, and the group, heirloom and buff panels. Its text sizes, text colors and buttons stay. Its own background color and opacity do nothing while the look is on. If you picked one of its modern themes, or another AddOn skins it, the look leaves it alone and the page says so.

**The tabs.** The guide's window has two tabs on its edge: **Guide** and **Quests**. Quests shows DaylightUI's quest list, as wide as the window, with the number of quests on the tab. A long list scrolls. When you pick a guide, or open Polestar's list of all steps, the Guide tab opens. The tab you had open last is remembered for each character.

**Shortest Path Forever.** Its journey stands at the free edge of the guide's window and moves with it. Without a guide, without the tabs or while the window is hidden, it stands by DaylightUI's quest tracker. Where the screen has no room there, it stands beside them. It also gets DaylightUI's look. Warnings, gray lines and the step you are on keep their own colors. Its arrow, map lines, alerts and menus stay as they are.

## Settings

In DaylightUI's options, under the name of this AddOn, on the page **Guide**. `/dui tandem` opens it. The page before it, **Overview**, says what this AddOn does.

| Setting | What it does | At the start |
| --- | --- | --- |
| Your guide | Which guide AddOn this one works with. Only there when more than one is on. In a fight your new pick waits for the end | The one that is on |
| Match DaylightUI's look | The look of your guide. Not there for RestedXP. Off gives you back the look you had | On |
| Mark of the current step | Polestar only: how the step that its arrow points at stands out. An outline, a filled row, a wide bar, or Polestar's own line. Works with DaylightUI's look | Outline |
| Moving sparks | Polestar only: two lights run round the current step, as on DaylightUI's main buttons. They go with every mark, need DaylightUI's look, and rest while its Motion effects is off | Off |
| Dock the quest tracker as a tab | The two tabs. Off puts the quest tracker back in its own place | On |
| Open Quests by itself | When the Quests tab comes up without a click: never, for a new quest, or for a new quest and progress. In a fight it waits for the end. A dot on the tab shows that something is new | Never |

Shortest Path Forever has a card of its own there while it is on:

| Setting | What it does | At the start |
| --- | --- | --- |
| Match DaylightUI's look | The look of its journey. Off gives back its own | On |
| Stand beside the guide | Its place by the guide's window or the quest tracker. Off puts it back in its own place | On |
| Who shows the way | Only with Polestar: which of the two has the arrow and the route. The other one stays quiet. It is Polestar's own setting | What Polestar has, Polestar at first |

The page also says so when something is in the way.

## Good to know

- **In a fight**, the tabs are locked: they are dimmed, and a click does nothing. What you change on the options page is saved and acts when the fight ends, and the page says so. No tab opens in a fight; one that would have opens after it. If you asked for the guide in the fight, late news from it does not open Quests over it; you see the dot.
- **Your guide and your quests go on in a fight.** When a kill counts or you loot an item for a quest, the new number shows at once on the open tab. The other tab gets a dot.
- **Polestar and Shortest Path Forever together:** pick one under "Who shows the way". If Polestar's arrow goes away by itself, Shortest Path Forever runs a journey of its own. Type `/path clear` to end it. If it comes back, turn off the guides that Shortest Path Forever follows, in its options. In a fight Shortest Path Forever takes no new step.
- **Quest item buttons** stay beside the window on both tabs, so you can always use them. If your guide has buttons of its own on that side, they stand one column further out.
- **When the guide's window is hidden**, such as in a dungeon, or Polestar is in super compact, the quest list goes back to its own place in DaylightUI. It returns with the window.
- **While the list is a tab**, its width, height and background follow the window. Your own settings for them come back with the switch.
- **The game's own quest tracker** does not show while DaylightUI's tracker is on: DaylightUI sees to that with its own switch "Use Daylight UI's quest tracker" (quest tracker options, under Behavior). If that switch is off, our options page has a button that turns it on. The game's tracker cannot be a tab. The game protects its item buttons, and another AddOn near them can stop them from working.
- **Other AddOns that do the same work:** use this one or theirs, not both. While one of these is on, this AddOn does nothing: Daylight Polestar, Daylight SPF, Zygor Forge Skin, XpieUI's Zygor skin and KstyleUI's skins. Addon Skins has a part for Polestar, one for RestedXP and one for Shortest Path Forever. While such a part is on, this AddOn leaves that one alone. A small window asks which plugin you want to use. **Guide Tandem** turns the others off for this character and reloads the game. Of Addon Skins it turns off only that part, which counts for all characters with the same DaylightUI profile. **The others** is remembered for this character, and you are not asked again. **Not now** or Escape changes nothing until your next login. To choose again, use the button on the options page. We do not know all others. If the window looks wrong with one of them, turn off that AddOn or our switch.
- **RestedXP:** when a step sets your hearthstone or takes you back from the spirit healer, the Guide tab opens by itself, because RestedXP does it only while its steps show. In a fight it opens when that ends. Pressing the window's resize corner opens Guide too. The window with tips goes away with the current steps while Quests is open.
- **Questie:** if you told DaylightUI to show Questie's quest tracker, there are no tabs. To get them, use the button "Turn on" on our options page. Questie's own tracker cannot be the tab. Questie's map icons stay either way.
- **Guidelime:** a window that is very low has no room for the quest list. The page says so. An open search closes when you open Quests. Its target and item buttons stay beside the window on both tabs, and DaylightUI's quest item buttons stand behind them. If both are set to the side at the edge of the screen, there is no room for them: pick the other side in one of the two.
- **Zygor Guides:** with Zygor's option "Flip viewer upside-down" on there are no tabs, and the page says so. When Zygor loads another guide, also by itself at the end of one, the Guide tab opens, and so it does when Zygor asks how you liked a guide. That question is not on the Quests tab. If its action bar stands on the window, the tabs stand on top of that bar. Our font can change the height of the window a little; Zygor makes it as high as its steps need.
- **Azeroth Pilot Reloaded:** while Quests is open, the step's item and target buttons are hidden with the step, so their keys should do nothing. Picking a route does not open the Guide tab.
- **Shortest Path Forever:** if you drag the journey somewhere else, it stays there. To bring it back, right-click its title and pick "Under the quest tracker" under "Tracker position". Other Forever AddOns can share its column; they move with it and stand on the same background. It does not move in a fight.
- **If you pick another skin in Polestar**, or restore a saved setup with another skin than the one you had, the look here goes off. Your own skin is what Polestar saves, in each of its profiles and saved setups, so it is there if you remove this AddOn.

## Known limits

Tabs on the guide window, and the quest list on it, use parts of the guide AddOns and DaylightUI that their authors do not promise to keep. After an update of one of them, the tabs may be missing until this AddOn is updated. The page says so, and the other AddOns keep working as usual. The look of Polestar uses its official way to add skins.

## License

Guide Tandem is © 2026 DreamScape Visionery, LLC, **All Rights Reserved**. It is free to use in the game. You may not share it or parts of it, or use its code or pictures elsewhere, without permission. The [LICENSE](LICENSE) file has the exact words. It contains no code, art or text from DaylightUI or a guide AddOn and is not made by their authors.
