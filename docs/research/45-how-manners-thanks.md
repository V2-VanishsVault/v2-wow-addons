# How Manners thanks somebody who buffed you

Read on 2026-12-31 for Sundry's "Thanks for a buff" ([plan](../plan/helpers-addon.md)). Source: [Manners](https://github.com/fpsacha/Manners) by fpsacha, MIT, "Copyright (c) 2026 Sacha": `Favours.lua`, `ThankPress.lua`, `Ask.lua` and a part of `Phrases.lua`, read by an agent on the web. Not read: `Options/`, `Speech.lua`, `Queue.lua`. Nothing was copied, and nothing was tried in the game by us.

## What it offers

| Option | How it goes out |
| --- | --- |
| Emote at the giver, one or several at random | By itself |
| Whisper, with lines of the player's own and `{name}`, `{class}`, `{buff}` | By itself |
| Buff them back | A press on its card casts it |
| Ask before thanking | Holds the emote and the whisper back until a press |

No `/say` was found among its thanks. It uses `/say` to ask for a buff, and there always through a macro in the player's press. No comment in what was read says why.

## How it finds who it was

- `aura.sourceUnit` of the player's own aura, read at `UNIT_AURA`. Name, class and group are copied at once, because the units of nameplates are used again for others.
- **Its store page says that on Forever the game needs friendly nameplates to tell which stranger it was.**
- Without a source it watches `UNIT_SPELLCAST_SUCCEEDED` of the units in sight. One fitting cast within about a second names the giver; two name nobody.
- Secret values are never compared.

## Its limits

- Once in 300 seconds for a person, 1800 for a group member, 10 seconds between any two thanks.
- Nothing in a fight, in an instance, while stealthed, or while the game restricts chat (`C_ChatInfo.InChatMessagingLockdown`).
- A pause of 1 to 3 seconds before the thanks, so that it does not look like a machine.
