-- The Info Bar's arithmetic (InfoBar/Layout.lua): nothing overlaps, and what gives way first.
local Info = dofile("tests/Lustre/infobar.lua")(Harness)

local function items(...)
    local out = {}
    for i, item in ipairs({ ... }) do
        out[i] = { id = item[1], size = item[2], small = item[3] or item[2] }
    end
    return out
end

local function five(s1, s2, s3, s4, s5)
    return {
        { id = "s1", items = s1 or {} },
        { id = "s2", items = s2 or {} },
        { id = "s3", items = s3 or {} },
        { id = "s4", items = s4 or {} },
        { id = "s5", items = s5 or {} },
    }
end

-- Every shown item lies on the bar, after the one before it.
local function sound(solved)
    local last = 0
    for _, section in ipairs(solved.sections) do
        for _, id in ipairs(section.items) do
            assert.is_true(solved.at[id] >= last, id .. " overlaps")
            last = solved.at[id] + solved.size[id]
        end
    end
    assert.is_true(last <= solved.length, "off the bar")
end

describe("the Info Bar's layout", function()
    local Layout = Info.boot().IB.Layout

    it("puts the sections at the ends, the middle and the quarters", function()
        local solved = Layout.Solve({
            length = 1000,
            sections = five(
                items({ "a", 100 }),
                items({ "b", 100 }),
                items({ "c", 100 }),
                items({ "d", 100 }),
                items({ "e", 100 })
            ),
        })
        sound(solved)
        assert.are.same({ a = Layout.PAD, b = 200, c = 450, d = 700, e = 900 - Layout.PAD }, solved.at)
        assert.is_false(solved.compact)
    end)

    it("pushes sections apart instead of over each other", function()
        local solved = Layout.Solve({
            length = 1000,
            sections = five(items({ "a", 400 }), nil, items({ "c", 300 }), nil, items({ "e", 100 })),
        })
        sound(solved)
        assert.equals(Layout.PAD + 400 + Layout.SPACE, solved.at.c)
        solved = Layout.Solve({
            length = 1000,
            sections = five(items({ "a", 100 }), nil, items({ "c", 300 }), nil, items({ "e", 500 })),
        })
        sound(solved)
        assert.is_true(solved.at.c + 300 <= solved.at.e)
    end)

    it("turns labels into icons first, and only then hides items, the middle ones first", function()
        local function solve(length)
            return Layout.Solve({
                length = length,
                sections = five(
                    items({ "a", 100, 40 }, { "b", 100, 40 }),
                    nil,
                    items({ "c", 100, 40 }),
                    nil,
                    items({ "d", 100, 40 }, { "e", 100, 40 })
                ),
            })
        end
        local solved = solve(500)
        sound(solved)
        assert.is_true(solved.compact)
        assert.are.same({}, solved.hidden)
        solved = solve(250)
        sound(solved)
        assert.are.same({ c = true }, solved.hidden)
        for length = 0, 600, 7 do
            sound(solve(length))
        end
        solved = solve(110)
        assert.is_true(solved.hidden.b and solved.hidden.c and solved.hidden.d)
        assert.is_nil(solved.hidden.a)
    end)

    it("makes a bar that fits as long as its items, and no longer than allowed", function()
        local sections = five(items({ "a", 100 }, { "b", 50 }), nil, nil, nil, items({ "e", 60 }))
        local solved = Layout.Solve({ length = 1000, fit = true, sections = sections })
        sound(solved)
        assert.equals(100 + 50 + 60 + Layout.GAP + Layout.SPACE + 2 * Layout.PAD, solved.length)
        assert.is_true(Layout.Solve({ length = 200, fit = true, sections = sections }).length <= 200)
        assert.is_true(Layout.Solve({ length = 1000, fit = true, sections = five() }).length > 0)
        local roomy = Layout.Solve({ length = 1000, fit = true, empty = 30, sections = sections })
        assert.equals(solved.length + 3 * (30 + Layout.SPACE), roomy.length)
    end)

    it("finds the place for a drop, in empty sections too", function()
        local solved = Layout.Solve({
            length = 1000,
            sections = five(items({ "a", 100 }, { "b", 100 }), nil, items({ "c", 100 }), nil, nil),
        })
        local function drop(at)
            local section, before = Layout.Drop(solved, at)
            return section .. ":" .. (before or "end")
        end
        assert.equals("s1:a", drop(0))
        assert.equals("s1:b", drop(100))
        assert.equals("s1:end", drop(200))
        assert.equals("s2:end", drop(260))
        assert.equals("s3:c", drop(460))
        assert.equals("s3:end", drop(540))
        assert.equals("s4:end", drop(750))
        assert.equals("s5:end", drop(1000))
        assert.equals(nil, (Layout.Drop({ sections = {}, length = 100 }, 5)))
    end)
end)
