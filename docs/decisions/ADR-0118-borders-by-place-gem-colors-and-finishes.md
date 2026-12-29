# ADR-0118: Borders by place, gem colors and finishes

- **Status:** Accepted
- **Date:** 2026-12-28
- **Decided by:** Owner (a color of its own for the gems of Jeweled; a finish for every border but Glass; windows, frames and nameplates apart; metals and gemstones in two rows); agent (what falls under which place, the tinted face, the hooks, the settings; reversible)
- **Related:** ADR-0107, ADR-0109, ADR-0117, ADR-0119; changes the part of ADR-0109 where Borders has one entry in "Settings for"

## Context

After a test in the game the owner asked for four things on the Borders page:

1. The gems of Jeweled in a color or gradient other than the border's.
2. The finishes of Brushed metal on all other borders except Glass.
3. Windows, frames and nameplates each with a border of their own.
4. Metals and gemstones under two headings.

DaylightUI has one setting for all borders, `general.shellStyle`. When it lays out a frame it asks `Style.PickedShellStyle()` once, without saying for which frame. The texture budget has about 0.02 MiB left.

## Decision

### Places

- **"Settings for" has All borders, Windows, Frames and Nameplates.** All borders stays DaylightUI's own setting, so its Shell style menu goes on working. Each of the three is "Same as all borders" until the player gives it a style.

- **What falls under which place:**

  | Place | Frames | How we know |
  | --- | --- | --- |
  | Windows | Bags, the character window and all others DaylightUI marks as a window, and every card and button in them. DaylightUI's options, setup guide, profile box, mover editor, screen edge editor, chat copy window, link box and meter report | `Style.WindowSlotOf(frame)`; those from the options on have no mark, so by their global names |
  | Nameplates | Nameplates, also with a see-through border | DaylightUI draws them with code of their own; a see-through one is a shell whose look is `Nameplates` |
  | Frames | All the rest: unit frames, action bars, chat, meters, quest tracker, minimap, tooltips, menus | Neither of the above |

- **A place with its own border has its own style, color, gem color, metal, finish and glow.** It starts as the one it had at that moment. What the player changes is kept when the place follows the others again for a while.

- **Daylight Default can be picked for one place**, while another has a style of ours, and the other way round.

- **A shell's own style goes first**, as before: the theme cards in DaylightUI's setup guide name theirs.

- **No hooks without need.** With nothing of ours picked anywhere there are none. While all places are the same there are exactly the ones there were. The others go in while a place differs, and the two for the glow only while the places have different lights.

- **With a DaylightUI that lacks one of the parts below**, only the choice of place goes away.

| Part of DaylightUI (not promised) | What for |
| --- | --- |
| `Style.LayoutShell`, wrapped | Remembers which shell is being laid out |
| `Style.PickedShellStyle`, wrapped | Answers for the place of that shell |
| `Style.SHELL_STYLES` | The style as DaylightUI has registered it |
| `Style.RestColors`, `Style.RestColorsOf`, wrapped before too | The band's color. The first knows the shell, the second does not |
| `Body.Layout`, `Body.Paint` of the nameplates | A nameplate looks colors and glow up without a name |
| `ShellGlow.Of`, `ShellGlow.OfLook`, `DUI.DB.General` | The light of each place |
| `Style.WindowSlotOf` | Tells a window |
| `glowSeen` on a shell (read) | Finds the shells on aura buttons, which no repaint reaches |
| `DUI.NotifyStyleChanged` | Draws all borders again after a setting of ours changed |

### Light

Neon and a glowing Glass hold DaylightUI's border glow (ADR-0107). That is one setting. While all three places want the same light we hold it, as before. While they differ we hold nothing, and answer for the place when DaylightUI looks a glow up. A place without a light of ours then keeps the player's own glow.

DaylightUI's repaint leaves the borders on the client's aura buttons alone (buff icons of the Cooldown Manager). It draws them again only when a General glow setting changes, and with different lights we change none. So each time such a light comes, changes or goes, we have those shells laid out again, once the client allows it. We find them in the game's list of frames by the `glowSeen` DaylightUI leaves on them. That needs no hook, and it also finds the ones made before.

### Finish

- **Bezel, Neon tube, Double line and Jeweled have None, Brushed, Polished and High Polish.** None is the start.
- **No new pictures.** The finish is the aluminum face Brushed metal already has, tinted in the border's color, with the same brushing over it. Aluminum is the brightest and has nearly no color of its own (3% at most), so it needs no desaturating.
- **The color stays the picked one.** Gray times a color keeps its hue. The face is 0.55 to 0.98 bright, about 0.8 on average, so the color first goes 18% toward white, as light on metal does.
- **All colors of a gradient show.** One texture can blend two colors, so a long edge has one piece for each step, cut on whole pixels.
- **Aggro stays plain.** The face goes and DaylightUI's red band shows, with the brushing over it, as on Brushed metal. When only the client may know (a secret flag), it fades the face itself. A gradient does not listen to a texture's own alpha, so the tinted face is on a frame of its own that fades as a whole.
- A frame too small for a face keeps the plain color. On a nameplate nothing new is made in a fight.

### Gems

The gems have the same color rows as the border, after "Same as the border". In that they are a step lighter than the border, as before. A color of their own is shown exactly as picked. A gradient runs from the left gem to the right one, and the top and bottom gems have its middle. Aggro turns them red whatever their color.

### Metal and Gemstone

Two rows of tiles over the one setting there was, so only one is picked over both. Finish follows below them.

### Settings

`borderGems`, `borderFinish`, `borderPlace` and `borderFor.<window|frame|plate>.<style|color|gems|metal|finish|glow>`. The old ones keep their names and meaning, so a border from before looks the same after the update. A word a version does not know acts as the default: the place follows all borders, the finish is None.

## Consequences

- The state in `Borders.lua` that was one color is one table for each look. What the styles and places are is in a file of its own, `BorderLooks.lua`, because `Borders.lua` had reached Lua's limit of 200 local variables.
- `Borders.lua` leans on more parts of DaylightUI that it does not promise to keep. An error on one frame still costs that frame alone, and five end all of ours (ADR-0117).
- Tooltips and menus are Frames, even those a window opens. So is the Cooldown Manager's layout editor: it fills the screen, and its pieces show how the real frames will look.
- Undo takes a place's style and all it was given with it back in one click. Reset page puts every place back. Neither changes what the page is about.
- Not seen in the game yet: how the finishes look on thin borders, and whether the pieces of a gradient meet without a line.

## Alternatives considered

- **`opts.shellStyle` on each shell.** DaylightUI reads it, but it belongs to whoever made the shell, we would have to find every shell, and take it back from each.
- **A frame's name or a list of modules for each place.** Long, and wrong for every new window. The mark DaylightUI uses for its fonts is there already.
- **`MOD` blending of a gray face over the band.** It ignores alpha, masks and the fading of a frame.
- **A see-through gray over the band.** It washes the color out.
- **New gray pictures.** No room in the texture budget, and no gain over aluminum.
- **Steel or titanium as the face.** They go down to 0.3 of the light, and the color would be hard to tell.
- **Hold DaylightUI's glow for one place and turn it off for the others.** That would mean settings of single frames that belong to the player.
