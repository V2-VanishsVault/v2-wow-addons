# The probe AddOn

`LustreProbe` is a test tool for the owner's game. It asks the game the open questions of our plans in one visit, and gives one report as text to paste. It is not a part of any AddOn of ours: `scripts/addons.ts` does not list it, so no check, package or release takes it, and `bun run dev:link` does not link it.

It takes the place of the two small test AddOns that [combat-text.md](../../docs/plan/combat-text.md) and [helpers-addon.md](../../docs/plan/helpers-addon.md) had planned, and of the lines to type in the other plans.

## Put it into the game

In the fish shell, from the top folder of this repository. Close the game first: it looks for new AddOns only when it starts.

```fish
set addons "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
ln -s (pwd)/tools/probe/LustreProbe $addons/LustreProbe
```

If the first try says "File exists", it is linked already. To see which folder is linked:

```fish
readlink "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns/LustreProbe"
```

## Take it out again

First press "Stop all and put everything back" in its window, and log out to the character list. Then close the game and remove the link. This removes only the link, not the files:

```fish
set addons "/Volumes/FTL/Gaming/World of Warcraft/_forever_/Interface/AddOns"
test -L $addons/LustreProbe; and rm $addons/LustreProbe
```

## Use it

Type `/lprobe`. Lustre, DaylightUI and Lightning Bug should be on, and your character alone and out of a fight.

1. Press "Run all quick checks".
2. Go through groups 2 to 5 from left to right. Pick a line, read what to do, and press its button. When there is a question, press the answer that fits.
3. Group 6 is optional. It needs a battleground, a dungeon or another player.
4. Group 7 is about [Thanks for a buff](../../docs/plan/helpers-addon.md). "Run all quick checks" leaves it out. Three of its four lines do something others can notice, so read the next part first.
5. Group 8 is about [flights and postcards](../../docs/plan/flights.md). It needs a flight master and two flights. "Run all quick checks" leaves it out.
6. Press "Copy the report", then Ctrl+C (Cmd+C on a Mac), and paste it into the chat with Claude.

Answers stay over a reload and a logout. Pressing a button again begins its answer anew. Only in those three lines of group 7, and in some lines of group 8, each try is added below the last.

### Group 7, "7 Thanks"

If the game was running when this group was added, close the game and start it again: a reload may not find a new file. The tab shows only when the file is loaded.

Do it in the open world and out of a fight. If the game shows a message that an action was blocked, press Ignore in it, not Disable. That message is an answer too.

1. "Does the game say who buffed you?": turn on friendly nameplates in the game's options (Nameplates), as the game may name a stranger only with them. Press "Start". Let others give you buffs you do not have yet: someone in your group, a stranger who is your target, a stranger whose nameplate you see, and a stranger with neither. Wait two seconds after the last one, then press "Stop".

2. "May an AddOn whisper without a click?": press "Whisper to myself, 5 seconds from now", and take your hands off the keys and the mouse until the line with the answer comes, about 9 seconds later. The whisper goes to your own character only.

3. "Can a button buff them back?": for a mage, priest, druid or paladin who has learned the buff (Arcane Intellect, Power Word: Fortitude, Mark of the Wild, Blessing of Might). The buff is for the last player whom step 1 found, while they are in sight, else for your friendly target.
   1. Right after step 1, while a stranger who buffed you still stands near with a nameplate, target another player, best somebody of your group. With a creature as your target the game may hide its id, and the second way then answers "cannot tell" about your target.
   2. Press "Show button 1: by unit". The button "Buff them back (by unit)" comes to the top of the screen. Click it once. It goes away. Leave your target alone and wait 3 seconds for the answer.
   3. Press "Show button 2: by name", click "Buff them back (by name)", and wait 3 seconds again.
   4. For the rank: press "Use my target instead", target a friendly player of a much lower level, and do 2 and 3 once more.

   "Put the button away" takes the button away without a cast. It also goes by itself after two minutes and when a fight begins.

