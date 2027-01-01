-- The thank-you card (Thanks.lua): the portrait of who gave you a buff in a ring of the class color, the name, the
-- buff, a line that says what a click does or what went out, and a short sparkle. One card at a time; up to three wait.
-- The card itself is not protected, so it may go at any time. The button for the buff back is: it is a frame of its own
-- that lies over the picture of it here (ThanksBack.lua), and is never fastened to the card.
-- Its size is a setting. Below FULL the words would be too small to read, so the card then has two lines in place of
-- three, and a tooltip with all of it. It is never scaled: that is DaylightUI's, for its movers. They keep its middle
-- (or the corner the player picked) in its place when its width and height change.
local _, ns = ...

if not ns.Thanks then
    return
end

local API, me, Thanks = ns.API, ns.me, ns.Thanks
local helper = Thanks.helper
local Card = {}
Thanks.Card = Card

local KEY = "thanks"
local PLACE = { "CENTER", UIParent, "CENTER", 360, 140 }
-- At 100%. Card.Fit works out the rest.
local WIDE, HIGH, PAD = 322, 72, 12
local FACE, RING = 44, 62 -- the ring's hole is 0.72 of its picture
local ICON, BACK, GAP = 15, 34, 14 -- the buff you got, the one you can give back, and from the face to the words
local HEAD, BODY, SMALL = 15, 13, 12 -- how large DaylightUI's "head", "body" and "small" are
local LEAST, MOST, USUAL = 0.5, 1.25, 0.65
local FULL = 0.94 -- three lines from 95% on. A little less, because the steps of a slider add up to 0.9499...
local STAYS, AFTER = 8, 3 -- seconds: a card, and what is left of it at least after something went out
local WAITING = 3
local MEDIA = "Interface\\AddOns\\" .. ns.ADDON .. "\\Media\\"
-- The sparkle: where each star stands from the middle of the face, its size, and when it lights up.
local STARS = {
    { -20, 21, 28, 0 },
    { 23, 15, 36, 0.08 },
    { 11, -25, 24, 0.16 },
    { -26, -8, 20, 0.22 },
    { 2, 27, 20, 0.3 },
    { 30, -9, 18, 0.36 },
}

local card -- the frame, made when the helper starts for the first time
local fit -- the sizes of the parts now: { size, full, wide, high, pad, left, back, gap }
local now -- the person on the card. leaves = when it goes
local queue = {}
local leaving -- a token while the card fades out

local function paint(region, role)
    local c = API.Colors()[role]
    region:SetTextColor(c[1], c[2], c[3])
end

-- What went out, or what a click does. Under the mouse the hint comes back, as long as a click still does something.
local function speak(over)
    local said = not (over and now.clicks) and now.said or nil
    card.words:SetText(said or now.hint)
    paint(card.words, said and "TEXT" or "LABEL")
    -- Two lines: the second is the buff, until there is news or a click that does something.
    local words = fit.full or now.said ~= nil or (over and now.clicks) == true
    card.words:SetShown(words)
    card.buff:SetShown(fit.full or not words)
    card.icon:SetShown(fit.full or not (words or now.back))
end

-- The small card has no room for long words, so the mouse brings them all.
local function tell()
    if fit.full then
        return
    end
    local colors = API.Colors()
    local function add(text, role)
        local c = colors[role]
        GameTooltip:AddLine(text, c[1], c[2], c[3], true)
    end
    GameTooltip:SetOwner(card, "ANCHOR_TOP")
    GameTooltip:SetText(now.name, unpack(colors.TITLE))
    add(now.buff or "A buff", "VALUE")
    if now.said then
        add(now.said, "TEXT")
    end
    if now.hint ~= now.said then
        add(now.hint, "LABEL")
    end
    GameTooltip:Show()
end

local function hush()
    if GameTooltip:IsOwned(card) then
        GameTooltip:Hide()
    end
end

