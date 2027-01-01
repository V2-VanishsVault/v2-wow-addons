# Lustre: shapes for the unit frames

Owner: "New unit frame shape options (if possible)". They are in the first release ([ADR-0181](../decisions/ADR-0181-what-the-first-release-holds.md)).

**It is possible.** Five new ends for the frames, and the same ends for the cast bars. Nothing is built yet, and nothing here was seen in the game. Facts were read on 2026-12-31 from the installed DaylightUI **3.5.3**; line numbers are of that version. `UF` is `UnitFrames.lua` and `CB` is `CastBar.lua`, both in `DaylightUI_UnitFrames`. `Style` is `DaylightUI/Style.lua`.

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

Depth is how far the end reaches in, as a share of the frame's height. "As in DaylightUI" is the first tile, and the default.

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
| `shapes.all.shape` | `"daylight"` | **Shape:** the tiles |
| `shapes.<frame>.shape` | `"same"` | The same tiles, with "As all frames" first |
| `shapes.cast.shape` | `"same"` | The same tiles, with "As its frame" first. For the player's, target's and focus' cast bar |
| `shapes.<place>.depth` | `0` | **Depth**, 15% to 60%. 0 means the shape's own; "Reset" goes back to it |
| `shapes.<place>.ends` | `"both"` | **Ends:** Both, Inner end only. Help: "The end at the portrait stays straight while the portrait sits on the frame." |

`<frame>` is DaylightUI's own key: `player`, `target`, `focus`, `targettarget`, `pet`, `party`. Undo is `ns.LookEdits.New(true)`, as on Borders.

Lines that show only when they apply:

- "Changes show after the fight."
- "You set this frame's ends on DaylightUI's page. Pick the shape again to use it."
- "Another plugin holds the ends of this frame."
- "This cast bar is inside its frame, so it has the frame's shape."
- "Glass cannot follow this shape. The frame has DaylightUI's border for now."
- "Shapes do not work with this version of DaylightUI."

## How it works

DaylightUI cuts an end with a mask: a picture that hides what lies past a line. All pieces that reach the end share these masks. **We keep its masks and give them another picture.** So no texture gets one mask more. That matters, as a texture takes three at most and DaylightUI uses them all in places (`Style.Clip`, `Style.lua:3313`).

### 1. Ask for ends, through the public API

`me.Override("UnitFrames", { ... })` (`API.md:1904`) holds these for each shaped frame, in one batch. `API.Off(handle)` gives the player's own back; nothing is saved over them.

| Setting | Held at |
| --- | --- |
| `<frame>.slant` | `true` |
| `<frame>.slantOuter` | `true` with Both |
| `<frame>.slantUnder`, `.slantUnderOuter` | `false` |
| `<frame>.ownAngle`, `.lean` | `true`, the depth |
| `<frame>.tab.slant` | `"off"` (not on `targettarget`, which has no tab) |

When the player changes one of them in DaylightUI, DaylightUI drops our hold of that one. We note it and do not take it again until the player picks a shape again, as `borderGlowKept` does for the glow. An end flipped by the player (`sl.under`) keeps DaylightUI's line.

### 2. Know the frame

`me.Wrap(UF, "Layout", ...)` (`UnitFrames.lua:1994`): before DaylightUI's own code runs, `shapeOf[f]` is set from `UF.FrameKey(f.spec)` (`:78`), in a table with weak keys. All callers look the function up in its table, previews too (`Units.lua:457`, `Group.lua:335`, `PageSample.lua:512`).

### 3. Give the masks our picture

`me.Hook(Style, "LayoutSlant", ...)` (`Style.lua:3559`), after DaylightUI's. All callers go through the table. For a frame in `shapeOf`:

1. `sl = Style.GetSlant(frame)`. Stop when `sl.ref` is set, when there is no `sl.side`, or when the height is secret (`issecretvalue`). DaylightUI's slant then stays.
2. Go through `sl.clips`. `clip.masked[end]` keeps what lies inside a line, `clip.stopped[end]` what lies outside one. Each mask is shared, so it is dressed once per pass.
3. The line of a mask lies `d` inside the edge: `outer` 0, `band` one pixel, `line` T - 1 pixel, `inner` T (T = the border). A stop lies one pixel deeper than the line it is named for.
4. `SetTexture(ours, ...)`, `ClearAllPoints`, `SetPoint` twice, `SetWidth(4 * cut)`, as DaylightUI does.