4. "May an AddOn thank somebody with an emote?": target a friend or a friendly character of the game next to you. Press "Thank my target now, from this click" and wait for the answer. Then press "Thank my target, 5 seconds from now", hands off. People nearby see both.

"Stop", or "Stop all and put everything back", within the 5 seconds keeps the message or the emote from going out.

### Group 8, "8 Flight"

Close the game and start it again when this group is new: a reload does not find new files. DaylightUI's flight timer and its welcome on landing should be on.

On the ground, out of a fight:

1. "Do the pictures move well?": press "Strip: 50 a second", "Strip: 5 a second", "Strip: 1 a second" and "Strip: 0.03 a second", one after another. A small window comes at the right edge of the screen; you can drag it. Watch each for some seconds, the last one for half a minute. Then press "Busy picture, two sizes" and look at fine lines and roofs. Press the answer that fits, then "Put the pictures away".
2. "Does the gryphon flap?": press "Show", look, press the answer, then "Put it away".

At a flight master:

3. "What does the flight map tell?": press "Start", then talk to the flight master. The line ends by itself when his map opens. Close his map again.
4. "Which points will you fly over?": press "Start this and the next two". Talk to the flight master and pick a point with at least one stop on the way, best over a zone border. Fly to the end, without a reload and without landing early. Stand still for 10 seconds after the landing. Then "What can be read in the air?" and "What happens at the landing, in which order?" have ended too.

On a second flight with at least one stop ahead:

5. "May our button land you early?": in the air, press "Land early now, at the next point" once. **This changes your flight.** Wait until you have landed, and press the answer. If a message about a blocked action comes, press Ignore in it, not Disable.
6. "Optional: what carries you?": in the air, press "Write down what carries me", and press what you ride.

On another continent, or with a character of the other faction, press "Add another flight map" in the third line before you talk to the flight master.

## What it promises

- **Names.** The report holds no name of a player, realm, guild or account. The probes write down only what they know is none. Your own names are cut from every line as well. Of a text that may hold somebody's name, such as one another AddOn offers, only its length is written.
- **Casts.** One button casts, and only in your click on it: your own class's buff, once. It learns whom to buff in that click, and forgets it right after. It is never shown, hidden or changed in a fight.
- **Flights.** Group 8 only watches. It never picks a point. One button changes a flight, "Land early now, at the next point", once for each press, and not in a fight.
- **Hooks.** The flight lines listen to four functions of DaylightUI (`OnTake`, `Update`, `Welcome`, `OnEarly`). Such a hook can't be taken off before the next reload. It does nothing when no line runs.
- **Messages.** Only group 7 writes to the chat or does an emote, and nothing before its own button was pressed. One press sends one thing. In a fight or an instance it sends nothing.
- **Settings.** Before a setting is changed, the old value is saved. It comes back when the probe stops, after ten minutes, after an error, at logout, and at the next login if all else failed. A change you make yourself meanwhile wins.
- **Your things.** It makes one macro and one set of gear of its own, both named `LProbeTest`, and deletes only those. When you have one with that name, it does nothing. It takes off only a buff you cast after you pressed the button.
- **Reloads.** Only the two buttons of group 5 reload, and they say so. Only one button touches the AddOn list, and only the entry of `LustreProbe`.
- **Fights.** Nothing protected is changed in a fight. What has to wait is done after it.

**One gap:** if the game crashes while a setting is held, the game may keep the setting and lose our note of it. The ones it changes are `enableFloatingCombatText`, `floatingCombatTextCombatDamage_v2`, `floatingCombatTextAuras_v2`, `floatingCombatTextReactives_v2` and `scriptErrors`. The first four are in the game's combat options; `/console scriptErrors 1` or `0` sets the last. The notes belong to one character, so log in with the same one again.

## How to read the answers

The report gives each probe's id in brackets. "secret" means that the game lets an AddOn hold the value but not read it. "is missing" means that the game has no such call.

### Quick

