# Flights and postcards

A new part of Lustre. On a flight path, a small window shows pictures of the places you fly from, over and to. A flapping gryphon moves along the route. On landing, the last picture opens into a postcard: "Welcome to Stormwind".

**State on 2027-01-01:** build steps 4 to 9 are done: the window, the postcard (Postcard and Rune circle), only one greeting, the page, the presets, and the pack Lustre Postcards with 54 painted places. The specs pass on stubs. **Nothing was seen in the game yet.** Open: whether the owner likes the pictures, four that are missing (Rogmar, Farholde, Summit, Foothills), and the other five styles.

The mockup: `bun scripts/flight-sheet.ts` draws `flight-journey.png`, `flight-postcard.png` and `flight-journey.mp4` into `dist/sheets/`. Its four towns are painted from general words. **They show a painting style, not how the places look in the game.**

Read on 2026-12-31 in DaylightUI 3.5.3, Polestar as installed, and the API docs of build 1.60.1.71427.

| Mark | Means |
| --- | --- |
| [R] | Read in code or in the API docs |
| [C] | Calculated from files we have |
| [G] | A guess, something from memory, or a proposal |
| [S] | Seen in the mockup |
| [T] | Only the game can show it |

Sizes are in the units of the interface, at size 1. Seconds count from the event named.

## What the owner asked for

1. Pictures of the place left and of the destination, with a slow scroll from one to the other.
2. A picture for **each** flight point on the way, scrolling as you fly over it.
3. A flapping gryphon as the spark on the line.
4. A small line: "now passing over" and the zone. Close to a flight point it names the point, so that each picture has its name.
5. A postcard on landing, much like the banners.

All five are possible. The limits are in "What is not possible".

## What the player sees

| Moment | On the screen |
| --- | --- |
| A point is picked on the flight map | Nothing yet |
| Take-off, at most 0.1 seconds late | The window fades in over 0.4 seconds. The picture of the place left is in its middle. The small line says "Leaving Ironforge" for 15 seconds |
| In the air | The pictures move slowly to the left. The gryphon moves to the right along the line. The time runs down |
| On the long way, 10 seconds after a point | The window steps back: the picture to 75% brightness, its frame to half strength |
| Over a flight point | The picture of that point is in the middle, the gryphon is over its dot, the dot swells once, and the line says "Now passing over Thelsamar". All is bright again |
| A new zone below | "Now passing over Loch Modan". The old words fade into the new ones in 0.2 seconds |
| The last 15 seconds | All is bright. In the last 10 the time turns amber, as in DaylightUI |
| Touchdown | Words, line and gryphon go. The window opens into the postcard |
| 3.4 seconds after touchdown | The postcard is gone, together with DaylightUI's hidden welcome. Zone banners work as always |

Flights have no event for take-off [R]. DaylightUI asks ten times a second, and we follow it.

## The window

### Three sizes

```text
+--------------------------------------------------+
| FLYING TO                                   1:01 |
| Stormwind                                        |
|        (picture of the place below, in full)     |
|                   >gryphon<                      |
|    o-----------------o----------------------O    |
|            Now passing over Thelsamar            |
+--------------------------------------------------+
```

**Standard is the one we suggest.** Large is for those who want more picture. It is not the same window scaled, or the small words would be too small in Standard. Small has one row: no "Flying to" and no small line.

Measured from the top left corner:

| Piece | Standard | Large | Small |
| --- | --- | --- | --- |
| Window | 340 x 124 | 420 x 160 | 300 x 64 |
| "Flying to", left | x 13, top 8, size 11 | x 16, top 9, size 11 | None |
| Name, left | top 20, size 18, at most 220 wide | top 22, size 22, at most 280 | x 12, top 8, size 15, at most 200 |
| Time, right | 13 from the edge, top 9, size 17 | 16 from the edge, top 11, size 20 | 12 from the edge, top 8, size 15 |
| Line | x 32 to 308, y 101, 3 thick | x 38 to 382, y 133, 3 thick | x 18 to 282, y 53, 2 thick |
| Dots: start, stops, end | 7, 6, 10 | 7, 6, 10 | 5, 4, 7 |
| Gryphon, a square | 50, its body 15 above the line | 62, its body 19 above | 26, its body 8 above |
| Small line, middle | top 107, size 11, at most 300 wide | top 141, size 12, at most 340 | None |

- Everything inside is cut at the window's edge (`SetClipsChildren`) [R].
- **Edge:** a line of 2 in the accent color, 1 dark inside it, and a soft shadow of 10 outside. Square corners.
- **Heading and time stand in the upper corners.** In the first mockup the heading was in the middle and covered the landmark of every picture [S].
- **The line begins and ends where the creature just has room.** So the creature never has to be held back at an end, and it is always over the front of the fill.
- A dot lights up when it is reached. Close to it, it swells to one and a half times its size and back.

### Calm on the long way

A flight takes minutes, so the window must not shine all the time. From 10 to 12 seconds after a point the picture goes to 75% brightness and the edge to half strength. Both come back before the next point, and for the last 15 seconds. On legs under 20 seconds it never comes, because a point is always less than 10 seconds away.

The picture gets the darker of calm and light of the hour, not both. So a calm night does not get darker still.

### Place and size on the screen

- It hangs from the top of DaylightUI's timer, 12 higher, where that box begins. So it starts 76 below the top of the screen. Standard ends at 200, Large at 236. On a screen 768 units high, Standard takes a sixth of the height, Large a fifth [C]. The owner's scale is not known.
- The player moves it with DaylightUI's unlock mode, on the handle "Flight timer". Our window is larger than that handle.
- It is kept on the screen, also when the player puts it at the foot (`SetClampedToScreen`).
- Its scale is DaylightUI's from the unlock mode, times our Size, 0.7 to 1.5.
- DaylightUI's width and text sizes do not count here. Its font does.

## The strip of pictures

### Layout

| | Standard | Large | Small |
| --- | --- | --- | --- |
| Window (V) | 340 wide | 420 wide | 300 wide |
| One picture (P) | 490 x 124 | 600 x 160 | 430 x 64 |
| Overlap of two pictures (O) | 80 | 100 | 80 |
| From middle to middle (D = P - O) | 410 | 500 | 350 |
| Share of the rows of the file | 51% | 53% | 30% |
| Texture coordinates, top and bottom | 0.247, 0.753 | 0.233, 0.767 | 0.351, 0.649 |

- Picture number `i` (from 0) has its middle at `i * D` on a long band. Only the band moves.
- With a picture in the middle of the window, the next one reaches in by 5 in Standard and 10 in Large, where it is still nearly clear. An earlier layout let it in by 30, and that looked like a colored stain [S].
- **Soft overlap:** each picture lies over the one before it. A mask, torn like a cloud and not a straight fade, makes its left edge soft over the overlap. The lower picture stays whole, so the world never shines through. This needs one mask per picture and no gradient, so ADR-0167 is kept.
- **Mist over each join:** a bank of pale mist, 1.6 times as wide as the overlap, 55% strong, moves with the join. It takes the light of the hour. At most two are in the window.
- **The mist softens the clash and does not cure it** [S]. Autumn forest into dry land now looks right. Snow into forest and dry land into sea can still be told as two pictures. What cures it is how they are painted: see "How to paint one".
- The masks hang on the pictures and move with them. Whether that looks right is [T].
- Each mask must be freed from whole pixels as its picture is (`SetSnapToPixelGrid(false)`, `SetTexelSnappingBias(0)`). DaylightUI does the same for its line [R]. Our `Kit.Mask` does not, and lets nothing through outside its file [R]. So the strip gets a mask function of its own, and each mask is 2 larger than its picture on all sides. Otherwise a mask that lags by a pixel would cut the picture.