local function newStar(spec)
    local star = card:CreateTexture(nil, "OVERLAY", nil, 2)
    star:SetTexture(MEDIA .. "thanks-spark.png")
    star:SetBlendMode("ADD")
    star:SetAlpha(0)
    local run = star:CreateAnimationGroup()
    run:SetToFinalAlpha(true)
    local function add(kind, order, seconds, delay)
        local part = run:CreateAnimation(kind)
        part:SetOrder(order)
        part:SetDuration(seconds)
        part:SetStartDelay(delay)
        part:SetSmoothing("OUT")
        return part
    end
    local light, grow = add("Alpha", 1, 0.16, spec[4]), add("Scale", 1, 0.16, spec[4])
    light:SetFromAlpha(0)
    light:SetToAlpha(1)
    grow:SetScaleFrom(0.3, 0.3)
    grow:SetScaleTo(1, 1)
    local dim, turn = add("Alpha", 2, 0.4, 0), add("Rotation", 2, 0.4, 0)
    dim:SetFromAlpha(1)
    dim:SetToAlpha(0)
    turn:SetDegrees(45)
    star.run = run
    return star
end

local function sparkle()
    if API.MotionOn() then
        for _, star in ipairs(card.stars) do
            star.run:Stop()
            star.run:Play()
        end
    end
end

-- The size the player picked, 1 = 100%.
local function picked()
    local size = ns.Get("thanksSize")
    return ns.IsNumber(size) and math.max(LEAST, math.min(MOST, size)) or USUAL
end

local function between(low, value, high)
    return math.max(low, math.min(high, value))
end

--- Gives the card and its parts the size the player picked.
function Card.Fit()
    local size = picked()
    if not card or (fit and fit.size == size) then
        return
    end
    local function px(at100)
        return math.floor(at100 * size + 0.5)
    end
    fit = { size = size, full = size >= FULL, wide = px(WIDE), high = px(HIGH), pad = px(PAD) }
    fit.left = fit.pad + px(FACE) + px(GAP)
    fit.gap = math.max(5, px(8))
    fit.back = fit.full and px(BACK) or math.min(BACK, math.floor(fit.high * 0.56 + 0.5)) -- still easy to hit

    -- How large the letters are, and how far below the top each line starts.
    local name, line, words = HEAD * size, BODY * size, SMALL * size
    local first, second, third = 11 * size, 32 * size, 50 * size
    if not fit.full then
        name, line = between(12, 20 * size, HEAD), between(11, 18 * size, BODY)
        words = line
        first = (fit.high - 1.2 * (name + line) - 1) / 2 -- a line is about 1.2 times as high as its letters
        second = first + 1.2 * name + 1
        third = second
    end
    card.name:SetTextScale(name / HEAD)
    card.buff:SetTextScale(line / BODY)
    card.words:SetTextScale(words / SMALL)
    fit.lines = { [card.name] = first, [card.buff] = second, [card.words] = third }

    card:SetSize(fit.wide, fit.high)
    API.Skin(card, { window = true }) -- DaylightUI wants to be asked again after a new size
    card.face:SetSize(px(FACE), px(FACE))
    card.face:SetPoint("LEFT", card, "LEFT", fit.pad, 0)
    card.ring:SetSize(px(RING), px(RING))
    fit.icon = fit.full and px(ICON) or math.floor(line + 1.5)
    card.icon:SetSize(fit.icon, fit.icon)
    card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", fit.left, 1 - second)
    card.back:SetSize(fit.back, fit.back)
    card.back:SetPoint("RIGHT", card, "RIGHT", -fit.pad, 0)
    for i, star in ipairs(card.stars) do
        local x, y, wide = unpack(STARS[i], 1, 3)
        star:SetSize(wide * size, wide * size)
        star:SetPoint("CENTER", card.face, "CENTER", x * size, y * size)
    end
end

--- Where the picture of the buff back lies: how far right of the card's middle, and its size. Its height is the card's.
function Card.BackSpot()
    return fit.wide / 2 - fit.pad - fit.back / 2, fit.back
end