Keep masks use `CLAMP` both ways. Stop masks use `CLAMPTOBLACKADDITIVE` across and `CLAMP` up and down, so that the strip along the top border has no gap.

How the line moves in by `d`, so that the border is as wide along the shape as elsewhere:

| Shape | The mask | Width of a border of 4, calculated for a height of 50 |
| --- | --- | --- |
| Spearhead, Swallowtail | Moved in by `d * sqrt((H/2)^2 + cut^2) / (H/2)` | 4.00; 4.00 to 4.66 (the inside of the notch) |
| Rounded | Box smaller by `d` on all sides, cut - `d` | 4.00 |
| Cut corners | Box smaller by `d` on all sides; cut `c * (1 + d * sqrt(1/c^2 + 1/h^2) - d/h) - d`, where `h = H / 3` is the height of the cut | 3.87 to 4.00 |
| Saber | Box smaller by `d` at the end and the bottom, cut - `d` | 3.81 to 4.00 |

The strips DaylightUI lays at an angled end are `cut + 3T` wide (`Style.lua:3025`). That covers every shape up to 60%: the Spearhead needs the most, `cut + 1.6T`.

The lit line along the top has no mask. In the same hook `s.lit` is set to begin where our shape meets the top edge. It is not touched when `s.litShown` is false.

### 4. Upright bar edges

`me.Wrap(Style, "AngleFill", ...)` (`Style.lua:3753`): for a bar inside a shaped frame (up to four parents), call the original with no side. DaylightUI then treats the fill as square. Heals, shields and the cost shade ask the fill for its angle (`UF.FillLean`, `UnitFrames.lua:4189`) and follow by themselves. No health value is read: the edge hangs on the fill's own texture.

`me.Wrap(UF, "ClipOverheal", ...)` (`UnitFrames.lua:4199`): on a shaped frame a heal is cut at both ends with `Style.Clip(f, tex, "inner")` and `Style.LayoutSlant(f)`. Otherwise it would fill the corners that are cut away.

### 5. Shadow and glow

`me.Hook(Style, "PlaceSoftRing", ...)` (`Style.lua:2603`), called for the shadow and for each ring of the border glow. At a shaped end:

- the upper corner piece takes our picture of the whole end, `cut + S` wide and `H + 2S` tall (S = the reach);
- the side strip and the lower corner piece are hidden;
- the top and bottom strips stop where the shape meets those edges.

A corner piece has one flat color, so DaylightUI goes on coloring it, threat red too. DaylightUI sets the picture, size and place of these pieces anew at every layout, so there is nothing for us to put back. The side strip is not used: it fades with a gradient, which would spoil a picture.

### 6. Cast bars

`ns.Internal("UnitFrames", "CastBar")`. Only bars with a border of their own; `h.into` is a bar inside its frame.

- `me.Wrap(CB, "Layout", ...)` sets `shapeOf[h]` from `h.kind`. Step 3 to 5 then work on the bar as on a frame.
- While the bar has a shape, `me.Override` holds `<unit>Castbar.slant`, `.slantLeft`, `.slantUnder`, `.slantUnderLeft`, `.ownAngle` and `.lean`. With its own angle a bar under the frame is a box of its own (`CB.OwnShape`, `CastBar.lua:652`), and DaylightUI starts it under the frame's lower corner.
- `me.Wrap(CB, "EdgeInset", ...)` (`:664`) answers with our profile, so that the bar also starts right under a Swallowtail, whose lower corner is out.
- **Between the frames** (`CB.Middle`, `:683`) DaylightUI leans the bar's ends along the frames. Next to a shaped frame, or with a shape of its own, the bar stands 6 from each frame's box. Its ends are straight, or its own shape. The function must answer the new cut (`:853` reads it), so this is a Wrap. `CastBar/CastBar.lua` hooks the same function for "Bottom": its hook becomes this Wrap, and it asks `ns.CastShapes.Middle(bar)` first. One owner, one order.

Party, arena and boss cast bars keep DaylightUI's look.

### 7. Lustre's own borders

Our border styles draw a straight lean (`endOf` in `Borders.lua`, `Glass.lua`; `slant` in `FrameArt/Sources.lua`). They ask `ns.Shapes.EndAt(frame, side)`, which answers `nil` or `{ shape, cut, top, bottom }`.