| Id | The answer | What it decides |
| --- | --- | --- |
| `sdk-wait` | "quiet" twice | The example for other developers stays as it is. An error: it asks `C_AddOns.DoesAddOnExist` first ([info-bar-sdk](../../docs/plan/info-bar-sdk.md), 1) |
| `sdk-xpcall` | "Values are handed on: yes" and "names our file: yes" | Calls of other authors' items are built as planned. First one no: wrap the call in a function. Second one no: add `debugstack()` to the message (info-bar-sdk, 2) |
| `sdk-broker` | One line for each object: its kind, how long its text is, and on the second press whether it changed | "data source" with a text that changes is worth offering. If nothing changes, the switch for it starts off (info-bar-sdk, 3) |
| `preset-text` | "And back: a", "It came back whole: yes" | Looks can be copied as text. An error there: that part stays out. The three "Damaged" lines go into our stubs ([presets](../../docs/plan/presets.md), 2) |
| `bug-globals` | "secure false, by LustreProbe" for our names, "secure true" for `UIParent` | The Globals page as designed. No name: one group without blame. Error or always true: the switch "Watch new names". All names over 50 ms: only on a click ([lightning-bug](../../docs/plan/lightning-bug.md), 2) |
| `bug-cvars` | How many settings were read, how fast, and how many gave an error | Under 20 ms: no slices needed. Errors: those are left out and counted. An empty list: the page has only the watch and a search by name (lightning-bug, 3) |
| `bug-profiler` | The time for all loaded AddOns, and for the memory | Under 0.5 ms: as designed. Up to 2 ms: a sample every 10 seconds. More: only the 20 most expensive. Memory over 50 ms: only on a click (lightning-bug, 5) |
| `help-settings` | Four settings and their first values | Whether a helper "stand up or dismount" is worth a plan. "nil": the game does not have it ([helpers-addon](../../docs/plan/helpers-addon.md), 8) |
| `help-spells` | What the spells of food and potions are named, next to the samples | "reads as food" for plain food, and so on: use the sample spells. Potions with "none of the samples": compare with items 118 and 2455. Food that "gives a buff" and reads as food: leave it out by its text (helpers-addon, 3) |
| `help-calls` | Which calls are there | A missing one closes its helper, or sends it the other way its plan names |

### Look

| Id | The answer | What it decides |
| --- | --- | --- |
| `shape-ends` | Round | Shapes are built as planned. Nothing changed: our hook makes masks of its own. Gone, or a box: only leaning ends ([unit-shapes](../../docs/plan/unit-shapes.md), 1) |
| `pop-lower` | The button that brought the lower half of the 3D portrait back, and the numbers of its frames | "One level up": the lower part lay at the level of the portrait's dark disc. "Empty the third figure": DaylightUI's own model hides it, though it is at opacity 0. "Plain box": a frame that cuts may not hang from a model. "Opacity": it was not set again. All four are built into `PortraitPop.lua`; None, or a half that is still missing there: read the numbers ([ADR-0179](../../docs/decisions/ADR-0179-3d-portraits-that-step-out-of-the-frame.md)) |
| `preset-time` | The longest frames, next to one at rest | Under 50 ms: done. More: our listeners wait and run once at the end (presets, 1). It needs Lustre's Presets page |
| `preset-paste` | The letters that came through the box, by hand and by code | 8,000: fine. Fewer: `SetMaxLetters(0)` or a box with more lines (presets, 3) |
| `tip-card` | One line for each kind of card | "class secret" for another player: no picture for those, and a line on the page. No answer changes the design ([lustre-tooltips](../../docs/plan/lustre-tooltips.md), 1) |
| `tip-mount` | The mount's name and source | Both: the mount line has both. No source: the name alone. "Mounts found: 0" while you ride: the line and its setting are dropped (lustre-tooltips, 2) |

### Fight

