# What to test next

First what changed after your last 13 points: 34 steps, about 50 minutes. Then what is left of the list before: 114 steps, about 150 minutes. Each part stands alone, so stop whenever you like. Write "ok" or what went wrong under Result, or send me just the numbers. They are the same as in [the full test run](agents/in-game-test-run.md).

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

**If you have only ten minutes:** 805, 806, 810, 813, 817, 822, 824, 827, 830, 834, 835 and 836. **Ten more:** 690, 695, 699, 701, 705, 709, 715, 721, 742, 753, 757, 764 and 774.

## The changes from your 13 points

Turn Motion effects on in DaylightUI first. Most of these steps need it.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 805 | Lustre, Day and Night: look at the shape tiles, then show the arch, the low arc and the ring for a moment each. | Real curves, on the tiles too. The border you picked for your frames follows each curve, without gaps and with clean corners at the foot. No sky sticks out. | |
| 806 | Borders page, Settings for Day and Night: with the arch on, click Bezel, Neon tube, Double line, Jeweled, Glass and Brushed metal. Add a gradient. | Each style is the one you know from frames, bent to the arch. Jeweled has four gems. Through Glass you see the world. | |
| 807 | Drag Border width up and down slowly. Then turn on the shine and wait for it. | The border gets thicker and thinner without gaps. The light runs along the curve. Tell me if the game stutters while you drag. | |
| 808 | Pick the ring and turn on Round the minimap. Turn the sky off and on. Then /reload. | The border lies on both edges of the ring. Without the sky there is no border. All is the same after the reload. | |
| 809 | Lustre, Cursor: click through all looks of Around the cursor. Drag the distance and the size to the left end. | All are smaller than before, unless you had set your own numbers. They can now get much smaller than you could make them. | |
| 810 | Pick Crossing orbits and watch it for ten seconds. | Two orbs with tails and no slanted rings. The one in front is large and bright, the one behind small and dim. | |
| 811 | Pick Orbs, Runes and Turning stars, and move the mouse over snow and over something dark. | They circle in space, and runes stay readable. Tell me if the middle of the circle is not the middle of your pointer, and which way it is off. | |
| 812 | Info Bar: look for Spec, and for Stats and XP if you had it on a bar. Point at Spec. | One item is left, where one of the two stood. It shows only your spec. Its tooltip has talents, a line, Character Stats, Experience and two buttons. | |
| 813 | Stand so that a creature is behind the tooltip. Move the pointer onto the tooltip and click Talents, then again Character. | The tooltip stays open and does not change to the creature. Each button lights up and opens its window. No "action blocked". | |
| 814 | Hold Shift over the tooltip. Compare the numbers with the character window. Let go of Shift, then kill something and hand in a quest. | With Shift it tells what each stat does and which gear gives it. The numbers are the same. Without it, "Earned this session" is right. | |
| 815 | Attack an easy mob and point at Spec in the fight. | A line instead of the buttons: they open after the fight. No error. | |
| 816 | Lustre, Banners and Scenes: pick Silk ribbon, Engraved steel and Brush stroke. Press Preview three times for each, and watch the example too. | The gradient stays in color each time. Nothing turns gray. | |
| 817 | Settings for: Scenes. Look says Photoreal. Preview all six scenes, best once over snow or sand and once at night. | Moving pictures that look real: water, forge, brewing, workshop, sewing, campfire. No thin lines, and no scene ends in a straight cut or a gray band. Each gear has its stand. Tell me for each: keep, change or drop. | |
| 818 | Go fishing and catch something. | The bobber floats in the water, the water closes in to a small pool with a ragged shore as time runs out, and the catch makes a splash. | |
| 819 | Craft five of something at a forge. Then sit at a campfire until you are rested. | The forge gets brighter from the middle outward, and the count can be read. It ends with the last one. The fire flares up when you are rested. | |
| 820 | Start a preview and press Alt+Z twice. Start one more and attack an easy mob. | The scene is right again after Alt+Z. In the fight it goes at once, with no error. | |
| 821 | Set Look to DaylightUI's own and preview one, then back to Photoreal. Press Ctrl+R and compare the frame rate without a scene, while fishing and at a campfire. | DaylightUI's picture is unchanged. Tell me the three frame rates. | |
| 822 | Lustre, Festive: Always Winter Veil. Look at one garland for twenty seconds. | Single lamps go dark and come back, each at its own time. Stars flash. It is easy to see. | |
| 823 | Turn Motion effects off in DaylightUI, look at the garland, and turn it on again. | All lamps are lit and stand still. Then they twinkle again. | |
| 824 | Weather: Always snow, with Festive still on. Look at the damage and threat meters, the arch or low arc of Day and Night, and Polestar's window. | All wear snow and garland, once each. On Day and Night they follow the curve. Polestar's text can still be read. | |
| 825 | Open Mage's Table or another plugin with its own window. Cast from it, then attack an easy mob and cast in the fight. | It has snow and garland. Every spell still works. No "action blocked". | |
| 826 | Turn on Quest tracker background in DaylightUI's options for quests. Then turn single kinds off and on, on the Weather and the Festive page. | The box gets snow and garland; without it the bare list has none. Each switch changes only its kind. | |
| 827 | Lustre, Cast Bar: look at the example, then change a bar texture or border on another page and come back. | It looks like your own frames, and a Frostbolt fills again and again. It shows the change. | |
| 828 | Switch between Top and Bottom, rank, target, latency and icon. Turn on Who interrupted you. | The example follows each switch. Every second cast is interrupted, and it says by whom. | |
| 829 | Make the options window as narrow as it goes. | The example gets smaller and stays whole. Nothing overlaps. | |
| 830 | Lustre, Arrows: a tilted arrow with a gem. Follow a waypoint and turn round on the spot. | The gem sits in a metal ring sunk into the arrow. It turns and gets flatter with the arrow, and the light on the ring stays at the upper left. | |
| 831 | Try the other gem shapes and the sets Modern, Gilded and Flat. Then View: From above. | Each gem is set into the metal. From above the arrow looks as it did before. | |
| 832 | Needs Lustre Circles, so do rows 786 and 787 first. Portraits, Animated circle: pick Bulwark and watch it for ten seconds, large and small. | The shield clearly turns, and the ring of light goes the other way. | |
| 833 | The same for Glacier, Aegis, Verdict, Concord, Moonwheel and Snare for ten seconds each. | Each clearly turns and none feels hurried. Verdict's hammers and balance stay upright. | |
| 834 | Make the options window as narrow as it goes. Look at the switches named Invert gradient on Cursor, Arrows, Banners and Scenes, and Gradients. | No name lies over the words beside it. Where there is no room, the words stand below. | |
| 835 | /lbug test, then /lbug. Point at Errors, Blocked and Warnings, then click each twice. | Red, orange and gold edges. Brighter under the mouse; picked, a thicker edge and a light wash in the same color. The second click takes it away. | |
| 836 | Guide Tandem, with Polestar: turn on Moving sparks. Try all four marks, and finish a step. | Two lights run round the current step, as on DaylightUI's main buttons, and move on to the next step. The text can still be read. | |
| 837 | Turn Motion effects off in DaylightUI, look at the page, and turn it on again. | The lights rest, and the page says so. Then they run again. | |
| 838 | With Lightning Bug on the Info Bar, type /lbug test. Try two or three looks of the bar, then press Clear all. | The number is white on a red badge and easy to read on each. After Clear all the badge is gone. | |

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