| Style | On a shaped frame |
| --- | --- |
| Bezel, Neon, Double, Jeweled | The band has the color all the way round. The fine shading stops before the shaped end |
| Brushed metal | The metal stops there too; the end has the metal's plain color |
| Glass | Not drawn: the frame gets DaylightUI's border, and the page says so |
| Shine | Off on that frame |
| Weather, Festive | Nothing is hung on an edge where the shape has cut it away |

### On, off and errors

With no shape picked there is no hook, no hold, and no cost. Every hook runs in `ns.Guard("shapesError", stop)`. `stop` takes out the hooks and holds and asks DaylightUI for one layout, which puts its own pictures back on all masks. Changes wait for the end of a fight: DaylightUI's `ns.Refresh` does (`Units.lua:439`).

## The art

Drawn by code in `scripts/shape-textures.ts`, white on clear.

- **Masks:** 5 shapes, keep and stop, left and right, at 32, 64, 128 and 256 pixels: 80 PNG files. The size nearest to the mask's width in screen pixels is used, so the edge stays about one pixel soft. The shape lies in the quarter of the picture at the end; the rest is solid.
- **Shadows:** 5 shapes, three reaches: 15 files, turned round for the left with `SetTexCoord`.

## Not doable, or not now

| Wish | Why |
| --- | --- |
| Clicks only inside the shape | A button's click area is a rectangle (`SetHitRectInsets`). The cut corners stay clickable |
| A shape for upper and lower edges, or a circle of health | DaylightUI cuts ends only. This would be frames of our own, which click, move and fade by themselves |
| The moving edge of a bar in the shape | Possible, but the heals and shields behind it would need our masks too, and some have three already. Not in this version |
| Raid, arena and boss frames, pets of the party | Raid: up to 40 tiles whose straight ends need no mask now. Each shape would add masked textures on all of them. The others: too many layouts to test at once |
| Nameplates | Another module with its own drawing (`DaylightUI_Nameplates/Plate.lua`) |
| The power line of Ribbon in the shape | It is a few pixels high; it goes on at a slant |
| Overheal past a shaped end | It has no outline to follow there |

## Risks

- **Internals.** Only `me.Override`, `me.Hook` and `me.Wrap` are promised. The rest is checked before use: `Style.GetSlant`, `LayoutSlant`, `LayoutShell`, `GetShell`, `PlaceSoftRing`, `AngleFill`, `Clip`, `UF.Layout`, `FrameKey`, `ClipOverheal`, `CB.Layout`, `EdgeInset`, `Middle`, and the fields `clips`, `masked`, `stopped`, `side`, `cut`, `ref`, `under`. If one is missing, the page says so and nothing is hooked.
- **Taint and combat.** We never size, move, show or hide a unit button. We change masks and textures, and only inside calls where DaylightUI has just set the same ones, also in a fight. That this is never blocked is expected, not proven; test step 7.
- **Secrets.** No health, threat or cast value is read. Sizes are checked with `issecretvalue`.
- **Cost.** No mask more on any texture. A frame whose end was straight before gets the masks DaylightUI uses for a slant. The hook on `LayoutSlant` runs for every slanted box of DaylightUI, nameplates too; for those it is one lookup in a table. A cast bar sliding out asks for its layout on each frame of the slide, for a fraction of a second.
- **The same slant, another shape.** DaylightUI skips a slant that has not changed (`sl.laid`, `Style.lua:3276`). `UF.Layout` and `CB.Layout` end in `Style.LayoutShell`, which always cuts anew, so a new pick asks for a refresh of the module.

## Probes

Two, before anything is drawn. Both are typed in the game, out of a fight. `/reload` ends them.

**1. Does a new picture on DaylightUI's masks change the whole end?** The player's frame must have its slanted end.

```text
/run local n=DaylightUI:GetModule("UnitFrames").ns for _,c in ipairs(DaylightUI.Style.GetSlant(n.frames.player).clips)do local m=(c.masked or{}).right if m then m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")end end
```

| What shows | Meaning |
| --- | --- |
| The right end of bars and background is round. The border's own strip may look torn | Build as planned. The strip has stop masks, which this line leaves alone |
| Nothing changes | The client keeps the first picture. Our hook then makes masks of its own and puts them in the place of DaylightUI's, one for one |
| The end is gone, or a box is drawn | Masks are limited in a way we do not know. Stop, and offer only leaning ends with one click, through the settings in step 1 |

