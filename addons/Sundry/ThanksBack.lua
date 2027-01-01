-- The buff back (Thanks.lua): a secure button over the picture on the thank-you card. In your click the game itself
-- casts your class's buff on who buffed you, by their unit, so your target stays as it is.
-- It is fastened to the screen and not to the card, or the card would be locked in a fight too. It goes as a fight
-- begins, before the game locks it. What it casts is written in only in the click, and taken out after it: the unit of
-- a nameplate may be somebody else a moment later.
local _, ns = ...

if not ns.Thanks then
    return
end

local API, Thanks = ns.API, ns.Thanks
local helper = Thanks.helper
local Back = {}
Thanks.Back = Back

local RESULT = 3 -- seconds the game has to say what came of the click
-- Each class's lasting buff for others: its first rank, and that of the same buff for a whole group. Any rank gives the
-- name, and by its name the game casts your best one.
local BUFFS = {
    MAGE = { 1459, 23028 }, -- Arcane Intellect, Arcane Brilliance
    PRIEST = { 1243, 21562 }, -- Power Word: Fortitude, Prayer of Fortitude
    DRUID = { 1126, 21849 }, -- Mark of the Wild, Gift of the Wild
    PALADIN = { 19740, 25782 }, -- Blessing of Might, and the greater one
}
local WISDOM = { 19742, 25894 } -- Blessing of Wisdom, for those who only cast
local CASTERS = { MAGE = true, PRIEST = true, WARLOCK = true }

local NO_REACH = "The button did not reach who buffed you."

local key -- the secure button
local offer -- what it is for: { person, name }
local press -- the click whose answer we wait for: { person, name, sent, failed }

local function myClass()
    local _, class = UnitClass("player")
    return ns.IsText(class) and class or nil
end

local function nameOf(id)
    local name = C_Spell.GetSpellName(id)
    return ns.IsText(name) and name or nil
end

local function iconOf(id)
    local icon = C_Spell.GetSpellTexture(id)
    return ns.IsNumber(icon) and icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

--- Whether your class has such a buff at all.
function Back.HasOne()
    return BUFFS[myClass() or ""] ~= nil
end

--- The buff on the example card: yours, or a mage's.
function Back.Example()
    local first = (BUFFS[myClass() or ""] or BUFFS.MAGE)[1]
    return { name = nameOf(first) or "A buff", icon = iconOf(first) }
end

local function isKnown(id, name)
    return Thanks.Yes(C_SpellBook.IsSpellKnown(id)) or Thanks.Yes((C_SpellBook.FindSpellBookSlotForSpell(name)))
end

-- True only when we can see that this unit has neither form of the buff. The game gives an error for a unit whose buffs
-- it keeps from AddOns: one report, and then no more tries.
local function lacks(unit, buff)
    if Thanks.Hidden() then
        return false
    end
    for _, id in ipairs(buff) do
        local name = nameOf(id)
        if name then
            local ok, aura = ns.Try(C_UnitAuras.GetAuraDataBySpellName, unit, name, "HELPFUL")
            if not ok then
                Thanks.PutAside("buff", "The game does not let an AddOn see which buffs they have.")
            end
            if not ok or issecretvalue(aura) or aura ~= nil then
                return false
            end
        end
    end
    return true
end

-- What you could give this person now: { name, icon }, or nil.
local function gift(person)
    local class = myClass()
    local buff = class == "PALADIN" and CASTERS[person.class or ""] and WISDOM or BUFFS[class or ""]
    local name = buff and nameOf(buff[1])
    if not name or not isKnown(buff[1], name) then
        return nil
    end
    local unit = Thanks.UnitOf(person)
    if
        not unit
        or not Thanks.Yes(UnitCanAssist("player", unit))
        or Thanks.Yes(UnitIsDeadOrGhost(unit))
        or not lacks(unit, buff)
    then
        return nil
    end
    return { name = name, icon = iconOf(buff[1]) }
end

local function finish(words, done)
    local mine = press
    press = nil
    Back.ear.Close()
    Thanks.Answered("buff", done ~= nil, NO_REACH)
    if done then
        mine.person.buffed = true
    end
    Thanks.Card.Say(mine.person, words, done) -- draws the card again, and with it the button
end