| Id | The answer | What it decides |
| --- | --- | --- |
| `hit-numbers` | Count, kinds of hits, and a line for each spell | See the next table. The lines "In a fight: true" are the profiler: "recent average: secret" there means that the recording pauses in fights (lightning-bug, 5) |
| `hit-numbers-off` | Did our count go up with the game's combat text off? | No: "On your target" needs that setting, and its page says so ([combat-text](../../docs/plan/combat-text.md), 1) |
| `hide-numbers` | Gone at once, the rest stayed | The switch "Hide the game's numbers" is built, when `logout-write` is good too (combat-text, 4) |
| `logout-write` | "the write at logout was kept" | The same. "was lost": the switch is left out, and the page links to DaylightUI's |
| `buff-picture` | The right one | Lines about buffs get their picture. None, or "picture none": they stay without (combat-text, 5) |
| `blocked-stack` | The rows of the stack, and "The line that asked is in it" | Lines: the Stack tab shows them, and Blocks gets a column "Where". None: the tab says that the game does not tell (lightning-bug, 7) |

What `hit-numbers` says about the plan [combat-text](../../docs/plan/combat-text.md):

| Part of the answer | What it decides |
| --- | --- |
| The same count as the game's numbers; action, flag and school can be read, and the amount is secret | "On your target" is built as designed. Ticks missing: the page says so. No hits at all: it falls away (1) |
| "First hit after it: same moment" for instant spells | The rules for guessing the spell stay. A few hundredths later: "this very moment" becomes 0.05 seconds (2) |
| "its text names: Fire" for spells, "none" for weapon abilities | The first choice is "Spell or school". Wrong for more than one in ten: "School only" (3) |
| The picture stood left of the number, and no 0 before a word | As designed. No picture: it hangs from the line's frame instead (6) |

### Change

| Id | The answer | What it decides |
| --- | --- | --- |
| `sound-mute` | 1 and 4 | Muted sounds are built. All four, or a missing call: the helper is dropped (helpers-addon, 2). Only the third silent: the kit plays another file than we think, so look for the right one first |
| `macro-edit` | "The new text is there: yes" | Macros that keep up are built (helpers-addon, 3) |
| `macro-lines` | I began to eat or drink; "the second line was used" | A potion macro holds up to three lines. Nothing: one line (helpers-addon, 3) |
| `gear-mount` | "the piece is on again" for mounting and for dismounting | The riding set may be built, in a later AddOn for the wardrobe (ADR-0222). Only "From a timer after it": wait 0.5 seconds. Mounting never: dropped. Dismounting never: a second set, picked by the player (wardrobe-addon) |
| `buff-off` | "Without a click: the buff is gone" | Unwanted buffs are built. Only with a click: a button. Never: dropped (helpers-addon, 1) |
| `addon-switch` | "As before: yes" | Putting an AddOn back for one character is enough. Only "As before now: yes": it is also turned on for all characters (lightning-bug, 6). It was asked of an AddOn that is on everywhere |
| `cvar-watch` | "HOOK name, by AddOn", "EVENT name", "REFUSED" | The AddOn's folder there: "Changed by" is built. No folder: only "Changed this session". An event without a hook line: "The game or you". Anything refused that does not come without it: no hook (lightning-bug, 4) |

### Reload

| Id | The answer | What it decides |
| --- | --- | --- |
| `reload-secure` | "The interface was reloaded." | Divide and Conquer is built, whatever the plain button does (lightning-bug, 1) |
| `reload-plain` | "The interface was reloaded." or "there was no reload" | When only this one works, a plain button is enough. When neither does, Divide and Conquer is left out. When this one fails, `Replace.lua` keeps its words "type /reload" |

### Optional

| Id | The answer | What it decides |
| --- | --- | --- |
| `opt-card` | As `tip-card`, in a dungeon or battleground | The same |
| `opt-mount` | As `tip-mount`, for another player | Whether the mount line works for others. Until then it is built on the answer for your own |
| `opt-queue` | The times of "confirm" and of the end, and the seconds left | The call exists: use its number, and its first value shows if it counts in seconds. It is missing: count from "confirm", if two queues last the same. Else the timer is dropped (helpers-addon, 5) |
| `opt-trade` | The order of the events, and which message came | The words of `ERR_TRADE_COMPLETE`: built as written. Secret or other words: compare its number. None: both accepted and no cancel (helpers-addon, 6) |
| `opt-invite` | The invitation came, and which check knew your friend | Built with the check that said true. Not invited: dropped (helpers-addon, 7) |

