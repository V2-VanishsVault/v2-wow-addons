-- Three to five colors on a border (Borders.lua): round a portrait set into its frame, on nameplates and in Neon's
-- light; threat over them, and nothing left. The first color is on the left, as on DaylightUI's own edges. How it
-- looks is only to be seen in the game.
local B = dofile("tests/stubs/borders.lua")(Harness, assert)
local RED, DIM = B.RED, B.DIM

local function stopsOf(n)
    local stops = {}
    for i = 1, n do
        stops[i] = { i / 10, 0.5, 0.5 }
    end
    return stops
end

local function opts(n)
    return { general = { accentStops = stopsOf(n) }, lustre = { borderColor = "accent" }, before = B.painter }
end

-- A unit frame with a round portrait set into it, laid out.
local function portrait(n, style)
    local t, s, frame, Socket = B.socketBoot(style or "Lustre:bezel", opts(n))
    t.layout(s)
    local band = s.join.band
    band:SetPoint("CENTER", frame, "CENTER", 0, 0)
    band:SetSize(60, 60)
    band:SetTexture("Interface\\disc")
    local made = B.record(t, frame.socket)
    s.join.sweep = true
    Socket.Layout(frame, { half = 30, wide = 0, off = 4 })
    return t, s, made, Socket, frame
end

