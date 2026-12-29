# Guide Tandem quick test

Guide Tandem gives your guide AddOn the look of DaylightUI and puts two tabs on its window: Guide and Quests. Write "ok" or what went wrong under Result. The long list is in `docs/agents/in-game-test-run.md`, from row 538.

## Before you start

- Restart the game: this version has new files.
- In DaylightUI's quest tracker options, under Behavior, "Use Daylight UI's quest tracker" is on. That also removes the game's own tracker. If it is off, Guide Tandem's page has a button that turns it on.
- Turn on DaylightUI, its Quest Tracker, Guide Tandem and Lightning Bug. Have a few quests in your log.
- Leave Addon Skins on, and install Daylight Polestar, Daylight SPF and Shortest Path Forever again. The first part needs them, and on 2026-12-28 those three were not in the game's AddOns folder.
- For fights use easy hostile mobs.
- If something breaks, type `/lbug`, copy the report and paste it in our chat.

## Which plugin

Turn on Polestar and Shortest Path Forever, and no other guide AddOn. Without Daylight Polestar, Daylight SPF and Shortest Path Forever the window names only Addon Skins, for Polestar: then skip row 6, and in row 5 look only at that switch.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 1 | Log in and wait a few seconds | A small window asks which plugin you want to use. It names Daylight Polestar, Daylight SPF and Addon Skins, what they change, and what is turned off. No window of DaylightUI, Daylight Autoloot or Glowey's plugins is up with it | |
| 2 | Press Escape, then `/reload` | The window goes, the game menu stays shut, and chat has one line. After the reload it asks again | |
| 3 | Click the button with the names of the others, then `/reload` | No question and no line in chat. All looks as it does without us | |
| 4 | In DaylightUI's options, Guide Tandem, click Choose. Start a fight while the question is open | The question opens over the options. It goes in the fight and comes back after it. No "Interface action failed" | |
| 5 | Click Guide Tandem in the window | The game reloads in that one click. Polestar has our look and the tabs. In the AddOn list the two are off for this character only. Addon Skins is on; only its switches for Polestar and Shortest Path Forever are off | |
| 6 | Turn Daylight SPF on again and `/reload` | It asks again. Click Guide Tandem once more | |

Addon Skins keeps these switches in your DaylightUI profile, so they are off for all characters with this profile. Turn them on again after the test if you want them.

## Which guide

Turn on Polestar and one more guide AddOn. If it is RestedXP, the question which plugin can come once more, for its part of Addon Skins. Click Guide Tandem there.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 7 | Log in | After the loading screen a small window asks which guide you use, with a button for each and "Not now". Both guides look as they do without us | |
| 8 | Press Escape, then `/reload` | The window goes and the game menu stays shut. After the reload it asks again | |
| 9 | Pick one, then `/reload` | Only that guide has the look and the tabs. No question after the reload | |
| 10 | In DaylightUI's options, Guide Tandem, pick the other one under "Your guide" | It changes over at once. The first one looks as it did without us | |

## Polestar

Leave only Polestar on.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 11 | Log in | No question. Polestar's window has DaylightUI's look and two tabs: Guide, and Quests with their number. The quest list is not in its old place | |
| 12 | Click Quests, then Guide, a few times | The list fills the window; the guide comes back at its old height. No flicker | |
| 13 | Drag the window and change its width, on both tabs | The tabs and the list stay on it | |
| 14 | Change DaylightUI's accent. Open Polestar's settings and its guide list | All follow at once and look like DaylightUI | |
| 15 | Turn both switches off, then on | Off: your own Polestar skin, and the quest tracker where it was before. On: all back | |
| 16 | Open Quests and `/reload` | Quests opens again | |

## A fight

This part matters most: only the game can tell what it locks.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 17 | With Guide open, kill and loot a mob that counts for a quest, while a second one still fights you | The new number shows at once. A dot on Quests | |
| 18 | The same with Quests open | The new number shows at once. A dot on Guide | |
| 19 | Click the other tab during the fight | The tabs are dimmed. Nothing happens, not even later. No "Interface action failed" | |
| 20 | Use a quest item in the fight, if you have one | It works on both tabs | |

## Shortest Path Forever

Turn it on beside Polestar and start a journey.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 21 | Look at the journey, open both tabs, drag the window | It has DaylightUI's look, stands at the free edge of the window and moves with it | |
| 22 | Turn "Stand beside the guide" off, then on. The same with its look | Off: its own place, its own look. On: all back. The guide does not change | |
| 23 | Turn Polestar off and log in. Track and untrack a few quests | The journey stands by the quest tracker and follows its edge smoothly, without a gap or a jump | |

## The other guides

One guide on at a time, all others off. Do rows 24 to 26 for each: RestedXP, Guidelime (with Questie), Zygor Guides, Azeroth Pilot Reloaded.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 24 | Log in, click Quests and Guide a few times | DaylightUI's look and the two tabs. On Quests nothing of the guide shows through. On Guide all of it is back | |
| 25 | Finish a step while Quests is open | The guide goes on. Nothing of it flashes over the list | |
| 26 | Fight an easy mob, once on each tab | As in rows 17 to 19 | |
| 27 | RestedXP: look at the options page | No switch for the look; it tells where DaylightUI has its own | |
| 28 | Guidelime: look at the buttons beside its window | Its buttons and DaylightUI's quest item buttons stand side by side | |
| 29 | Zygor: at the end of a guide, open Quests and click an empty spot of the list | Nothing of Zygor opens. Its question is back on Guide | |
| 30 | Azeroth Pilot Reloaded: fold and unfold its window on each tab | Folded, the quest list is in its own place. Unfolded, it is back | |

## Last

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 30a | Open Guide Tandem in DaylightUI's options and look at Overview | A dotted path and an arrow rise from the ninja's scroll, with four short texts beside him | |
| 31 | `/lbug` | No error from Guide Tandem | |
| 32 | In that window click About, then Errors | The ninja with a glowing lightning bug on his hand and three texts, then the errors again | |
| 33 | `/lbug test`, and look at the bug button, the minimap and the AddOn list | A lightning bug with a glowing yellow tail. On the button the light pulses until you open the window | |

## What do you think?

- Is it clear what each answer does in the question which plugin you want to use?
- Is the question which guide you use clear, and in the right place on the screen?
- Should the quest item buttons show only while the Quests tab is open?