### Thanks

| Id | The answer | What it decides |
| --- | --- | --- |
| `thanks-caster` | For each buff from others: "caster told: yes" or "no", the kind of unit, and whether it gives a name and a class | "yes" for a stranger on a nameplate, and "no" for one with neither: the helper works for group members, your target and nameplates. "no" everywhere: no card. "secret": that person gets none. "from a player: no" is a buff of the world or of a computer character. "cannot tell": the game does not compare those two units. Look at "friendly nameplates on" before a "no" for strangers counts |
| `thanks-caster`, "its cast" | Which units a cast was heard from, and whether its spell was told | "same spell: yes" where no caster was told: the cast can name them. "cannot tell": it cannot be built on. Casts of bystanders are counted too |
| `thanks-whisper` | "By itself: IT WENT OUT" | The whisper goes by itself. Anything else: it goes out with the click on the card |
| `thanks-buffback` | "By unit" and "By name": IT WAS CAST, for the right one, on them now | "By unit" works for a stranger on a nameplate: the card uses the unit, and your target is never touched. Only "By name" works: the card uses the macro, if the target stays the same. Neither: no buff back |
| `thanks-buffback`, "your target is the same afterwards" | "yes" or "no" | "no" by name: the macro does not bring the old target back, so the page has to say it, or the way is dropped. Changes in between with "yes" are as they should be there. "Right after the press: yes" and then "no": you, or something later, changed it. "cannot tell": the id of your target was secret, as a creature's may be. It counts little when they were your target before |
| `thanks-buffback`, "Rank lowered" | "yes", "no" or "cannot tell" | Look at it only where "they are too low for your best rank" says "yes". There "yes" means that the game picks the rank itself. "refused" with `SPELL_FAILED_LOWLEVEL`: the button has to pick the rank |
| `thanks-emote` | "From your click" and "By itself", and "Its words name the one you thank: yes" | The click is enough for the card. Words without the name: the emote needs a target |

### Flight

| Id | The answer | What it decides |
| --- | --- | --- |
| `fly-strip` | "All smooth, soft and cut" | The strip is built as planned ([flights](../../docs/plan/flights.md)). Jerks: whole pixels are still used somewhere. Soft edges wrong: pictures with a soft edge of their own, as PNG. They stand out: the window does not cut. Shimmer: `scripts/blp.ts` learns to add a smaller copy |
| `fly-strip`, "IsObjectLoaded" | For a picture that is there, and for a file that is not, at four moments | True late for the first, never for the second: a landscape shows until it is true. True for a file that is not there: the list of the pack decides alone. Only the first time in a session counts, as the game keeps files in its memory |
| `fly-book` | "Both", or "Only the left one" | The game's FlipBook flaps, no code of ours. "Only the right one": our own step |
| `fly-map` | Each point as "id name = map", and the ids for Thorium Point, Southshore and Ratchet | The list of maps in `Places.lua`, and which of two ids the game uses. "state" is 0 for where you are, 1 for a point you can fly to, 2 for one you can't |
| `fly-route` | "Flight.Hops in our hook" gives the ids in order | The route is read at the pick. "nothing": it is read when the map opens, if "Ways that can be read at the opening" in `fly-map` counts all |
| `fly-route`, "Its stops" | Shares that rise, each between 0 and 1 | The check at the start of a flight stays as planned |
| `fly-air`, the zones | A line for each change of zone or map, with the second | The passing line works. No change on a flight over a border: the line names points only. The banners that came tell how much there is to silence |
| `fly-air`, "closest at second" | DaylightUI's line at that moment, beside its dot for that point | Nearly the same number: going by time is good enough. Far apart, and `UnitPosition` can be read: the position corrects it. The difference times the flight's length is the error in seconds |
| `fly-land` | The order around second 0, when the taxi flag goes | Whether "Only one greeting" in the plan holds: `Update`, `Welcome`, then a zone banner that waited. The lines with zone, subzone and map at 0, 1 and 5 seconds tell when the subzone is right |
| `fly-early` | "At the next flight point", and no word of a block | Our window gets the button. "blamed on", or you flew on to the end: no button, and words that point to the game's own |
| `fly-creature` | A display id, a model file and your pick | Ids that differ from creature to creature: they could replace the guess. The same ids each time are only your own figure: the guess stays, and your picks correct its list |

