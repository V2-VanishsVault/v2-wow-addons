# What to test next

Everything new since your last time in the game, as far as the records tell: the Info Bar, Day and Night, and the fonts. About 45 minutes; stop whenever you like. Write "ok" or what went wrong under Result. The numbers in "Rows" are those of [the full test run](agents/in-game-test-run.md), which has more detail.

## Before you start

1. Quit the game fully. New files need a restart, a `/reload` is not enough.

2. Your game loads the main folder of the repository. Put this branch there. In fish:

   ```fish
   cd "$HOME/Developer/Game Mods/v2-wow-addons"
   git fetch origin
   git switch --detach origin/feat/day-arc
   ```

   It holds the Info Bar too. When you are done, `git switch main` takes it back.

3. Start the game with DaylightUI, Lustre and Lightning Bug on.

4. If something breaks, type `/lbug`, copy the report and paste it in our chat. If something only looks wrong, take a screenshot.

## 1. Does it load?

| # | Do | You should see | Rows | Result |
| --- | --- | --- | --- | --- |
| 1 | Log in | No error. Your screen looks as before: Info Bar and Day and Night are off | | |
| 2 | Open DaylightUI's options, Lustre | Eight pages. The last two are Info Bar and Day and Night | | |
| 3 | Open each page once | No error, no green or empty boxes, no text on top of other text | | |

## 2. Day and Night

| # | Do | You should see | Rows | Result |
| --- | --- | --- | --- | --- |
| 4 | Look at the example, then click Turn it on | A day passes in half a minute. Then the scene stands at the top of your screen, with the time. **Green or black areas mean the game does not load our picture files: tell me first** | 678 | |
| 5 | Click each shape, landscape and rim | Each shows at once, cut cleanly. The sun is never cut by the rim | 679 | |
| 6 | Compare with the world, and set Sunrise and Sunset to fit | **Write down** when it gets light and dark in the game | 680 | |
| 7 | Look again after a quarter of an hour | The time is right and the sun or moon has moved | 681 | |
| 8 | Point at it, then hold the right mouse button on it and turn | The tooltip shows. The camera turns | 682 | |
| 9 | `/dui unlock`: move and scale it. Change Width. `/reload` | It stays where you put it | 683 | |
| 10 | Shape Ring, Round the minimap on. Change the minimap's size | The ring touches the map and follows it. The map's buttons work. **Take a picture** | 684 | |
| 11 | Turn Round the minimap off | The ring is back where it stood | 685 | |
| 12 | Fade on Fades in combat, then fight an easy hostile mob | It fades and comes back. No "action blocked" | 686 | |
| 13 | Reset page | All is as at the start | 687 | |

## 3. The Info Bar

| # | Do | You should see | Rows | Result |
| --- | --- | --- | --- | --- |
| 14 | Info Bar page, Turn it on | One bar along the bottom. DaylightUI's Data bar is gone, and its action bars moved up | 642, 643 | |
| 15 | Look at the icons on the bar and in the list | The game's own pictures, or ours in color. No green squares | 644 | |
| 16 | Pick every look, also those of the classes | Realistic, no seam. **Write down** where you see it repeat, and which class does not fit | 645 | |
| 17 | Try each choice for the text, and the thickness from least to most | Text can be read. The picture is never squeezed | 646, 647 | |
| 18 | Set the width to fit, fixed and whole edge. Turn on bars 2 to 4, one at each edge | They do not overlap. Upright bars run from Top to Bottom | 648, 649 | |
| 19 | Drag items: in the page's list, on the bar with the left button, and to another bar | A line shows where it will land, and it lands there | 650 to 652 | |
| 20 | Lock the positions, then drag with the left and the right button | Left: nothing moves. Right: it moves | 653 | |
| 21 | Give an item its name in place of its icon, then one-color icons | Both work | 655 | |
| 22 | Loot, sell, repair, hand in a quest, then point at Currency | Each amount under its own source. **Write down** what lands under "Other", and any currency that is missing | 656 to 658 | |
| 23 | Point at Durability and Bags. Click Bags | True numbers. The bags open | 659, 660 | |
| 24 | Professions: point at it, open and close a profession window, point again. The same with Glowey's Recipes on | First it asks you to open the window, then lists what still gives a point | 661, 662 | |
| 25 | Skills, and Stats and XP: compare with the character window | The same numbers | 663, 664 | |
| 26 | Click Performance, Friends, Guild, Party Loot, Location and Mail | The right windows open | 665, 666 | |
| 27 | Clock: 12 and 24 hours, and the sun or moon | Right. There is no line any more: that is Day and Night | 667 | |
| 28 | Hearthstone: point at it and click it | The inn's name. It casts once | 668 | |
| 29 | `/run error("info bar test")` | Lightning Bug's item counts one more, and a click opens its window | 669 | |

## 4. In a fight

Fight one easy hostile mob with both on.

| # | Do | You should see | Rows | Result |
| --- | --- | --- | --- | --- |
| 30 | Point at every item, click Bags and Friends, and start to drag one before the fight begins | No error and no "action blocked". The drag ends when the fight starts | 670, 671 | |
| 31 | Turn the Info Bar off during a fight, then end it | After the fight DaylightUI's bars are back in their places | 672 | |
| 32 | Turn it on, `/reload`, and look at your frame rate with four bars and with none | Everything is kept. **Write down** both frame rates | 673 | |

## 5. Fonts

| # | Do | You should see | Rows | Result |
| --- | --- | --- | --- | --- |
| 33 | Open a font menu in DaylightUI | 34 names that start with Lustre | 638 | |
| 34 | Pick Lustre Outfit, Lustre Questrial and Lustre Fondamento | The text changes. No letter is an empty box | 639 | |
| 35 | Pick Lustre Jost Bold for the unit frames, then restart the game | It is there from the first moment | 640 | |

## 6. Two questions from last time

| # | Do | Tell me | Result |
| --- | --- | --- | --- |
| 36 | If the navigation arrow is still missing, type `/path clear` | Does it come back? | |
| 37 | Type `/rl` (DaylightUI's own command) | Does it reload? | |

## Not on this list

Older parts for which I have no result from you: tilted arrows (rows 619 to 624), borders for small icons, other addons and the minimap (625 to 629), the Overview and About pages (630 to 633), the shine (634 to 637), and Guide Tandem ([its quick test](guide-tandem-quick-test.md)). Skip what you have already seen.