### Motion

Each stop has a share `s` of the way, 0 to 1. DaylightUI calculates it from the legs [R]. Between stop `i` and stop `i + 1`:

```text
u = (p - s[i]) / (s[i + 1] - s[i])
v = u - 0.95 * sin(2 * pi * u) / (2 * pi)
middle of the window on the band = (i + v) * D
```

So the strip nearly rests at a point and hurries between two. At a point, `v` is a whole number: the picture stands exactly in the middle while the gryphon is over the dot.

**Why 0.95:** the join is what looks least good, so it should pass quickly. With 0.6 it was well inside the window for 54% of each leg in Standard, with 0.95 for 43% [C]. On the longest leg that is still 4.9 minutes of 11. At 1 the picture would stand quite still at the point.

Speeds in the Standard window, a second [C]:

| Leg | Near a point | In the middle |
| --- | --- | --- |
| 16 s, the shortest | 1.3 | 50 |
| 60 s | 0.34 | 13.3 |
| 158 s, the median | 0.13 | 5.1 |
| 674 s, the longest | 0.03 | 1.2 |

- On the longest leg the picture almost stands still. Thin clouds drift over it, so that it does not look frozen. Their number (2 to 4) and height differ from flight to flight.
- Textures must not snap to whole pixels, or a slow strip will jerk.
- When DaylightUI changes the total time in the air, our progress glides to the new value in 0.5 seconds, if that is less than half a leg. If it is more, gliding would race over whole pictures that are not loaded. Then the strip fades out and in at its new place in 0.5 seconds.

### Examples

| Flight | Points | Shares | Time |
| --- | --- | --- | --- |
| Stormwind to Sentinel Hill | 2 | 0, 1 | 78 s |
| DaylightUI's sample: Ironforge, Thelsamar, Stormwind | 3 | 0, 0.55, 1 | 102 s, shown at 41 s |
| Summit of Eternity, Tainted Foothills, Everlook, Talrendis Point, Ratchet, Theramore, Gadgetzan, Cenarion Hold | 8 | 0, 0.06, 0.20, 0.38, 0.52, 0.63, 0.79, 1 | 956 s |

- **Two points:** one leg, two pictures. Nothing special.
- **Eight points:** the most on any quickest route, for both factions [C]. The legs take 62, 125, 176, 135, 105, 156 and 197 seconds. The dots stand where the time puts them, so the first stop is only 24 from the start. The gryphon covers both there, which is fine.
- The real route goes over the points the player knows. It can have more stops than the quickest one. The code has no limit.

### Which pictures are loaded

- At most three pictures can be seen at a time. Three textures are used in turn. When a picture has left the window on the left, its texture gets the next one, and its level is set so that it lies on top.
- On the shortest leg, 16 seconds, that leaves 12.7 seconds to load in Standard, 11.8 in Large and 10.3 in Small [C].
- At take-off there is no such time: the first three are asked for when the player picks the point.
- Until a picture is there (`IsObjectLoaded` on the texture [R]), its landscape shows, then it fades in over 0.3 seconds. What `IsObjectLoaded` answers for a file that is missing is [T].
- **When the pack comes in the middle of a flight,** such as after a `/reload` in a fight (`Packs.Load` waits for the end of it [R]), the landscapes show until then. Then the pictures come over them in 0.3 seconds, also in the window that is open.

### When something is not known

| Case | What shows |
| --- | --- |
| The order of the points is known, but the time of a leg is not | Pictures spread evenly. No dots, as in DaylightUI. The small line names zones only |
| No total time | "2:46 in the air", smaller and dimmer, so that nobody takes it for the time left. A thin line without dots or fill, with the gryphon in its middle. The picture is that of the last point of the route in the current zone, else of the start. A new one fades in over 1 second |
| Nothing known, such as a quest flight | DaylightUI shows no timer, so neither do we |
| Druid flights from Nighthaven | Two pictures, Moonglade and the destination. DaylightUI knows both ends [R] |
| A point without a picture, or the pack is missing | A landscape: one of our skies with forest, mountains or desert in front. These are in Lustre today. The second of two equal ones is mirrored. Each has a row of its own (`Places.LOW`), or the window would show mostly its sky |
| After a `/reload` | All as before. Our list of points is saved with the key of the flight, and used only when the key is the same |
| `/reload`, and our list is lost | Both ends come from DaylightUI's key. Landscapes stand for the points between |
| After a login in flight | The same. There is no postcard, because DaylightUI gives no welcome then [R]. The zone banner is no longer kept silent |
| Early landing asked | The name and the time change to the next stop, as in DaylightUI. The strip goes on to that stop, `landAt`, and ends there |
| After an early landing | The window fades in 0.3 seconds. No postcard. The zone banner: see "Only one greeting" |
| DaylightUI's route line is switched off | No line and no dots. The gryphon still flies along the same way: DaylightUI goes on setting its bar [R] |
| The flight is over sooner than counted | DaylightUI takes learned times up to 25% off [R]. If less than half a leg is left, the strip runs on to the destination in 0.3 seconds. If more, it fades to the destination's picture |
| The interface is hidden at landing (Alt-Z) | DaylightUI goes on counting [R]. If our window cannot be seen then, there is no opening: the card is put at rest, and a timer ends it |
| Taken away in the air, by a summon or a battleground | DaylightUI would greet the wrong place. We compare the map under the player with the maps of the destination. If they differ, no postcard, and DaylightUI's welcome shows as it is |

## The gryphon

- **Drawn, not 3D.** A 3D model loads late, ignores the fading of its parents [R], and we know no id for a flying animation. At this size a drawing looks as good.
- **One sheet per kind:** 1024 x 256, PNG with a clear ground, 8 x 2 pictures of 128 x 128, in the order they are played: nine or ten for the beat, one for the glide, one in white for the stamp. It looks to the right.
- **The beat:** about 1 second. Two beats, then a glide of 4 to 7 seconds, not the same length each time. On the down stroke the body rises by 2 and sinks back. There is no other bobbing.
- The game has an animation for such sheets, FlipBook [R]. If it fails on our file, our own step function changes the texture coordinates [T].
- On landing it flies out on the right in 0.4 seconds.
- With "Motion effects" off in DaylightUI it holds the glide. It still moves along the line, because that is information.

**The two drawn for the mockup must be drawn again** [S]:

- **They have no true glide.** The cell meant for it has half folded wings and galloping legs, and reads as a running dog. The mockup now holds a cell with raised wings instead. Needed: wings spread wide and a little raised, hind legs stretched back, front claws tucked in.
- **They have a black comic line,** and the landscapes are soft paintings. Needed: no black line, only a soft dark shadow of about 2. A pale rim makes it a sticker, so there is none.
- Three of the eight cells are nearly the same low wing. One must become a real in-between.
- A soft dark patch of 25% lies behind the creature, so that it is not lost over ruins and huts.

