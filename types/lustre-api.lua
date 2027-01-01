---@meta
-- LuaLS annotations for LustreAPI, what Lustre offers other AddOns. addons/Lustre/API.md says it in full. Never loaded
-- by the game. A proposal until the first release of Lustre. All Rights Reserved: no license to copy this file has been
-- given yet (API.md, "Two things are not decided yet").

---@class LustreAPI
---@field versions table<string, integer[]> versions.InfoBar is { major, minor }; only to read
LustreAPI = {}

---@alias LustreInfoBar.Refusal
---| "addon" # there is no AddOn with that folder
---| "version" # the major or the minor is not a number
---| "old" # this Lustre is older than what you ask for
---| "gone" # the support of that major has ended
---| "off" # DaylightUI does not let Lustre run

--- The handle for the Info Bar, or nil and why. The same AddOn and major get the same handle.
---@param addon string the folder of your AddOn
---@param major integer
---@param minor integer the lowest one that has what you use
---@return LustreInfoBar? bar
---@return LustreInfoBar.Refusal? why
function LustreAPI.InfoBar(addon, major, minor) end

--- Writes in chat what Lustre knows of your AddOn: for you, not for players.
---@param addon string
function LustreAPI.Check(addon) end

--- Its calls are written with a dot.
---@class LustreInfoBar
---@field Add fun(key: string, item: LustreInfoBar.Item): boolean, string? offers an item; false and what was wrong
---@field Update fun(key: string) something changed: read it again
---@field Get fun(key: string, setting: string): any one of the item's settings, or its default
---@field Set fun(key: string, setting: string, value: any): boolean saves one; false before login or when it does not fit
---@field IsShown fun(key: string): boolean it stands on a bar that is shown
---@field IsUpright fun(key: string): boolean that bar is upright

---@alias LustreInfoBar.Get fun(setting: string): any
---@alias LustreInfoBar.Color
---| "TEXT"
---| "VALUE"
---| "LABEL"
---| "TITLE"
---| "GOOD"
---| "WARN"
---| "BAD"
---| "OFF"
---| number[]
---@alias LustreInfoBar.Icon string|number|{ atlas: string }
---@alias LustreInfoBar.Setting boolean|number|string|number[]

---@class LustreInfoBar.Item
---@field name string
---@field cells fun(get: LustreInfoBar.Get): string|number|LustreInfoBar.Cell[]|nil
---@field label? string|false
---@field icon? LustreInfoBar.Icon|fun(get: LustreInfoBar.Get): LustreInfoBar.Icon?
---@field events? (string|string[])[]
---@field event? fun(event: string, ...: any): boolean?
---@field every? number
---@field start? fun()
---@field stop? fun()
---@field available? fun(): boolean?
---@field defaults? table<string, LustreInfoBar.Setting>
---@field options? LustreInfoBar.Row[]
---@field tooltip? fun(tip: LustreInfoBar.Tip, get: LustreInfoBar.Get)
---@field click? fun(button: "LeftButton"|"RightButton", frame: Frame)

---@class LustreInfoBar.Cell
---@field text? string|number
---@field color? LustreInfoBar.Color
---@field dim? boolean
---@field icon? LustreInfoBar.Icon|false
---@field label? string|number|false
---@field bar? LustreInfoBar.Bar

---@class LustreInfoBar.Bar
---@field value number
---@field max number
---@field color? LustreInfoBar.Color

---@alias LustreInfoBar.Row LustreInfoBar.Switch|LustreInfoBar.Slider|LustreInfoBar.ColorRow|LustreInfoBar.Choice|LustreInfoBar.TextRow

---@class LustreInfoBar.Switch
---@field type "switch"
---@field key string
---@field label string
---@field desc? string
---@field hidden? fun(get: LustreInfoBar.Get): boolean?
---@field disabled? fun(get: LustreInfoBar.Get): boolean?

---@class LustreInfoBar.Slider
---@field type "slider"
---@field key string
---@field label string
---@field desc? string
---@field hidden? fun(get: LustreInfoBar.Get): boolean?
---@field disabled? fun(get: LustreInfoBar.Get): boolean?
---@field min number
---@field max number
---@field step? number

---@class LustreInfoBar.ColorRow
---@field type "color"
---@field key string
---@field label string
---@field desc? string
---@field hidden? fun(get: LustreInfoBar.Get): boolean?
---@field disabled? fun(get: LustreInfoBar.Get): boolean?

---@class LustreInfoBar.Choice
---@field type "choice"
---@field key string
---@field label string
---@field desc? string
---@field hidden? fun(get: LustreInfoBar.Get): boolean?
---@field disabled? fun(get: LustreInfoBar.Get): boolean?
---@field choices LustreInfoBar.Option[]

---@class LustreInfoBar.TextRow
---@field type "text"
---@field label string
---@field hidden? fun(get: LustreInfoBar.Get): boolean?

---@class LustreInfoBar.Option
---@field id string|number
---@field label string

---@class LustreInfoBar.Line
---@field icon? LustreInfoBar.Icon
---@field left? string|number
---@field right? string|number
---@field color? LustreInfoBar.Color
---@field rightColor? LustreInfoBar.Color
---@field dim? boolean

--- What a tooltip is written on. Its calls are written with a colon, and only while your function runs.
---@class LustreInfoBar.Tip
local Tip = {}

---@param name string
---@param value? string|number
function Tip:Title(name, value) end

---@param text string
function Tip:Head(text) end

---@param row LustreInfoBar.Line
function Tip:Row(row) end

---@param value number
---@param max number
---@param text? string|number
---@param color? LustreInfoBar.Color
function Tip:Bar(value, max, text, color) end

---@param text string|number
---@param color? LustreInfoBar.Color
function Tip:Text(text, color) end

---@param rows LustreInfoBar.Line[]
---@param max? integer 12 when left out
function Tip:List(rows, max) end

---@param count integer
function Tip:More(count) end

function Tip:Rule() end

---@param words string
function Tip:Click(words) end
