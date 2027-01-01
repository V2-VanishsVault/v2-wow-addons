-- Where a report can go, read from an AddOn's .toc (Authors.lua): our own fields and the common ones, strange and
-- secret values left out, and the one step to the AddOn a module belongs to.
local ADDON = "!LightningBug"

local function authors(metadata, needs)
    local session = Harness.new()
    session:load(ADDON)
    for folder, fields in pairs(metadata) do
        session.world.metadata[folder] = fields
    end
    session.env.C_AddOns.GetAddOnDependencies = function(folder)
        return unpack((needs or {})[folder] or {})
    end
    return session.ns[ADDON].Authors, session
end

local function kinds(author)
    local out = {}
    for _, place in ipairs(author.places) do
        out[#out + 1] = place.kind .. " " .. place.address
    end
    return out
end

describe("the places an AddOn names", function()
    it("put the author's own fields for us first, and one of each kind", function()
        local Authors = authors({
            Foo = {
                ["X-LightningBug-Report"] = "https://github.com/some-one/Foo.git",
                ["X-LightningBug-Discord"] = "discord.gg/bugs",
                ["X-LightningBug-Note"] = "Say which\tprofile you use.",
                ["X-Github"] = "https://github.com/other/thing",
                ["X-Discord"] = "https://discord.gg/chat",
                ["X-Website"] = "https://foo.example/",
                ["X-Curse-Project-ID"] = "1234",
                ["X-Wago-ID"] = "aB3",
                ["X-WoWI-ID"] = "99",
            },
        })
        local author = Authors.For("Foo")
        assert.are.same({
            "github https://github.com/some-one/Foo",
            "discord https://discord.gg/bugs",
            "curse https://www.curseforge.com/projects/1234",
            "wago https://addons.wago.io/addons/aB3",
            "wowi https://www.wowinterface.com/downloads/info99",
            "website https://foo.example/",
        }, kinds(author))
        assert.are.equal("some-one", author.places[1].owner)
        assert.are.equal("Foo", author.places[1].name)
        assert.are.equal("Say which profile you use.", author.note)
        assert.is_nil(author.from)
    end)

    it("may be a page that is no repository", function()
        local Authors = authors({ Foo = { ["X-LightningBug-Report"] = "https://foo.example/bugs" } })
        assert.are.same({ "page https://foo.example/bugs" }, kinds(Authors.For("Foo")))
    end)

    it("read a repository out of every way to write it, and nothing else", function()
        local Authors = authors({})
        for _, value in ipairs({
            "https://github.com/a/b",
            "http://www.GitHub.com/a/b.git",
            "github.com/a/b/issues",
            "https://github.com/a/b?tab=readme",
            "https://github.com/a/b#top",
        }) do
            local owner, name = Authors.Repository(value)
            assert.are.equal("a b", tostring(owner) .. " " .. tostring(name), value)
        end
        for _, value in ipairs({
            "https://github.com/a",
            "https://github.com/sponsors/a",
            "https://github.com/a/..",
            "https://github.com.evil.example/a/b",
            "https://evil.example/github.com/a/b",
            "https://github.com/a/b@evil",
            "https://github.com/a/b" .. string.rep("c", 200),
        }) do
            assert.is_nil(Authors.Repository(value), value)
        end
    end)

    it("leave out what is no safe address or id", function()
        local Authors, session = authors({
            Foo = {
                ["X-LightningBug-Report"] = "javascript:alert(1)",
                ["X-Discord"] = "https://discord.com@evil.example/x",
                ["X-Website"] = "https://foo.example/ |cffff0000red",
                ["X-Curse-Project-ID"] = "12/../34",
                ["X-Wago-ID"] = "a b",
                ["X-WoWI-ID"] = "",
                ["X-eMail"] = "no address",
            },
        })
        assert.are.same({}, Authors.For("Foo").places)
        session.world.metadata.Foo = { ["X-Website"] = Harness.secret("https://foo.example") }
        assert.are.same({}, Authors.For("Foo").places)
    end)

    it("leave out a library's page, but not for the library", function()
        local page = { ["X-Website"] = "https://www.wowace.com/projects/ace3" }
        local Authors = authors({ Foo = page, ["Ace3"] = page })
        assert.are.same({}, Authors.For("Foo").places)
        assert.are.equal(1, #Authors.For("Ace3").places)
    end)

    it("come from the group or the first AddOn it needs, one step only", function()
        local Authors = authors({
            Main = { ["X-Website"] = "https://main.example/" },
            Part = { Group = "Main" },
            Module = {},
            Deep = {},
        }, { Module = { "Main", "Other" }, Deep = { "Module" } })
        local part, module = Authors.For("Part"), Authors.For("Module")
        assert.are.equal("Main group", part.from .. " " .. part.how)
        assert.are.equal("Main dependency", module.from .. " " .. module.how)
        assert.are.same({ "website https://main.example/" }, kinds(module))
        assert.are.same({}, Authors.For("Deep").places)
    end)

    it("are always https, and only Discord's own sites are called Discord", function()
        local Authors = authors({
            Foo = { ["X-LightningBug-Report"] = "HTTP://foo.example/bugs", ["X-Discord"] = "http://www.discord.com/x" },
            Bar = { ["X-Discord"] = "https://discord.gg.evil.example/x" },
            Baz = { ["X-LightningBug-Discord"] = "discord.evil/x", ["X-Discord"] = "discord.gg/real" },
            Long = { ["X-Website"] = "https://a.example/" .. string.rep("b", 182) },
            Longer = { ["X-Website"] = "https://a.example/" .. string.rep("b", 183) },
        })
        assert.are.same(
            { "page https://foo.example/bugs", "discord https://www.discord.com/x" },
            kinds(Authors.For("Foo"))
        )
        assert.are.same({ "website https://discord.gg.evil.example/x" }, kinds(Authors.For("Bar")))
        assert.are.same(
            { "website https://discord.evil/x", "discord https://discord.gg/real" },
            kinds(Authors.For("Baz"))
        )
        for _, other in ipairs({ "ftp://a.example/x", "javascript://a.example/x", "file://a/x" }) do
            assert.is_nil(Authors.Address(other), other)
        end
        assert.are.equal(1, #Authors.For("Long").places)
        assert.are.equal(0, #Authors.For("Longer").places)
    end)

    it("are never those of a library an AddOn needs", function()
        local page = { ["X-Website"] = "https://some.example/" }
        local Authors = authors({ LibFoo = page, Ace3 = page, Library = page }, {
            One = { "LibFoo", "Ace3" },
            Two = { "Ace3", "Library" },
        })
        assert.are.same({}, Authors.For("One").places)
        assert.are.equal("Library", Authors.For("Two").from)
    end)

    it("are none for an AddOn that is gone, or none at all", function()
        local Authors, session = authors({})
        assert.are.same({}, Authors.For("Gone").places)
        assert.are.same({}, Authors.For(nil).places)
        assert.are.equal(0, session.ns[ADDON].Capture.internalErrors)
    end)
end)
