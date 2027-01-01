-- Where a report to an AddOn's author can go, read from the fields of its .toc. Nothing of the AddOn runs, so this
-- works for one that broke while it loaded.
--
-- An author can write three fields for us (README.md, "For authors"). Their names are a promise and never change:
--   ## X-LightningBug-Report: https://github.com/owner/repository      where reports should go
--   ## X-LightningBug-Discord: https://discord.gg/invite               the invite to use for bugs
--   ## X-LightningBug-Note: Please say which profile you use.          what the author wants to know
-- They win over the common fields the sites themselves use (X-Github, X-Discord, X-Curse-Project-ID, ...).
--
-- Every field is the words of a stranger: an address must be http or https, short, and made of the signs an
-- address may have; an id only of letters and digits. What does not fit is left out. We always give out https, and
-- only an address of Discord's own sites is called Discord.
--
-- Pure functions, WoW API only: no library, no frames, nothing saved.
local _, ns = ...

local Authors = {}
ns.Authors = Authors

local readable = ns.Capture.Readable

local MAX_ADDRESS, MAX_ID, MAX_NOTE = 200, 32, 200
-- The signs of an address (RFC 3986) but the "@": what stands before one looks like the site and is not.
local ADDRESS = "^https://[A-Za-z0-9][A-Za-z0-9%-%._~:/%?#%[%]!%$&'%(%)%*%+,;=%%]+$"
-- Discord's own sites. Anything else an author calls Discord is shown as a website.
local DISCORD = { ["discord.gg"] = true, ["discord.com"] = true, ["discordapp.com"] = true }
-- First parts of a GitHub address that are not an owner.
local NOT_OWNERS = {
    about = true,
    apps = true,
    features = true,
    marketplace = true,
    orgs = true,
    settings = true,
    sponsors = true,
    topics = true,
    users = true,
}

--- One field of an AddOn's .toc, without the spaces around it, or nil.
function Authors.Field(folder, field)
    if not (C_AddOns and C_AddOns.GetAddOnMetadata) then
        return nil
    end
    -- A question: the client raises an error for an AddOn that is not installed any more.
    local ok, value = pcall(C_AddOns.GetAddOnMetadata, folder, field)
    value = ok and readable(value) or nil
    value = value and string.match(value, "^%s*(.-)%s*$")
    return value ~= "" and value or nil
end

--- An http or https address that is safe to show and copy, as https, or nil.
function Authors.Address(value)
    value = value and string.gsub(value, "^[Hh][Tt][Tt][Pp][Ss]?://", "https://")
    return value and #value <= MAX_ADDRESS and string.find(value, ADDRESS) and value or nil
end

--- The owner and the repository of a GitHub address, with or without https://, or nil.
function Authors.Repository(value)
    if not value or #value > MAX_ADDRESS then
        return nil
    end
    local rest = string.gsub(value, "^[Hh][Tt][Tt][Pp][Ss]?://", "")
    rest = string.gsub(rest, "^[Ww][Ww][Ww]%.", "")
    local owner, name, after =
        string.match(rest, "^[Gg]it[Hh]ub%.[Cc][Oo][Mm]/([A-Za-z0-9%-%._]+)/([A-Za-z0-9%-%._]+)(.*)$")
    if not owner or NOT_OWNERS[string.lower(owner)] or not string.find(after .. "/", "^[/%?#]") then
        return nil
    end
    name = string.gsub(name, "%.git$", "")
    if string.find(name, "^%.*$") or string.find(owner, "^%.*$") then
        return nil
    end
    return owner, name
end

-- The address in a Discord field, and whether it is Discord's. Many authors leave https:// out.
local function invite(value)
    if value and string.find(value, "^[Dd]iscord%.%a+/") then
        value = "https://" .. value
    end
    local address = Authors.Address(value)
    local host = address and string.match(string.lower(address), "^https://([^/%?#]+)")
    return address, host ~= nil and DISCORD[string.gsub(host, "^www%.", "")] == true
end

-- A website is often that of a library the AddOn was made from, and its author can't help.
local function isLibraryPage(address, folder)
    local own = string.lower(folder)
    if string.find(own, "^lib") or string.find(own, "^ace") then
        return false
    end
    local page = string.match(string.lower(address), "wowace%.com/%a+/([^/%?#]+)")
        or string.match(string.lower(address), "curseforge%.com/wow/addons/([^/%?#]+)")
    return page ~= nil
        and (string.find(page, "^lib") or string.find(page, "^ace%-?3") or string.find(page, "^callbackhandler"))
            ~= nil