**2. Can a mask be clear at the sides and run on up and down?**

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
| `addons/Lustre/Shapes/Profiles.lua` | Yes | The five shapes: names, depth, `At(id, t)` (how far in at a height from 0 to 1), how a line moves in by `d`. No game calls |
| `addons/Lustre/Shapes/Shapes.lua` | Yes | `ns.Shapes`: `Works()`, `Of(frame)`, `EndAt(frame, side)`, `Apply()`, the holds, steps 1 to 5 |
| `addons/Lustre/Shapes/CastShapes.lua` | Yes | `ns.CastShapes`: step 6 |
| `addons/Lustre/Shapes/Page.lua` | Yes | The page |
| `addons/Lustre/Textures/shapes/` | Yes | The art |
| `scripts/shape-textures.ts`, its test | Yes | Draws the art |
| `tests/Lustre/shapes_spec.lua`, `shapes_page_spec.lua` | Yes | The specs |
| `addons/Lustre/Core/Plugin.lua` | Shared | Defaults and the page |
| `addons/Lustre/Lustre.toc` | Shared | `Shapes/` before `Borders.lua` (without the page) and after `CastBar/Example.lua` (the page) |
| `addons/Lustre/Borders.lua`, `Glass.lua`, `Shine.lua` | Shared | Step 7 |
| `addons/Lustre/FrameArt/Sources.lua` | Shared | Step 7 |
| `addons/Lustre/CastBar/CastBar.lua` | Shared | The Wrap of `CB.Middle` |
| `scripts/textures.ts`, `addons/Lustre/Textures/Manifest.lua` | Shared | The new files |
| `docs/plan/lustre.md`, `addons/Lustre/CLAUDE.md`, a new ADR | Shared | Settings, internals, the decision |

## Build steps

1. `Profiles.lua`, `shape-textures.ts` and their tests. A contact sheet of all ends in their border, for the eye.
2. `Shapes.lua`, steps 1 to 4, for the player and the target. The owner runs both probes before this.
3. Shadow and glow.
4. Focus, target of target, pet and party.
5. Cast bars, with "Bottom" between the frames.
6. Lustre's borders, weather and festive decorations.
7. The page, with Undo and the live example.
8. ADR, docs, `bun run check`, then the test in the game.

Step 1 needs no probe, and nor do the settings and words of the page.

## Specs

- Profiles: each shape is 0 at its farthest point and 1 at its deepest. With borders of 2, 4 and 8 and a height of 50, the band is within 10% of its width, the inside of the notch apart.
- The pictures: the clear part matches `At` within one pixel, and a left picture is the right one turned round.
- No shape picked: no hook, no hold, no call.
- Picking and taking back: the exact holds, `API.Off`, and DaylightUI's pictures on the masks after the next layout.
- A shared mask is dressed once. The count of masks per texture is the same before and after.
- A flipped end, a slant with `ref`, and a secret height keep DaylightUI's pictures.
- The player changes `player.lean` in DaylightUI: our hold is not taken again until the next pick.
- `AngleFill`: no side inside a shaped frame, untouched elsewhere.
- `CB.Middle`: gap 6 to both boxes, the answer is the new cut, and Top and Bottom both work.
- A missing internal: nothing hooked, and the page's line. An error in a hook: reported once, everything back.

## Test steps in the game

1. Shapes page: each tile with All frames. The example and the real frames change at once. Undo takes it back.
2. A thin border, then a thick one, for each shape. It is as wide at the end as on top, with no gap where they meet.
3. Lose and regain health. Look at a nearly full bar: no color outside the shape, and no dark corner when it is full.
4. Depth at 15% and 60%. Name and numbers stay readable.
5. Portrait on the frame, portrait on its own, no portrait. Ends: Both, then Inner end only.
6. Cast a spell with the bar under the frame, between the frames at Top and at Bottom, and on its own. Do the same with the swing timer on.
7. Fight an easy hostile mob. Get threat, be healed if you can, change target, call a pet. No message about a blocked action, and the red border follows the shape.
8. Change a shape in the fight. It comes after it, and the page says so.
9. Each of our border styles, then Shine, weather and a holiday, with Spearhead and Rounded.
10. Ribbon as the frame style, and a pet with its happiness stripe. Note what looks wrong.
11. Change the frame's angle on DaylightUI's page. Yours stays, also after `/reload`.
12. "As in DaylightUI": every frame is as it was. Switch Lustre off and look again.
