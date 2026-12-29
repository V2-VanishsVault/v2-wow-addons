# ADR-0028: Embed LibSharedMedia-3.0, CallbackHandler-1.0 and LibDataBroker-1.1 unmodified

- **Status:** Accepted
- **Date:** 2026-12-17
- **Decided by:** Owner (embed the three libraries unmodified); agent (where each lives and the license handling)
- **Related:** [ADR-0008](ADR-0008-actions-are-functions-and-named-commands.md), [ADR-0016](ADR-0016-combat-taint-and-secret-value-rules.md), [ADR-0021](ADR-0021-build-our-own-unless-noted.md), [ADR-0092](ADR-0092-use-common-community-libraries.md), [ADR-0100](ADR-0100-lightning-bug-gets-a-libdatabroker-data-source.md), [research 03](../research/03-daylightui-study.md), [research 16](../research/16-textures-gradients-animation.md)

## Context

ADR-0021 says we build our own solution for everything players run, unless an ADR notes an exception. LibStub is the only exception so far.

Three community libraries are conventions other AddOns expect:

- **LibSharedMedia-3.0 (LSM)** is the shared registry of textures, fonts, borders, backgrounds and sounds. Players pick a status bar texture or font in one AddOn from what every other AddOn registered. Without it, our textures are invisible to other AddOns, and theirs to us.
- **CallbackHandler-1.0** is the event helper LSM needs. LSM uses it to announce new media.
- **LibDataBroker-1.1 (LDB)** is the shared format for launchers and data feeds. Broker displays (minimap button bars, info bars) show any AddOn's LDB objects.

The owner asked for them to be embedded unmodified, and asked whether newer alternatives exist. None replaces them as the convention: other AddOns still read and write these three.

The three licenses differ, and ADR-0021's wording assumed MIT, BSD or public domain:

- CallbackHandler-1.0 ships a BSD-style `LICENSE.txt`.
- LSM states LGPL-2.1 in its file header and ships no license file.
- LDB states no license at all: no license file and no header.

LSM also calls `getfenv(0)` to find the global table. ADR-0008 and our forbidden-API scan ban `getfenv`.

## Decision

We will embed the three libraries unmodified, as exceptions to ADR-0021.

- **Where each lives here.**
  - LibStub, CallbackHandler-1.0 and LibDataBroker-1.1 are in `addons/!LightningBug/Libs/` and ship with Lightning Bug (ADR-0100). They load after `Capture.lua`, so an error in a library is caught like any other.
  - LibSharedMedia-3.0 is in `tests/vendor/`, with LibStub and CallbackHandler-1.0, for the fake DaylightUI of the specs. It does not ship. Lustre uses the copy that DaylightUI brings.
  - Each copy is byte for byte the upstream file. The LibStub and CallbackHandler copies bundled inside the LSM download are not used.
- **Licenses, as stated upstream.**
  - CallbackHandler-1.0: BSD-style, `LICENSE.txt` beside it.
  - LSM: LGPL-2.1, as its header says. LGPL section 1 asks for the license text with the code. `LICENSE.txt` beside it is the official text, downloaded on 2026-12-17 from <https://www.gnu.org/licenses/old-licenses/lgpl-2.1.txt> (26,419 bytes; SHA-256 `20e50fe7aae3e56378ebf0417d9de904f55a0e61e4df315333e632a4d3555d95`), as `NOTICE.md` records.
  - LDB: no license stated. We embed it anyway, by the owner's choice. `NOTICE.md` says so.
  - The package build lists every license and notice file under `Libs/` in the packaged `LICENSE`.
  - `docs/THIRD-PARTY.md` has a row for each.
- **`getfenv` stays banned in our code.** LSM's `getfenv(0)` is allowed only inside `Libs/`, which the linters, the Lua parse and the forbidden-API scan skip. ADR-0008 does not change.
- **A further library needs its own ADR** (ADR-0092).

## Consequences

- Our textures show up in other AddOns' pickers, and our data source in broker displays.
- A newer copy of LSM or CallbackHandler in another AddOn wins through LibStub. Our code must work with any version that keeps the public API.
- The repository carries three more licenses. LDB has none, so its legal status is unclear. A release is blocked until the owner is satisfied with that risk; THIRD-PARTY.md and the NOTICE file record it.

## Alternatives considered

- **Our own media registry and launcher format:** other AddOns would not see our media, and broker displays would not show our AddOns. The owner chose the conventions.
- **Newer alternatives:** none has replaced these three as what other AddOns read and write.
- **Patch out LSM's `getfenv(0)`:** the copy would no longer be unmodified, and a newer copy elsewhere would load anyway.
- **Leave LDB out until its author states a license:** the owner chose to embed it.