end

local function id(value, pattern)
    return value and #value <= MAX_ID and string.match(value, pattern) or nil
end

-- The places an AddOn's own fields name, best first, one of each kind, and the author's note.
local function own(folder)
    local places, kinds = {}, {}
    local function add(kind, address, more)
        if address and not kinds[kind] then
            local place = more or {}
            place.kind, place.address = kind, address
            kinds[kind], places[#places + 1] = true, place
        end
    end
    local function addGitHub(value)
        local owner, name = Authors.Repository(value)
        if owner then
            add("github", "https://github.com/" .. owner .. "/" .. name, { owner = owner, name = name })
        end
        return owner ~= nil
    end
    local function field(name)
        return Authors.Field(folder, name)
    end
    local function addDiscord(value)
        local address, real = invite(value)
        add(real and "discord" or "website", address)
    end

    local wanted = field("X-LightningBug-Report")
    if not addGitHub(wanted) then
        add("page", Authors.Address(wanted))
    end
    addDiscord(field("X-LightningBug-Discord"))
    local github, website = field("X-Github"), field("X-Website")
    local site = Authors.Address(website)
    if site and isLibraryPage(site, folder) then
        site = nil
    end
    if addGitHub(github) then
        if Authors.Repository(website) then
            site = nil -- a repository again: one is enough
        end
    elseif addGitHub(website) then
        site = nil
    end
    addDiscord(field("X-Discord"))
    local curse = id(field("X-Curse-Project-ID"), "^%d+$") or id(field("X-CurseForge-ID"), "^%d+$")
    add("curse", curse and "https://www.curseforge.com/projects/" .. curse)
    local wago = id(field("X-Wago-ID"), "^[A-Za-z0-9]+$")
    add("wago", wago and "https://addons.wago.io/addons/" .. wago)
    local wowi = id(field("X-WoWI-ID"), "^%d+$")
    add("wowi", wowi and "https://www.wowinterface.com/downloads/info" .. wowi)
    add("website", site)
    local mail = field("X-eMail") or field("X-Email")
    add("email", mail and #mail <= MAX_ADDRESS and string.match(mail, "^[A-Za-z0-9%._%%%+%-]+@[A-Za-z0-9%.%-]+%.%a+$"))

    local note = field("X-LightningBug-Note")
    note = note and string.gsub(note, "%c", " ")
    note = note and ns.Report.Cut(note, MAX_NOTE)
    return places, note
end

-- A library that stands alone: its author can't help with the AddOn that needs it.
local function isLibrary(folder)
    return string.find(folder, "^!*Lib[%u%d_%-]") ~= nil
        or string.find(folder, "^Ace%-?3") ~= nil
        or string.find(folder, "^CallbackHandler") ~= nil
end

-- The AddOn a module belongs to: its Group, else the first one it can't run without, libraries left out. Returns
-- it and how.
local function parentOf(folder)
    local group = Authors.Field(folder, "Group")
    if group and group ~= folder then
        return group, "group"
    end
    if C_AddOns and C_AddOns.GetAddOnDependencies then
        -- A question, as above.
        local found = { pcall(C_AddOns.GetAddOnDependencies, folder) }
        for i = 2, found[1] and #found or 0 do
            local name = readable(found[i])
            if name and name ~= "" and name ~= folder and not isLibrary(name) then
                return name, "dependency"
            end
        end
    end
    return nil
end

--- Where a report about the AddOn in `folder` can go: { folder, places, note, from, how }.
---   places  { { kind, address }, ... }, best first. kind: github (with owner and name), page, discord, curse, wago,
---           wowi, website or email. May be empty.
---   note    what the author wants to know, or nil
---   from    the AddOn the places are really of, when `folder` names none itself; how: "group" or "dependency"
function Authors.For(folder)
    if type(folder) ~= "string" then
        return { places = {} }
    end
    local places, note = own(folder)
    if #places > 0 or note then
        return { folder = folder, places = places, note = note }
    end
    local parent, how = parentOf(folder) -- one step, never further
    if parent then
        places, note = own(parent)
        if #places > 0 then
            return { folder = folder, places = places, note = note, from = parent, how = how }
        end
    end
    return { folder = folder, places = {} }
end