local function build()
    card = CreateFrame("Button", nil, UIParent)
    card:SetFrameStrata("HIGH")
    card:Hide()
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    API.Skin(card, { window = true }) -- before the texts: they take the font of a window from it

    card.shine = card:CreateTexture(nil, "ARTWORK", nil, -2) -- the class color, from the face into nothing
    card.shine:SetTexture("Interface\\Buttons\\WHITE8X8")
    card.shine:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -4)
    card.shine:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -4, 4)
    card.light = card:CreateTexture(nil, "ARTWORK", nil, -1)
    card.light:SetAllPoints(card.shine)
    card.light:SetColorTexture(1, 1, 1, 0.05)
    card.light:Hide()

    card.face = card:CreateTexture(nil, "ARTWORK")
    -- A portrait comes round from the game. The class icon and the question mark are square: their corners would stand
    -- out of the ring.
    local round = card:CreateMaskTexture()
    round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    round:SetAllPoints(card.face)
    card.face:AddMaskTexture(round)
    card.ring = card:CreateTexture(nil, "OVERLAY")
    card.ring:SetTexture(MEDIA .. "thanks-ring.png")
    card.ring:SetPoint("CENTER", card.face, "CENTER", 0, 0)

    local function line(size)
        local text = API.Text(card, size, "LEFT")
        text:SetWordWrap(false)
        return text
    end
    card.name = line("head")
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.buff = line("body")
    card.words = line("small")

    card.back = card:CreateTexture(nil, "ARTWORK", nil, 1)
    card.back:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.rim = card:CreateTexture(nil, "ARTWORK") -- a thin line around it, so that it looks like a button
    card.rim:SetPoint("TOPLEFT", card.back, "TOPLEFT", -1, 1)
    card.rim:SetPoint("BOTTOMRIGHT", card.back, "BOTTOMRIGHT", 1, -1)
    card.backLight = card:CreateTexture(nil, "OVERLAY")
    card.backLight:SetAllPoints(card.back)
    card.backLight:SetColorTexture(1, 1, 1, 0.2)
    card.backLight:Hide()

    card.stars = {}
    for i, spec in ipairs(STARS) do
        card.stars[i] = newStar(spec)
    end
    Card.Fit() -- before the mover, which takes the card's size

    card:SetScript(
        "OnClick",
        helper.Guard(function(_, button)
            if not now then
                return
            elseif button == "RightButton" then
                Card.Next()
            elseif now.sample then
                Card.Say(now, "An example. It sends nothing.")
            else
                Thanks.Emote(now)
            end
        end)
    )
    card:SetScript("OnEnter", function()
        API.Light(card.light, true)
        if now then
            speak(true)
            tell()
        end
    end)
    card:SetScript("OnLeave", function()
        API.Light(card.light, false)
        hush()
        if now then
            speak(false)
        end
    end)
    card:SetScript("OnHide", hush)
    local settings = { page = ns.ADDON .. "." .. helper.page, setting = helper.id }
    if me.RegisterMover(card, KEY, helper.name, PLACE, settings) ~= true then
        ns.Report(ns.TITLE .. ": DaylightUI did not take the mover of the thank-you card")
    end
    me.On("UnlockChanged", helper.Guard(Card.Preview))
    me.On("TestModeChanged", helper.Guard(Card.Preview))
    me.On(
        "FramePlaced",
        helper.Guard(function(moved)
            if moved == "plugin." .. ns.ADDON .. "." .. KEY then
                Card.Fill() -- the button goes with the card
            end
        end)
    )
end

--- Writes the words and the colors of the card again, in the size that is picked now.
function Card.Fill()
    Card.Fit()
    if not now then
        return
    end
    local r, g, b
    if now.class then
        r, g, b = API.ClassColor(now.class)
    else
        r, g, b = unpack(API.Colors().TITLE)
    end
    card.name:SetText(now.name)
    card.name:SetTextColor(r, g, b)
    card.ring:SetVertexColor(r, g, b)
    card.shine:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.28), CreateColor(r, g, b, 0))
    for _, star in ipairs(card.stars) do
        star:SetVertexColor((1 + r) / 2, (1 + g) / 2, (1 + b) / 2)
    end
    card.buff:SetText(now.buff or "A buff")
    paint(card.buff, "VALUE")
    card.icon:SetTexture(now.icon or "Interface\\Icons\\INV_Misc_QuestionMark")

    -- The buff back: a picture, and for a real person the button over it.
    local back = Thanks.Back.Offer(now, card)
    card.back:SetShown(back ~= nil)
    card.back:SetTexture(back and back.icon or nil)
    card.rim:SetShown(back ~= nil)
    card.rim:SetColorTexture(r, g, b, 0.9)
    now.back = back ~= nil
    local right = -fit.pad - (back and fit.back + fit.gap or 0)
    for text, top in pairs(fit.lines) do
        -- Before the buff stands its icon, but on a small card not beside the one you can give back.
        local icon = text == card.buff and (fit.full or not back)
        text:SetPoint("TOPLEFT", card, "TOPLEFT", fit.left + (icon and fit.icon + 5 or 0), -top)
        text:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, -top)
    end

    -- Without the emote a click does nothing, so it goes through to the game. The mouse still keeps the card there.
    local clicks = Thanks.Has("emote") and not now.thanked
    card:EnableMouse(true)
    card:SetMouseClickEnabled(clicks)
    now.clicks = clicks
    now.hint = clicks and Thanks.Emotion()[3] or back and "Click the icon to buff them back" or "Gave you this buff"
    speak(false) -- news first: also when the mouse is on the card
    if GameTooltip:IsOwned(card) then
        tell()
    end
