# ADR-0017: Testing and verification: static gates, headless tests, in-game checklists

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Agent, within the owner's brief (reversible)
- **Related:** ADR-0010, ADR-0011, ADR-0018, [research 13](../research/13-monorepo-and-release-tooling.md), [research 14](../research/14-agentic-development-setup.md)

## Context

The game client cannot run in CI, and agents cannot launch it (the sandbox blocks launching apps). Rendering, taint and real secret-value behaviour only exist inside the client. Logic, the AddOn lifecycle, events, timers and the combat queue can be tested outside it with stubs. Research 13 and 14 found that LuaJIT and luacheck both accept Lua 5.2+ syntax that WoW rejects (`goto`, `//`, `1LL`), so a real Lua 5.1 parser is needed.

## Decision

**Static gates (every commit and CI):**

- luacheck (`std = "lua51"` plus WoW globals), StyLua (`syntax = "Lua51"`), and a real Lua 5.1 parse with `luac5.1 -p` (or `lua5.1`), not LuaJIT.
- A forbidden-API check: no `loadstring`, `RunScript`, `setfenv` or writes to Blizzard globals outside a reviewed allowlist (ADR-0008, ADR-0016).
- `.toc` checks (ADR-0011).
- LuaLS `--check` with Ketho's WoW annotations plus our `types/`, non-blocking at first (the annotations predate Forever).

**Headless tests:** specs under `tests/<AddOn>/`, against our own small WoW stubs (`tests/stubs/`), with WoW calls kept behind thin adapter modules so logic stays testable. They cover the settings, the looks put on and taken off, the combat queue, the guides and Lightning Bug's grouping and caps.

**In game (the owner):**

- `docs/agents/in-game-smoke.md` lists a short checklist per feature; a feature counts as done only when its checklist passes.
- Agents read results back from Lightning Bug's SavedVariables and `Logs/FrameXML.log` after a `/reload`, without ever printing the account name in the path.

## Consequences

- Agents can verify logic and syntax on their own; visual and combat behaviour always needs a human session in game.
- The stubs must stay small and honest: they model what we rely on, nothing more.

## Alternatives considered

- **A full fake WoW client (like DaylightUI's harness):** large to build and still cannot model taint or rendering.
- **CheckThat toolkit:** promising; a one-day spike can replace our stubs if it proves better.
