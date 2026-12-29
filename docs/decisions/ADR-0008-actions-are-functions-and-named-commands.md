# ADR-0008: Actions are functions and named commands, never code strings

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner
- **Related:** [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md)

## Context

The owner asked whether a button could take an "action": a function, "or even raw Lua", that runs on a click.

In Lua terms:

- A **function value** (a closure) is the same as passing a function to `addEventListener` in JavaScript. It keeps access to its local variables, tooling can check it, and its errors point at real code.
- **Raw Lua** means a code string compiled at runtime with `loadstring`, the equivalent of `eval()`. It runs with the full rights of the AddOn that compiles it, errors only when clicked, and is invisible to luacheck and the language server. Worse, profiles are shared as import strings, so code strings in profiles become a way to ship code to other players. WeakAuras-style code boxes have been used to steal gold this way.
- The **trigger** is a script handler: `OnClick`, `OnEnter`, `OnValueChanged`. In WoW, a game "event" is something else (`RegisterEvent("PLAYER_LOGIN")`).
- Casting a spell, using an item or targeting cannot run from addon Lua at all. Those must be **secure actions**: attributes on a secure button, set out of combat.

## Decision

An action takes one of three forms, and nothing else:

1. **A callback (function).** Named after its trigger, for example `onClick`.
2. **A named command (data).** The name of a registered command plus its arguments. It is safe to store in settings and import strings, because it contains no code. An unknown command does nothing and logs one warning.
3. **A secure action (attributes).** Attributes on a secure button (`spell`, `item`, `macro`, `target`), checked when it is made, set out of combat, locked in combat.

No shipped code calls `loadstring`, `RunScript` or `setfenv`. CI fails if any appears outside a reviewed allowlist.

## Consequences

- Code gets real errors and tooling support.
- Settings and shared strings can never carry code to another player.
- The rule against code strings binds all three AddOns. None of them needs named commands or secure actions so far.
- An opt-in power-user snippet box (a restricted environment with an import warning) remains possible later; it needs its own ADR and is not planned.

## Alternatives considered

- **Raw Lua strings as first asked for:** rejected for the safety and debugging reasons above.