## 6. Lightning Bug: tiles

The status line is gone. Seven tiles stand across the top instead.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 742 | With DaylightUI on, type /lbug test, then /lbug. | One row of seven tiles under the title, no text cut off or overlapping, and five tiles above the report. | |
| 743 | Point at every tile of the top row. Drag the window by the Problems tile. | Each has a tooltip. Only Errors, Blocked and Warnings light up. The window moves. | |
| 744 | Click Errors, then click it again. | The tile gets a thicker red edge and a light red wash, and the list shows only errors. The second click brings all back. | |
| 745 | Click Blocked, leave the window open and type /lbug test. Go to About and back. Then close and open the window. | Under the list it says how many are hidden and "(1 new)", also after About. After opening again the test error is at the top. | |
| 746 | Click Warnings. Then type /lbug warnings on, and /lbug warnings off to go back. | "No warnings this session" and how to record them. The hint goes at once when you turn it on. | |
| 747 | Set DaylightUI's Text scale to 1.6 with the window open, then back to 1. | The tiles grow or take a second row and nothing is cut off. At 1 all is as before. | |
| 748 | Turn DaylightUI off, /reload, and look at the window once more. Turn it on again. | The plain window has the same tiles. | |

## 7. Lustre: Spec, and one bar at a time

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 749 | Info Bar page: add Spec and character to a bar. Compare its tooltip with the talent window. | The round class icon and the name of the tree with the most points. The numbers of the talents are the same. | |
| 750 | Left-click Spec. Then attack an easy mob and click it in the fight. | The talents open. In the fight only a line in the chat, no error. | |
| 751 | With two sets of talents: right-click, pick the other one and stand still. On the page, give both sets a name. | The bar follows after the cast. The names are in the tooltip and the menu, also after a /reload. | |
| 752 | Have DaylightUI's Data bar on and the Info Bar off. Attack an easy mob and turn the Info Bar on in the fight. The next fight, turn it off. | Always one bar. A line under the switch says which one waits for the end of the fight. | |