Notes for reading `fly-land`: it looks once for each picture on the screen, so a time is exact to one of those. Events are written when they come. Two lines with the same time stand in the order they were heard.

In `fly-early`, "DaylightUI goes to ... now" proves nothing: its own hook changes the name also when the game blocks the call. Only where you land counts.

The last line of a try that sends something is one of: "IT WENT OUT", "BLOCKED" (the game sent `ADDON_ACTION_BLOCKED` or `ADDON_ACTION_FORBIDDEN` for us), "refused silently", "the call gave an error", "refused, and the game said why", or "heard" with a reason why it does not count: other words than the test, or a sender that is secret or not told. "Refused silently" means only that nothing was heard in 4 seconds.

"Your own target was let go first" means that the macro began with `/cleartarget`, because your target could have got the buff if the one we mean could not be targeted. The card has to do the same. "It was there before: yes" with "New or begun anew: no" is the buff of an earlier try, so it does not count.

The last line of a buff back is one of: "IT WAS CAST", "it was cast, but on yourself" or "on somebody else", "it was cast, but on whom cannot be told", "BLOCKED", "refused, and the game said why" (a line above has the message, by its name in the game's files, never its words), "refused, and the game did not say why", "the cast began, and no end of it was heard", "something was cast, but which spell is secret", "a cast of this buff ended, but none began after the press", "the game waits for you to click somebody", "no cast was heard, but the game gave a message", or "nothing was heard". Only a cast that begins within a second of the press counts.

With the chat turned off in the settings or for the account, nothing is sent, and the answer says so.

## What it does not ask

- Whether the combat log tells of the cast. AddOns are not to register `COMBAT_LOG_EVENT_UNFILTERED` in this game, so the probe does not try.
- Whether a whisper to a stranger goes out as one to yourself does. Nobody else is written to for a test.
- Whether an emote reaches somebody who is not your target. To see it, clear your target within the 5 seconds of the second button: the answer then says "The one it names is your target: no". That press of a key may count as a click, so do it at once.
- How often the guessed spell is right (combat-text). That needs the finished part.
- Whether a mask can run on up and down (unit-shapes, 2). The pictures have a clear rim now, so nothing hangs on it.
- Whether two `/use` lines work the same in a saved macro. `macro-lines` uses the game's own macro button with the same text.
- Whether `/cast [@Name]` reaches a stranger. The macro targets by the exact name for a moment, casts, and goes back to the old target.
- Whether the strip stays smooth in the real window, with words, line, mist and clouds over it. `fly-strip` shows only pictures and masks.
- Whether DaylightUI's stops let the mouse through while its timer is hidden. Nothing of DaylightUI is hidden here.
- Flights that a quest or a talk starts. `fly-air` and `fly-land` watch them as well, but nobody picks a point, so `fly-route` stays empty.

## For the one who changes it

`Core.lua` holds the rules: `ns.Call` for a call that may be missing, `ns.Guard` for our own code, `ns.HoldCVar` for a setting, `ns.cleaners` for the rest. Each other file is one group of the window.

| Command | Does |
| --- | --- |
| `luajit tools/probe/test.lua` | Presses every button in several made-up games, and checks what is put back. Add `report` to see the report of one |
| `bun tools/probe/flight-art.ts build`, `check` | Makes the test pictures in `LustreProbe/Flight/` from the drafts in `tools/flight-art/`, or compares them (needs ImageMagick). None of them will ship |
| `luacheck tools/probe`, `stylua --check tools/probe`, `bun scripts/lua-parse.ts tools/probe` | The linters. `bun run check` does not look at the Lua here |