Back.ear = Thanks.Ear(function(event, _, ...)
    if not press then
        return
    end
    local spell = select(event == "UNIT_SPELLCAST_SENT" and 3 or 2, ...)
    local hidden = issecretvalue(spell)
    if not hidden and not (ns.IsNumber(spell) and nameOf(spell) == press.name) then
        return -- another spell of yours
    elseif event == "UNIT_SPELLCAST_SENT" then
        local to, name = ..., press.person.name
        press.wrong = ns.IsText(to) and to ~= name and string.sub(to, 1, #name + 1) ~= name .. "-"
    elseif event ~= "UNIT_SPELLCAST_SUCCEEDED" then
        press.failed = true
    elseif press.wrong then
        Thanks.PutAside("buff", "The game cast it on somebody else.")
        finish("It went to somebody else.", false)
    else
        finish("You buffed them back.", true)
    end
end)

-- In the click, before the game acts.
local function before(self)
    if InCombatLockdown() then
        return
    end
    self:SetAttribute("type", nil)
    local unit = offer and not press and Thanks.UnitOf(offer.person)
    if not unit then
        return
    end
    local mine = { person = offer.person, name = offer.name }
    press = mine
    Back.ear.Open(
        "UNIT_SPELLCAST_SENT",
        "UNIT_SPELLCAST_SUCCEEDED",
        "UNIT_SPELLCAST_FAILED",
        "UNIT_SPELLCAST_FAILED_QUIET",
        "UNIT_SPELLCAST_INTERRUPTED"
    )
    self:SetAttribute("spell", mine.name)
    self:SetAttribute("unit", unit)
    self:SetAttribute("type", "spell")
    helper.After(RESULT, function()
        if press == mine then
            if mine.failed then
                finish("The game refused the buff.", false)
            else
                finish("Nothing was cast.")
            end
        end
    end)
end

-- After it: the button forgets whom it was for.
local function after(self)
    if InCombatLockdown() then
        return
    end
    for _, name in ipairs({ "type", "spell", "unit" }) do
        self:SetAttribute(name, nil)
    end
    if offer and not press then
        Thanks.Card.Say(offer.person, "They are out of sight.")
    end
end

local function build()
    key = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    key:Hide()
    key:SetSize(Thanks.Card.BACK, Thanks.Card.BACK)
    key:SetFrameStrata("DIALOG") -- one above the card's
    key:RegisterForClicks("LeftButtonUp")
    key:SetAttribute("useOnKeyDown", false) -- else a setting of the player's may ignore the click
    key:SetScript("PreClick", helper.Guard(before))
    key:SetScript("PostClick", helper.Guard(after))
    key:SetScript(
        "OnEnter",
        helper.Guard(function(self)
            if offer then
                local title, text = API.Colors().TITLE, API.Colors().TEXT
                key.light:Show()
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText("Buff them back", title[1], title[2], title[3])
                GameTooltip:AddLine(offer.name .. " on " .. offer.person.name, text[1], text[2], text[3])
                GameTooltip:Show()
            end
        end)
    )
    local function leave(self)
        if key.light then
            key.light:Hide()
        end
        if GameTooltip:IsOwned(self) then
            GameTooltip:Hide()
        end
    end
    key:SetScript("OnLeave", leave)
    key:SetScript("OnHide", leave)
end

--- Puts the button over its picture on the card when there is something to give back. Gives { name, icon }, or nil.
function Back.Offer(person, card)
    local wanted = Thanks.Has("buff") and not person.buffed and not InCombatLockdown()
    local give = wanted and not person.sample and gift(person)
    local x, y = card:GetCenter()
    if not give or not x then
        Back.Hide()
        -- On an example only the picture.
        return wanted and person.sample and Back.HasOne() and Back.Example() or nil
    end
    -- A button that shows already is not hidden meanwhile: the card is drawn again when the game answers a whisper, and
    -- a press on the button at that moment would be lost.
    if not key then
        build()
    end
    key.light = card.backLight
    -- The card's own scale, so that its places count for the button too.
    key:SetScale(card:GetEffectiveScale() / UIParent:GetEffectiveScale())
    key:ClearAllPoints()
    key:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + Thanks.Card.WIDE / 2 - Thanks.Card.PAD - Thanks.Card.BACK / 2, y)
    key:Show()
    offer = { person = person, name = give.name }
    return give
end

--- Takes the button away. In a fight it is away already.
function Back.Hide()
    offer = nil
    if key and key:IsShown() and not InCombatLockdown() then
        key:Hide()
    end
end

--- The helper stops: no answer counts any more.
function Back.Stop()
    press = nil
    Back.ear.Close()
    Back.Hide()
end

--- The game wrote a red message while we wait for an answer.
function Back.Refused()
    if press then
        press.failed = true
    end
end

--- The game kept an action of ours from us.
function Back.Blocked()
    if press then
        Thanks.PutAside("buff", "The game blocked the button.")
        finish("The game blocked the button.", false)
    end
end