## 8. Lustre: Party XP

Best with a second player. The first row works alone.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 753 | Add Party XP to a bar and point at it while you are alone. | An XP icon with "Party XP", dimmed. Your own row with a percent and a bar. | |
| 754 | Group with somebody without Lustre. | Their name in class color, their level and "XP not shared". If you see a percent, tell me: then the game gives it. | |
| 755 | Group with somebody who has Lustre with Party XP on a bar, or who shares with Polestar. | Their percent within about 10 seconds, marked "from Lustre" or "from Polestar". | |
| 756 | Turn off "Share your XP with your group" and gain XP. | The other player's number for you stays as it was. | |

## 9. Lustre: Activity

Needs a guild or friends. Sharing, the chat line and the card are off until you turn them on.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 757 | Add Activity to a bar, wait a minute, and click it. | A bell, no flood of entries, no error. The window opens with Today and Earlier. Escape closes it out of a fight. | |
| 758 | Play on until a guild member gains a level, joins or leaves. | The number on the bar goes up within a few minutes. The tooltip tells who and how long ago. | |
| 759 | Look whether guild news and guild achievements ever show up. | Just tell me yes or no. I do not know whether Forever has them. | |
| 760 | Enter a dungeon and point at Activity. Look again after you leave. | It says that the guild list is hidden. Nobody shows as having left. | |
| 761 | Right-click a person in the window. Mute them, then unmute them in the item's settings. | Whisper, invite and mute. A muted person is gone from the list and comes back. | |
| 762 | Turn on the card. When a guild member or friend gains a level, press Say grats. | The card waits until a fight is over. One message goes out, only on your click. | |
| 763 | Turn on sharing and read the text beside it. If a guild mate has Lustre with it too, loot or craft something rare. | The text names all that is sent. The guild mate sees the entry, with the item's name and color. | |

## 10. Lustre: Banners and Scenes

A new page after Cursor. The banners are DaylightUI's own until you pick a style. The scenes are Photoreal from the start (rows 817 to 821).

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 764 | Open the page and pick each style for Level up, New zone and Reputation. | The example comes in, stays and goes, easy to read on snow, grass and in a cave. | |
| 765 | Press the button that shows it on the screen, for each banner and a few styles. | Only our banner, with none of DaylightUI's letters behind it. | |
| 766 | Walk into another zone, then into a small area of it. | The full banner, then a smaller one. | |
| 767 | Gain a level, or some reputation, with a style picked. | The right level and gains, or the right standing with its bar. Never two banners at once. | |
| 768 | Press Alt+Z during a banner and again two seconds later. Once more, but wait until it must be over. | The banner is still there and goes in time. The second time nothing is left behind. | |
| 769 | Set the speed to 0.5 with Constellation for New zone, and walk between small areas. | You can still read the small banner. | |
| 770 | Scenes: preview the forge at Behind everything, Above the bars, and Above all but windows, with your bags open. | It moves in front of the bars, then in front of the frames, but never in front of the bags. Buttons still take clicks. | |
| 771 | Turn on each moving layer and preview its scene. | These lie over the scene, also over the photoreal ones. Nobody has seen them yet. Tell me for each: keep, change or drop. | |
| 772 | Preview a raised scene and attack an easy mob. | The scene goes at once. No error and no "action blocked" message. | |
| 773 | Set a banner back to DaylightUI's own and preview it. Turn off Motion effects and preview one of ours. | DaylightUI's banner is whole again. With Motion effects off, ours stands still. | |

## 11. Lustre: Cast Bar

