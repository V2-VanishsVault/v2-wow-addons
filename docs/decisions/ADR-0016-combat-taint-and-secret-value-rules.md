# ADR-0016: Combat, taint and secret-value rules for all code

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Agent, within the owner's brief (reversible)
- **Related:** [ADR-0014](ADR-0014-lightning-bug-architecture.md), [research 01](../research/01-wow-forever-platform.md), [research 08](../research/08-wow-rendering-capabilities.md)

## Context

Two separate restriction systems apply on Forever:

- **Taint and combat lockdown** (old): code from AddOns is "tainted"; protected frames and 74 protected widget methods cannot be used by tainted code in combat. Writing into Blizzard's tables or replacing Blizzard functions spreads taint into Blizzard's own code, which then gets blocked.
- **Secret values** (Midnight-era, the "black box" in the owner's brief): combat data such as health, auras and cooldowns arrives as values an AddOn can display but not read. Comparing, doing arithmetic on, or using a secret as a table key raises an error. Health is always secret, and so is `UnitPower` for every unit (the player included) unless that power type is flagged never-secret; auras and cooldowns, and the `UNIT_AURA` event's payload, are secret under combat, encounter, Mythic+ and PvP restrictions; the combat log is closed to AddOns. Secrets also spread: secret text makes a FontString's measurements secret.

The brief's summary understates this: it is not only "during encounters".

## Decision

These rules apply to every line of code in the repository. Reviews and the `taint-auditor` agent check them.

### Taint

1. Post-hook Blizzard code only with `hooksecurefunc` and `HookScript`. Never replace a Blizzard function or method. Post-hooks on **global functions** are allowed. Post-hooks on a **frame's methods** (`hooksecurefunc(frame, "SetPoint", ...)`) are allowed only with a comment giving the reason and a passed in-game check; a source scan lists them for review.
2. Never write fields onto Blizzard frames or into Blizzard's shared tables (`UIPanelWindows`, `StaticPopupDialogs`, global font objects). Keep per-frame state in weak-keyed tables of our own.
3. Check `frame:IsForbidden()` before touching any frame we do not own.
4. Hide Blizzard art with `SetAlpha(0)` rather than `Hide()`; park whole frames out of combat only.

### Combat

5. Every layout, attribute or visibility change on a protected frame waits in a queue that runs at `PLAYER_REGEN_ENABLED`, or, for values under a restriction, when `ADDON_RESTRICTION_STATE_CHANGED` reports that the restriction has ended.
6. Never let a protected frame anchor to one of our non-protected frames.

### Secret values

7. Each AddOn checks for itself, before any other use of a value that may be secret. Lustre and Guide Tandem call `issecretvalue` where the value comes in. Lightning Bug has its own checks in `Capture.lua` ([ADR-0014](ADR-0014-lightning-bug-architecture.md)).
8. Never compare, do arithmetic on, concatenate or use as a table key any value returned by a combat API. Display it only through setters that accept secrets (`StatusBar:SetValue`, `FontString:SetText`, `Cooldown:SetCooldownFromDurationObject`, `SetAlphaFromBoolean`, `SetVertexColorFromBoolean`).
9. Never measure a part that may show a secret (string width, text height); check `IsAnchoringSecret` and `issecretvalue` first.

## Consequences

- Features that need logic on combat data (custom aura timers, "colour by cast", damage meters from the combat log) are not doable.
- When Blizzard tightens secrets again, every place that takes in a value of the game has to be looked at. A search for `issecretvalue` finds those that check already.

## Alternatives considered

- **One shared helper for secrets:** the first form of rule 7, with one place to fix. It ended with the move to this repository ([ADR-0133](ADR-0133-a-repository-of-their-own-for-the-three-addons.md)), because these three AddOns share no library.
