# ADR-0106: One Color page that applies V2 gradients

- **Status:** Accepted
- **Date:** 2026-12-27
- **Decided by:** Owner (a page of our own with examples; picking the place there; no enable or disable toggles; one page, Color, with the swatches switch and the "where to find" lines on top; "Settings for", a live example, Invert gradient, a checkmark on the gradient in use, a way to remove one); agent (how None remembers, the line under the example and its buttons, the places, all or nothing writes, Undo; reversible)
- **Related:** ADR-0103, ADR-0104, [research 28](../research/28-daylightui-as-a-host-for-plugins.md), [research 29](../research/29-daylightui-themes-borders-and-fixed-menus.md)

## Context

Our 30 gradients were entries in DaylightUI's Accent color menu (ADR-0104). The owner wanted a page that lists them with examples, and asked whether they could go in the color menus of the bars too. They cannot: those menus are fixed lists. Each has a "Custom gradient" choice, though, with two to five colors, and a plugin may fill it in through a public call. The owner then decided: "If the user can select where to apply a gradient on our page, there is no need for the enable/disable toggles. All choices with our gradients will be made there."

The first version had a page Gradients beside the page Lustre, with an "Apply to" menu on each gradient. The owner tried it and found three problems: a gradient could only be replaced, not removed; often nothing on screen changed, except with the accent; and two pages were one too many. Nothing seemed to change because the shared health color does not reach a frame that has a color of its own, and the page did not say so. The owner asked for the design of DaylightUI's Bar animation card: "we need the live example, like that has, with the Settings for dropdown to choose what to apply it to. Then we can display all of the gradients below it, and the user can click on the one they want, a checkmark appears next to it, and the live example updates to show how it looks."

## Decision

### The page

- Lustre has one options page, **Color**. First the V2 swatches switch, then three lines that say where our other looks are, then the gradients, then the bar palettes. Its id stays `main`, and a link to the old Gradients page opens it.
- The gradient card has **Settings for** (a dropdown of places, which remembers the last one), a **live example** of that place (pinned above the whole page since 2026-12-28, see ADR-0109), **Invert gradient**, **Undo**, **None (as it was before)**, and every gradient as a tile, by pack: a strip of all its colors, its name, and a checkmark on the one the place has. One click applies. A click on the checked tile does nothing, because None is the way to remove one.
- The example shows what the place has now, whoever set it: a bar with an empty end, in the player's bar texture and shape as far as public calls tell; a box for the borders and the glow; a strip for the accent; three bars for "All bars".
- The colors are eased as DaylightUI eases them: bars by "softness" and "brightness", the accent, the borders and every bar that follows the accent by the accent's own softness, and the glow not at all. A bar that follows the accent is drawn from left to right and never mirrored. With a bar's own gradient switch off, the experience bar shows its last color and a meter the middle one.
- A color that DaylightUI does not tell a plugin is not made up. The example draws only an outline, and the words say "its colors cannot be shown here". This is so for a power bar by power type or in its power gradient, a bar by health, the Dark and Daylight looks, the cast and swing fills with two colors, the own colors of combo points and class resources, and the experience bar's blue.
- When the player may not see the gradient in game, one line under the example says why: frames that keep their own color (by name), a bar that is off, a gradient switch that is off, the glow that is off, a bar animation that covers the bar, a bar that only shows at times, or a fight. Where a setting solves it there is a button, such as "Use it on these frames too". It never happens by itself, and Undo takes it back.
- For "All bars" the line names every such bar at once, and one button solves all of it.
- The line names only bars whose setting DaylightUI would let the player change now. A frame that is off, or that the raid frames replace, is left out: it is not on screen, and one refused write would take back the whole click. One case is different: DaylightUI takes an animation's colors only for the bar picked in its own Bar animation card. For the others the button opens that setting.
- An animation covers a gradient when it is Flow or runs over Flow, as our Caustics does, and has colors of its own. "By power type" counts too, but not on your own bar while your power is rage.
- There are no toggles that add or remove gradients, and no preview on hover, which would have to write settings.
- The drawing code is ours. The menu, buttons, switch, texts and colors come from DaylightUI's public calls.

### The places

