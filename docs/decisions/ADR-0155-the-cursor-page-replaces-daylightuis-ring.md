# ADR-0155: The Cursor page has three parts, and its ring stands in for DaylightUI's

- **Status:** Accepted; the sizes and four looks are amended by [ADR-0165](ADR-0165-cursor-looks-that-circle-in-space.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (that Lustre gets a replacement for DaylightUI's cursor ring, with animations that need no ring, more trails, and opacity sliders); agent for the details below (reversible, open to the owner's veto)
- **Related:** [Cursor plan](../plan/cursor.md), [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md) (errors are passed on), [ADR-0143](ADR-0143-day-and-night-is-a-part-of-its-own.md) (a part with a page of its own)

## Context

DaylightUI can draw a ring round the mouse pointer, with a trail that belongs to the ring. The owner finds its animations hard to see and its trail almost invisible, and wants to choose: animations without a ring, more trails, and how bright each is.

What the game allows (looked up in Forever's own API documentation, build 1.60.1):

- It has no event for a moving mouse. `GetCursorPosition` must be asked.
- Whether the pointer is hidden because the mouse turns the camera is told by four events (`PLAYER_STARTED_LOOKING`, `PLAYER_STARTED_TURNING` and their ends). `IsMouselooking` is used by other AddOns but documented nowhere.
- The times of a cooldown can be secret in a fight. The game's own swipe takes them as a duration object.

## Decision

1. **Three parts, each with its own switch, all off at first**: around the cursor (ten looks, no ring), trail (eight looks), ring. The page shows the settings of one at a time. Each has its own color and its own opacity slider.
2. **Every piece can be seen on snow and in a cave.** It has a dark edge or shadow, then its color, then light on top. Light alone disappears on a bright ground.
3. **The animation round the cursor shows** always, in combat, while the mouse moves, when it is shaken, or when it moves after three seconds of rest. All five are cheap. The trail and the ring show always or in combat.
4. **While our ring is on, we hold DaylightUI's off** with its public `me.Override`. That is never saved, and DaylightUI's ring is back when ours goes off. When the player turns DaylightUI's ring on again, theirs wins and ours waits; the page says so and offers ours again. This is what the Info Bar does with DaylightUI's Data bar. DaylightUI tells its modules of a change only after a fight. So when its ring is switched off or held off during one, it goes on showing until the end, and ours waits that long; the page says so.
5. **While our ring is off, DaylightUI's ring is left alone.** The page says that it is on, with a button that turns it off. Only that click changes the setting, and Undo takes it back.
6. **A trail is a line, not dots** (the looks made of pieces apart). The way between two frames is a curve, with marks at even distances. Strips between them share their corners. So a fast hand leaves no gaps.
7. **No piece gets bright and dark more than three times a second** ([WCAG 2.3.1](https://www.w3.org/WAI/WCAG22/Understanding/three-flashes-or-below-threshold.html)). The speed slider ends at 2, where the quickest look, three spreading rings, flash 2.5 times a second. The flash after a global cooldown comes once for each.
8. **DaylightUI's Motion switch counts.** Off: the animation and the ring stand still and follow the pointer, and there is no trail.
9. **Cooldowns and casts are the game's own swipes.** The global cooldown always goes in as a duration object. A cast uses plain times where the game gives them, and only then has a light at its tip.
10. **The textures stay out of the manifest** and have a budget of their own, 300 KB. `scripts/cursor-textures.ts` draws and checks them. Its sheet runs the AddOn's own Lua, so it shows what the AddOn draws.

## Consequences

- With everything off there is no frame, no script, no event and no timer.
- After a `/reload` in a fight with both rings switched on, DaylightUI's may show until the fight ends, and ours after it. Never both.
- While a trail is on, or a look that waits for the mouse, a timer asks 30 times a second where the pointer is. An animation that always shows runs in every frame.
- The pointer itself stays the game's. An AddOn cannot make it larger, and what we draw lies under it.
- The pointer moves with the graphics card and our pieces with the frame rate, so at a low frame rate they lag behind it a little. No AddOn can change that.
- Ids of looks are saved, so they stay.

## Alternatives considered

- **Change DaylightUI's ring with its own settings.** It has too few, and its trail has no brightness.
- **Turn DaylightUI's ring off for good when ours goes on.** It would change the player's settings without a click on them.
- **`IsMouselooking`.** Undocumented, so it can go away without notice. The events say the same.
- **The game's `Line` objects for a ribbon.** Each has square ends, so a curve shows gaps on one side and overlaps on the other.
- **A model or particle effect of the game.** It cannot be colored freely, and none is made for this.
- **Animation groups instead of a script.** They cannot follow the pointer.
