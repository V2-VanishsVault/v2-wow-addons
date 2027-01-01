-- Ends for the unit frames and cast bars (addons/Lustre/Shapes/Shapes.lua, CastShapes.lua, ADR-0193): that nothing is
-- there until an end is picked, what is held of DaylightUI's settings, which picture each of its masks gets and where,
-- the shadow, upright bars, what the player takes back, and that an error or a missing part leaves DaylightUI's ends.
-- Whether the client shows the pictures on those masks is only to be seen in the game.
local boot = dofile("tests/stubs/shapes.lua")(Harness)

local function near(want, got)
    assert.is_true(math.abs(want - got) < 0.001, "expected " .. want .. ", got " .. tostring(got))
end
local function point(region, name)
    for i = 1, region:GetNumPoints() do
        local at, _, _, x, y = region:GetPoint(i)
        if at == name then
            return x, y
        end
    end
end
local function none(t)
    assert.equals(0, t.hooks())
    assert.equals(nil, next(t.held()))
    assert.equals("dui-keep", t.picture(t.frames.player, 1, "right"))
end

describe("shapes", function()
    it("do nothing until an end is picked", function()
        local t = boot()
        none(t)
        assert.equals(1, t.laid)
        t.set("place", "player")
        t.set("player.left", "daylight")
        none(t)
        assert.equals(1, t.laid)
    end)

    it("hold DaylightUI's ends while one is picked, and give all back", function()
        local t = boot()
        t.set("all.left", "spear")
        t.set("all.right", "round")
        local held = t.held()
        assert.equals(true, held["player.slant"])
        assert.equals(true, held["player.slantOuter"])
        assert.equals(false, held["player.slantUnder"])
        assert.equals(true, held["player.ownAngle"])
        assert.equals(0.5, held["player.lean"]) -- the deeper of the two
        assert.equals("off", held["player.tab.slant"])
        assert.equals(nil, held["targettarget.tab.slant"])
        assert.equals(nil, held["raid.slant"])
        assert.equals("round-keep-r-", string.match(t.picture(t.frames.player, 1, "right"), "^(.-)%d+"))
        assert.equals("spear-keep-l-", string.match(t.picture(t.frames.player, 1, "left"), "^(.-)%d+"))
        assert.equals("dui-keep", t.picture(t.frames.raid, 1, "right"))

        t.set("all.left", "daylight")
        t.set("all.right", "daylight")
        none(t)
        assert.equals(0.21, t.db.player.lean)
        assert.equals(false, t.db.player.slantOuter)
        assert.equals("frame", t.db.player.tab.slant)
        assert.equals(nil, t.ns.Shapes.Of(t.frames.player))
        assert.equals(0, #t.errors)
    end)

    it("are there at login", function()
        local t = boot({ player = { left = "same", right = "spear" } })
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear%-keep"))
        assert.equals("dui-keep", t.picture(t.frames.target, 1, "left"))
        assert.equals(false, t.held()["player.slantOuter"]) -- the left end is DaylightUI's, which is straight
    end)

    it("turn round on frames that face you, and not when the switch is off or a frame has its own", function()
        local t = boot({ all = { left = "spear", right = "rise" } })
        assert.truthy(string.find(t.picture(t.frames.target, 1, "right"), "^spear"))
        -- "/" becomes "\", whose upper corner is out at the left.
        assert.truthy(string.find(t.picture(t.frames.target, 1, "left"), "^upper"))
        t.set("all.mirror", false)
        assert.truthy(string.find(t.picture(t.frames.target, 1, "left"), "^spear"))
        assert.truthy(string.find(t.picture(t.frames.target, 1, "right"), "^upper"))
        t.set("all.mirror", true)
        t.set("target.left", "cut")
        assert.truthy(string.find(t.picture(t.frames.target, 1, "left"), "^cut"))
        assert.truthy(string.find(t.picture(t.frames.target, 1, "right"), "^spear"))
    end)

    it("lay each mask by its own line, and a shared one once", function()
        local t = boot({ player = { left = "same", right = "upper" } })
        none(t) -- "upper" is no end but a drawing: as an unknown word it is DaylightUI's
        local sets = 0
        local P = t.ns.ShapeProfiles
        t.set("player.right", "spear")
        local f = t.frames.player
        local mask = f.clips[2].masked.right
        assert.equals(mask, f.clips[3].masked.right)
        local set = mask.SetTexture
        function mask.SetTexture(...)
            sets = sets + 1
            return set(...)
        end
        t.Style.LayoutSlant(f)
        assert.equals(3, sets) -- twice by DaylightUI, once by us
        local border = t.Style.BorderPx(f)
        local x, top, bottom, width = P.Mask("spear", false, 50, 20, border)
        local atX, atY = point(mask, "TOPRIGHT")
        near(-x, atX)
        near(-top, atY)
        atX, atY = point(mask, "BOTTOMRIGHT")
        near(-x, atX)
        near(bottom, atY)
        near(width, mask:GetWidth())
        -- The strip that stops at the band: a pixel deeper than the band's own line, which lies a pixel in.
        local stop = f.clips[4].stopped.right
        assert.truthy(string.find(t.picture(f, 4, "right", "stopped"), "^spear%-stop%-r"))
        near(-P.Mask("spear", true, 50, 20, 2), (point(stop, "TOPRIGHT")))
    end)

    it("take the depth that is set, each end its own, within what the shape can", function()
        local t = boot({ player = { left = "spear", leftDepth = 0.2, right = "round", rightDepth = 0.05 } })
        near(10, t.ns.Shapes.EndAt(t.frames.player, "left").cut)
        near(12.5, t.ns.Shapes.EndAt(t.frames.player, "right").cut) -- Rounded begins at 25%
        assert.equals(0.25, t.held()["player.lean"])
    end)

    it("keep DaylightUI's end beside one of ours, with its own angle and lean", function()
        local t = boot({ player = { left = "spear", right = "daylight" } }, {
            db = { ["player.slantUnder"] = true, ["player.ownAngle"] = true, ["player.lean"] = 0.1 },
        })
        local one = t.ns.Shapes.EndAt(t.frames.player, "right")
        assert.equals("lower", one.shape)
        near(5, one.cut)
        near(5, one.top)
        near(0, one.bottom)
        t.set("player.leftDepth", 0.3) -- read from the player's own, not from what we hold
        near(5, t.ns.Shapes.EndAt(t.frames.player, "right").cut)
    end)

    it("answer for the borders only where an end of ours is", function()
        local t = boot({ player = { left = "flat", right = "notch" } })
        local EndAt = t.ns.Shapes.EndAt
        assert.equals(nil, EndAt(t.frames.player, "left"))
        assert.equals(nil, EndAt(t.frames.target, "left"))
        assert.equals(nil, EndAt(t.env.UIParent, "left"))
        local one = EndAt(t.frames.player, "right")
        assert.equals("notch", one.shape)
        near(15, one.cut)
        near(0, one.top)
        near(0, one.bottom)
    end)

    it("leave a slant on another frame's line and a secret height alone", function()
        local t = boot({ player = { left = "same", right = "spear" } })
        local f = t.frames.player
        t.Style.GetSlant(f).ref = { frame = f }
        t.Style.LayoutSlant(f)
        assert.equals("dui-keep", t.picture(f, 1, "right"))
        t.Style.GetSlant(f).ref = nil
        local height = f.GetHeight
        function f.GetHeight()
            return Harness.secret(50)
        end
        t.Style.LayoutSlant(f)
        assert.equals("dui-keep", t.picture(f, 1, "right"))
        f.GetHeight = height
        t.Style.LayoutSlant(f)
        assert.truthy(string.find(t.picture(f, 1, "right"), "^spear"))
        assert.equals(0, #t.errors)
    end)

    it("draw the shadow round the end with one piece, and the rest up to it", function()
        local t = boot({ player = { left = "flat", right = "spear" } })
        local f = t.frames.player
        local ring = f.shell.shadow
        local name, x, top, _, width = t.ns.ShapeProfiles.Shadow("spear", 50, 20, 8)
        assert.truthy(string.find(ring.TOPRIGHT:GetTexture(), name, 1, true))
        near(width, ring.TOPRIGHT:GetWidth())
        local atX, atY = point(ring.TOPRIGHT, "TOPRIGHT")
        near(-x, atX)
        near(-top, atY)
        assert.equals(false, ring.RIGHT:IsShown())
        assert.equals(false, ring.BOTTOMRIGHT:IsShown())
        assert.equals(true, ring.LEFT:IsShown())
        assert.equals("dui-shadow", ring.TOPLEFT:GetTexture())
        near(-20, (point(ring.TOP, "TOPRIGHT")))
        near(4, (point(ring.TOP, "BOTTOMLEFT")))
        near(4 - top, ring.TOPLEFT:GetWidth()) -- the straight end takes the picture's reach
        near(20 * 0, point(ring.BOTTOM, "TOPLEFT") - 4)
        -- The lit line starts where the point's slope is at that height.
        assert.is_true(-point(f.shell.lit, "TOPRIGHT") > 15)
        near(3, (point(f.shell.lit, "TOPLEFT")))
    end)

    it("end Neon's core line where the shape is, above and below", function()
        local t = boot({ player = { left = "flat", right = "round" } }, {
            prepare = function(t)
                t.dui.ShellGlow = {
                    Layout = function(shell)
                        local core = shell.glow.core
                        for key, y in pairs({ TOP = -2, BOTTOM = 2 }) do
                            core[key]:ClearAllPoints()
                            core[key]:SetPoint(key .. "LEFT", shell, key .. "LEFT", 2, y)
                            core[key]:SetPoint(key .. "RIGHT", shell, key .. "RIGHT", -2, y)
                        end
                    end,
                }
            end,
        })
        for _, place in ipairs({ "player", "target" }) do
            local shell = t.frames[place].shell
            shell.glow = { core = { TOP = shell:CreateTexture(), BOTTOM = shell:CreateTexture() } }
            t.dui.ShellGlow.Layout(shell)
        end
        local core = t.frames.player.shell.glow.core
        near(-25, (point(core.TOP, "TOPRIGHT"))) -- a half circle of 50: its top begins 25 in, for a line inside it too
        near(-25, (point(core.BOTTOM, "BOTTOMRIGHT")))
        near(2, (point(core.TOP, "TOPLEFT")))
        near(-2, (point(t.frames.target.shell.glow.core.TOP, "TOPRIGHT")))
        assert.equals(2, core.TOP:GetNumPoints())
        assert.equals(0, #t.errors)
    end)

    it("keep the moving edge of bars upright in a shaped frame, and only there", function()
        local t = boot({ player = { left = "same", right = "spear" } })
        assert.equals(nil, t.frames.player.health.edge)
        assert.equals("left", t.frames.target.health.edge[1])
        -- A box with a slant of its own, on a shaped frame.
        local box = t.newFrame(t.frames.raid.spec, t.frames.player)
        t.Style.Slant(box, "right", 5)
        t.Style.AngleFill(box.health, "right", 5)
        assert.equals("right", box.health.edge[1])

        local heal = t.frames.player.health:CreateTexture()
        t.UF.ClipOverheal(t.frames.player, heal)
        assert.equals("inner", heal.clip[1])
        assert.equals(nil, heal.clip[2])
        t.UF.ClipOverheal(t.frames.target, heal)
        assert.equals("dui", heal.clip)
    end)

    it("never put a fourth mask on the tip of a heal", function()
        local t = boot({ player = { left = "spear", right = "spear" } })
        local player = t.frames.player
        local tip, own, edge = player.health:CreateTexture(), player:CreateMaskTexture(), player:CreateMaskTexture()
        tip:AddMaskTexture(own)
        tip:AddMaskTexture(edge)
        t.Style.Clip(player, tip, "inner", nil, "left") -- as DaylightUI had it before the shape was picked
        t.Style.LayoutSlant(player)
        assert.equals(3, tip:GetNumMaskTextures())

        t.UF.ClipOverheal(player, tip, false)
        assert.equals("right", tip.clip[2])
        assert.equals(3, tip:GetNumMaskTextures())
        tip:RemoveMaskTexture(edge) -- it does so after that, and lays the frame out again later
        t.UF.ClipOverheal(player, tip, false)
        assert.equals(nil, tip.clip[2])
        assert.equals(3, tip:GetNumMaskTextures())
        assert.equals(nil, t.ns.shapesError)
        assert.equals(0, #t.errors)
    end)

    it("go from a frame whose ends the player sets in DaylightUI, until one is picked again", function()
        local t = boot({ all = { left = "spear", right = "spear" } })
        t.dui.fake.playerSets("UnitFrames", "player.lean", 0.3)
        t.session:flush()
        assert.equals(nil, t.held()["player.slant"])
        assert.equals(0.3, t.db.player.lean)
        assert.equals(true, t.ns.Shapes.Kept("player"))
        assert.equals("dui-keep", t.picture(t.frames.player, 1, "right"))
        assert.truthy(string.find(t.picture(t.frames.target, 1, "right"), "^spear"))
        assert.equals(false, t.ns.Shapes.Kept("target"))

        t.set("kept", t.ns.Shapes.NotKept("player")) -- as a click on the page does
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear"))
        t.set("all.left", "daylight")
        t.set("all.right", "daylight")
        assert.equals(0.3, t.db.player.lean) -- theirs, not the one from before
        assert.equals(0, #t.errors)
    end)

    it("leave a frame to another plugin that has its ends, and take the others", function()
        local t = boot()
        local override = t.ns.me.Override
        t.ns.me.Override = function(...)
            local handle = override(...)
            t.db.player.slantOuter = false -- as the other one wants it
            return handle
        end
        t.set("all.left", "spear")
        assert.equals(true, t.ns.Shapes.Other("player"))
        assert.equals(false, t.ns.Shapes.Other("target"))
        assert.equals(nil, t.held()["player.slant"])
        assert.equals(nil, t.ns.Shapes.Of(t.frames.player))
        assert.truthy(string.find(t.picture(t.frames.target, 1, "right"), "^spear"))
        assert.equals(0, #t.errors)
    end)

    it("wait for the end of a fight", function()
        local t = boot()
        t.session:setCombat(true)
        t.set("all.right", "spear")
        assert.equals("dui-keep", t.picture(t.frames.player, 1, "right"))
        t.session:setCombat(false)
        t.session:flush()
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear"))
    end)

    it("leave all to DaylightUI when a part is missing", function()
        for _, name in ipairs({ "PlaceSoftRing", "LayoutSlant", "AngleFill", "FrameKey", "ClipOverheal" }) do
            local t = boot({ all = { left = "spear", right = "spear" } }, {
                no = name,
                prepare = function(t)
                    t.own.Refresh = function() end
                end,
            })
            assert.equals(false, t.ns.Shapes.Works())
            assert.equals(0, t.hooks())
            assert.equals(nil, next(t.held()))
        end
    end)

    it("put everything back after an error, and report it once", function()
        local t = boot({ all = { left = "spear", right = "spear" } })
        t.ns.ShapeProfiles.Mask = function()
            error("a broken mask")
        end
        t.Style.LayoutSlant(t.frames.player)
        t.session:flush()
        assert.truthy(t.ns.shapesError)
        assert.equals(1, #t.errors)
        none(t)
        assert.equals(0.21, t.db.player.lean)
        t.set("all.left", "round")
        none(t)
    end)
end)

describe("shapes on the cast bar", function()
    it("hold nothing there when a part is missing, and the frames still have theirs", function()
        local t = boot({ all = { left = "spear", right = "spear" }, cast = { left = "round", right = "round" } }, {
            no = "EdgeInset",
            prepare = function(t)
                function t.CB.Layout() end
            end,
        })
        assert.equals(false, t.ns.CastShapes.Works())
        assert.equals(nil, t.held()["playerCastbar.slant"])
        assert.truthy(string.find(t.picture(t.frames.player, 1, "right"), "^spear"))
        assert.equals(0, #t.errors)
    end)

    it("are those of its frame, in a box of its own", function()
        local t = boot({ player = { left = "flat", right = "notch" } })
        local held = t.held()
        assert.equals(true, held["playerCastbar.ownAngle"])
        assert.equals(false, held["playerCastbar.slantLeft"])
        assert.equals(nil, held["targetCastbar.slant"])
        assert.equals(nil, held["focusCastbar.slant"])
        assert.truthy(string.find(t.picture(t.bar, 1, "right"), "^notch"))
        -- It starts under the frame's corner, which is out at a Swallowtail.
        assert.equals(0, t.barInsets[1])
        near(0, t.barInsets[2])
        t.set("player.right", "spear")
        near(20, t.barInsets[2])
    end)

    it("can be others, or DaylightUI's", function()
        local t = boot({ cast = { left = "round", right = "round" } })
        assert.truthy(string.find(t.picture(t.bar, 1, "left"), "^round"))
        assert.equals("dui-keep", t.picture(t.frames.player, 1, "right"))
        assert.equals(nil, t.held()["player.slant"])
        assert.equals(7, t.barInsets[1])
        t.set("cast.left", "daylight")
        t.set("cast.right", "daylight")
        none(t)
        assert.equals(false, t.db.playerCastbar.ownAngle)
    end)

    it("leave a bar inside its frame to the frame's own cut", function()
        local t = boot({ player = { left = "spear", right = "spear" } })
        t.bar.into = t.frames.player
        t.CB.Layout(t.bar, t.db.playerCastbar)
        assert.equals(nil, t.ns.Shapes.Of(t.bar))
        assert.equals(t.db.playerCastbar, t.barCfg)
    end)

    it("reach DaylightUI's previews, which bring settings of their own", function()
        local t = boot({ cast = { left = "round", right = "round" } })
        t.CB.Layout(t.bar, { at = "free", slant = false, slantLeft = false, height = 20 })
        assert.equals("both", t.Style.GetSlant(t.bar).side)
        assert.equals(20, t.barCfg.height)
    end)

    it("stand beside the frames' boxes between them, and lean again without a shape", function()
        local t = boot(nil, { db = { ["playerCastbar.at"] = "middle" } })
        near(2, (point(t.bar, "TOPLEFT")))
        t.set("player.right", "spear")
        near(6, (point(t.bar, "TOPLEFT")))
        near(-6, (point(t.bar, "TOPRIGHT")))
        near(8, t.barCut) -- what DaylightUI goes by for the words on it: 40% of 20
        assert.equals(0, t.bar.fanRate)
        assert.truthy(string.find(t.picture(t.bar, 1, "right"), "^spear"))

        t.set("cast.left", "flat")
        t.set("cast.right", "flat")
        assert.equals(nil, t.Style.GetSlant(t.bar).side)
        near(0, t.barCut)

        t.set("cast.left", "same")
        t.set("cast.right", "same")
        t.set("player.right", "same")
        near(2, (point(t.bar, "TOPLEFT")))
        near(4.2, t.barCut)
        none(t)
        assert.equals(0, #t.errors)
    end)

    it("stand so at the bottom of the frames too", function()
        local t = boot({ player = { left = "same", right = "spear" } }, { db = { ["playerCastbar.at"] = "middle" } })
        t.ns.Set("castBar.align", "bottom")
        t.session:flush()
        near(6, (point(t.bar, "BOTTOMLEFT")))
        assert.equals(nil, (point(t.bar, "TOPLEFT")))
        near(8, t.barCut)
        t.ns.Set("castBar.align", "top")
        t.session:flush()
        near(6, (point(t.bar, "TOPLEFT")))
        assert.equals(0, #t.errors)
    end)
end)
