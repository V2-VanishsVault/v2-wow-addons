-- The graph (Graph.lua): points joined without losing a peak, gaps, the axis, and the lines drawn and used again.
local ADDON = "!LightningBug"

local function open()
    local session = Harness.new()
    session:boot({ ADDON })
    local ns = session.ns[ADDON]
    local parent = session.env.CreateFrame("Frame", nil, session.env.UIParent)
    local g = ns.Graph.Make(ns.Look.Kit(nil), parent)
    g.Layout(400, 200)
    return session, ns.Graph, g
end

-- each() for a list of values, one a second from `from`.
local function points(values, from, allowed)
    return function(put)
        for i, value in ipairs(values) do
            put(from + i - 1, value)
        end
        return allowed or 2.5
    end
end

local function shown(g)
    local n = 0
    for _, line in ipairs(g.lines) do
        n = n + (line:IsShown() and 1 or 0)
    end
    return n
end

describe("the graph's axis", function()
    it("ends at the first step that holds the largest value", function()
        local _, Graph = open()
        for most, top in pairs({ [0] = 0.1, [0.1] = 0.1, [0.11] = 0.2, [0.3] = 0.5, [0.9] = 1, [3] = 5, [12] = 20 }) do
            assert.is_true(math.abs(top - Graph.Top(most)) < 1e-9, most .. " gave " .. Graph.Top(most))
        end
    end)
end)

describe("the graph's points", function()
    it("are at most 120, each the largest in its piece", function()
        local _, Graph = open()
        local values = {}
        for i = 1, 1800 do
            values[i] = i == 777 and 9 or 0.1
        end
        local joined, most = Graph.Join(points(values, 1000), 1800, 120)
        assert.is_true(#joined <= 120, #joined)
        assert.are.equal(9, most)
        local found = 0
        for _, point in ipairs(joined) do
            found = found + (point[2] == 9 and 1 or 0)
        end
        assert.are.equal(1, found)
    end)

    it("leave a gap for a missing value and for a pause", function()
        local _, Graph = open()
        local joined = Graph.Join(points({ 1, 1, false, 1 }, 0), 120, 121)
        assert.are.same({ 1, 1, false, 1 }, {
            joined[1][2],
            joined[2][2],
            joined[3],
            joined[4][2],
        })
        joined = Graph.Join(function(put)
            put(0, 1)
            put(50, 2)
            return 12.5
        end, 120, 120)
        assert.is_false(joined[2])
        assert.are.equal(3, #joined)
    end)
end)

describe("the graph", function()
    it("draws one line region for each step, uses them again and hides the rest", function()
        local _, _, g = open()
        g.Draw({ { name = "Foo", color = 1, each = points({ 1, 2, 3, 4 }, 97) } }, 120, 100)
        assert.are.equal(3, shown(g))
        g.Draw({
            { name = "Foo", color = 1, each = points({ 1, 2, 3, 4 }, 97) },
            { name = "Bar", color = 2, each = points({ 1, 2 }, 99) },
        }, 120, 100)
        assert.are.equal(4, shown(g))
        local made = #g.lines
        g.Draw({ { name = "Bar", color = 2, each = points({ 1, 2 }, 99) } }, 120, 100)
        assert.are.equal(1, shown(g))
        assert.are.equal(made, #g.lines)
        assert.are.equal("Bar", g.legend[1].text:GetText())
        assert.is_false(g.legend[2].text:IsShown())
    end)

    it("needs at most 476 regions for four full lines", function()
        local _, _, g = open()
        local values, series = {}, {}
        for i = 1, 1800 do
            values[i] = i % 7
        end
        for i = 1, 4 do
            series[i] = { name = "A" .. i, color = i, each = points(values, 0) }
        end
        g.Draw(series, 1800, 1800)
        assert.is_true(#g.lines <= 476, #g.lines)
        assert.is_true(#g.lines > 400, #g.lines)
    end)

    it("shows a lone point between two gaps, and says when there is nothing", function()
        local _, _, g = open()
        g.Draw({ { name = "Foo", color = 1, each = points({ false, 1, false }, 98) } }, 120, 100)
        assert.are.equal(1, shown(g))
        assert.is_false(g.empty:IsShown())
        g.Draw({}, 120, 100)
        assert.are.equal(0, shown(g))
        assert.is_true(g.empty:IsShown())
    end)

    it("makes room when the numbers of its axis get longer", function()
        local _, _, g = open()
        for _, text in ipairs(g.axis) do
            text.GetStringWidth = function(self)
                return 7 * #(self:GetText() or "")
            end
        end
        g.Draw({ { name = "Foo", color = 1, each = points({ 1, 2 }, 99) } }, 120, 100)
        g.Draw({ { name = "Foo", color = 1, each = points({ 1, 20000 }, 99) } }, 120, 100)
        assert.is_true(g.left >= 7 * #g.axis[3]:GetText() + 6, g.left .. " for " .. g.axis[3]:GetText())
    end)

    it("does not draw while it is hidden", function()
        local _, _, g = open()
        g.frame:Hide()
        g.Draw({ { name = "Foo", color = 1, each = points({ 1, 2 }, 99) } }, 120, 100)
        assert.are.equal(0, #g.lines)
    end)

    it("says the time and the values under the mouse, and follows it only there", function()
        local session, _, g = open()
        g.Draw({ { name = "Foo", color = 1, each = points({ 1, 2 }, 99) } }, 120, 100)
        session:script(g.frame, "OnEnter")
        assert.is_not_nil(g.frame:GetScript("OnUpdate"))
        g.mouse = g.wide
        g.rewrite()
        local text = table.concat(session.env.GameTooltip._lines, "\n")
        assert.matches("Foo: 2%.0 ms", text)
        assert.matches("miss none", text)
        session:script(g.frame, "OnLeave")
        assert.is_nil(g.frame:GetScript("OnUpdate"))
    end)
end)