| Kind | Chosen by "Automatic" |
| --- | --- |
| Gryphon | Alliance |
| Hippogryph | Alliance, from night elf points: 26, 27, 28, 31, 33, 41, 49, 62, 64, 65 |
| Wind rider | Horde |
| Bat | Horde, from Forsaken points: 10, 11, 13 |

**This is a guess [G].** No call tells which creature carries the player. The owner corrects the list while flying. A menu lets the player pick one kind for always.

## "Now passing over"

One line in the middle of the foot. It says one thing at a time:

| When | Words |
| --- | --- |
| The first 15 seconds | "Leaving Everlook". Not if DaylightUI's switch for "from" is off |
| While a flight point is at most 8 seconds away, before or after | "Now passing over Talrendis Point" |
| Else | "Now passing over Azshara", the zone |

- On a leg under 40 seconds, a fifth of the leg stands for the 8 seconds, so that the zone gets its turn. The same goes for the 15.
- The names of the points come from DaylightUI's saved flight. Later the place left is in the tooltip of the first dot.
- The zone comes from `GetZoneText()` [R]. So it is in the language of the game. We ask once a second, while the window shows. No event is needed.
- Without a zone, or with a secret one, the line is empty between the points.
- It never names the subzone. Subzones change too often in the air.
- How late the game changes the zone in flight is [T]. If it never does, the line names only points.

## Words over any picture

- **Three soft shades:** one behind the heading, one behind the time, and the foot of the window. Each is a picture with its own soft edge. We use no gradient call, so fading is safe. A shade over the full width turned snow and sky into a gray bar [S].
- **Their color is the picture's own dark,** the mean of its darkest third, made very dark. `Places.lua` has it for each picture. Near black made stains on snow [S]. Between two pictures it goes from one color to the other.
- **How strong:** 47% behind heading and time, 70% at the foot. In Small 55% behind name and time, and 20% over the rest.
- **On white snow that gives cream words about 3.4 to 1 above and 7 to 1 at the foot** [C]. The first is enough only for large words, so the outline carries "Flying to".
- **Outline and shadow** on all words, in DaylightUI's font.
- **Cream for words,** the accent color only for "Flying to" and the line. An accent that is too dark is made lighter (`Kit.Readable`).
- **The time keeps DaylightUI's text and color,** amber in the last seconds. We read both from its frame.
- **The line** has a dark bed of 5 under it, so that it shows over snow.
- **Long names** get smaller, down to 60%, then end in dots.
- **Stops** show their name when the pointer is on the dot, as in DaylightUI. Our dots do that, and clicks go through to the world.

Test grounds for the sheets: Everlook (snow), Tanaris (light sand), Duskwood (night), Un'Goro (busy green).

## Light of the hour

It is cheap, so it is in. Our Day and Night already knows the time of the game's sky (`Time.Sky`) [R]. Once a minute the pictures get a tint with `SetVertexColor`.

| Hour | Tint [G] |
| --- | --- |
| Day | 1, 1, 1 |
| Dawn | 0.98, 0.77, 0.75 |
| Dusk | 0.96, 0.65, 0.52 |
| Night | 0.45, 0.52, 0.74 |

Dawn and dusk are strong on purpose: the light is what makes the tenth flight differ from the first. They can be told apart in the mockup [S]. Between them it fades, as the landscape of Day and Night does. Those values are darker and are private to `Scene.lua`: the steps of the hours get exported, the tints stay apart.

The pictures must be painted in neutral daylight for this. **A tint only darkens. It cannot light the windows of a town at night.** Places that are always dark, such as Duskwood and the Undercity, are painted dark and get no tint.

## The postcard

It takes the place of DaylightUI's welcome, as the banners take the place of theirs. It is built in files of its own, `Flights/Card.lua` and `Flights/Arrival.lua`, and is no entry of `Banners.PARTS`: it opens from the window and has a place, a picture and a short form, which the three banners do not have. It works without the flight window too, and then it simply grows from small.

### Size and words

The card is 384 x 262 and starts 90 below the top of the screen, so it ends at 352. It hangs on the holder of DaylightUI's welcome, whose place the player can change.

| Piece | Place and size in the card |
| --- | --- |
| Paper | 384 x 262, the parchment of Old scroll with a slightly worn edge |
| Picture | 360 x 180, the whole 1024 x 512 file, at 12 from the left and the top |
| Accent line | Round the picture, 4 outside it, 1 thick, with the small diamond of the scroll banner in the middle of its foot |
| "Welcome to" | Middle, top at 202, size 12, in the accent color as ink |
| Name | Middle, top at 214, size 27 as in the zone banner [R], at most 350 wide |
| Subzone and PvP status | One line, middle, top at 244, size 12. The status keeps the color of DaylightUI |
| Stamp | 44 x 52 in the upper right corner of the picture, 8 from both edges: the whole creature in one dark color on the player's accent. No postmark |

- The words are in the player's font, as in the other banners.
- **The subzone is left out when it is the name of the point,** or the card would say "Sentinel Hill" twice. Whether the game gives the right subzone at touchdown is [T].
- The card stands straight. The game cannot tilt a frame together with its text.

### How the window becomes the card

| Seconds after touchdown | What happens |
| --- | --- |
| 0 to 0.3 | The strip runs on to the destination, or fades to it. Words and line fade in 0.2, the gryphon leaves |
| 0.1 to 0.55 | The window opens: from 340 x 124 at its place to 360 x 180 at the card's. The picture inside goes from 490 x 245 to 360 x 180. Nothing is stretched |
| 0.1 to 0.4 | The window's own edge fades. It is gone before any paper comes, or both would show as a dirty double line |
| 0.42 to 0.75 | The paper slides out from behind the picture |
| 0.6 to 0.85 | The words come |
| 0.72 | The stamp lands, in 0.15 seconds |
| 0.87 to 3 | It rests |
| 3 to 3.4 | It leaves, in the way of its style |

- **It is over when DaylightUI's own welcome is over:** 0.4 + 2.6 + 0.4 = 3.4 seconds [R]. That is why there is no setting for how long it stays. After those 3.4 seconds DaylightUI plays the banners that waited, and a longer card would lie under them. A longer one would need an order of its own beside DaylightUI's.
- It leaves at once when a fight starts (`PLAYER_REGEN_DISABLED`).
- Large opens from 420 x 160 and 600 x 300: there the window gets a little narrower. Small opens from 300 x 64 and 430 x 215. Without our window, the card grows from 90% of its size.
- Both places are measured at landing, because the player can move both.
- The opening and the leaving are one function of the time, so that nothing jumps. It draws only while something moves. At rest only the ring turns, by the game's own animation.
- The card waits until the strip has reached the destination, at most 0.7 seconds. Then it takes the picture over from the window, which keeps only the creature that flies off in front of the card.
- The paper of the card is 512 x 256, the thinner ring 512 x 512, both made by `tools/flight-art/build.ts` from the art of our banners. The ring is pressed thinner there, not drawn anew.
- With motion off, the card is there at once and goes at once.