-- The slices that show, left to right.
local function slices(made)
    local out = {}
    for _, tex in ipairs(made) do
        if tex.swept and tex:IsShown() and tex:GetParent():IsShown() and tex:GetTexture() == "Interface\\disc" then
            out[#out + 1] = tex
        end
    end
    return out
end

local function near(want, got)
    assert.truthy(math.abs(want - got) < 0.001, want .. " expected, got " .. tostring(got))
end

local function alpha(tex)
    return (select(4, tex:GetVertexColor()))
end

describe("a border of up to five colors", function()
    it("runs round a portrait in slices that meet, DaylightUI's ring clear under them", function()
        for n = 2, 5 do
            local t, s, made = portrait(n)
            assert.equals(nil, t.ns.bordersError)
            local shown = slices(made)
            assert.equals(n - 1, #shown)
            for i, slice in ipairs(shown) do
                near(i / 10, slice.swept[2])
                near((i + 1) / 10, slice.swept[6])
                if i > 1 then
                    near(shown[i - 1]._texCoord[2], slice._texCoord[1])
                end
            end
            assert.equals(0, alpha(s.join.band))
        end
    end)

    it("leaves no color over threat, and comes back after it", function()
        local t, s, made = portrait(5)
        s.opts.borderColor, s.opts.bandColor, s.join.color = RED, DIM, RED
        t.Style.PaintJoin(s.join, s)
        assert.equals(0, #slices(made))
        assert.equals(1, alpha(s.join.band))
        assert.equals(1, (s.join.band:GetVertexColor()))
        s.opts.borderColor, s.opts.bandColor, s.join.color = nil, nil, nil
        t.Style.PaintJoin(s.join, s)
        assert.equals(4, #slices(made))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("lets the client pick between the colors and a secret threat flag's red", function()
        local t, s, made = portrait(4)
        local flag = Harness.secret(true)
        t.Style.JoinBandFromBoolean(s.join, s, flag, RED)
        assert.equals(nil, t.ns.bordersError)
        local gate = slices(made)[1]:GetParent()
        assert.equals(flag, gate._alphaFromBoolean.value)
        assert.equals(0, gate._alphaFromBoolean.ifTrue)
        assert.equals(1, gate._alphaFromBoolean.ifFalse)
        local band = s.join.band._vertexFromBoolean
        assert.equals(flag, band.value)
        assert.equals(1, band.ifTrue[1])
        assert.equals(1, band.ifTrue[4])
        assert.equals(0, band.ifFalse[4])
    end)

    it("takes the slices away when the portrait goes, the style changes, and after an error", function()
        for _, off in ipairs({
            function(_, _, Socket, frame)
                Socket.Layout(frame, nil)
            end,
            function(t)
                t.pick("daylight")
            end,
            function(t, s)
                t.pick("Lustre:glass")
                t.Style.PaintJoin(s.join, s) -- as DaylightUI does when the style changes
            end,
            function(t, s)
                B.fail(t, s)
            end,
        }) do
            local t, s, made, Socket, frame = portrait(5)
            assert.equals(4, #slices(made))
            off(t, s, Socket, frame)
            assert.equals(0, #slices(made))
            if s.join.band:IsShown() then
                assert.equals(1, alpha(s.join.band)) -- DaylightUI's ring is painted again, not left clear
            end
        end
    end)

    it("splits a nameplate's middle at three colors, and joins it for threat and when it is off", function()
        local t, plate, Body = B.plateBoot("Lustre:bezel", opts(5))
        Body.Layout(plate)
        Body.Paint(plate)
        assert.equals(nil, t.ns.bordersError)
        local mid = plate.layers.band.mid
        local pieces = t.Style.EdgePieces(mid)
        assert.equals(5, #pieces.stops)
        assert.equals(true, pieces[1]:IsShown())
        plate.borderColor, plate.bandColor = RED, DIM
        mid:SetVertexColor(1, 0, 0, 1)
        Body.Paint(plate)
        assert.equals(false, pieces[1]:IsShown())
        assert.equals(0.8, (mid:GetVertexColor()))
        plate.borderColor, plate.bandColor = nil, nil
        Body.Paint(plate)
        assert.equals(true, pieces[1]:IsShown())
        t.pick("daylight")
        assert.equals(false, pieces[1]:IsShown())
    end)

    it("makes no pieces on a nameplate in a fight: two colors until after it", function()
        local t, plate, Body = B.plateBoot("Lustre:bezel", opts(5))
        Body.Layout(plate)
        t.Style.JoinEdge(plate.layers.band.mid)
        local fresh = plate.holder:CreateTexture(nil, "BORDER")
        plate.layers.band.mid = fresh
        t.env.InCombatLockdown = function()
            return true
        end
        Body.Paint(plate)
        assert.equals(nil, t.Style.EdgePieces(fresh))
        near(0.1, fresh.swept[2])
        near(0.5, fresh.swept[6])
    end)

    it("gives Neon's light the colors between its ends only while it is ours", function()
        local t = B.boot("Lustre:neon", opts(5))
        local stops = stopsOf(5)
        assert.equals(5, #t.Style.StopsBetween(stops[1], stops[5]))
        assert.equals(nil, t.Style.StopsBetween(stops[1], stops[4]))
        local frame = t.env.CreateFrame("Frame", nil, t.env.UIParent)
        local set = { TOP = frame:CreateTexture(), BOTTOM = frame:CreateTexture() }
        t.dui.ShellGlow.PaintRing(set, stops[1], stops[5], 0.5, "BLEND")
        assert.equals(5, #t.Style.EdgePieces(set.TOP).stops)
        t.dui.ShellGlow.PaintRing(set, RED, RED, 0.5, "BLEND") -- threat is one color
        assert.equals(false, t.Style.EdgePieces(set.TOP)[1]:IsShown())
        t.dui.ShellGlow.PaintRing(set, stops[1], stops[5], 0.5, "BLEND")
        t.pick("Lustre:bezel")
        assert.equals(false, t.Style.EdgePieces(set.TOP)[1]:IsShown())
        assert.equals(nil, t.Style.StopsBetween(stops[1], stops[5]))
        assert.equals(nil, t.ns.bordersError)
    end)

    it("keeps the gradient on a nameplate whose outline alone has a color, as the focus has", function()
        for _, n in ipairs({ 2, 5 }) do
            local t, plate, Body = B.plateBoot("Lustre:bezel", opts(n))
            local mid = plate.layers.band.mid
            local function sweeps()
                local pieces = t.Style.EdgePieces(mid)
                return n > 2 and pieces ~= nil and pieces[1]:IsShown() or n == 2 and mid.swept ~= nil
            end
            Body.Layout(plate)
            plate.borderColor = { 0.4, 0.8, 1 }
            mid:SetVertexColor(0.3, 0.2, 0.1, 1) -- DaylightUI painted the band before us
            mid.swept = nil
            Body.Paint(plate)
            assert.equals(true, sweeps())
            plate.borderColor, plate.bandColor = RED, DIM
            mid:SetVertexColor(1, 0, 0, 1)
            mid.swept = nil
            Body.Paint(plate)
            assert.equals(false, sweeps())
            assert.equals(nil, t.ns.bordersError)
        end
    end)
end)
