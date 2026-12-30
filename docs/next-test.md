# What to test next

Only what is new since your 13 points: 52 steps, about 60 minutes. Each part stands alone, so stop whenever you like. Write "ok" or what went wrong under Result, or send me just the numbers. They are the same as in [the full test run](agents/in-game-test-run.md).

## Before you start

1. Quit the game fully. There are new files, so a `/reload` is not enough.

2. Put the new version in the folder your game loads. In fish, one after the other:

   ```fish
   cd "$HOME/Developer/Game Mods/v2-wow-addons"
   ```

   ```fish
   git fetch origin
   ```

   ```fish
   git -c core.fileMode=false switch --detach origin/feat/day-arc
   ```

3. Start the game with DaylightUI, Lustre, Lightning Bug, Guide Tandem and Polestar on.

4. If something breaks, type `/lbug`, press Copy and paste the report in our chat. If something only looks wrong, take a screenshot.

**If you have only ten minutes:** 690, 691, 695, 699, 701, 705, 709, 713, 715, 721, 729 and 732.

## 1. Lightning Bug: the buzz, the colors and Copy

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 690 | Type /lbug sound test, then /lbug status | You hear the buzz. The status says when it was tried and that the game says the buzz played. | |
| 691 | Type /reload, wait 5 seconds, type /run error("color test"). Wait 5 seconds and type it again | The buzz plays the first time, not the second. | |
| 692 | Type /lbug button never, then /run error("hidden button test"). Afterwards type /lbug button errors | The buzz plays although no bug button shows. The button comes back at the end. | |
| 693 | Play until an AddOn has an action blocked, then open /lbug | One buzz for the first blocked action. Two different blocked functions of one AddOn are two rows. | |
| 694 | Open /lbug, pick an error, press Full / short until the full report shows | A colored report without a ```text line. Below it the row Copy as: GitHub, Discord, Plain text. | |
| 695 | Click GitHub, press the copy keys, and paste into a new GitHub issue's preview | The box shows plain selected text, then the report again. GitHub shows a title, a table with two clean columns, the message, and a stack that folds open. | |
| 696 | Click Discord, press the copy keys, and paste into a Discord message | It fits in one message: a bold first line, one code block, and "What I was doing:" at the end. | |
| 697 | Type /reload, open /lbug, pick an error and press Copy | Discord is still the picked format, and Copy uses it. | |
| 698 | Pick an error of Lustre, Guide Tandem or Lightning Bug, press Report, copy the link and open it in the browser | The bug form opens with the AddOn, the version, the client and the report filled in. | |

## 2. Guide Tandem: Polestar

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 699 | With Polestar and Match DaylightUI's look on, take a step with several mobs and look at the rows under the guide window. Move the mouse over one | The rows have the color of DaylightUI's buttons, a light line on top and a thin black rim. The edge takes your accent under the mouse. | |
| 700 | Walk up to a listed mob, click its row, fight it, and click another row in the fight | The row gets a green edge while the mob is close. The clicks target as before, with no "action blocked" message. | |
| 701 | Look at the step that Polestar's arrow points at | An outline in your accent goes round the whole row, inside the window's border. The thin line at the far left is gone. | |
| 702 | In DaylightUI's options, Guide Tandem, change Mark of the current step to Filled row, Wide bar and Polestar's own line | It changes at once. On the filled row the small gray line, such as the drop chance, can still be read. | |
| 703 | With Shortest Path Forever on, set Who shows the way to Shortest Path Forever, then back to Polestar | Only the picked one shows an arrow and a route. Polestar's guide window stays. | |
| 704 | With Polestar guiding, start a journey in Shortest Path Forever, open Guide Tandem's page, then type /path clear | The page says why Polestar shows no arrow. After /path clear Polestar's arrow comes back. | |

## 3. Lustre: borders, Day and Night, circles

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 705 | Borders page: pick a style for all borders. Look at tiny icons, small icons and a window. | The smaller the icon, the thinner its border. Windows look as before. | |
| 706 | Look at Mage's Table (the spell ring and the small icons on top). | Thin borders, and each picture fills its border with no empty ring. | |
| 707 | Go into a fight with an easy mob and out again, with Mage's Table open. | No error. The icons are still filled to the border. | |
| 708 | Keep Action buttons on Daylight Default and move Border width for all borders. | The action buttons do not change. | |
| 709 | Pick a style for Action buttons. Try square, circle, diamond, hexagon, octagon and shield. | Every shape has the border, and the icon stays inside it. A proc or a press still shows DaylightUI's color. | |
| 710 | Cast a spell and look at the cast bar with its icon. | No gap between icon, bar and border. This bar keeps its width whatever the slider says. | |
| 711 | Settings for Nameplates: set Border width to 50%, then switch between Daylight Default and a style. | The border gets thinner and the health bar always fills it. | |
| 712 | Change a unit frame's border thickness in DaylightUI, then set Borders back to Daylight Default. | The thickness you set is still there. | |
| 713 | Day and Night: look at the arch, the low arc, the line and the ring. | No rims. Each has the border of your frames; the ring has its color. | |
| 714 | Borders page, Settings for Day and Night: pick another style, then Same as Frames. | Only Day and Night changes, then it follows the frames again. | |
| 715 | Portraits page, your circle: set sparks to Few, then More. | Bright sparks flash on the example and on your own portrait within a few seconds. | |
| 716 | Turn on Reverse direction. | Every layer turns the other way, sparks too. | |
| 717 | Switch Width between Full and Narrow. | The circle gets smaller. The hole round your portrait stays the same. | |

## 4. Lustre: Info Bar

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 718 | Log in with the settings you have now and open Lustre, Info Bar. | Every bar stands where it stood. They are called Bar 1 to Bar 4, with no edge in the name. A bar you had dragged away earlier says Place: Free. | |
| 719 | Look at "AddOns that add more" with DaylightUI's Auction House module and Auctionator on. Pick Auctionator under "Prices from", then point at Bags on the bar. | The list says who is used and why. After the pick it says "Used, your choice" at Auctionator, and the tooltip names Auctionator for the prices. | |
| 720 | Pick Automatic. On DaylightUI's Professions page set "Profit prices from" to Auctionator and come back. | The list says "Used, DaylightUI's Professions page says so" at Auctionator. | |
| 721 | Set Place of Bar 1 to Top, Bottom, Left and Right, one after the other. | It goes there. At Left and Right it is vertical with its items below each other, else horizontal. | |
| 722 | At Left, set Direction to Horizontal. At Bottom, set it to Vertical. | The bar turns and stays at its edge. The vertical bar at the bottom does not push your action bars up. | |
| 723 | Set Place to Free, type /dui unlock, drag the bar to the middle, lock, then /reload. | With Free it first stays where it was. After the /reload it is where you dropped it. | |
| 724 | Put Bar 1 and Bar 2 both at Bottom, and give Bar 2 a fixed length. In /dui unlock slide Bar 2 sideways, then drag Bar 1 up into the screen, and lock. | Before the drag the bars lie on each other. After it Bar 1 says Free, and Bar 2 still says Bottom and stands on the bottom edge. | |
| 725 | In /dui unlock make a bar bigger with the mouse wheel and lock. Attack an easy mob, change the bar's Place in the fight, and finish the fight. | No error and no "action blocked" message. The bar is in its new place at the latest after the fight, and still as big. | |
| 726 | Type a name in the Name box and press Enter. Look at "Settings for", the list of items and /dui unlock. | The name is everywhere. In unlock mode it reads "Info Bar: " and the name, without a /reload. | |
| 727 | Change the name and press Escape. Then empty the box and press Enter. | Escape keeps the old name. The empty box gives "Bar 1" back. | |
| 728 | On a vertical bar with the Rock look, point at items, drag one up and down with the right mouse button, then drag it onto a horizontal bar. | The picture is turned, not stretched. Tooltips open to the side with room. The item lands where the mark was. | |

## 5. Lustre: Cursor

A new page. Everything on it is off until you turn it on.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 729 | Open Lustre's settings, page Cursor. Watch the example, then click through all looks of Around the cursor and Trail. | A pointer moves by itself over snow, grass and a cave. Every look is clearly different and easy to see on all three grounds. All names on the tiles can be read. | |
| 730 | Turn on Around the cursor and close the settings. Move the mouse slowly and quickly, also over open windows, and click on things. | The animation follows the pointer and lies above the windows. No ring is drawn. All clicks work as before. | |
| 731 | Move Opacity of Around the cursor, of the trail and of the ring from the lowest to the highest value. For the ring, cast something meanwhile. | All go from faint to fully bright, the global cooldown and cast rings too. | |
| 732 | Turn on Trail with the look Ribbon and draw fast circles and sharp turns with the mouse, clicking now and then. Do the same with Light, Comet and Falling sparks. | The first three are one line without gaps or thin stripes, also at a click; it narrows in the sharpest turns. Sparks fly off and fall, their tails behind them. All fade away by themselves. | |
| 733 | Under When it shows pick While the mouse moves, then When you shake the mouse, then When it moves after a rest. Try each as the line below it says. | It appears only at that moment and fades out after the seconds you set. A normal quick movement does not count as a shake. | |
| 734 | Hold the right mouse button and turn the camera, then the left one. Then hold both and let go of only one while you go on turning. Then click both quickly. | Everything round the pointer is gone while the camera turns, also with one button left, and back right after the last one. A quick click does not make it flicker. | |
| 735 | Turn on Ring. Fight an easy mob: use instant spells, cast one with a cast time, and channel one if you have one. | A thin ring runs down with each global cooldown and ends with a short light. The outer ring fills with a cast, with a light at its tip, and runs down with a channel. No error in Lightning Bug. | |
| 736 | With all of ours off, turn on Cursor ring in DaylightUI (Quality of Life) and open our page. Click Turn it off, then Undo. Then turn on our Ring, and off again. | The page says that DaylightUI's ring is on. The button turns it off and Undo brings it back. There are never two rings: DaylightUI's rests while ours is on and is back once ours is off. | |
| 737 | With our Ring on, turn DaylightUI's Cursor ring off and on again in its settings. Open our page with Settings for: Ring. | Only DaylightUI's ring shows. Our page says that ours waits. Use this one brings ours back. | |
| 738 | With DaylightUI's Cursor ring on and ours off, start a fight with an easy mob and turn on our Ring during it. Look at our page, then end the fight. | Never two rings. In the fight the page says that ours shows after it. Once the fight is over, ours takes the place of DaylightUI's. | |
| 739 | Turn off Motion effects in DaylightUI, look at the pointer, then turn it on again. | The animation and the ring stand still but follow the pointer, and there is no trail. With Motion effects on, all moves again. | |
| 740 | Change the UI scale and look at the pointer again. With Trail on, hide the interface with Alt+Z, move the mouse to the other side of the screen, and press Alt+Z again. | Everything is still centered on the pointer. With the interface hidden, our pieces are hidden too. When it comes back, no line shoots across the screen. | |
| 741 | On our page set Distance from the cursor to 120, then Size of the ring to 160. | The example shows all of it, drawn smaller, and says so. On the screen it has the full size. | |

## Not in this version

Lightning Bug's tiles, the Info Bar items Spec, Party XP and Activity, circles for each specialization, tooltips, and banners and scenes. They come next.
