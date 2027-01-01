# Lustre: shapes for the unit frames

Owner: "New unit frame shape options (if possible)". They are in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)).

Then, on 2026-12-31: "what we really want is each of those ends as options for left side and right side." So **left and right end are picked on their own** ([ADR-0193](../decisions/ADR-0193-an-end-for-each-side.md)).

**It is possible.** Six new ends for the frames beside DaylightUI's straight and angled ones, and the same for the cast bars. Build steps 1 to 7 are done, and the pictures ship. **Probe 1 is answered (owner, 2027-01-01): the end became round,** so the game shows a new picture on DaylightUI's masks. The shapes themselves were not seen in the game yet. As built: [ADR-0209](../decisions/ADR-0209-how-the-end-shapes-are-built.md). Facts were read on 2026-12-31 from the installed DaylightUI **3.5.3**; line numbers are of that version. `UF` is `UnitFrames.lua` and `CB` is `CastBar.lua`, both in `DaylightUI_UnitFrames`. `Style` is `DaylightUI/Style.lua`.

## What DaylightUI has already

A frame has an inner end (where its bars fill to) and an outer end (at the portrait). Each can be straight, `/` or `\`, at an angle from 1% to 100% of the height (`Options.lua:28`, `:43`). So leaning boxes and trapezoids exist. An end is always **one straight line**. The new shapes are ends that are not.

The outer end stays straight while the portrait sits on the frame, as the ring covers it (`UF.FrameEnds`, `UnitFrames.lua:121`). That stays so for our shapes.

## What the player sees

| Id | Name | The end | Depth at first |
| --- | --- | --- | --- |
| `spear` | Spearhead | A point in the middle, like `>` | 40% |
| `round` | Rounded | A half circle; a pill when both ends have it | 50% |
| `cut` | Cut corners | Upper and lower corner cut off, straight between them | 30% |
| `notch` | Swallowtail | A notch cut into the end, like a ribbon | 30% |
| `saber` | Saber | Upper corner out, a curve back to the lower edge | 55% |
| `saberup` | Saber, turned over | Lower corner out, a curve back to the upper edge | 55% |
| `rise` | Angled / | A straight line, as `/` on both sides | 50% |
| `fall` | Angled \ | A straight line, as `\` on both sides | 50% |
| `flat` | Straight | Upright; needs no mask | |

Depth is how far the end reaches in, as a share of the frame's height. "As in DaylightUI" is the first tile, and the default, on each side.

The angled ends are ours too, because DaylightUI has one angle for both ends of a frame (`lean`) and each end here has a depth of its own. At the right end `/` has its upper corner out, at the left end its lower one: `ns.ShapeProfiles.Inward(id, side)` answers which drawing that is, `upper` or `lower`. The other functions there take a drawing, and raise an error for `rise` and `fall`. For the straight end `Mask`, `Picture` and `Shadow` answer nothing, as DaylightUI draws it.

| Part | What it does |
| --- | --- |
| Border, its colored band, background | Follow the shape, with an even width |
| Health, power, heals, shields | Cut by the shape. The **moving** edge of a bar is upright |
| Shadow and border glow | Follow the shape, with pictures of ours |
| Name and numbers | Keep clear of the end by the full depth, as they do with a slant |
| Name tab | Gets straight ends |
| Portrait | Unchanged. Its own shape is on DaylightUI's page |
| Cast bar with its own border | Wears the same shape, or another one |
| Cast bar inside the frame | Cut by the frame's shape |
| Power line under the frame (Ribbon), swing timers | Go on from the frame's lower corner at a slant, as DaylightUI draws them |

## Settings

A page of its own, "Shapes" (`Lustre.shapes`), after Borders. The live example is the one of the Cast Bar page: `ns.CastExample.New(stage)` shows the player's own frame, the target's and the cast bar, drawn by DaylightUI ([ADR-0169](../decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md)).

| Key (module `Lustre`) | Default | Words on the page |
| --- | --- | --- |
| `shapes.place` | `"all"` | **Settings for:** All frames, Player, Target, Focus, Target of target, Pet, Party, Cast bars |
| `shapes.all.left`, `.right` | `"daylight"` | **Left end**, **Right end:** a row of tiles each, as on your own frame |
| `shapes.all.mirror` | `true` | **Mirror on frames that face you.** `Mirror` also turns `/` into `\`, or the two frames would not face each other. Help: "Swaps the two ends on frames with the portrait on the other side, such as the target's." |
| `shapes.<frame>.left`, `.right` | `"same"` | The same tiles, with "As all frames" first. Here left is left: nothing is swapped |
| `shapes.cast.left`, `.right` | `"same"` | The same tiles, with "As its frame" first. For the player's, target's and focus' cast bar |
| `shapes.<place>.leftDepth`, `.rightDepth` | `0` | **Depth** under each row, 15% to 60%. Rounded starts at 25% and both Sabers at 45%; Cut corners ends at 40% and Swallowtail at 45%. Beyond that their border gets uneven (`Range`). 0 means the end's own; "Reset" goes back to it. Hidden for Straight and As in DaylightUI |

A button, **Same on both sides**, copies the left end to the right.

"As in DaylightUI" beside an end of ours: that end is straight or angled as the player has it in DaylightUI, at DaylightUI's depth.

`<frame>` is DaylightUI's own key: `player`, `target`, `focus`, `targettarget`, `pet`, `party`. Undo is `ns.LookEdits.New(true)`, as on Borders.

Lines that show only when they apply:

- "Changes show after the fight."
- "The portrait covers this end, so it stays straight while the portrait sits on the frame." At that end only.
- "You set this frame's ends on DaylightUI's page. Pick the shape again to use it."
- "Another plugin holds the ends of this frame."
- "This cast bar is inside its frame, so it has the frame's shape."
- "The border style Glass cannot follow this shape. Frames with it have DaylightUI's border for now."
- "Shapes do not work with this version of DaylightUI."
- "Shapes do not work on the cast bars of this version of DaylightUI."

## How it works

DaylightUI cuts an end with a mask: a picture that hides what lies past a line. All pieces that reach the end share these masks. **We keep its masks and give them another picture.** So no texture gets one mask more. That matters, as a texture takes three at most and DaylightUI uses them all in places (`Style.Clip`, `Style.lua:3313`).

### 1. Ask for ends, through the public API

`me.Override("UnitFrames", { ... })` (`API.md:1904`) holds these for each shaped frame, in one batch. `API.Off(handle)` gives the player's own back; nothing is saved over them.

| Setting | Held at |
| --- | --- |
| `<frame>.slant` | `true`, or `false` when the inner end is straight |
| `<frame>.slantOuter` | The same for the outer end |
| `<frame>.slantUnder`, `.slantUnderOuter` | `false` |
| `<frame>.ownAngle`, `.lean` | `true`, the deeper one of the two ends. Name and numbers keep clear by it. Each mask is laid with the depth of its own end (step 3) |
| `<frame>.tab.slant` | `"off"` (not on `targettarget`, which has no tab) |

When the player changes one of them in DaylightUI, DaylightUI drops our hold of that one. We note it and do not take it again until the player picks a shape again, as `borderGlowKept` does for the glow. Which side is the inner one comes from the frame's own `sl.side`, never from its name.

### 2. Know the frame

`me.Wrap(UF, "Layout", ...)` (`UnitFrames.lua:1994`): before DaylightUI's own code runs, `shapeOf[f]` is set from `UF.FrameKey(f.spec)` (`:78`), in a table with weak keys. All callers look the function up in its table, previews too (`Units.lua:457`, `Group.lua:335`, `PageSample.lua:512`).

### 3. Give the masks our picture

`me.Hook(Style, "LayoutSlant", ...)` (`Style.lua:3559`), after DaylightUI's. All callers go through the table. For a frame in `shapeOf`:

1. `sl = Style.GetSlant(frame)`. Stop when `sl.ref` is set, when there is no `sl.side`, or when the height is secret (`issecretvalue`). DaylightUI's slant then stays.
2. Go through `sl.clips`. `clip.masked[end]` keeps what lies inside a line, `clip.stopped[end]` what lies outside one. Each mask is shared, so it is dressed once per pass.
3. The line of a mask lies `d` inside the edge: `outer` 0, `band` one pixel, `line` T - 1 pixel, `inner` T (T = the border). A stop lies one pixel deeper than the line it is named for.
4. `SetTexture(ours, ...)`, `ClearAllPoints`, `SetPoint` twice, `SetWidth(4 * cut)`, as DaylightUI does.

All masks use `CLAMP` both ways. Every picture has a clear rim, 1/32 of its width, on the side past the line. Without it the game would draw the last column of a keep mask on past the line: with Cut corners the band would cover the dark outline. With the rim a stop mask needs no other wrap mode either, so the strip along the top border has no gap whatever probe 2 says.

`ns.ShapeProfiles.Mask(id, stop, height, cut, d)` answers the box of each mask, rim included: in from the end (below 0 is outside the frame), from the top, from the bottom, and its width. `SetPoint` at the end's two corners takes these. `Picture` names the file.

How the line moves in by `d`, so that the border is as wide along the shape as elsewhere:

| Shape | The mask | Width of a border of 4, calculated for a height of 50 |
| --- | --- | --- |
| Angled | Moved in by `d * sqrt(H^2 + cut^2) / H` | 4.00 |
| Spearhead, Swallowtail | Moved in by `d * sqrt((H/2)^2 + cut^2) / (H/2)` | 4.00; 4.00 to 4.66 (the inside of the notch) |
| Rounded | Box smaller by `d` on all sides, cut - `d` | 4.00 |
| Cut corners | Box smaller by `d` on all sides; cut `c * (1 + d * sqrt(1/c^2 + 1/h^2) - d/h) - d`, where `h = H / 3` is the height of the cut | 3.87 to 4.00 |
| Saber | Box smaller by `d` at the end and at the curved edge (the bottom, or the top when turned over), cut - `d` | 3.81 to 4.00 |

A line's cut never falls below 2% of the height: where the border is thicker than the end is deep, its inside is square. DaylightUI's border is 8 pixels by default, more than a quarter of a small frame's height. A spec checks heights of 31, 50 and 80 with borders of 2, 4 and 8: 90% to 110% of the width everywhere, and up to 125% inside the notch. That is at each end's own depth. At others every border is less even, thin ones too: a Saber at 15% is down to about 60% of the width. Calculated for a height of 60 and a border of 8, the narrowest place is 4.5 (Saber) and 5.9 (Rounded) at 15% deep, and 6.2 (Cut corners) at 60%. The inside of a notch is 12.5 wide at 60%. Angled and Spearhead stay at 8 throughout.

The strips DaylightUI lays at an angled end are `cut + 3T` wide (`Style.lua:3025`). That covers every shape up to 60%: the Spearhead needs the most, `cut + 1.6T`.

The lit line along the top has no mask. In the same hook `s.lit` is set to begin where our shape meets the top edge. It is not touched when `s.litShown` is false.

### 4. Upright bar edges

`me.Wrap(Style, "AngleFill", ...)` (`Style.lua:3753`): for a bar inside a shaped frame (up to four parents), call the original with no side. DaylightUI then treats the fill as square. Heals, shields and the cost shade ask the fill for its angle (`UF.FillLean`, `UnitFrames.lua:4189`) and follow by themselves. No health value is read: the edge hangs on the fill's own texture.

`me.Wrap(UF, "ClipOverheal", ...)` (`UnitFrames.lua:4199`): on a shaped frame a heal is cut at both ends with `Style.Clip(f, tex, "inner")` and `Style.LayoutSlant(f)`. Otherwise it would fill the corners that are cut away.

### 5. Shadow and glow

`me.Hook(Style, "PlaceSoftRing", ...)` (`Style.lua:2603`), called for the shadow and for each ring of the border glow. At a shaped end:

- the upper corner piece takes our picture of the whole end. `ns.ShapeProfiles.Shadow(id, height, cut, S)` answers its name and box (S = the reach);
- the side strip and the lower corner piece are hidden;
- the top and bottom strips stop at the depth of the end, where the piece begins, and take the reach of the picture, or there is a step. At a straight end beside a shaped one, DaylightUI's side strip and corner pieces take that reach too. It is the same for all ends: minus the top of the box `Shadow` answers.

A reach is a share of the frame's height in the picture, so the nearest of six is used: 6%, 9%, 13.5%, 20%, 30% and 45%. Between them the shadow is at most about a quarter wider or narrower than asked. Sideways it also grows and shrinks with the depth of the end: from about a quarter of the reach (Saber at 15%; Angled 30%) to twice the reach (Cut corners and Swallowtail at 60%). So two ends of different depth have shadows of different width. Past 45%, which is a glow of 27 on a frame of 60, it stays at 45%.

A corner piece has one flat color, so DaylightUI goes on coloring it, threat red too. DaylightUI sets the picture, size and place of these pieces anew at every layout, so there is nothing for us to put back. The side strip is not used: it fades with a gradient, which would spoil a picture.

Neon's core line has no mask either. After `DUI.ShellGlow.Layout` its upper and lower line are set to end where the shape is at that height.

### 6. Cast bars

`ns.Internal("UnitFrames", "CastBar")`. Only bars with a border of their own; `h.into` is a bar inside its frame.

- `me.Wrap(CB, "Layout", ...)` sets `shapeOf[h]` from `h.kind`. Step 3 to 5 then work on the bar as on a frame.
- While the bar has a shape, `me.Override` holds `<unit>Castbar.slant`, `.slantLeft`, `.slantUnder`, `.slantUnderLeft`, `.ownAngle` and `.lean`. With its own angle a bar under the frame is a box of its own (`CB.OwnShape`, `CastBar.lua:652`), and DaylightUI starts it under the frame's lower corner.
- `me.Wrap(CB, "EdgeInset", ...)` (`:664`) answers with our profile, so that the bar also starts right under a Swallowtail, whose lower corner is out.
- **Between the frames** (`CB.Middle`, `:683`) DaylightUI leans the bar's ends along the frames. Next to a shaped frame, or with a shape of its own, the bar stands 6 from each frame's box. Its ends are straight, or its own shape. The function must answer the new cut (`:853` reads it), so this is a Wrap. `CastBar/CastBar.lua` hooks the same function for "Bottom": its hook becomes this Wrap, and it asks `ns.CastShapes.Middle(bar)` first. One owner, one order.

Party, arena and boss cast bars keep DaylightUI's look.

### 7. Lustre's own borders

Built. Our border styles ask `ns.Shapes.EndAt(frame, side)`, which answers `nil` or `{ shape, cut, top, bottom }`. "Angled /" and "Angled \" are one straight line, which the code for DaylightUI's slant draws. The other ends are drawn in pieces (`Shapes/Pieces.lua`, `ns.EndPieces`): textures with moved corners (`SetVertexOffset`) between the outer and the inner line of the border, 2 for Spearhead and Swallowtail, 3 for Cut corners, 12 for Rounded and 8 for Saber. They need no mask, so DaylightUI's three stay all there are. `bun scripts/shape-border-sheet.ts` draws them into `dist/sheets/shapes-lustre-borders*.png`.

| Style | On a shaped frame |
| --- | --- |
| Bezel, Neon, Double, Jeweled | The shading goes round the whole end and turns with it, sampled from the corner picture of the style |
| Brushed metal | Face and brushing go round too, over DaylightUI's strip, which wears the same picture |
| Glass | Follows the angled ends. At the others the frame gets DaylightUI's border, and the page says so |
| Shine | Goes round like the shading |
| Weather, Festive | Nothing is hung on an edge where the shape has cut it away (`FrameArt.Slant`) |

### On, off and errors

With no shape picked there is no hook, no hold, and no cost. Every hook runs in `ns.Guard("shapesError", stop)`. `stop` takes out the hooks and holds and asks DaylightUI for one layout, which puts its own pictures back on all masks. Changes wait for the end of a fight: DaylightUI's `ns.Refresh` does (`Units.lua:439`).

## The art

Drawn by code in `scripts/shape-textures.ts`, white on clear.

- **Masks:** 8 ends, keep and stop, left and right, at 32, 64, 128 and 256 pixels: 128 PNG files. The size nearest to the mask's width in screen pixels is used, so the edge stays about one pixel soft. The shape lies in a quarter of the picture, beside the clear rim; the rest is solid.
- **Shadows:** 8 ends, six reaches: 48 files of 128 x 128, turned round for the left with `SetTexCoord`. The inside is clear, so no light shows through a see-through background.

All 176 files stay under 0.25 MiB. They ship in `Textures/shapes`, and the test runs the script's `check`. They stay out of `Manifest.lua`, as the art of the weather does.

## Not doable, or not now

| Wish | Why |
| --- | --- |
| Clicks only inside the shape | A button's click area is a rectangle (`SetHitRectInsets`). The cut corners stay clickable |
| A shape for upper and lower edges, or a circle of health | DaylightUI cuts ends only. This would be frames of our own, which click, move and fade by themselves |
| The moving edge of a bar in the shape | Possible, but the heals and shields behind it would need our masks too, and some have three already. Not in this version |
| Raid, arena and boss frames, pets of the party | Raid: up to 40 tiles whose straight ends need no mask now. Each shape would add masked textures on all of them. The others: too many layouts to test at once |
| Nameplates | Another module with its own drawing (`DaylightUI_Nameplates/Plate.lua`). A normal plate has no border masks to change: it is three filled, leaned boxes, and only the fill has masks. It would take pieces of our own for outline, band, line, background and shadow, masks for all that lies on the bar, and a second way for when Missing health or Border opacity is lowered. 20 to 40 plates can show at once, and little of a shape is seen at a height of 16. Our advice: not now. DaylightUI's own rules: plates of units you cannot attack are always straight, and at first only the right end leans |
| The power line of Ribbon in the shape | It is a few pixels high; it goes on at a slant |
| Overheal past a shaped end | It has no outline to follow there |

## Risks

- **Internals.** Only `me.Override`, `me.Hook` and `me.Wrap` are promised. The rest is checked before use: `Style.GetSlant`, `LayoutSlant`, `LayoutShell`, `GetShell`, `PlaceSoftRing`, `AngleFill`, `Clip`, `UF.Layout`, `FrameKey`, `ClipOverheal`, `CB.Layout`, `EdgeInset`, `Middle`, and the fields `clips`, `masked`, `stopped`, `side`, `cut`, `ref`, `under`. If one is missing, the page says so and nothing is hooked.
- **Taint and combat.** We never size, move, show or hide a unit button. We change masks and textures, and only inside calls where DaylightUI has just set the same ones, also in a fight. That this is never blocked is expected, not proven; test step 7.
- **Secrets.** No health, threat or cast value is read. Sizes are checked with `issecretvalue`.
- **Cost.** No mask more on any texture. A frame whose end was straight before gets the masks DaylightUI uses for a slant. The hook on `LayoutSlant` runs for every slanted box of DaylightUI, nameplates too; for those it is one lookup in a table. A cast bar sliding out asks for its layout on each frame of the slide, for a fraction of a second.
- **The same slant, another shape.** DaylightUI skips a slant that has not changed (`sl.laid`, `Style.lua:3276`). `UF.Layout` and `CB.Layout` end in `Style.LayoutShell`, which always cuts anew, so a new pick asks for a refresh of the module.

## Probes

Two. The first is answered, the second is not needed. Both are typed in the game, out of a fight. `/reload` ends them.

**1. Does a new picture on DaylightUI's masks change the whole end?** The player's frame must have its slanted end.

**Answer (owner, 2027-01-01): yes, the end became round.** That is the first row of the table, so the build stays as planned. The health and power bars looked squeezed. By our reading the test picture did that: it is a whole circle, clear at its sides, while ours are solid there. Test row 1050 checks that the bars keep their full height.

```text
/run local n=DaylightUI:GetModule("UnitFrames").ns for _,c in ipairs(DaylightUI.Style.GetSlant(n.frames.player).clips)do local m=(c.masked or{}).right if m then m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")end end
```

| What shows | Meaning |
| --- | --- |
| The right end of bars and background is round. The border's own strip may look torn | Build as planned. The strip has stop masks, which this line leaves alone |
| Nothing changes | The client keeps the first picture. Our hook then makes masks of its own and puts them in the place of DaylightUI's, one for one |
| The end is gone, or a box is drawn | Masks are limited in a way we do not know. Stop, and offer only leaning ends with one click, through the settings in step 1 |

**2. Can a mask be clear at the sides and run on up and down?** No longer needed: the clear rim in our pictures does this with `CLAMP` alone. Only probe 1 was needed.

```text
/run LP=CreateFrame("Frame",nil,UIParent)LP:SetSize(200,200)LP:SetPoint("CENTER")local t=LP:CreateTexture()t:SetAllPoints()t:SetColorTexture(1,0,0)
```

```text
/run local t,m=LP:CreateTexture(nil,"OVERLAY"),LP:CreateMaskTexture()t:SetAllPoints()t:SetColorTexture(0,1,0)m:SetTexture(DaylightUI.MEDIA.."mask-trail-r.png","CLAMPTOBLACKADDITIVE","CLAMP")m:SetPoint("CENTER")m:SetSize(100,50)t:AddMaskTexture(m)
```

The first line gives a red square to compare with; the second draws green over it. The left edge of the green is a slanted or soft line, which is how the picture is.

| What shows | Meaning |
| --- | --- |
| A green column, 100 wide, from top to bottom of the red square | Build as planned |
| Green only in a low box in the middle | Both ways are clear outside. The stop masks then keep the full height, and their pictures are drawn with the smaller box inside |
| Green across the whole width | Both ways run on. The same answer, with a clear rim at the sides of the picture |

## Files

| File | New | What |
| --- | --- | --- |
| `addons/Lustre/Shapes/Profiles.lua` | Yes | Built. The nine ends: names, depth, `Inward(id, side)`, `At(id, t)` (how far in at a height from 0 to 1), how a line moves in by `d`, the boxes of masks and shadows. No game calls |
| `addons/Lustre/Shapes/Shapes.lua` | Yes | `ns.Shapes`: `Works()`, `Of(frame)`, `EndAt(frame, side)`, `Apply()`, the holds, steps 1 to 5 |
| `addons/Lustre/Shapes/Pieces.lua` | Yes | `ns.EndPieces`: step 7 of "How it works", the pieces of our borders along an end |
| `addons/Lustre/Shapes/CastShapes.lua` | Yes | `ns.CastShapes`: step 6 |
| `addons/Lustre/Shapes/Page.lua` | Yes | The page |
| `addons/Lustre/Textures/shapes/` | Yes | The art |
| `scripts/shape-textures.ts`, its test, `scripts/shape-sheet.ts`, `.lua` | Yes | Built. Draws the art and the sheets |
| `tests/Lustre/shape_profiles_spec.lua` | Yes | Built. The spec of the outlines |
| `tests/Lustre/shapes_spec.lua`, `shapes_page_spec.lua` | Yes | The specs |
| `addons/Lustre/Core/Plugin.lua` | Shared | Defaults and the page |
| `addons/Lustre/Lustre.toc` | Shared | `Shapes/` before `Borders.lua` (without the page) and after `CastBar/Example.lua` (the page) |
| `addons/Lustre/Borders.lua`, `Glass.lua`, `Shine.lua` | Shared | Step 7 |
| `addons/Lustre/FrameArt/Sources.lua` | Shared | Step 7 |
| `addons/Lustre/CastBar/CastBar.lua` | Shared | The Wrap of `CB.Middle` |
| `docs/plan/lustre.md`, `addons/Lustre/CLAUDE.md`, a new ADR | Shared | Settings, internals, the decision |

## Build steps

1. Done: `Profiles.lua`, `shape-textures.ts` and their tests. `bun scripts/shape-textures.ts sheet` draws all ends in their border into `dist/sheets/shapes*.png`: `shapes-mixed.png` with each end at the left only, at the right only, and frames with two different ends; the others at the real heights, with four borders, at four depths, and with shadow and glow on three grounds.
2. Done: `Shapes.lua`, steps 1 to 4. It was built before probe 1 was answered. `maskOf` is the one place that says which mask gets our picture.
3. Done: shadow and glow.
4. Done: focus, target of target, pet and party.
5. Done: cast bars, with "Bottom" between the frames.
6. Done: Lustre's borders, weather and festive decorations, with `ns.Shapes.EndAt`. Glass follows the angled ends only.
7. Done: the page, with Undo and the live example.
8. ADR, docs, `bun run check`, then the test in the game.

Step 1 needs no probe, and nor do the settings and words of the page.

## Specs

- Profiles: each shape is 0 at its farthest point and 1 at its deepest. With borders of 2, 4 and 8 and heights of 31, 50 and 80, the band is within 10% of its width, the inside of the notch apart.
- The pictures: the clear part matches `At` within one pixel, and a left picture is the right one turned round.
- No shape picked: no hook, no hold, no call.
- Picking and taking back: the exact holds, `API.Off`, and DaylightUI's pictures on the masks after the next layout.
- A shared mask is dressed once. The count of masks per texture is the same before and after.
- A slant with `ref` and a secret height keep DaylightUI's pictures.
- Different ends and depths left and right; one end straight; "As in DaylightUI" on one side; the swap on the target, on and off.
- The player changes `player.lean` in DaylightUI: our hold is not taken again until the next pick.
- `AngleFill`: no side inside a shaped frame, untouched elsewhere.
- `CB.Middle`: gap 6 to both boxes, the answer is the new cut, and Top and Bottom both work.
- A missing internal: nothing hooked, and the page's line. An error in a hook: reported once, everything back.

## Test steps in the game

1. Shapes page: each tile with All frames. The example and the real frames change at once. Undo takes it back.
2. A thin border, then a thick one, for each shape. It is as wide at the end as on top, with no gap where they meet.
3. Lose and regain health. Look at a nearly full bar: no color outside the shape, and no dark corner when it is full.
4. Depth at 15% and 60%. Name and numbers stay readable.
5. Portrait on the frame, portrait on its own, no portrait. Another end left than right, each with its own depth, and one end straight.
6. Cast a spell with the bar under the frame, between the frames at Top and at Bottom, and on its own. Do the same with the swing timer on.
7. Fight an easy hostile mob. Get threat, be healed if you can, change target, call a pet. No message about a blocked action, and the red border follows the shape.
8. Change a shape in the fight. It comes after it, and the page says so.
9. Each of our border styles, then Shine, weather and a holiday, with Spearhead and Rounded.
10. Ribbon as the frame style, and a pet with its happiness stripe. Note what looks wrong.
11. Change the frame's angle on DaylightUI's page. Yours stays, also after `/reload`.
12. "As in DaylightUI": every frame is as it was. Switch Lustre off and look again.