### The short one

The card is charming twice and in the way by the tenth time [G]. So the full card comes on the first landing at a place each day. After that the window itself greets: it keeps its size, its words fade, and "Welcome to Theramore" comes on its foot. It is gone after 1.8 seconds. The setting "The large card" has each time, once a day and never. The places of the day are kept in `LustreFlightDB.landed`, only while a style is picked. A preview does not count.

### Styles

Built are "DaylightUI's own", "Postcard" and "Rune circle". The other five of the table come later. Color, size, speed and opacity work as for the other banners. Speed changes the coming and going, not the 3.4 seconds.

| Style | The picture in it | Order | New art |
| --- | --- | --- | --- |
| Postcard | On parchment, with accent line and stamp. The one we suggest | First | `card.png`, `stamp.png` |
| Rune circle | Round, 220 across, in a ring of 286. The window closes to the round picture first, then the ring comes and turns. Words on the haze over its foot. Wide places lose their sides | First | A round mask, a thinner ring |
| Old scroll | Printed on the parchment, 288 x 144, with an uneven edge from the first moment. Rolls 270 high. The words just fit | Later | A taller paper |
| Silk ribbon | 360 x 180 in one thin frame of the ribbon's color. The ribbon covers its lowest 14. Its tails are there at once and move out | Later | The ribbon in three pieces |
| Brush stroke | Painted on by the moving mask [G] | Later | A taller stroke |
| Engraved steel | In a window of the plate. Words engraved below [G] | Later | A plate with a window |
| Constellation | Fades out of a night sky. Stars stand round it [G] | Later | A soft mask |

- At most three masks lie on one texture in all of them.
- The ribbon of our banners opens with a mask from the middle, so its tails come last [R]. On the card that gave blurred stumps [S].

### Only one greeting

Today a landing can give a zone banner that is cut off, then "Welcome to Stormwind", then one more zone banner.

| Moment | What shows |
| --- | --- |
| In the air, with our window and its small line on | The small line only. The zone banner stays invisible, ours too |
| In the air, without the small line | The zone banner, as today. Our window goes to 20% while it plays |
| A reputation or a level-up in the air | It plays. Our window goes to 20% meanwhile |
| Landing at the chosen place | The postcard only |
| A zone or subzone change in those 3.4 seconds | DaylightUI holds it [R] and plays it when the card has gone. If it names the zone or the subzone that was on the card, it stays invisible |
| Early landing asked, or login in flight | From then on the zone banner is as always |
| After such a landing, if the zone's banner was kept silent in the air and the zone is still the same | We call `ZoneTitle.Play` once. DaylightUI would play nothing: for it the zone is not new [R] |
| A level-up during the card | It wins. DaylightUI calls `StopWelcome` [R], and the card leaves at once |
| A reputation during the card | It waits for DaylightUI's welcome, 3.4 seconds [R] |
| Landing while a level-up shows | DaylightUI gives no welcome [R], so there is no card. The window fades |

How it works:

- **`Arrival.lua` follows the welcome as `Banners.lua` follows its three.** DaylightUI's frame is `DaylightUIFlightWelcome`, its holder `DaylightUIFlightWelcomeHolder` [R]. The holder gets alpha 0 in the same call, we follow the `OnHide` of the frame, and give the alpha back then.
- **We draw only if `Flight.Welcoming()` is true after the call.** Our hook on `Flight.Welcome` also runs when DaylightUI showed nothing: with its setting off, without a name, or during a level-up [R].
- **Only `Banners.lua` touches the holder of the zone banner.** It already sets its alpha when a zone style is picked [R]. Flights sets a flag, `Banners.Quiet("zone", want)`. `playZone` and `playSub` ask it before they draw. `want` is true in the air, and a function of zone and subzone after the card. A banner that is kept quiet stays so until DaylightUI says that it is over. When the flag goes, the alpha comes back at once. With no zone style picked, the flag alone makes `Banners.lua` follow the zone banner.
- After a landing with a card, the flag stays until the zone banner that waited has been decided on, at most 1 second after the card. Otherwise it goes at landing, when early landing is asked, after an error, when the setting changes and at logout.
- A silent zone banner still counts as shown in DaylightUI. So a reputation can come about 3 seconds late. We accept that.
- If any piece is missing, all greetings are DaylightUI's, as today.

## Settings

A new page "Flights", after "Day and Night". Above it plays a flight in 20 seconds over four points, Everlook to Theramore, with their pictures or, without the pack, with landscapes, then the postcard, then again. After a change of the postcard the flight is in its last three seconds, so that the change is soon to be seen. The example is 200 high and shrinks as a whole when it has to.

**The landing without a flight:** the button "A landing on the screen" and `/dui landing` do the same. Both show Stormwind, and neither counts as a landing of the day. Not in a fight, and not in the air.

| Key | Name | Choices | Default |
| --- | --- | --- | --- |
| `flights.look` | Look | DaylightUI's own, Standard, Large, Small | DaylightUI's own |
| `flights.size` | Size | 0.7 to 1.5 | 1 |
| `flights.flyer` | Who flies | Automatic, Gryphon, Hippogryph, Wind rider, Bat | Automatic |
| `flights.over` | Now passing over, with "Leaving" and the points | on, off | on |
| `flights.light` | Light of the hour | on, off | on |
| `flights.clouds` | Clouds | on, off | on |
| `flights.color` | Color | as for the banners | your accent |
| `flights.opacity` | Opacity | 50% to 100% | 100% |
| `banners.arrival.style` | Postcard on landing | the list above | DaylightUI's own |
| `banners.arrival.color`, `size`, `speed`, `opacity` | as for the other banners | | as there |
| `banners.arrival.full` | Full postcard | always, once a day, never | once a day |

- The rows of the postcard are on the page "Flights". "Banners and Scenes" does not have them yet.
- DaylightUI's switches for "Flying to", stops, from, time and the line count for ours too. We only read them.
- **Off means off.** With both looks on DaylightUI's own there is no hook, no frame, no timer, no event, no saved flight, and no pack is loaded.
- New keys go into the presets (`Presets/Rules.lua`) and into "Reset page".

**The page says what the picture can promise:** it is in the middle over its point only as well as DaylightUI knows the time.

The line beside the example names what is in the way, the first that fits. Nothing is said while both looks are DaylightUI's own. The pack is not said there: it has a row of its own at the end of "In flight", "Pictures of the places", as the circles have on the Portraits page (`PackRow.lua`). The row goes when the pack is loaded. An error of ours, a switched-off Quality of Life and switched-off motion have lines too.

| Case | Words | Button |
| --- | --- | --- |
| DaylightUI's flight timer is off | "DaylightUI's flight timer is switched off, so there is no flight to show." | Turn it on |
| The welcome is off | "DaylightUI's welcome on landing is switched off, so no postcard comes." | Turn it on |
| A plugin shows it instead | Its name | None |
| DaylightUI is not as we know it | "This version of DaylightUI is not one we know, so it keeps its own timer." | None |
| Polestar's timer is on too | "Polestar shows a flight timer too, and both are at the top of the screen. Without it, Polestar offers no games in flight." | Switch Polestar's off |
| The pack is missing (its own row) | "A painted picture for each of 54 flight points. Without them, landscapes show.", then that the pack is not out yet | Show link |