end

local function face(person)
    local unit = person.sample and "player" or Thanks.UnitOf(person)
    if unit then
        card.face:SetTexCoord(0, 1, 0, 1)
        SetPortraitTexture(card.face, unit)
    elseif person.class then -- out of sight meanwhile
        card.face:SetAtlas("classicon-" .. string.lower(person.class))
    else
        card.face:SetTexCoord(0.08, 0.92, 0.08, 0.92) -- the atlas of the one before leaves its own
        card.face:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
end

-- Goes when its time is over, unless the mouse is on it.
local function watch(person)
    if person ~= now or person.stays then
        return
    end
    local left = person.leaves - GetTime()
    if left <= 0 and not card:IsMouseOver() then
        Card.Next()
    else
        helper.After(math.max(0.5, left), function()
            watch(person)
        end)
    end
end

local function show(person)
    now, leaving = person, nil
    person.leaves = GetTime() + STAYS
    face(person)
    card:SetAlpha(1)
    card:Show()
    Card.Fill()
    API.SlideIn(card, 36, 0, "NORMAL")
    sparkle()
    watch(person)
end

-- The next one who waits and may be shown.
local function nextOne()
    while queue[1] do
        local person = table.remove(queue, 1)
        if not Thanks.Quiet() then
            return person
        end
    end
end

--- This card goes, and the next one comes.
function Card.Next()
    local mine = {}
    now, leaving = nil, mine
    Thanks.Back.Hide()
    me.Tween(
        "thanksCard",
        1,
        0,
        "NORMAL",
        helper.Guard(function(alpha)
            if leaving == mine then
                card:SetAlpha(alpha)
            end
        end),
        helper.Guard(function()
            if leaving ~= mine then
                return
            end
            leaving = nil
            card:Hide()
            local person = nextOne()
            if person then
                show(person)
            else
                Card.Preview()
            end
        end)
    )
end

--- Somebody gave you a buff. A real card takes the place of an example.
function Card.Show(person)
    if leaving or (now and not now.sample) then
        if #queue < WAITING then
            queue[#queue + 1] = person
        end
    else
        show(person)
    end
end

--- What became of it, while this person is on the card, or when the card comes. glad = with a sparkle.
function Card.Say(person, words, glad)
    person.said = words
    if person ~= now then
        return
    end
    person.leaves = math.max(person.leaves, GetTime() + AFTER)
    Card.Fill()
    if glad then
        sparkle()
    end
end

--- Away at once, with all who wait: a fight, a loading screen, or the helper stops.
function Card.Drop()
    now, leaving, queue = nil, nil, {}
    Thanks.Back.Hide()
    if card then
        card:Hide()
    end
end

local function example(stays)
    local _, class = UnitClass("player")
    local buff = Thanks.Back.Example()
    show({
        sample = true,
        stays = stays,
        name = UnitName("player"),
        class = class,
        buff = buff.name,
        icon = buff.icon,
    })
end

--- The button on the page: an example with your own face. It sends nothing.
function Card.Sample()
    if InCombatLockdown() then
        ns.Say("You are in a fight. Show the example again after it.")
    elseif helper.IsRunning() and not leaving and (not now or now.sample) then
        example(now and now.stays)
    end
end

--- While DaylightUI's frames are unlocked the example stays, so that there is something to move.
function Card.Preview()
    if not helper.IsRunning() then
        return
    end
    local wanted = me.IsPreviewing(KEY) == true and not InCombatLockdown()
    if wanted and not now and not leaving then
        example(true)
    elseif not wanted and now and now.stays then
        Card.Next()
    end
end

function Card.Start()
    if not card then
        build()
    end
    me.SuspendMover(KEY, false) -- after Card.Stop; places it
    Card.Preview()
end

--- The helper is off: no card, and no handle for it while the frames are unlocked.
function Card.Stop()
    Card.Drop()
    if card then
        me.SuspendMover(KEY, true)
    end
end