- The accent, the window borders (the accent plus "Gradient window borders", and the label says that this changes the accent), the border glow (first and last color), and every bar with a "Custom gradient" choice: unit frames, nameplates, experience bar, damage meters, quest progress and tooltip. A place is listed only when its module is on and its rows would accept the change now. The glow is listed while it is off too, because the line under the example can turn it on.
- "All bars" leaves alone every bar that follows another one: a unit frame on "Same as Shared look", a personal display that follows the player frame or the shared look, a tooltip on "Same as unit frames".
- Raid frames are not a place. DaylightUI 3.4 has their color menus, with "Custom gradient" in them, but no rows for its colors, so a plugin cannot fill them in. They take the shared gradient while they follow the shared look.
- Cooldown Manager gradients and proc effects are left out. The first are kept inside each spell's card, without an options row a plugin may write, and the second have no gradient of this kind.

### None, Invert and Undo

- **None** gives a place back what it had before its first gradient of ours. We save that in Lustre's settings, so it lasts over a reload and over swaps between our gradients. It counts only while the place still has one of ours: a color the player chose since is left alone. Without a saved color, DaylightUI's default is used.
- **Invert gradient** is kept per place. It reverses the colors at once when one of our gradients is on, and the checkmark stays on that gradient. When the player turned the colors round in DaylightUI, the switch follows.
- **Undo** takes back the last click, once. It is off when one of those settings has changed since, so it never throws away a newer choice. If DaylightUI would refuse one of the writes now, for example because the glow was switched off, nothing changes, the step is kept, and a chat line names what to turn on.

### Writing

- We write with `me.SetSetting` and `me.ResetSetting`, only from the player's click, in this order: color mode, count, colors. If one write is refused, everything written before it is put back, last first, and one chat line says why.
- DaylightUI redraws a module and its options page after every write, so writes are spread over frames: about 8 ms of them per frame. Only one change runs at a time; a click in between says so and does nothing. We do not use DaylightUI's internal `Batch`, which would save redraws, because `API.md` does not list it.
- In a fight DaylightUI saves at once and redraws afterwards. The line under the example says that, only for the places the change is about, and after anything that will still be in the way when the fight is over.
- What a place has is read from DaylightUI's settings by comparing the saved colors with ours, both ways round. No two of our gradients share their colors or their two ends, and a test keeps it so.
- We no longer call `me.AddAccent`. Thirty entries do not go in the Accent color menu any more.
- The bar palettes stay registered (ADR-0104), because they only work that way. So they are on our page and in DaylightUI's Gradient palette menu.

## Consequences

- An applied gradient is an ordinary DaylightUI setting. It stays when Lustre is turned off or removed, and the player can change its colors in DaylightUI.
- If we change a gradient's colors in a later version, places that have the old colors keep them, lose the checkmark, and None no longer gives back what was there before.
- The example is close, not exact. The two colors of a class gradient are not in the public calls, so they are estimated, and some colors cannot be shown at all (see above). An animation of another plugin that covers a bar cannot be recognized.
- The list of places holds DaylightUI's setting names. If an update renames one, that place is no longer offered; nothing breaks. Each DaylightUI update needs a look at the list.
- Reading DaylightUI's rows is slow, because it lists every font and texture for them. The page keeps them until a setting of the same module changes, and reads them once after a click. How that feels with many fonts is a test-run question.
- "All bars" can be about a hundred writes, each with a redraw, so it takes from a moment to a few seconds. How long, and whether it stutters, is a test-run question. A reload in the middle leaves the bars done so far, without Undo.
- An accent picked from the menu in a test version of Lustre falls back to DaylightUI's default. No version was released.

## Alternatives considered

- **An "Apply to" menu on every gradient:** our first version. It could not remove a gradient, showed no result, and asked for the place again each time.
- **Two pages, Lustre and Gradients:** also our first version. The first page had one switch and four lines of text.
- **Changing frames with their own color by itself:** it would overwrite choices the player made. The line and its button leave that to the player.
- **Toggles that add or remove each gradient:** the owner dropped them. The page makes them pointless.
- **Adding to the bars' color menus:** they are fixed lists inside DaylightUI. It would mean writing its internal tables.
- **Keeping the accents in the menu as well:** two ways to the same thing, and 30 lines in a menu.
- **`me.Override`:** not saved, and it locks the player's own rows while it is on.