A new page. All of it is off until you pick something. The last row belongs to Party XP.

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 774 | Set DaylightUI's cast bar to "Between your frame and the target's". On Lustre's Cast Bar page pick Bottom, target an easy mob and cast. Then pick Top. | The lower edges line up, with the same gap at both ends. Top puts the bar exactly where it was. | |
| 775 | With Bottom, try straight, slanted and flipped frame ends, the Ribbon style, and the target frame switched off. | The bar never touches a frame. In Ribbon it lines up with the power line. | |
| 776 | In /dui unlock move the target frame lower than yours and lock. Then move it very close to yours and lock. | The bar follows your frame. With too little room it goes back to the top place. | |
| 777 | Attack an easy mob and switch between Top and Bottom in the fight. | The bar moves only after the fight. No "action blocked" message. | |
| 778 | With Bottom, fight an easy mob with your weapon and cast now and then. | Tell me if the swing timers below the bar are in the way. | |
| 779 | Turn on the spell rank and the target. Cast at a mob, at yourself, an area spell and a channel. | "Frostbolt (Rank 3) > Name". No name where there is no target. Never the rank twice. | |
| 780 | Queue a second spell on another target during a cast. | The first cast keeps its own target. | |
| 781 | Turn on "Who interrupted you". Let a mob interrupt you, if you meet one that can. Then stop a cast by moving. | Only the first names someone. | |
| 782 | Turn on the icon and the latency number, and cast a spell with a long name. | Nothing overlaps. Tell me how the fill looks behind the icon. | |
| 783 | Make several bandages or other items at once. | DaylightUI's count, such as 3/50, is unchanged. | |
| 784 | Press the buttons for DaylightUI's latency zone, channel ticks and instant casts. Then turn all of ours off and /reload. | Each opens the right place. Afterwards the cast bar is as DaylightUI has it. | |
| 785 | Put Party XP on a bar and join a group for the first time. Then /reload. | One line in the chat says that your XP is shared and where to turn it off. It never comes again. | |

## 12. Lustre: Circles

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 786 | Open Portraits, Animated circle, before you link Lustre Circles. Press Show link on the card "More circles". | The card says the pack is not out yet. The link stands in a box, marked to copy. | |
| 787 | Run dev:link, restart the game and open the same page. | The card is gone. 17 more circles, each with the name of its talent tree. | |
| 788 | Try the circles of your mage: Pyre and Glacier. Then look through the others, large and small, narrow, on snow and grass. | Tell me for each: keep, change or drop. No square edges, no missing pictures. | |
| 789 | Pick a circle of the pack and /reload. | It is there right after login. | |
| 790 | Turn on "Follow my talents". | Your portrait shows the circle of the tree with the most points, and the note names the right tree. Off: your pick is back. | |
| 791 | Switch Lustre Circles off in the AddOn list and /reload. Then press Switch on. | Your class's first circle stands in and the page says why. Then yours is back. | |
| 792 | /reload during a fight with an easy mob, with a circle of the pack picked. Open the circles in a fight too. | The stand-in shows until the fight ends. No stutter, no error. | |

## 13. Lustre: Bar textures

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 793 | In DaylightUI pick Lustre Walnut as bar texture, then Silk, Slate, Leather and Wolf Fur. | Each looks like its material in the bar's own color. Names and numbers stay easy to read. | |
| 794 | Look at small bars, such as party frames and nameplates. Pick "Lustre Walnut (Tube)". | No flicker. The grain stays and the bar looks round. | |

## 14. Lustre: Weather

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 795 | On Lustre's Weather page press Preview snow, then rain, then sand. | Each settles in about 5 seconds, stays 20, and goes away. Names stay readable, also under the name tab. | |
| 796 | Turn the weather on with Always snow. Walk into an inn and out again. | It grows for about 75 seconds, melts indoors in about 6 and comes back. | |
| 797 | Set it to the weather outside. In rain, snow or a sandstorm type /dui weather, once in light and once in heavy weather, and once indoors. | Send me the lines. They replace my guess for the strength. | |
| 798 | Fight an easy mob with it on. Try Hidden and As always too. | Fainter and nothing falls, until the fight ends. No "action blocked" message. | |
| 799 | Try empty action slots, round buttons, a round minimap, and square and round portraits. | Nothing floats where nothing is. The snow follows each shape. | |

## 15. Lustre: Festive

| # | Do | You should see | Result |
| --- | --- | --- | --- |
| 800 | On Lustre's Festive page preview each of the eight holidays. | Your frames wear it for 20 seconds. Tell me which to change. | |
| 801 | Pick "During each holiday" and read the line on the page. | Until 2 January it is Winter Veil. It says if that comes from the game's calendar or from Lustre's dates. | |
| 802 | Type /dui festive outdoors, and again a few seconds later. | A list with number, title and dates. Send me the lines. | |
| 803 | Turn on Always snow with Winter Veil, change targets and fight an easy mob. In a group, compare the frame rate with both off. | Snow lies behind the garland, nothing flickers, no error. Tell me the two frame rates. | |
| 804 | Turn Motion effects off in DaylightUI. Then turn weather and decorations off. | First all stands still. Then nothing is left on any frame. | |

## Not in this version

Tooltips, combat text, unit frame shapes and presets. They come next.
