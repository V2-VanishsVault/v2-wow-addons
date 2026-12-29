# ADR-0019: Sources policy: what agents and contributors may read and reuse

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Agent, applying the owner's rules (never copy another suite's code; ADR-0009) and the stated terms of third parties (reversible)
- **Related:** [ADR-0007](ADR-0007-license-everything-under-mit.md), [ADR-0009](ADR-0009-use-wowforeverguides-as-linked-guidance-with-a-local-cache.md), [ADR-0018](ADR-0018-own-forever-api-lookup-tool.md), [ADR-0092](ADR-0092-use-common-community-libraries.md) (widens the library rows)

## Context

The project learns from a lot of other people's work: other UI suites, Blizzard's UI source, community libraries and guides. Their terms differ, the repository is public and MIT-licensed (ADR-0007), and agents read source quickly and widely. ElvUI's own `AGENTS.md` forbids using its repository as input or reference for AI tools without permission.

## Decision

| Source | May agents read it? | May we reuse code or text? |
| --- | --- | --- |
| The owner's own earlier work (DaylightVault, StandardUI, StandardUI_Lab, `!BugVault`) | Yes | Yes |
| Blizzard's UI source and API docs (Gethe/wow-ui-source, pinned) | Yes, from `.cache/` | No: never committed (ADR-0018); patterns may be learned |
| DaylightUI, EllesmereUI (source-available, all rights reserved) | Yes, to learn | No |
| **ElvUI** | **No**: off-limits to agents, as its own terms require | No |
| BugGrabber, BugSack (all rights reserved) | Yes, to learn their public data format for coexistence | No |
| LibEditMode (custom license) | Yes | Only embedded unmodified, if ever adopted |
| MIT, BSD or public-domain libraries (LibStub, CallbackHandler, CheckThat) | Yes | Yes, with their license file kept beside them |
| wowforeverguides.com | Yes, from the local cache | No verbatim text (ADR-0009) |
| warcraft.wiki.gg and other community docs | Yes | Facts only, with a link; no copied text |

## Consequences

- `CLAUDE.md` carries this table in short form, and the review agents check new code against it.
- A fact that only ElvUI's source confirms must be found again elsewhere: in Blizzard's code, or in an AddOn we may read.

## Alternatives considered

- **Treat ElvUI like DaylightUI (learn-only):** contradicts ElvUI's stated terms for AI tools.