## Taking over DaylightUI's timer

DaylightUI keeps counting, learning and deciding. Only its look is replaced, as with the banners (ADR-0159).

### What we read

| What | From where | If it is missing |
| --- | --- | --- |
| The table | `ns.Internal("QoL", "Flight")` | No takeover |
| The points in order | Our hook on `Flight.OnTake(slot)`, then `Flight.Hops(slot)` while the map is open. It gives the ids of each leg [R] | Only both ends, from the saved key |
| Key, shares of the stops, names | `DUI.DB.Character().flight` | No pictures of stops |
| Early stop | `landAt` in it. Not `early`: after a login in flight DaylightUI sets that itself [R]. `early` only means no postcard and no button | The strip goes to the end |
| Progress, 0 to 1 | `DaylightUIFlightTimer.f.bar:GetValue()` | No takeover |
| Whether there is a total time | `f.time.tone == "VALUE"` means the clock counts up. The saved flight does not have the total [R] | If the bar stands at 0 for more than 5 seconds, we take it as not known |
| Name, from, time | The texts of `f` | No takeover |
| Start and end | Our hook on `Flight.Update` | No takeover |
| Landing | Our hook on `Flight.Welcome`, then `Flight.Welcoming()` | No postcard |
| Subzone and PvP status | `GetSubZoneText()` and `ZoneTitle.PvP()`, both at touchdown. DaylightUI's welcome has only a label and a name [R] | That part of the line is left out |

**At landing the saved flight is already gone:** DaylightUI clears it before it calls `Update` and `Welcome` [R]. So `Route.lua` keeps its own copy until the card is over. `/dui landing` gives only the name Stormwind and no flight. Then the card takes point 2.

**Is it the DaylightUI we know?** That the pieces exist is not enough. At the start of each flight we check that the bar runs from 0 to 1, and that the stops are numbers between 0 and 1 in rising order. If not, the timer goes back to DaylightUI and the page says so.

**Not documented:** `GetNumRoutes`, `TaxiGetNodeSlot`, `TakeTaxiNode` and `TaxiRequestEarlyLanding` are not in the API docs of this build. DaylightUI calls them [R]. Their limits are not known, so `fly-route` and `fly-early` stay in the probe.

`Update`, `OnTake` and `Welcome` are called through the table, so `me.Hook` sees them, and `me.Unhook` takes them off again [R]. **One trap:** for the changes of test mode and unlock mode, DaylightUI keeps the original `Update`. There we listen to `me.On("TestModeChanged")` and `me.On("UnlockChanged")` too.

On landing DaylightUI calls `Update` first and `Welcome` right after it. So our `Update` waits one frame before it fades the window. Otherwise the postcard would have nothing to grow from.

### How it is hidden and given back

1. The **holder** `DaylightUIFlightTimer` gets alpha 0. It is never hidden, or DaylightUI would stop moving its bar [R].
2. The mouse is taken from its stops and its button, or they would still answer where nothing is seen [G, T]. Stops made later are caught at each `Update`.
3. At the end, on "DaylightUI's own", or after any error: alpha 1 first, then the mouse. The stops get only hovering back, not clicks, as DaylightUI has them.
4. All our code runs through `ns.Guard("flightsError", stop)`. The first error gives everything back and is reported.

**Land early:** our own button, 18 x 18, in the upper right corner of the window. It shows when theirs would, calls `Flight.LandEarly()`, and takes its words from `Flight.LeaveTip()`. That this works from our code is [T]. The time moves 22 to the left while the button shows, in all three sizes. **If the game blocks it, no button shows,** and the tooltip of the window points to the game's own leave button. DaylightUI's is no way out: it is a child of the box we hide, and it calls the same function [R].

**Test mode and unlock mode** show DaylightUI's sample. We show ours with the points 6, 8 and 2. The welcome it shows there stays in DaylightUI's look, as the zone banner does today.

### Polestar's timer beside it

- Polestar's own timer is 220 x 34, 140 below the top [R]. Our window covers 76 to 200, Large to 236. **They lie on each other, as DaylightUI's and Polestar's do today.**
- We never hide or move Polestar's. The page says so and offers one button. Only that click sets Polestar's `maps.flightTimer` to off, and a row "Polestar's flight timer" below sets it back until the next login. Our own Undo knows only settings of ours and of DaylightUI. We use `Polestar.Get` and `Polestar.Set`, which are not public: without them the page says nothing.
- Polestar's small games are offered only while its timer shows [R]. Without the timer there are none. The words by the button say so.

## The pictures

### Where they live

**Built on 2027-01-01: an optional pack, `LustrePostcards`, titled "Lustre Postcards".** It works like Lustre Circles: data only, loaded on demand, never in a fight. Lustre asks for it when a flight begins, after a `/reload` in the air, and when the page opens, and only while one of our looks is on. Not when a flight map opens: that would need an event of its own, and the files are read only as they are drawn anyway.

| | In Lustre | In a pack |
| --- | --- | --- |
| 58 pictures, on disk | Lustre's folder grows from 25.8 to 41 MB, of which 17.3 are textures today [C] | Lustre stays as it is |
| Download | 8 to 9.5 MiB more for everybody [C, from three samples] | Only for those who want it |
| Work for the player | None | A second install, and a restart of the game |
| Work for us | Little | One more AddOn to build, check and release |

Our rule sends optional art of one kind over 2 MiB into a pack (ADR-0152). This is seven times that.

In Lustre itself: the gryphon and its kin, shades, edge, mask, clouds and the art of the cards. **At most 1.2 MiB.** Without the pack all works, with landscapes.

`Packs.lua` knows a second kind, `postcards`, with its own check of each entry, and its texts name the right pack. An entry is only the id of a place. The row and the dark color of each picture are in Lustre's `Places.lua`.

The four pictures of the mockup went from Lustre into the pack.

### Format and budget

| | |
| --- | --- |
| Format | BLP with DXT1, written by `scripts/blp.ts`. No transparency |
| Size | 1024 x 512, 263,316 bytes each |
| 54 pictures, as built | 14,219,064 bytes, 13.6 MiB |
| 58 pictures | 15,272,328 bytes, 14.6 MiB |
| Budget of the pack | 15.5 MiB. With smaller copies 18.5 |
| With one smaller copy each | 328,852 bytes each, 18.2 MiB for 58 [C] |
| In memory | Three in the air and one for the card, about 1 MiB. Whether the game frees them after is [T] |

**Smaller copies (mipmaps):** our BLP writer makes none [R]. A picture of 1024 shown 490 or 360 wide is at or under half its size, and a slow strip shows shimmer easily. `fly-strip` tests one busy picture at 490 and at 360. If it shimmers, `scripts/blp.ts` learns to add one copy of half the size.

Half the size (512 x 256) would take 3.7 MiB. It is enough for the window but soft on the card.

### How to paint one

