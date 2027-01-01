# Lustre: Cast Bar

Owner, 2026-12-30: features of Quartz for DaylightUI's cast bar, and a choice of top or bottom when the bar is between the player and target frames. Facts: [note 41](../research/41-cast-bars-and-quartz.md). Decision: [ADR-0160](../decisions/ADR-0160-the-cast-bar-page.md).

## First version

**Built on 2026-12-30, not seen in the game.** A page "Cast Bar" with a live example: DaylightUI's own copies of your frame, the target's frame and your cast bar, in your settings, playing a cast ([ADR-0169](../decisions/ADR-0169-the-cast-bar-example-is-daylightuis-preview.md)). Everything is off, or as DaylightUI has it, until the player picks something.

| Part | What the player sees |
| --- | --- |
| Between the frames: Top or Bottom | Top is DaylightUI's own. Bottom puts the lower edge of the bar on the lower edge of the player and target frames |
| Spell rank | "Frostbolt (Rank 3)", or short, on your own bar |
| Target of your cast | "Heal > Name" on your own bar |
| Who interrupted you | "Interrupted by Name" on your own bar |
| Spell icon between the frames | DaylightUI leaves it out there |
| Latency as a number | Milliseconds beside DaylightUI's zone |
| Links | To DaylightUI's own switches for the latency zone, channel ticks and instant casts, which are off at first |

## How "Bottom" works

A Lustre setting 'Cast bar between the frames: Top / Bottom', default Top, on a new Lustre page 'Cast Bar'. DaylightUI does not let plugins add rows to its own pages. Gray it out unless DaylightUI's cast bar is on and its position is 'Between your frame and the target's'.

1. Put an after-hook (me.Hook) on CB.Middle, reached through ns.Internal('UnitFrames', 'CastBar') and guarded with ns.Guard. DaylightUI first sets height, slant and fill angle; for Top we do nothing.
2. For Bottom, work out all numbers first, then clear the points. An error then leaves DaylightUI's top position untouched.
3. Anchor the bar's bottom corners to the bottom corners of the player and target frames. Keep DaylightUI's up/down slider as a fine adjustment.
4. Side gap for each frame: 6 minus the smaller of (a) the frame's inset at the height of the bar's top edge plus the bar's own slant, and (b) the frame's inset at the bottom. CB.EdgeInset gives the frame insets. This covers slanted, straight and flipped ends. Convert between scales with the effective scales, because the bar uses the player frame's scale.
5. In styles whose power is a line under the frame (Ribbon), count that line (f.foot) as the bottom, because it is the lowest visible bar. This is my suggestion; see the open questions.
6. If the bottoms of the two frames differ, follow the player frame: one bottom anchor there, plus a width calculated outside combat. Calculate again after a layout and when unlock mode ends. If they match, use both anchors, so the bar follows by itself.
7. If the target frame is switched off, keep DaylightUI's own width and anchor only to the player frame.
8. After a change, ask the UnitFrames module for one refresh ('playerCastbar.at'). It waits for the end of combat and also places the swing timers, which hang from the bar.

Settled by the agent, open to the owner's veto:

- In a style with the power as a line under the frame, that line counts as the bottom, because it is the lowest bar one sees.
- Frames of different height: the bar follows the player's frame, because one straight bar cannot meet both.
- The swing timers hang from the bar, so with Bottom they reach below the frames during a cast.

## Shape and border of the spell icon

Decided on 2026-12-31 ([ADR-0186](../decisions/ADR-0186-shape-and-border-of-the-spell-icon.md)), built the same day. Settings: `castBar.iconShape` ("square", "round"), `castBar.iconBorder` ("auto" = as the size has it, "on", "off").

- The lent badge of `CastBar.lua` serves every size once the icon is round or has a border. `isLarger` alone no longer decides.
- Round: one circle mask on the icon and on each line of the border. Masks come off when the icon is given back.
- A round icon goes on toward a leaning or shaped end until it touches the border there. A square one keeps its upper corner clear of it.
- The room for name and fill counts the border only when there is one.
- Tests: each shape and border at Normal and 150%, in every place of the bar, switching back and forth, giving back, a layout in a fight, Undo, Reset page.

## By school

The look of the bar by the school of the spell has a plan of its own: [cast-schools.md](cast-schools.md).

## Later

- **After a test in the game:** a mark for the moment the next spell can be queued, and a warning when the target is out of range.
- **If the owner wants them:** a pet cast bar (DaylightUI hides the game's and has none), a line for the global cooldown, buffs and debuffs as bars (a project of its own).
- **Not built, because DaylightUI has it:** channel ticks, merged crafting, swing timers, target and focus bars, breath and fatigue, flight progress, the power bar.
