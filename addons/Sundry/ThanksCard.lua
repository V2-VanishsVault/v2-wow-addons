-- The thank-you card (Thanks.lua): the portrait of who gave you a buff in a ring of the class color, the name, the
-- buff, a line that says what a click does or what went out, and a short sparkle. One card at a time; up to three wait.
-- The card itself is not protected, so it may go at any time. The button for the buff back is: it is a frame of its own
-- that lies over the picture of it here (ThanksBack.lua), and is never fastened to the card.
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
local WIDE, HIGH, PAD = 322, 72, 12
local FACE, RING = 44, 62 -- the ring's hole is 0.72 of its picture
local ICON, BACK = 15, 34 -- the buff you got, and the one you can give back
local LEFT = PAD + FACE + 14 -- where the words start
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

Card.WIDE, Card.PAD, Card.BACK = WIDE, PAD, BACK

local card -- the frame, made when the helper starts for the first time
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
end

local function newStar(spec)
    local star = card:CreateTexture(nil, "OVERLAY", nil, 2)
    star:SetTexture(MEDIA .. "thanks-spark.png")
    star:SetBlendMode("ADD")
    star:SetSize(spec[3], spec[3])
    star:SetPoint("CENTER", card.face, "CENTER", spec[1], spec[2])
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

local function build()
    card = CreateFrame("Button", nil, UIParent)
    card:SetSize(WIDE, HIGH)
    card:SetFrameStrata("HIGH")
    card:Hide()
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    API.Skin(card, { window = true })

    card.shine = card:CreateTexture(nil, "ARTWORK", nil, -2) -- the class color, from the face into nothing
    card.shine:SetTexture("Interface\\Buttons\\WHITE8X8")
    card.shine:SetPoint("TOPLEFT", card, "TOPLEFT", 4, -4)
    card.shine:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -4, 4)
    card.light = card:CreateTexture(nil, "ARTWORK", nil, -1)
    card.light:SetAllPoints(card.shine)
    card.light:SetColorTexture(1, 1, 1, 0.05)
    card.light:Hide()

    card.face = card:CreateTexture(nil, "ARTWORK")
    card.face:SetSize(FACE, FACE)
    card.face:SetPoint("LEFT", card, "LEFT", PAD, 0)
    -- A portrait comes round from the game. The class icon and the question mark are square: their corners would stand
    -- out of the ring.
    local round = card:CreateMaskTexture()
    round:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    round:SetAllPoints(card.face)
    card.face:AddMaskTexture(round)
    card.ring = card:CreateTexture(nil, "OVERLAY")
    card.ring:SetTexture(MEDIA .. "thanks-ring.png")
    card.ring:SetSize(RING, RING)
    card.ring:SetPoint("CENTER", card.face, "CENTER", 0, 0)

    card.lines = {} -- text -> how far below the card's top it stands. Card.Fill sets the right end
    local function line(size, top, left)
        local text = API.Text(card, size, "LEFT")
        text:SetPoint("TOPLEFT", card, "TOPLEFT", left, top)
        text:SetWordWrap(false)
        card.lines[text] = top
        return text
    end
    card.name = line("head", -11, LEFT)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(ICON, ICON)
    card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", LEFT, -31)
    card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    card.buff = line("body", -32, LEFT + ICON + 5)
    card.words = line("small", -50, LEFT)

    card.back = card:CreateTexture(nil, "ARTWORK", nil, 1)
    card.back:SetSize(BACK, BACK)
    card.back:SetPoint("RIGHT", card, "RIGHT", -PAD, 0)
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
        end
    end)
    card:SetScript("OnLeave", function()
        API.Light(card.light, false)
        if now then
            speak(false)
        end
    end)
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

--- Writes the words and the colors of the card again.
function Card.Fill()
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
    local right = -PAD - (back and BACK + 8 or 0)
    for text, top in pairs(card.lines) do
        text:SetPoint("TOPRIGHT", card, "TOPRIGHT", right, top)
    end

    -- Without the emote a click does nothing, so it goes through to the game. The mouse still keeps the card there.
    local clicks = Thanks.Has("emote") and not now.thanked
    card:EnableMouse(true)
    card:SetMouseClickEnabled(clicks)
    now.clicks = clicks
    now.hint = clicks and Thanks.Emotion()[3] or back and "Click the icon to buff them back" or "Gave you this buff"
    speak(false) -- news first: also when the mouse is on the card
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
