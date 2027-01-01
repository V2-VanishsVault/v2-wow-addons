# Lustre: Combat Text

Status: designed on 2026-12-31. Build steps 1 to 5 are built with specs, and not yet seen in the game ("What is built" below). `Target.lua` waits for the probes. In the first release (owner's decision). The wish, after seeing Mik's Scrolling Battle Text for Forever: an icon at each number for what caused it, and new animations, above all for critical hits. Facts: [note 36](../research/36-combat-text.md). That AddOn gave ideas only.

Checked against Blizzard's source and docs, build 1.60.1.71427, and the installed DaylightUI 3.5.3. Each statement below is one of two kinds: **from source** (read there), or **to be seen in the game** (a probe or a test step says how).

## What is built

"On you", the animations, the lines and motions of our own, the guess of a spell, and the page. Where it differs from the design further down, this list is right:

- **The target does not show on the page yet.** Its rows, its half of the example and the menu for the two parts appear once `Target.lua` sets `ns.CombatTarget`. So the five motions cannot be judged in the game before that. Only the looks have rows and defaults. `target.on`, `target.misses`, `target.group`, `target.hideGame` and `target.held` come with `Target.lua`.
- **The example works while "On you" is off:** the painter then runs only while the page is in sight, and only on the lines of DaylightUI's example. Without that example the page shows lines of our own with made-up hits.
- **A spell that hits with weapon damage gets the sword.** DaylightUI passes on every school but that one. With DaylightUI's "School colors" off it passes on none: then hits by spells have no icon, and the page says so.
- **The animation plays for hits and heals only.** DaylightUI calls a lit-up spell critical as well.
- **The painter ignores every call while it starts.** DaylightUI then runs it on all lines there ever were, with what they said long ago.
- **The slash has no mask.** The stroke grows from its left end, which looks the same and needs one file less.
- **A spell whose text is not loaded counts as "may be this one".** So the school icon shows until the text is there, and each hit asks for it again.

## What the player sees

A page "Combat Text" in Lustre, with a live example. Two parts, each with its own switch, both off at first.

| Part | What it is | Who draws the numbers |
| --- | --- | --- |
| **On you** | DaylightUI's combat text around your character gets an icon on each line, and a new animation on critical hits and heals | DaylightUI. We add to its lines |
| **On your target** | A stream of our own, near the target, with the damage your target takes: number, icon, color of the school, new motions, and the same animations for critical hits | Lustre. Nobody else can: DaylightUI has no such lines, and the game's numbers take no icon |

The game's own numbers over enemies stay as they are. One switch hides them while our stream shows.

**What the icon says:**

| Line | Icon |
| --- | --- |
| A spell hits you | The school: fire, frost, nature, shadow, holy, arcane |
| A weapon hits you | A sword |
| You dodge, parry, block, absorb, resist | A shield |
| Heals, shields and power you get | A heal, shield or power icon |
| A buff, debuff or lit-up spell | That spell's own icon, if probe 5 allows it. Else none |
| Your target takes magic damage | The icon of the spell you cast, when only one can have done it. Else the school |
| Your target takes weapon damage | The ability you used at that moment. Else your weapon. With a pet out: a plain sword, because the hit may be the pet's |

**In a group** the target stream rests and the game's numbers show. The reason is under "Not doable".

## What the game gives

All from source.

| Call | Readable | May be shown, never read |
| --- | --- | --- |
| `UNIT_COMBAT(unit, action, flag, amount, school)` | `action` (`WOUND`, `HEAL`, `DODGE`, `MISS`...), `flag` (`CRITICAL`, `GLANCING`, `ABSORB`...), `school` (bits: 1 physical, 2 holy, 4 fire, 8 nature, 16 frost, 32 shadow, 64 arcane) | `amount`: always secret, in and out of a fight (`UnitDocumentation.lua:4171`) |
| `COMBAT_TEXT_UPDATE(type)` | The type: `SPELL_DAMAGE_CRIT`, `HEAL`... Only what happens to you | All that `C_CombatText.GetCurrentEventInfo()` returns |
| `UNIT_SPELLCAST_SUCCEEDED(unit, castGUID, spellID)` for `player` | `spellID`, unless that spell is flagged secret | The casts of others, while the game restricts them |
| `COMBAT_LOG_EVENT_UNFILTERED` | Nothing. Closed to AddOns | Nothing |
| `C_DamageMeter` | Totals for each spell, after the fight | In the fight |

What a secret amount can go through, as AddOn code: `BreakUpLargeNumbers`, `AbbreviateNumbers`, `C_StringUtil.TruncateWhenZero` (an empty text for zero), `C_StringUtil.WrapString`, `FontString:SetText` and `SetFormattedText`. `C_Spell.GetSpellTexture` and `Texture:SetTexture` take secrets too.

What follows from that: a number can be shown, colored, moved and scaled. It cannot be compared, added up or measured. So the size of a line can follow the flag, never the amount.

**CVars** (the game's stored settings):

| CVar | Does | Who writes it |
| --- | --- | --- |
| `enableFloatingCombatText` | Without it `COMBAT_TEXT_UPDATE` does not come | DaylightUI (`CombatText/Kinds.lua:16`, `Feed.lua:277`). We never do |
| `floatingCombatTextCombatDamage_v2` | The game's numbers over what you hit | The player, DaylightUI from a click (`DamageText.lua:38` and `:129`), and we, only for "Hide the game's numbers" |

`UNIT_COMBAT` hangs on neither, as far as the source shows: Blizzard's pet and player frames register it without asking a CVar. To be seen in the game (probe 1).

## How "On you" works

DaylightUI promises plugins a painter for its lines since API 1.19 (`API.md:328`, `:530` and `:566`). Lustre already needs 1.32.

```lua
handle = me.Paint("combattext", guard(function(line, parts, info) ... end)) -- no "owns": we claim nothing
API.Off(handle) -- off again
```

- `parts` are `text`, `tick`, `rule`, `flare`. `info` is `{ kind, crit, stream, school, warning }`, can be `nil` on the first call, and is one table used again for each line: read it, never keep it.
- The painter runs in the same call that shows the line (`Feed.lua:162`), and a second time when the school of a spell hit arrives (`Feed.lua:130`), within the same frame. A call without `school` is a new line. One with `school` only corrects icon and colors. It must not start the animation again.
- Lines are used again. So at each new line: take off what hung there, then hang the new.
- Skip when `info` is `nil`, when `info.warning` is set, and when `line:IsShown()` is false.
- The icon is a frame of ours, a child of the line's frame, so it moves and fades with the line. It stands at the free side of the text: the left edge, or the right edge when the text is aligned left (`parts.text:GetJustifyH()`).
- Its size comes from `parts.text:GetFont()` (the font's height), never from the width of the text, which is secret.
- How a line moves stays DaylightUI's: it sets place, alpha and text scale in every frame (`Lines.lua`, `step`). Its glow, underline and motion rows stay on its own page, and ours links there. Our effect plays over DaylightUI's crit light; at "Crit light" 0 only ours is left.
- DaylightUI's own preview and `/dui test` use the same lines, so the icons show there as well.

**Icons of buffs and lit-up spells** (only if probe 5 is good): our own frame registers `COMBAT_TEXT_UPDATE` while the part is on. For `SPELL_ACTIVE`, `SPELL_AURA_START` and `SPELL_AURA_START_HARMFUL` it does this, without reading the name:

```lua
local name = C_CombatText.GetCurrentEventInfo()
icon:SetTexture((C_Spell.GetSpellTexture(name))) -- secret in, secret out, shown only
```

The order of two frames on one event is not promised. So both sides leave a note with `GetTime()`, the painter its line and our frame the event, and whoever comes second sets the icon. `C_Spell.GetSpellTexture` may return nothing: test with `type(x) == "nil"`, which is allowed on a secret.

## How "On your target" works

### When it runs

`active` is true when the switch is on, and the player is alone (`IsInGroup()` false) or has picked "Always". It is worked out at login, on `GROUP_ROSTER_UPDATE` and on a change of a setting. In a fight the change waits for `PLAYER_REGEN_ENABLED`, so that the two kinds of numbers swap once, and never in the middle.

While active, and only then, one frame has:

```lua
events:RegisterUnitEvent("UNIT_COMBAT", "target")
events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
events:RegisterEvent("START_AUTOREPEAT_SPELL")
events:RegisterEvent("STOP_AUTOREPEAT_SPELL")
```

A hit counts only when `UnitCanAttack("player", "target")` is true. So healing and friendly targets make no line.

### From an event to a line

| `action` and `flag` | Text |
| --- | --- |
| `WOUND`, no flag, `CRITICAL`, `CRUSHING`, `GLANCING` | The number, as DaylightUI's "Combat text numbers" says: `BreakUpLargeNumbers(amount)` or `AbbreviateNumbers(amount)` |
| `WOUND` with `ABSORB`, `BLOCK`, `RESIST` or `BLOCK_REDUCED` | `fs:SetFormattedText("%s%s", C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(amount), "", " "), word)`: "120 Resist", or only "Resist" when it was all |
| `MISS`, `DODGE`, `PARRY`, `BLOCK`, `RESIST`, `ABSORB`, `IMMUNE`, `EVADE`, `DEFLECT`, `REFLECT` | The game's own word, `_G[action]`, already in the player's language |
| `HEAL`, `ENERGIZE`, anything else | No line |

`flag == "CRITICAL"` makes it a critical hit. `GLANCING` is drawn at 0.8 of the size. `amount` goes into these calls and nowhere else: not into a table, a key, a comparison or `..`. Check `action`, `flag` and `school` with `issecretvalue` once for each event; when one is secret, show the number without an icon, in white.

### Which spell it was

`Guess.lua` is plain Lua without frames, so specs can cover it all. It keeps the last 12 casts in tables that are used again: icon, schools, time.

1. **A cast comes.** Drop it when `spellID` is secret or `C_Spell.IsSpellHarmful(spellID)` is false. The icon is `C_Spell.GetSpellTexture(spellID)`.
2. **Its schools.** The game has no call for a spell's school. But the spell's own text names it. For each school bit, look for `C_Spell.GetSchoolString(bit)` in `C_Spell.GetSpellDescription(spellID)` with `string.find(text, word, 1, true)`. Keep the answer for each `spellID`. An empty text is not loaded yet: do not keep it, call `C_Spell.RequestLoadSpellData`, and ask again at the next hit or cast.
3. **A magic hit comes.** Take all casts of the last 30 seconds that share a school with it. All have the same icon: that is the icon. Different icons: when exactly one was cast at this very `GetTime()`, that one. Else the icon of the school.
4. **A weapon hit comes.** A harmful cast at this very `GetTime()` whose text names no school: its icon. Else, with `UnitExists("pet")`, the plain sword. Else the weapon: `GetInventoryItemTexture("player", 16)`, or slot 18 while an auto-repeat shot runs and something is in that slot.
5. **The cast may come after its hit** in one frame. So when a cast comes, the lines made at the same `GetTime()` ask again. No timer is needed.

Why 30 seconds and not two: a tick of a spell over time must not take the icon of another spell in flight. This way a mage who casts only Frostbolt always sees Frostbolt. A warlock with Corruption and Shadow Bolt sees the school icon, which is true. Casts are not forgotten on a new target, for the same reason.

Step 2 is used only in languages we tested: `enUS` and `enGB` at first. Elsewhere the school icon shows, because in some languages the words change their endings. In a group (with "Always") it is the school icon as well.

**It can still be wrong**, and the page says so: a weapon enchant, trinket or another player's spell of the same school as your only recent cast.

### The lines

- At most 10 at once, from a pool. One `OnUpdate`, only while a line lives. No table, function or string is made in it.
- The place is a frame of 180 by 28, moved with `me.RegisterMover(anchor, "combattext", "Combat Text: Target", { "CENTER", UIParent, "CENTER", 320, 60 }, { page = "Lustre.combattext" })`. It follows unlock mode, not the enemy. No mover while the part is off.
- Font: `API.FontFile(API.GetSetting("general", "damage.sctFont"))`, and `API.Font()` when that is "auto" or no file. Outline and shadow: DaylightUI's `sct.outline` and `sct.shadow`. So both kinds of text match, with one place to change them.
- Five motions, written by us: **Float** (up with a light sway), **Toss** (up, over, and down), **Arc** (curves away), **Curl** (a widening turn), **Still** (grows in place and fades). Three lanes side by side; a new line pushes an older one in its lane on by its height.
- A critical hit is larger, lands from 1.6 of its size with `FontString:SetTextScale` in 0.18 seconds, stays 20 percent longer and travels less.
- Without `API.MotionOn()` lines stand, stacked, and there are no effects.

### Hiding the game's numbers

Only with "Hide the game's numbers" on, and only while `active`:

1. Out of a fight, when `C_CVar.GetCVarBool("floatingCombatTextCombatDamage_v2")` is true: save `combatText.target.held = true`, then `C_CVar.SetCVar("floatingCombatTextCombatDamage_v2", "0")`. Was it off already, we hold nothing and later switch nothing on.
2. Put back `"1"` and clear `held` when `active` ends, when the switch or the part goes off, after an error of ours, and at `PLAYER_LOGOUT`. So the numbers are there when Lustre is switched off or removed.
3. At login with `held` still true the game closed without a logout: put it back first, then go on from the start.
4. `CVAR_UPDATE` with this name that is not ours means that the player changed it elsewhere. That choice stays: clear `held` and our switch.

Damage of pets has CVars of its own. We leave it.

## The animations for critical hits

One file for both parts: `ns.CombatEffects.Play(host, text, size, style, school)` and `.Stop(host)`. Textures of ours around the text, moved by the game's animation groups, so no code runs in each frame. **No new art:** all are files Lustre ships, so the texture budget stays.

| Id | Name | What one sees | Files in `Textures/` |
| --- | --- | --- | --- |
| `school` | By school | Each school its own: fire embers, frost shards, nature ripple, shadow swirl, holy burst, arcane runes, weapon slash | Those below, `cursor/swirl`, `cursor/runes` |
| `burst` | Burst | A star and six rays fly out | `cursor/star`, `cursor/streak`, `cursor/glow` |
| `wave` | Shockwave | A ring spreads behind the number | `banners/ripple`, `cursor/ring-glow` |
| `embers` | Embers | Eight sparks rise and go out | `cursor/ember` |
| `shards` | Shards | Six facets break away | `cursor/facet`, `cursor/glint` |
| `slash` | Slash | A stroke of light runs through the number | `banners/stroke-thin`, `cursor/glint` |
| `none` | None | Only what DaylightUI does (On you), or the larger number (target) | |

- At most 10 textures in an effect, 0.7 seconds at most, one effect for each line.
- Each has a dark shade under it (`cursor/shade`), as the Cursor page has: light alone disappears on snow.
- By school needs the school, which arrives a moment later for a spell that hits you. So the effect starts at the next frame, from a one-shot `OnUpdate`, with what is known then. Heals get the holy burst in green. A hit without a school gets the slash.

## The page

`Lustre.combattext`, label "Combat Text", description: "Icons and new animations for the numbers of a fight, on you and on your target. All of it is off until you switch it on."

The example, always in sight, shows both parts. Left: DaylightUI's own sample (`ns.DUI.CombatText.Sample`, an internal, type-checked and called through `ns.Try`), on which our painter works by itself. Right: our lines with made-up hits. Without the internal only the right half shows. It plays only while seen.

Settings are saved under `combatText` in Lustre's settings. Keys and ids stay once shipped.

| Key | Default | Row | Words under it |
| --- | --- | --- | --- |
| `place` | `"target"` | Dropdown "Set up": On you, On your target | |
| `you.on` | `false` | Icons and animations on you | Adds to DaylightUI's combat text around your character |
| `you.icons` | `true` | Icons | The school of a spell, a sword for weapons, a shield for what you avoid |
| `you.iconSize` | `1` | Icon size, 0.6 to 2 | Next to the size of the text |
| `you.crit` | `"school"` | Critical hits: tiles of the table above | Plays over DaylightUI's own crit style |
| `target.on` | `false` | Show the damage on your target | A stream of numbers with icons. Move it in unlock mode |
| `target.icon` | `"spell"` | Icon: Spell or school, School only, None | The game does not say which spell a number came from. Lustre shows your spell when only one fits, else its school. An enchant or a trinket can be mistaken for it |
| `target.iconSize` | `1` | Icon size, 0.6 to 2 | |
| `target.motion` | `"float"` | Motion: Float, Toss, Arc, Curl, Still | |
| `target.crit` | `"school"` | Critical hits: the same tiles | |
| `target.size` | `24` | Text size, 12 to 50 px | |
| `target.critSize` | `1.5` | Size of critical hits, 1 to 2.5 | |
| `target.life` | `1.4` | Time on screen, 0.6 to 4 seconds | |
| `target.travel` | `140` | Travel distance, 0 to 400 px | |
| `target.colors` | `true` | Color by school | White when off |
| `target.misses` | `true` | Misses, dodges and parries | |
| `target.group` | `"alone"` | In a group: Rest, Always | The game does not say who dealt a hit. "Always" shows the damage of everyone on your target |
| `target.hideGame` | `false` | Hide the game's numbers | Only while these show. In a group, and when you log out, the game's numbers come back |
| `target.held` | `false` | No row | Ours: we switched the game's numbers off |

Lines on the page when something stands in the way, each with a button:

- "DaylightUI's combat text is off, so there is nothing to add to." Button: turn it on (`me.SetSetting("general", "sct.enabled", true)`), from the click only.
- "You are in a group, so the numbers on your target rest."
- Links: DaylightUI's Combat text page (`API.OpenOptions("combattext")`) and Damage numbers page (`API.OpenOptions("damage")`).

`ns.ResetCombatText` puts back all of `combatText`, and the game's numbers first.

## Not doable

| Wish | Why |
| --- | --- |
| Icons or new animations on the game's numbers over enemies | The game draws them itself. An AddOn reaches only their font, size and spread |
| The certain spell of each number | The combat log is closed, and `UNIT_COMBAT` names no spell. We work it out, and show the school when more than one fits |
| Only your own damage, in a group | `UNIT_COMBAT` does not say who dealt a hit. So the stream rests in a group. The game's own numbers are the only ones that know |
| The name or icon of the enemy's spell that hits you | Casts of others are secret while the game restricts them, and a hit names no spell |
| Adding up several hits, hiding small ones, larger text for larger hits | The amount is secret: no sum, no comparison |
| Main hand or off hand | The event does not say. The icon is the main hand's |
| New motions for DaylightUI's lines | It places them in every frame. We would have to replace its combat text as a whole (`me.StandIn("combattext")`), a second system for the same numbers |

**Left out of the first release, though possible:** numbers on other enemies than the target (`UNIT_COMBAT` for nameplates), lines that follow the nameplate, and healing you do. The last makes sense in groups, where nobody can tell whose heal it was.

## Risks

- **Secrets.** One slip with `amount` is an error on every hit. All use of it is in one function of `Target.lua`, and a spec feeds it the stub's secret value.
- **Secret places.** What is anchored to a text with a secret number gets a secret place. So we never ask such a frame for width, height or points.
- **Taint** (AddOn code making the game's own code untrusted): we hook nothing and touch no frame of the game. No frame of ours is protected, so all may be made, moved and hidden in a fight.
- **The CVar stays off** if the game crashes and Lustre is removed before the next login. The switch for it is then in DaylightUI under Damage numbers, and in the game's own combat options. The store text says so.
- **Cost.** The painter runs on each line of a fight: one table read, one texture, no new table after the pool is warm. Target: under 0.1 ms in a frame with ten lines. Both parts off: no event, no painter, no frame.
- **DaylightUI changes.** "On you" uses promised calls only. The one internal is the sample in the example, and it may fail without harm.
- **Errors.** All of it runs through `ns.Guard("combatTextError", stop)`. `stop` takes off painter, events and lines, and puts the game's numbers back.

## Probes

Built, for all plans together: the test AddOn `tools/probe/LustreProbe/` asks these six questions in its window, with a button each. What each answer means for this plan is in [its README](../../tools/probe/README.md). The lines and commands below are the first draft and show which calls are asked. Leave groups first, and use easy hostile mobs.

```lua
local f = CreateFrame("Frame")
local CVAR = "floatingCombatTextCombatDamage_v2"
local WORDS = { 2, 4, 8, 16, 32, 64 }
local function hid(v) return issecretvalue(v) and "SECRET" or tostring(v) end
local fs = UIParent:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
fs:SetPoint("CENTER", 300, 0)
local icon = UIParent:CreateTexture(nil, "OVERLAY")
icon:SetSize(28, 28)
icon:SetPoint("RIGHT", fs, "LEFT", -4, 0) -- hangs from a secret text, on purpose
f:RegisterUnitEvent("UNIT_COMBAT", "target")
f:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
f:RegisterEvent("COMBAT_TEXT_UPDATE")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function(_, event, a, b, c, d, e)
    local at = string.format("%.3f", GetTime())
    if event == "UNIT_COMBAT" then
        print(at, "HIT", hid(b), hid(c), "school", hid(e), "amount", issecretvalue(d) and "secret" or "plain")
        fs:SetFormattedText("%s%s", C_StringUtil.WrapString(C_StringUtil.TruncateWhenZero(d), "", " "), hid(c))
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if issecretvalue(c) then return print(at, "CAST secret") end
        local text, found = C_Spell.GetSpellDescription(c) or "", ""
        for _, bit in ipairs(WORDS) do
            local word = C_Spell.GetSchoolString(bit)
            if string.find(text, word, 1, true) then found = found .. word .. " " end
        end
        print(at, "CAST", c, C_Spell.GetSpellName(c), "harmful", tostring(C_Spell.IsSpellHarmful(c)),
            "schools:", found, "text", #text)
        icon:SetTexture((C_Spell.GetSpellTexture(c)))
    elseif event == "PLAYER_LOGOUT" then
        C_CVar.SetCVar(CVAR, "1")
    elseif a == "SPELL_ACTIVE" or a == "SPELL_AURA_START" or a == "SPELL_AURA_START_HARMFUL" then
        local name = C_CombatText.GetCurrentEventInfo()
        local file = C_Spell.GetSpellTexture(name)
        print(at, a, "icon", type(file) == "nil" and "none" or hid(file))
        icon:SetTexture(file)
    end
end)
SLASH_LUSTREPROBE1 = "/lprobe"
SlashCmdList.LUSTREPROBE = function(word)
    if word == "off" or word == "on" then
        print("set:", tostring(C_CVar.SetCVar(CVAR, word == "on" and "1" or "0")))
    end
    print(CVAR, tostring(C_CVar.GetCVar(CVAR)))
    for slot = 16, 18 do print("slot", slot, tostring(GetInventoryItemTexture("player", slot))) end
end
```

| No. | Question | How | What each answer means |
| --- | --- | --- | --- |
| 1 | Does `UNIT_COMBAT` come for every hit on the target? | Hit a mob with the weapon, a spell, and a spell over time. Count the game's numbers and the `HIT` lines. Once more with `enableFloatingCombatText` at 0 | Same count, plain action, flag and school: build as designed. Ticks missing: the page says so. None at all: "On your target" falls away, "On you" still ships |
| 2 | When does the hit come after the cast? | Compare the times of `CAST` and `HIT`: an instant spell, one that flies, a weapon ability | The same time for instant spells: rules 3 to 5 stay. Later by a few hundredths: "this very moment" becomes up to 0.05 seconds, and lines ask again that long |
| 3 | Does the spell's text name its school? | Cast each damage spell once, read `schools:` | One school each, and none for weapon abilities: default "Spell or school". Wrong or empty for more than one in ten: the default becomes "School only" |
| 4 | Does the CVar hide the game's numbers alone and at once, and does it last? | `/lprobe off`, hit a mob, `/lprobe on`. Then `/lprobe off`, log out and in, `/lprobe`: the probe writes 1 at logout | Hidden at once, and the write at logout is kept: build the switch. Otherwise leave "Hide the game's numbers" out, and link to DaylightUI's Damage numbers page instead |
| 5 | Is there an icon for the secret name of a buff or a lit-up spell? | In the game's combat options switch on auras and reactives for text on you. Buff yourself; use a class with a reactive ability | The picture shows: build it. `none` or an error: these lines stay without icon |
| 6 | Can a picture hang from a secret number, and does a zero vanish? | Look at the large text right of the middle during a fight | Number with the icon left of it, and no "0" before "ABSORB": as designed. An error about anchors: the icon hangs from the line's frame at a fixed distance |

**How often the spell is right:** kill ten mobs with your normal spells, with the finished stream. Count the spell icons, and how many are wrong. At most one in twenty: keep the default. More: default "School only".

## Files

Shared files are touched by other features too: change only the lines named.

| File | What |
| --- | --- |
| `addons/Lustre/CombatText/Icons.lua` | New. The icon of a school, a kind and the weapon; school colors from the V2 palette |
| `addons/Lustre/CombatText/Effects.lua` | New. The animations for critical hits |
| `addons/Lustre/CombatText/Painter.lua` | New. On you: DaylightUI's lines |
| `addons/Lustre/CombatText/Guess.lua` | New. Which spell it was. No frames |
| `addons/Lustre/CombatText/Lines.lua` | New. The pool and the five motions |
| `addons/Lustre/CombatText/Target.lua` | New. Events, alone or in a group, the mover, the game's numbers |
| `addons/Lustre/CombatText/Page.lua` | New. The page and its example |
| `tests/Lustre/combattext_spec.lua`, `tests/Lustre/combattext_guess_spec.lua`, `tests/Lustre/combattext_page_spec.lua` | New |
| `tools/probe/LustreProbe/` | Built. The probe, shared with the other plans |
| `addons/Lustre/Core/Plugin.lua` | **Shared.** `combatTextDefaults`, one line in `DEFAULTS`, one page |
| `addons/Lustre/Lustre.toc` | **Shared.** Six lines after `Festive\Page.lua`, a seventh for `Target.lua` |
| `tests/stubs/daylightui.lua`, `tests/stubs/wow.lua` | **Shared.** What the specs need and the stubs lack: lines for `"combattext"`, the `C_Spell` and `C_StringUtil` calls above, `SetTextScale` |
| `addons/Lustre/CLAUDE.md`, root `CLAUDE.md`, `tools/overview/`, `docs/agents/` test run, `docs/plan/PLAN.md`, `docs/plan/lustre.md`, an ADR | **Shared.** Words, after the build |

The school and kind icons are the game's own icon files, by path. Test step 2 checks that each exists.

## Build steps

Steps 1 to 5 are done.

1. `Icons.lua` and `Effects.lua`, with their specs.
2. `Painter.lua`: On you, without the icons of buffs.
3. `Lines.lua`, fed with made-up hits.
4. The page with its example, the settings and the reset. From here on the looks can be judged in the game, without a fight.
5. `Guess.lua` with its specs.
6. The probe. The owner runs it. All six questions in one evening.
7. `Target.lua`: events, group, mover. Then hiding the game's numbers, if probe 4 allows it. Then the icons of buffs, if probe 5 does.
8. The ADR, the words of the Overview and store pages, the test run, `bun run check`.

Steps 1 to 6 need no answer from the game. If the release must go out before step 7 is seen in the game, "On you" ships alone, and "On your target" is left off the page.

## Specs

- **Off means off:** with both switches off there is no painter, event, frame, timer or CVar write. Switching off undoes each.
- **Painter:** a new line gets its icon; the second call with a school changes it and does not start the effect again; a line used again carries nothing over; warnings, hidden lines and `info == nil` are skipped.
- **Secrets:** each action and flag with a secret amount runs without an error. A secret action, flag, school or `spellID` gives a line without icon, or no cast.
- **Guess:** one spell; two spells of a school; one of them at this very moment; a hit before its cast; a spell 31 seconds old; two ranks with one icon; a helpful spell; a weapon hit with and without a pet; a text not loaded yet; another language; "Always" in a group.
- **Lines:** never more than 10; the `OnUpdate` is gone after the last; each motion starts at its place and has no jump; without motion nothing moves.
- **Group:** joining in a fight changes nothing until it ends.
- **The game's numbers:** held only when they were on; put back at the end, after an error, on reset and at logout; a change by the player wins; a hold left from a crash is put back first.
- **Page:** each row has its default; the reset covers all keys; each id of a motion and an effect has its tile; every texture named in `Effects.lua` is there.

## Test steps in the game

1. Open Lustre, Combat Text. The example plays. Try each motion and each animation, on a dark place and on snow.
2. Switch on "Icons and animations on you". Run `/dui test`: each line has an icon, none is a green square or a question mark.
3. Let an easy hostile mob hit you, one that casts if you can. Weapon hits have the sword, spells their school. Wait for a critical hit: the animation plays once.
4. Switch on "Show the damage on your target". Kill five easy mobs with one spell. Each hit has a line with that spell's icon, and the numbers are those of the game.
5. Use two spells of one school, one of them over time. When it is not clear you see the school, not the wrong spell.
6. Use weapon abilities and plain swings. If you have a pet, once with it.
7. Switch on "Hide the game's numbers". Hit a mob: only ours show. Join a group out of a fight: the game's numbers are back, ours rest. Leave it: ours again.
8. Log out and in. Then switch Lustre off in the AddOn list: the game's numbers are there.
9. Move the stream in unlock mode, `/reload`, and it stays.
10. Fight three mobs at once for a minute. No stutter, and Lightning Bug has no report.
