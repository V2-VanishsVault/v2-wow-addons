# ADR-0127: Borders for small icons, other AddOns and the minimap

- **Status:** Accepted; its part on thickness is superseded by [ADR-0147](ADR-0147-borders-as-wide-as-their-box-allows-and-on-action-buttons.md)
- **Date:** 2026-12-28
- **Decided by:** Owner (controls of our own where DaylightUI has none); agent (the places, how each is told, the order, the size limit, and no thickness per place; reversible)
- **Related:** [ADR-0107](ADR-0107-border-styles-portrait-rings-and-portrait-images.md), [ADR-0109](ADR-0109-borders-and-portraits-get-pages-of-their-own.md), [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md), [ADR-0118](ADR-0118-borders-by-place-gem-colors-and-finishes.md)

## Context

The owner picked Brushed metal in Lead. It looks good on windows and unit frames. It also lands on small icons, the minimap, Mage's Table and RestedXP's item and target boxes, where it looks bad and nothing could turn it off. ADR-0118 has three places: windows, frames and nameplates. That is too coarse.

A border is drawn on a **shell**, the frame DaylightUI puts behind another frame. DaylightUI does not note who asked for a shell. So a new place needs something the client itself can tell us.

## Decision

"Settings for" on the Borders page has three more places. Each has everything a place has: style, color, gems, metal, finish and glow. Each can also have Daylight Default.

| Place | What it is | How it is told |
| --- | --- | --- |
| Small icons | Icons and buttons, everywhere | The frame's size: the longest side is at most 56 units and at most 1.5 times the other. Never a unit's frame, as a raid cell can be that small |
| Other addons | What another AddOn draws in DaylightUI's look, or DaylightUI's skins put on it | `GetSourceLocation` names the file that made a frame. The frame, or one it lies on, comes from an AddOn folder that is not DaylightUI, its modules, the game or Lustre |
| Minimap | The box around the map with all in it, and what lies on the map | The game's `Minimap` lies in the frame, or the frame lies on the map or beside it in that box, as the drawer of AddOn buttons does |

- **Order.** A nameplate is always a nameplate. Then the first of these that has a border of its own decides: small icons, other addons, the minimap. After them, window or frame as before. So a small icon of another AddOn is a small icon.
- **Nothing changes until the player picks.** A new place that follows is skipped. Its shells stay what they were: a window, or a frame. The page shows "as windows" or "as frames" when those have a border of their own.
- **56 units.** At their usual sizes, DaylightUI's action buttons, bag items and buffs are well below it. 56 is also the largest size Mage's Table allows for its buttons. A button the player makes larger counts as a frame.
- **A size can change.** While small icons have a border of their own, a frame of ours on each shell hears of its size. It has the shell laid out again only when the answer changes. Aura buttons take no script, and buttons DaylightUI wants quiet get none.
- **Secret values.** A size that may not be read is never compared. The shell stays what it was, or counts as not small. The same holds for a secret source location.
- **No cost while unneeded.** No size, file or parent is asked for a place that follows, and no script is on any shell.

## No thickness per place

The thickness, 8 pixels by default, is most of what makes an icon look bad. We still do not change it by place, because it would leave a gap.

- The border's thickness is in the options of whoever makes the shell, or in DaylightUI's General setting.
- The contents are moved in by the maker, not by the shell. Mage's Table reads General's thickness and insets its icons by it. Others ask DaylightUI for the frame's thickness.
- A thinner shell alone would leave an empty ring between icon and border. A thicker one would cover the icon.
- Changing what General answers, only for some callers, would mean guessing who asks.

Some parts have a thickness of their own in DaylightUI: action buttons, buffs, and sections with a style of their own. Those work with Lustre.

## Consequences

- With Small icons on Daylight Default, icons lose the metal and keep the thickness.
- Guide Tandem and Lightning Bug count as other addons.
- A library's frame belongs to the AddOn whose copy of the library made it, which may not be the one that uses it.
- DaylightUI's shaped icons ask for the resting color without saying who they are. They get the color of small icons. Daylight Addon Skins asks the same way for some of its outlines, and gets it too.
- Their light is still a frame's, so with a style that glows, a shaped icon and a square one can differ. The caller does not say who it is, and a portrait with a glow of its own asks the same way.
- A box of another AddOn that is as small as an icon counts as an icon. Mage's Table's fly-out with a single spell is one; with two spells it is Other addons.
- DaylightUI's info panel is one box for the map, the meter and the data texts. "Minimap" covers the whole box.
- Without `GetSourceLocation` or `Minimap`, the page leaves that place out.

## Alternatives considered

- **A list of AddOn names.** It is wrong for every AddOn we do not know, and must be kept up.
- **Wrap DaylightUI's plugin call `API.Skin` to note who calls.** It does not say who calls either, misses DaylightUI's own skins, and would need a hook from login on for a place nobody may use.
- **One place for each AddOn.** The list would be long and change with what is installed. One place for all of them covers the complaint.
- **Turn heavy styles off on small icons for everybody.** It would change what players have now.