- **One true landmark of the place,** the one a player knows it by. The four of the mockup have none: they are a snow town, a temple, a harbor and a castle [S].
- Neutral daylight, no words, no players, no flags of real places.
- **The horizon is at the same row in all,** about 150 of 512 [G], and the camera at the same height. Otherwise near trees stand beside a far town at a join.
- **The outer 15% at the left and right fade into the same pale haze,** without any strong line. This is what makes two pictures melt into each other. Mist alone does not do it.
- The landmark is between rows 130 and 380, and its best part between 184 and 328. Small shows little more. The keep of Theramore came out too tall, and its top is cut in the window [S]. A picture that cannot do that gets its own row offset in `Places.lua`.
- It is between columns 180 and 840. In the rune circle only the middle half shows.
- Above and below it only sky and ground. They show on the postcard.
- **Test the worst pairs first:** snow to forest, desert to sea, dark wood to sand.

**As built:** the paintings mostly lack the haze at the sides and the common horizon. So `build.ts` lays the haze on, four parts of five at the edge and none after 15%, in a darker blue gray for Undercity and Darkshire. It also lifts the shadows of Undercity, Bloodvenom, Brackenwall and Morgan's Vigil. 51 of the 54 have a row of their own, chosen by eye in the window [S]. On the sheet `flight-joins.png` 27 pairs of neighbors melt into each other, the worst ones too: snow to forest, desert to sea, night to day. Left to judge: on the postcard the haze shows as pale sides [S].

### How to make them

**The 54 there are were made from words alone,** all in one style. So their details are not those of the game. What follows is how the four that are missing, or a better one, should be made.

**Recommended:** the owner takes a screenshot of the place, and an AI tool repaints it in one painterly style. The place is then right and all 58 match.

| Way | For | Against |
| --- | --- | --- |
| Screenshot, then repainted | Right place, one style | Both steps. The world shown is Blizzard's, and AI pictures may have little protection |
| AI from words alone | No traveling | Wrong details. Nobody should do this for the four new places |
| Screenshots as they are | The true place | Light and weather differ. They can't be All Rights Reserved and need a notice |
| The game's own loading screens | No size at all | They show dungeons and continents, not towns |
| Zone maps of the game | No size at all | A map, not a view |

- **First two: Ratchet and Everlook,** from the owner's screenshots, beside the ones of the mockup. They show whether the place can be known, and both lie on the route of the sheets.
- **Then four more:** Talrendis Point and Theramore, so that the film shows a true flight, Stormwind and Orgrimmar. The owner approves the style on these six. Then the other 52.
- Nobody is asked to approve the four of the mockup as pictures of places, only their way of painting.
- **Screenshots are a must** for 559, 3203, 3242 and 3276. They are new in Forever, and nobody here knows how they look.
- The pictures of Spoken Places and Forever Dungeon Journal belong to others. We do not use them.
- The store pages must not let painted pictures pass as the game.

### Source folder

`tools/flight-art/`, built like `tools/scene-art/`:

| File | What |
| --- | --- |
| `originals/<name>.webp` | The originals, 24 MiB in all |
| `prompts.json` | The words each was made with, the tool and the day |
| `build.ts` | Cuts to 1024 x 512, writes the BLP files, `build` and `check` |
| `shipped.json`, `shipped-pack.json` | The hashes, of Lustre and of the pack. The tests compare them |
| `README.md` | How they were made, and whose they are |

The owner's screenshots stay out of the repository unless the owner wants them in. They can show names.

## The 58 pictures

They cover 71 of DaylightUI's 73 points: 67 places, and four towers that share a picture [C]. Ids, names and zones are [R]. What to show is from memory [G], and is checked in the game. "Land" is the stand-in landscape: F forest, M mountains, D desert.

### Eastern Kingdoms, 27

| File | Ids | Place | Land | What to show |
| --- | --- | --- | --- | --- |
| `stormwind` | 2 | Stormwind | F | White walls, blue roofs, cathedral |
| `sentinel-hill` | 4 | Sentinel Hill, Westfall | D | Stone tower over dry gold fields |
| `lakeshire` | 5 | Lakeshire, Redridge | M | Lake, long bridge, red hills |
| `ironforge` | 6 | Ironforge | M | The gate in the snowy mountain |
| `menethil` | 7 | Menethil Harbor, Wetlands | F | Keep and piers on a gray coast |
| `thelsamar` | 8 | Thelsamar, Loch Modan | M | Dwarf village, pines, the lake |
| `sepulcher` | 10 | The Sepulcher, Silverpine | F | Crypt and graves in dark pines |
| `undercity` | 11 | Undercity | F | Ruined Lordaeron. Always dark |
| `darkshire` | 12 | Darkshire, Duskwood | F | Lamps and bare trees. Always dark |
| `tarren-mill` | 13 | Tarren Mill, Hillsbrad | F | Run-down village, green hills |
| `southshore` | 14 | Southshore, Hillsbrad | F | Fishing town on a green shore |
| `refuge-pointe` | 16 | Refuge Pointe, Arathi | M | Small camp on a wide highland |
| `hammerfall` | 17 | Hammerfall, Arathi | M | Orc fort against a cliff |
| `booty-bay` | 18, 19 | Booty Bay, Stranglethorn | F | Goblin harbor on stilts |
| `gromgol` | 20 | Grom'gol, Stranglethorn | F | Camp on a jungle beach, zeppelin tower |
| `kargath` | 21 | Kargath, Badlands | D | Orc post in a red desert |
| `aerie-peak` | 43 | Aerie Peak, Hinterlands | M | Gryphon carved in rock |
| `revantusk` | 76 | Revantusk Village, Hinterlands | F | Troll huts on a beach under cliffs |
| `nethergarde` | 45 | Nethergarde Keep, Blasted Lands | D | Gray fortress, red cracked earth |
| `stonard` | 56 | Stonard, Swamp of Sorrows | F | Orc fort in a green swamp |
| `chillwind` | 66 | Chillwind Camp, W. Plaguelands | F | Tents in sick orange woods |
| `lights-hope` | 67, 68, 84 to 87 | Light's Hope Chapel, E. Plaguelands | F | Small chapel in brown haze |
| `flame-crest` | 70 | Flame Crest, Burning Steppes | D | Orc camp, black ash, lava |
| `morgans-vigil` | 71 | Morgan's Vigil, Burning Steppes | D | Human camp, charred cliffs |
| `thorium-point` | 74, 75, 3206 | Thorium Point, Searing Gorge | D | Dwarf post above a smoking pit |
| `rogmar` | 3203 | Rog'mar, Riverglades | F | Screenshot first |
| `farholde` | 3276 | Farholde Keep, Riverglades | F | Screenshot first |

### Kalimdor, 31

