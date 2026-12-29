# Test-only libraries

Three common World of Warcraft libraries. The real DaylightUI brings them along, so the fake one in `tests/stubs/daylightui.lua` loads them for the specs. No AddOn in this repository ships these copies. They are never packaged.

| Folder | Where it came from | License |
| --- | --- | --- |
| `LibStub/` | LibStub, as distributed with many AddOns ([WowAce](https://www.wowace.com/projects/libstub)) | Public domain, see `NOTICE.txt` |
| `CallbackHandler-1.0/` | CallbackHandler-1.0, by the Ace3 team ([WowAce](https://www.wowace.com/projects/callbackhandler)) | BSD-style, see `LICENSE.txt` |
| `LibSharedMedia-3.0/` | LibSharedMedia-3.0, by Elkano ([CurseForge](https://www.curseforge.com/wow/addons/libsharedmedia-3-0)) | LGPL-2.1, see `NOTICE.md` and `LICENSE.txt` |

The library files are unmodified. Do not edit or format them: replace one with a newer upstream copy instead. luacheck and StyLua skip this folder.
