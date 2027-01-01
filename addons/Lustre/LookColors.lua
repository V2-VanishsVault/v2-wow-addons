-- The colors to click on the Borders, the Portraits and the Arrows page (ADR-0109): the accent, the V2 colors with
-- their shades, "Invert gradient" and the V2 gradients. All show the same rows; each says what the color is for.
-- What is saved is one of the words of Tints.lua, or of a page's own tiles.
local _, ns = ...
if not ns.me or type(ns.me.AddOptionsGroup) ~= "function" then
    return
end

local Tints, Kit = ns.Tints, ns.PageKit
local LookColors = {}
ns.LookColors = LookColors

local MIDDLE = "50" -- the shade a color starts with
local THREAT = "Red, orange and pink are easy to confuse with the threat warning."
local FAMILY = "^color:([^:]+):([^:]+)$"

local gradientsOf, packs = {}, {}
for _, gradient in ipairs(ns.GradientData.gradients) do
    if not gradientsOf[gradient.pack] then
        gradientsOf[gradient.pack] = {}
        packs[#packs + 1] = gradient.pack
    end
    table.insert(gradientsOf[gradient.pack], {
        name = gradient.name,
        word = "gradient:" .. gradient.key,
        stops = gradient.stops,
    })
end

-- Words of the pages' own tiles that name no colors, so there is nothing to invert: DaylightUI's color, and gems in the
-- border's.
local PLAIN = { daylight = true, border = true }

local function paint(item, tile, each)
    local stops = tile.stops or tile.colors()
    if not Tints.Same(stops, item.stops) then
        item.stops, item.strips = stops, { stops } -- (item.pieces is where Kit.Strips keeps what it has drawn)
    end
    Kit.Strips(item, item.strips, each)
end

--- The rows. o:
---   words    what the rows are found by in the options search
---   get()    the word in use; set(word) saves one, from a click
---   first()  tiles before the accent, { name, word, colors() -> the stops }, or nil
---   packs    packs before the V2 ones: { title, { { name, word, stops }, ... } }, or nil
---   hidden() while no color can be picked
---   single   one color only: no gradients. title = the words above the first tiles
---   of       words behind the rows' names, for a page with two colors at once: " for the inset"
---   small    the first tiles are many: smaller ones, more beside each other
---   calm     a color that no threat warning is near: no line about it
---   changed, reset  the reset arrow of the first row, or nil. It puts the whole color back, in whatever row it was
---            picked: LookColors.Rows(page.Resets({ ... }, key))
function LookColors.Rows(o)
    local rows = {}
    local function family()
        return string.match(Tints.Split(o.get()) or "", FAMILY)
    end
    local function takes(word) -- a gradient keeps the direction of the one before
        local _, inverted = Tints.Split(o.get())
        local stops = Tints.Stops(word)
        o.set((not stops or #stops > 1) and Tints.Turn(word, inverted) or word)
    end

    local function tileRow(label, words, tiles, title, hidden, more)
        local row = {
            label = label,
            search = o.words .. " color " .. words,
            title = title,
            tiles = tiles,
            hidden = function()
                return o.hidden() or hidden ~= nil and hidden()
            end,
            state = function()
                local now = Tints.Split(o.get())
                for i, tile in ipairs(type(tiles) == "table" and tiles or tiles()) do
                    if tile.word == now or tile.family and tile.family == family() then
                        return i, true
                    end
                end
                return nil, true
            end,
            paint = paint,
        }
        for key, value in pairs(more or {}) do
            row[key] = value
        end
        rows[#rows + 1] = Kit.TileRow(row)
    end

    local accent = {
        name = "Accent color",
        word = "accent",
        colors = Tints.Accent,
        click = function()
            takes("accent")
        end,
    }
    local function firstTiles()
        local tiles = {}
        for i, tile in ipairs(o.first and o.first() or {}) do
            tiles[i] = {
                name = tile.name,
                word = tile.word,
                colors = tile.colors,
                click = function()
                    if PLAIN[tile.word] then
                        o.set(tile.word)
                    else
                        takes(tile.word)
                    end
                end,
            }
        end
        tiles[#tiles + 1] = accent
        return tiles
    end
    local of, small = o.of or "", { width = 100, columns = 6 }
    local more = { changed = o.changed, reset = o.reset }
    for key, value in pairs(o.small and small or {}) do
        more[key] = value
    end
    tileRow(o.title or "Color", "accent own", firstTiles, o.title or "Color", nil, more)

    local families, names = {}, {}
    for i, one in ipairs(ns.Palette.families) do
        names[i] = one.label
        families[i] = {
            name = one.label,
            family = one.name,
            stops = Tints.Stops("color:" .. one.name .. ":" .. MIDDLE),
            click = function()
                local _, step = family()
                o.set("color:" .. one.name .. ":" .. (step or MIDDLE))
            end,
        }
    end
    tileRow("V2 colors" .. of, "V2 palette " .. table.concat(names, " "), families, "V2 colors" .. of, nil, small)

    local shades, shadesOf = {}, nil
    tileRow(
        "Shade" .. of,
        "V2 shade dark light",
        function()
            local name = family()
            if name ~= shadesOf then
                shades, shadesOf = {}, name
                for i, step in ipairs(name and Tints.STEPS or {}) do
                    local word = "color:" .. name .. ":" .. step
                    shades[i] = {
                        name = step,
                        word = word,
                        stops = Tints.Stops(word),
                        click = function()
                            o.set(word)
                        end,
                    }
                end
            end
            return shades
        end,
        "Shade" .. of,
        function()
            return family() == nil
        end,
        { width = 80, columns = 5 }
    )

    if not o.single then
        rows[#rows + 1] = Kit.SwitchRow({
            label = "Invert gradient" .. of,
            search = o.words .. " invert reverse flip gradient colors",
            desc = "Runs the colors the other way round.",
            hidden = o.hidden,
            state = function()
                local word, inverted = Tints.Split(o.get())
                -- Words Tints does not know are a circle's own gradients.
                local stops = Tints.Stops(word)
                local usable = stops ~= nil and #stops > 1 or stops == nil and not PLAIN[word]
                return inverted, usable, not usable and "One color has nothing to invert" or ""
            end,
            click = function()
                local word, inverted = Tints.Split(o.get())
                o.set(Tints.Turn(word, not inverted))
            end,
        })
        local function pack(title, gradients)
            local tiles, found = {}, {}
            for i, gradient in ipairs(gradients) do
                found[i] = gradient.name
                tiles[i] = {
                    name = gradient.name,
                    word = gradient.word,
                    stops = gradient.stops,
                    click = function()
                        takes(gradient.word)
                    end,
                }
            end
            return title .. of, "gradient " .. title .. " " .. table.concat(found, " "), tiles, title .. of
        end
        for _, own in ipairs(o.packs or {}) do
            local title, words, tiles, heading = pack(own[1], own[2])
            tileRow(title, words, tiles, heading, own.hidden)
        end
        for _, name in ipairs(packs) do
            tileRow(pack(name, gradientsOf[name]))
        end
    end

    if o.calm then
        return rows
    end
    rows[#rows + 1] = {
        type = "text",
        label = THREAT,
        hidden = function()
            local word = o.get()
            local stops = Tints.Stops(word)
            return o.hidden() or not stops or not Tints.LooksLikeThreat(stops)
        end,
    }
    return rows
end