| File | Ids | Place | Land | What to show |
| --- | --- | --- | --- | --- |
| `thunder-bluff` | 22 | Thunder Bluff | M | Mesas, totems, rope bridges |
| `orgrimmar` | 23 | Orgrimmar | D | Spiked gates in a red canyon |
| `crossroads` | 25 | The Crossroads, Barrens | D | Palisade town on gold savanna |
| `taurajo` | 77 | Camp Taurajo, Barrens | D | Tauren tents on savanna |
| `ratchet` | 80, 3208 | Ratchet, Barrens | D | Goblin port on a dry coast |
| `auberdine` | 26 | Auberdine, Darkshore | F | Elf port in mist |
| `rutheran` | 27 | Rut'theran Village, Teldrassil | F | Dock at the foot of a giant tree |
| `astranaar` | 28 | Astranaar, Ashenvale | F | Elf town on an island, violet woods |
| `zoramgar` | 58 | Zoram'gar Outpost, Ashenvale | F | Orc camp on a gray strand |
| `splintertree` | 61 | Splintertree Post, Ashenvale | F | Orc post between huge trunks |
| `sun-rock` | 29 | Sun Rock Retreat, Stonetalon | M | Tauren camp high in brown peaks |
| `stonetalon-peak` | 33 | Stonetalon Peak | M | Elf outpost on a green summit |
| `freewind` | 30 | Freewind Post, Thousand Needles | D | Camp on top of a rock needle |
| `thalanaar` | 31 | Thalanaar, Feralas | F | Small elf outpost at a canyon |
| `feathermoon` | 41 | Feathermoon, Feralas | F | Elf stronghold on an island |
| `mojache` | 42 | Camp Mojache, Feralas | F | Tauren camp, jungle, waterfall |
| `theramore` | 32 | Theramore, Dustwallow | F | White towers on a sea rock |
| `brackenwall` | 55 | Brackenwall Village, Dustwallow | F | Huts in a marsh |
| `nijels-point` | 37 | Nijel's Point, Desolace | M | Green ledge above a gray waste |
| `shadowprey` | 38 | Shadowprey Village, Desolace | D | Troll huts on a gray coast |
| `gadgetzan` | 39, 40 | Gadgetzan, Tanaris | D | Walled goblin town in sand |
| `valormok` | 44 | Valormok, Azshara | F | Orc camp in orange woods |
| `talrendis` | 64 | Talrendis Point, Azshara | F | Elf ruins under autumn trees |
| `bloodvenom` | 48 | Bloodvenom Post, Felwood | F | Orc post by a green river |
| `talonbranch` | 65 | Talonbranch Glade, Felwood | F | Elf camp in sick woods |
| `moonglade` | 49, 62, 63, 69 | Moonglade | F | Still lake, elf lodges |
| `everlook` | 52, 53 | Everlook, Winterspring | M | Goblin town in snow |
| `cenarion-hold` | 72, 73 | Cenarion Hold, Silithus | D | Druid fort in yellow sand |
| `marshals-refuge` | 79 | Marshal's Refuge, Un'Goro | F | Camp on a jungle crater wall |
| `summit` | 559 | Summit of Eternity, Hyjal | M | Screenshot first |
| `foothills` | 3242 | Tainted Foothills, Hyjal | M | Screenshot first |

- 84 to 87 are the towers of the Eastern Plaguelands.
- 46 and 60 have no picture. 46 is an old ferry that no list of points has, 60 is in Alterac Valley [G]. They get a landscape.
- 3206, 3207 and 3208 are in the client at the places of Thorium Point, Southshore and Ratchet [R]. 3207 uses `southshore`.
- **Fewer would do at first:** one picture per zone is 40. The owner asked for each flight point, so 58 is the goal.

## What it costs

Counted from the plan, not measured.

| When | What | How much |
| --- | --- | --- |
| Each frame in the air | One `GetValue`; one `SetPoint` each for band and gryphon; one `SetWidth` for the line | 4 calls, 240 a second at 60 frames |
| For 2 seconds near a point, and while a dot swells | Calm, edge and dot | About 8 more calls a frame [G] |
| Ten times a second | Name, from and time are compared. Set only when new | About 40 calls a second |
| Once a second | The zone | 1 call |
| Once a minute | Light of the hour | A few |
| Clouds, flapping, rise and fall | The game's animations | No code of ours |
| On landing | The opening, 0.45 seconds | About 6 calls a frame |
| On the ground | Nothing | The step function hangs on our window, which is hidden |

- DaylightUI goes on moving its own hidden bar. That is about as much again.
- For comparison: our lake needs about 12,600 calls a second [C].
- The step function makes no table, function or text, except the new words.
- At most 6 picture textures, 3 masks, 2 banks of mist, 4 clouds and 3 shades are in the window. Landscapes need two textures each.

## What is not possible

- **A live view of the place below.** AddOns get no camera and no picture of the world. All views are painted beforehand.
- **Knowing which creature you ride.** We guess from the faction and the point left.
- **An exact moment over each point,** as long as we go by time. Learned times and the talent for faster flights can shift it by some seconds. Going by position may mend that [T].
- **Pictures for a flight nobody knows,** such as one that a quest starts.
- **Lights that go on at night** in a picture, without a second picture of it.
- **Towns from the game's own art.** It has dungeons and continents only, as far as we found.
- **A tilted postcard** with its text on it.
- **A postcard longer than 3.4 seconds,** as long as we follow DaylightUI's order of banners. After that time it plays what waited.

## What the probe must ask first

A new group "Flight" in `tools/probe/LustreProbe/Flight.lua`. One visit to a flight master and one flight with a stop answer all of it.

| Id | What it does | What it decides |
| --- | --- | --- |
| `fly-strip` | On the ground: three test pictures with soft masks on a moving band, in a window that cuts. At 0.03, 1, 5 and 50 a second. One busy picture at 490 and 360 wide. `IsObjectLoaded` for a file that is there and one that is not | Smooth, soft, and cut at the edge: as planned. Jerks: whole pixels are still used somewhere. Masks wrong: pictures with a soft edge of their own, as PNG. Shimmer: smaller copies |
| `fly-book` | Plays a sheet with FlipBook | It flaps: no code for it. Else our own step |
| `fly-map` | At an open flight map: ids, names, and the map under each point (`C_Map.GetMapInfoAtPosition`) | The list of maps for each picture. Which ids come at Thorium Point, Southshore and Ratchet |
| `fly-route` | Picks nothing. After the player picked a point: the ids from `Flight.Hops` and DaylightUI's saved flight | Whether our hook still finds the map open. Else we read at the opening of the map |
| `fly-air` | In the air, each second: zone text, map id, whether `UnitPosition` can be read. Times of the `ZONE_CHANGED` events | The passing line. Position as a correction. How much there is to silence |
| `fly-land` | The order and times of: taxi flag, control back, zone events, DaylightUI's welcome | Whether the table "Only one greeting" holds |
| `fly-early` | Presses "land early" from our code | Blocked: no button, and words that point to the game's own |
| `fly-creature` | Optional. Display ids on the taxi | Only if the guess is often wrong |

**`fly-strip` and `fly-map` decide most. They come before any code of the window.**

## Files

