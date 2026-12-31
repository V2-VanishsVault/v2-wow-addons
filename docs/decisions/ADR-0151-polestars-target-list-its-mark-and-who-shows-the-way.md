# ADR-0151: Polestar's target list and step mark in our look, and one switch for who shows the way

- **Status:** Accepted; sparks round the mark are added by [ADR-0173](ADR-0173-moving-sparks-round-the-current-step.md)
- **Date:** 2026-12-30
- **Decided by:** Owner (the target list gets the look; the mark must be easy to see; Shortest Path Forever stays only if it can be made clean); agent (how each is done, the choices of the mark and the default; reversible, open to the owner's veto)
- **Related:** adds to [ADR-0121](ADR-0121-tandem-polestar-and-the-quest-list-in-one-window.md) and [ADR-0123](ADR-0123-guide-tandem-one-guide-and-shortest-path-forever-apart.md); [ADR-0117](ADR-0117-errors-always-reach-the-error-handler.md), [ADR-0122](ADR-0122-tandem-locked-in-a-fight-and-alone-on-the-windows.md); [research note 39](../research/39-polestar-and-shortest-path.md)

## Context

The owner tried Guide Tandem with Polestar in the game. The rows with targets under the guide window did not look like the rest. The thin line on the current step was almost impossible to see. Shortest Path Forever beside Polestar felt clumsy, so the owner thought of taking our support for it out.

## Decision

- **The target list gets the look through Polestar's own Skin API**, hook `actionButton`, for the rows and the small mark that folds them. The rows are secure buttons, so we only color textures and add some: the ground of DaylightUI's buttons, the light line, a black rim and the accent under the mouse. Polestar's border stays, because it turns green when a mob is close. What the player set for these buttons in Polestar stays too.
- **The current step has a mark of ours, with a setting:** "Outline" (the default), "Filled row", "Wide bar" or "Polestar's own line". It stands inside DaylightUI's border. Its color is the player's own from Polestar, else the accent, mixed with white or black until its contrast with the window is at least 3 to 1. The fill is only as strong as the texts on it allow: at least 4.5 to 1 for the step, 3 to 1 for the small gray line under it.
- **It belongs to the look.** With "Match DaylightUI's look" off, all is as Polestar draws it.
- **Shortest Path Forever stays.** Polestar has a setting that makes one of the two guide and the other keep quiet. Our page shows it as "Who shows the way". Only the player's click writes it, and we save nothing. That is a guide's own setting written by us, which we allow here because the row says so, as the button in ADR-0124 does.
- **The page says why Polestar has no arrow** while Shortest Path Forever runs a journey of its own, and how to end it.
- **An adapter may add rows of its own to its card** (`guide.extras`), so the page still names no guide AddOn.

## Consequences

- Two hooks more in Polestar while a mark of ours is on: `GuideFrame.ShowMark`, and `SetAlpha` of each line that had the mark. Both names are internal to Polestar. If they go, Polestar's own line stays and the page says so.
- The outline is new for everyone who has the look on, without a question.
- The two switches for Shortest Path Forever and their saved values stay as they are.
- In a fight Shortest Path Forever still takes no new step. We cannot change that.
- The contrast is worked out against DaylightUI's window color. On a see-through window the world behind it can still be in the way.

## Alternatives considered

- **DaylightUI's whole window shell on each row:** the rows are 30 high with a gap of 2, so its border and shadow would lie over each other. Its background is also a frame of its own, which could end up over the text when Polestar raises a row.
- **Only make Polestar's line wider:** it is a setting of Polestar's, and the line would still begin under the border.
- **Send the steps to Shortest Path Forever ourselves:** Polestar does that already.
- **Take our support out:** the clumsy part is between the other two and would stay, and the other guides would lose the journey's look and place.
