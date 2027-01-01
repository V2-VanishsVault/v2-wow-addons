# ADR-0190: LustreAPI: Info Bar items of other AddOns

- **Status:** Accepted
- **Date:** 2026-12-31
- **Decided by:** Owner (an SDK); agent (the design)
- **Related:** [the plan](../plan/info-bar-sdk.md), [API.md](../../addons/Lustre/API.md)

## Context

The owner wants other developers to offer items for the Info Bar.

## Decision

- **One public global, `LustreAPI`,** with a major and a minor version for each part. `tests/Lustre/infobar_api_v1.txt` lists what is promised, and a spec holds code, API.md and types to it.
- **Everything that comes in is checked and copied first.** An error stops that item alone, and Lightning Bug names its AddOn.
- **No frames of ours, no secure buttons** and no way to see or move the bars. An item never puts itself on a bar.
- **A saved id is `x__<folder>__<key>`** and never changes.
- **Open for the owner:** the shortest notice before a call goes away (180 days proposed), the license of the example, types and code blocks, and items from LibDataBroker. Until then they give no license to copy.

## Consequences

- `LustreAPI` is a new global in `.luacheckrc`.
- The example in `examples/` is never packaged.