| File | New | What |
| --- | --- | --- |
| `addons/Lustre/Flights/Places.lua` | Yes | Id to picture, landscape, maps, dark color, row offset and "always dark". Data only |
| `addons/Lustre/Flights/Route.lua` | Yes | The points and shares of this flight. Saving and finding it again |
| `addons/Lustre/Flights/Strip.lua` | Yes | The formula, three textures in turn, masks, landscapes, light |
| `addons/Lustre/Flights/Flyer.lua` | Yes | The creatures, flapping, who flies |
| `addons/Lustre/Flights/Window.lua` | Yes | The three sizes, words, shades, line, button, calm |
| `addons/Lustre/Flights/Flights.lua` | Yes | Takes over DaylightUI's timer and gives it back. `ns.Flights` |
| `addons/Lustre/Flights/Card.lua` | Yes | Draws the postcard: Postcard, Rune circle and the short one. `ns.FlightCard` |
| `addons/Lustre/Flights/Arrival.lua` | Yes | When it comes and goes, its words, once a day, the zone banner after it. `ns.Arrival` |
| `addons/Lustre/Flights/Page.lua` | Yes | The page and its example |
| `addons/Lustre/Banners/Banners.lua` | Shared | `Quiet` for the zone banner |
| `addons/Lustre/DayArc/Scene.lua` | Shared | Hands out the steps of the hours |
| `addons/Lustre/Packs.lua` | Shared | The kind `postcards` |
| `addons/Lustre/Core/Plugin.lua`, `Lustre.toc`, `Presets/Rules.lua` | Shared | Defaults, page, files, presets |
| `addons/Lustre/Textures/flight/` | Yes | Art of the window and the creatures, outside the manifest, with its own budget |
| `addons/LustrePostcards/` | Yes | The pack: `.toc`, `Designs.lua` (its list), `Textures/`, icon, license |
| `tools/flight-art/build.ts`, `scripts/flight-art.test.ts` | Yes | Shades, edge, mask, mist, paper, stamp, ring, and the test of them |
| `scripts/flight-sheet.ts`, `scripts/flight-window-sheet.ts` and `.lua` | Yes | The mockup; the window and the card as our Lua lays them out |
| `scripts/blp.ts` | Shared | Only if `fly-strip` shimmers: smaller copies |
| `scripts/addons.ts` and the release files | Shared | The pack, as in [lustre-packs.md](lustre-packs.md) |
| `tools/flight-art/` | Yes | The pictures and the creatures |
| `tools/probe/LustreProbe/Flight.lua` | Yes | The probe |
| `tests/Lustre/flight_*_spec.lua`, `tests/LustrePostcards/` | Yes | The specs |
| A new ADR, `addons/Lustre/CLAUDE.md`, `docs/plan/lustre.md` | Shared | The decision, the internals, the rules |

## Build steps

1. The mockup of this plan. The owner agrees on size, strip and postcard.
2. The probe group "Flight". The owner flies once.
3. Ratchet and Everlook from screenshots, then four more, and the gryphon with a true glide. The owner approves the style.
4. `Places.lua`, `Route.lua` and `Strip.lua` with their specs. No frame on the screen yet.
5. The window, Standard, with the gryphon, and the takeover. Landscapes only.
6. The small line, calm, light of the hour, clouds, Large and Small.
7. "Arrival" with Postcard and Rune circle, the opening, the short card, and only one greeting.
8. The page, presets, texts. **Steps 4 to 8 are built (2027-01-01).**
9. **Done on 2027-01-01.** The pack with the pictures there are. A point without one shows a landscape, so it can grow.
10. The other five styles for the postcard. Scroll and ribbon need new art first. The other creatures. The other 52 pictures.
11. Position as a correction, if `fly-air` allows it.
12. ADR, docs, `bun run check`, then the test in the game.

Steps 4 to 8 do not wait for the pictures.

## Specs

- **Off:** both looks on DaylightUI's own. No hook, frame, timer or event. DaylightUI's holder was never touched.
- **Strip:** at each share the picture of that point is in the middle, to 0.01. With 2, 3 and 8 points, legs of 16 and 674 seconds, and equal shares after each other. It never runs backwards. A flight that ends at 80% of the time does not race over pictures. No point without a picture in the window. Never more than three textures.
- **Route:** ids from `Hops`; the druid key; names without shares; the saved list with the right and with another key; an early stop; `early` without `landAt` after a login. The copy is still there when the card comes.
- **Small line:** place left, point, zone; legs of 16, 40 and 176 seconds; without shares; without a zone.
- **Full card:** the first and the second landing at a place on one day, and the first on the next.
- **Places:** each of the 73 ids has an entry. Each file named is in the pack, and the other way round.
- **Takeover:** alpha and mouse come back after landing, after an error in each of our functions, after a change of the setting in the air, and with DaylightUI's timer switched off in the air.
- **A missing piece** of DaylightUI, one by one: nothing is hooked, and the page says so.
- **Landing:** `Update` and `Welcome` in one call give a card that starts from the window. `Update` alone gives a fade.
- **One greeting:** each row of that table, with a zone style picked and without. `Welcome` that shows nothing gives no card. Nothing of ours is up after 3.4 seconds.
- **Quiet:** the holder gets its alpha back after landing, error, setting change and logout, and never before.
- **Secret or nil** zone, time and position: no error, and an empty line.
- **Packs:** a bad entry is left out and reported, circles work as before, nothing loads in a fight.
- **Art:** sizes, hashes, both budgets. The shade is at least 47% behind heading and time and 70% behind the small line.

## Test steps in the game

1. Flights page, Standard, then Large and Small. The example plays. Change size, color, who flies.
2. `/dui test` and the unlock mode. Our window shows the sample. Move it, scale it, put it at the foot of the screen.
3. A flight without a stop. Look at the start, the middle and the end.
4. A flight over two or more points. At each dot its picture is in the middle, and the small line has its name. Note how many seconds it is off.
5. Point at a stop. Its name shows. Click there: the camera still turns.
6. Watch the passing line over three zones. No zone banner comes.
7. `/reload` in the air. The same picture comes back.
8. Log out and in again in the air.
9. Land early with our button, once in a new zone and once in one whose name you already saw in the air. No postcard, and one zone banner.
10. Land at the destination. One greeting only. Walk into a subzone after it. Fly there again on the same day: the short card.
11. Each style of the postcard with "A landing on the screen" on the Flights page, and once with `/dui landing`. Does the card open out of the window without a jump on a real landing?
12. Fly over snow, over sand, and at night. All words can be read at your scale and font, and the window is not too bright.
13. Long leg: does the strip move without jerks?
14. Alt-Z in the air and on landing. "Fade everything on a flight path" on.
15. With Polestar's timer on, and after the button of the page. Then "Turn it on again" below.
16. Once the pack is there: without it, landscapes. Switch the pack off and on.
17. DaylightUI's own look again, in the air. Its timer is there at once, and its stops and its button work.
18. A druid flight from Nighthaven, if there is a druid.

## Questions for the owner

1. **Which size at first, 340 x 124 or 420 x 160?** Recommended: 340. It is on the screen for minutes.
2. **The full postcard each time, or once a day for each place?** Recommended: once a day, then the short one.
3. **How shall the pictures be made?** Recommended: you take screenshots, and they are repainted in one painterly style. Ratchet and Everlook come first. After six you approve the style, then the other 52 follow.
4. **May the pictures be a separate download, "Lustre Postcards"?** They take about 15 MB, or 19 if smaller copies are needed. Recommended: yes. Lustre alone then shows landscapes.
5. **May the large zone banner stay quiet while you fly?** The small line says the same. Recommended: yes, and only while that line is on.
6. **Does this belong in the first release?** All planned features do so far. Recommended: no, right after it. It needs a flight for the probe, 58 pictures and one more AddOn. Nothing in the first release waits for it.
