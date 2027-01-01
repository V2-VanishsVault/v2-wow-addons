-- luacheck configuration for the AddOns and their tests.
-- The game runs Lua 5.1. luacheck accepts some newer syntax, so `bun run lint:parse` checks that too.

std = "lua51"
max_line_length = 120
codes = true

exclude_files = {
    "addons/*/Libs/**",
    -- Third-party libraries only the specs load, unmodified (tests/vendor/README.md).
    "tests/vendor/**",
    ".cache/**",
    "node_modules/**",
    "dist/**",
    "reference/**",
    -- Bun tooling and its fixtures.
    "tools/forever-api/**",
    -- LuaLS annotation stubs (`---@meta`): never loaded by the game or the tests, and they declare
    -- the game's own read-only globals on purpose.
    "types/**",
}

-- The only globals our AddOns may create (forever-lua.md, ADR-0003). Anything else needs
-- an ADR and an entry here.
globals = {
    "LightningBugDB",
    -- Lustre's gold by source and day, for each character (ADR-0137)
    "LustreLedgerDB",
    -- and what guild members and friends did, by guild (InfoBar/Activity/)
    "LustreActivityDB",
    -- and the player's own looks, for every character (Presets/Presets.lua)
    "LustrePresetsDB",
    -- What the player has seen of each AddOn's welcome and news (Welcome/Window.lua, ADR-0198)
    "LustreWelcomeDB",
    -- The points of the flight under way, for a /reload in the air (Flights/Route.lua, ADR-0199)
    "LustreFlightDB",
    "GuideTandemWelcomeDB",
    "SundryWelcomeDB",
    -- The list of Lustre Circles, for a client that does not hand out its table (ADR-0152)
    "LustreCirclesPack",
    -- The same for Lustre Postcards
    "LustrePostcardsPack",
    -- What other AddOns may use of Lustre (InfoBar/Public.lua, addons/Lustre/API.md)
    "LustreAPI",
    -- What Sundry keeps for each character, such as trades (Core/Plugin.lua, ADR-0183)
    "SundryCharDB",
    "SLASH_LIGHTNINGBUG1",
    "SLASH_LIGHTNINGBUG2",
    SlashCmdList = { other_fields = true },
}

-- WoW globals we read. Check each with `bun run api <name>` before adding it.
read_globals = {
    -- Lua extensions the client adds
    "strsplit",
    "strjoin",
    "strtrim",
    "strmatch",
    "tinsert",
    "tremove",
    "wipe",
    "date",
    "time",
    "debugstack",
    "debuglocals",
    "debugprofilestop",
    "newproxy",
    "issecretvalue",
    "canaccessvalue",
    "canaccesstable",
    "geterrorhandler",
    "seterrorhandler",
    "CallErrorHandler",
    "GetCallstackHeight",
    "GetErrorCallstackHeight",
    "hooksecurefunc",
    "CopyTable",

    -- Client, units, time
    "GetBuildInfo",
    "GetLocale",
    "IsMacClient",
    "WOW_PROJECT_ID",
    "WOW_PROJECT_CAMELOT",
    "GetTime",
    "UnitName",
    -- Guide Tandem (Core/Rivals.lua): the character whose AddOns it turns off, in the player's click (ADR-0124)
    "UnitGUID",
    "GetRealmName",
    "GetTimePreciseSec",
    "GetNormalizedRealmName",
    "InCombatLockdown",
    "Enum",
    "C_AddOns",
    -- Blizzard_SharedXML/EventUtil.lua: Guide Tandem waits for guide AddOns that load late, without a frame of its own
    "EventUtil",
    -- Lustre asks which events an item of another AddOn may hear (InfoBar/Public.lua)
    "C_EventUtils",
    "C_RestrictedActions",
    "C_StringUtil",
    "C_Timer",
    "C_UI",
    "C_Weather",

    -- UI
    "CreateFrame",
    "UIParent",
    "GameTooltip",
    "DEFAULT_CHAT_FRAME",
    "STANDARD_TEXT_FONT",
    -- Blizzard_SharedXMLBase/Color.lua: ColorMixin objects for Texture:SetGradient and color animations
    "CreateColor",
    -- Class info (Lustre's ExampleColors.lua). GetNumClasses and GetClassInfo are undocumented but
    -- used by Blizzard's own Classic UI; C_CreatureInfo and UnitClass are in the API docs.
    "GetNumClasses",
    "GetClassInfo",
    "C_CreatureInfo",
    "UnitClass",
    -- Lustre asks whether your own power is rage (GradientLooks.lua)
    "UnitPowerType",
    "UnitClassification",
    -- Lustre's circles (Circles.lua): a unit's class, the screen's size, the player's face on the page
    "UnitClassBase",
    "UnitIsPlayer",
    "GetPhysicalScreenSize",
    "SetPortraitTexture",
    -- and the character's talents, asked as Blizzard's own talent window does; checked before use
    "C_SpecializationInfo",
    "C_Traits",
    -- how many talent sets there are, and the game's names for them (the Info Bar's Spec.lua)
    "GetNumSpecGroups",
    "DUAL_SPEC_PRIMARY",
    "DUAL_SPEC_SECONDARY",
    -- Lustre's arrows (MapArrows.lua): the two maps, and where the player is and looks; checked before use
    "Minimap",
    "WorldMapFrame",
    "GetPlayerFacing",
    "GetCVarBool",
    "C_Map",
    -- Lustre's 3D looks (Finishes.lua): finds the bars made before a look was picked; checked before use
    "EnumerateFrames",
    -- Lustre's Info Bar (InfoBar/): the pointer while an item is dragged
    "GetCursorPosition",
    "IsMouseButtonDown",
    "IsShiftKeyDown",
    -- and what its items show. GetProfessions and GetProfessionInfo are not in Blizzard's docs, but its own code
    -- calls them. MinimapCluster, GameTimeFrame and the Toggle functions are Blizzard's frames and windows.
    "BNConnected",
    "BNGetNumFriends",
    "BreakUpLargeNumbers",
    "C_Bank",
    "C_BattleNet",
    "C_Calendar",
    "C_ChatInfo",
    "C_Club",
    "C_Container",
    "C_CurrencyInfo",
    "C_DateAndTime",
    "C_EncounterJournal",
    "C_FriendList",
    "C_GuildInfo",
    "C_Item",
    "C_MerchantFrame",
    "C_PartyInfo",
    "C_PvP",
    "C_QuestLog",
    "C_SkillInfo",
    "C_Spell",
    "C_Texture",
    "C_TooltipInfo",
    "C_TradeSkillUI",
    "ChatFrameUtil",
    "Constants",
    "EJ_GetEncounterInfoByIndex",
    "GameRulesUtil",
    "GameTimeFrame",
    "GetAchievementInfo",
    -- Lustre's banner for achievements (Banners/Achievements.lua)
    "ACHIEVEMENT_FLAGS_TOAST_ON_REPEAT_COMPLETION",
    "ACHIEVEMENT_UNLOCKED",
    "AchievementAlertSystem",
    "AlertFrame_ShowNewAlert",
    "bit",
    "EventToastManagerFrame",
    "GetAchievementCategory",
    "GetCategoryInfo",
    "InCinematic",
    "IsInCinematicScene",
    "MovieFrame",
    "GetAddOnMemoryUsage",
    "GetBindLocation",
    "GetFramerate",
    "GetGameTime",
    "GetGuildInfo",
    "GetInboxHeaderInfo",
    "GetInboxInvoiceInfo",
    "GetInboxNumItems",
    "GetInstanceInfo",
    "GetInventoryItemDurability",
    "GetInventoryItemID",
    "GetInventoryItemLink",
    "GetInventoryItemQuality",
    "GetInventoryItemTexture",
    "GetLatestThreeSenders",
    "GetLootThreshold",
    "GetMaxPlayerLevel",
    "GetMerchantItemCostInfo",
    "GetMerchantItemCostItem",
    "GetMerchantNumItems",
    "GetMinimapZoneText",
    "GetMoney",
    "GetNetStats",
    "GetNumGroupMembers",
    "GetNumGuildMembers",
    "GetNumGuildNews",
    "GetNumSubgroupMembers",
    "GetOptOutOfLoot",
    "GetPVPTimer",
    "GetPlayerInfoByGUID",
    "GetProfessionInfo",
    "GetProfessions",
    "GetQuestLogRewardXP",
    "GetRealZoneText",
    "GetRepairAllCost",
    "GetServerTime",
    "GetShapeshiftForm",
    "GetSubZoneText",
    "GetUnitSpeed",
    "GetXPExhaustion",
    "GetZoneText",
    "HasNewMail",
    "ITEM_QUALITY_COLORS",
    "IsInGroup",
    "IsIndoors",
    "IsInGuild",
    "IsInInstance",
    "IsInRaid",
    "IsMounted",
    "IsPVPTimerRunning",
    "IsResting",
    "IsSwimming",
    "IsXPUserDisabled",
    "LE_PARTY_CATEGORY_INSTANCE",
    "MinimapCluster",
    "OpenProfessionUIToSkillLine",
    "QueryGuildNews",
    "SetLootThreshold",
    "ToggleCharacter",
    "ToggleFriendsFrame",
    "ToggleGuildFrame",
    "ToggleProfessionsBook",
    "ToggleTimeManager",
    "ToggleWorldMap",
    "UnitArmor",
    "UnitAttackPower",
    "UnitDefenseSkill",
    "UnitHealthMax",
    "UnitIsConnected",
    "UnitIsGroupLeader",
    "UnitIsPVP",
    "UnitIsPVPFreeForAll",
    "UnitLevel",
    "UnitOnTaxi",
    "UnitFactionGroup",
    "UnitStat",
    "UnitXP",
    "UnitXPMax",
    "UpdateAddOnMemoryUsage",
    -- No EventRegistry here: Lightning Bug must never listen to BugGrabber's events (ADR-0022).
    -- A file that needs it gets it alone, with a reason, below this list.
    -- Lightning Bug's Escape checks (Window.lua): the player's cast and channel (documented), and two
    -- undocumented FrameXML functions, always type-checked: SpellIsTargeting (a spell waiting for a
    -- target) and StaticPopup_ForEachShownDialog (popups). Menu is Blizzard_Menu's table: only
    -- Menu.GetManager():CloseMenus() is called (Button.lua).
    "UnitCastingInfo",
    "UnitChannelInfo",
    "SpellIsTargeting",
    "Menu",
    -- MenuUtil (Blizzard_Menu/MenuUtil.lua): Lightning Bug's button menu calls only
    -- MenuUtil.CreateContextMenu, type-checked and pcall'd, never written onto (ADR-0097)
    "MenuUtil",
    "StaticPopup_ForEachShownDialog",
    -- Localized class names, read only (Lustre's ExampleColors.lua)
    "LOCALIZED_CLASS_NAMES_MALE",
    -- Blizzard_FrameXMLBase: the classes that can be played, read only (Lustre's ExampleColors.lua)
    "CLASS_SORT_ORDER",
    "PlaySound",
    "PlaySoundFile",
    -- The keys of a copy, held or not (Lightning Bug's Window.lua, ADR-0146); type-checked before use
    "IsControlKeyDown",
    "IsMetaKeyDown",
    "SOUNDKIT",
    -- Blizzard's error frame and its queue, read once by Lightning Bug's back-fill (ADR-0022)
    "ScriptErrorsFrame",
    "ScriptErrors",

    -- Libraries and other AddOns we only read
    "LibStub",
    "DaylightUI", -- the host Lustre and Guide Tandem plug into, and an optional look for Lightning Bug (ADR-0103, ADR-0105)
    "DaylightGuides", -- the flags of Glowey's DaylightUI plugins, read by Guide Tandem (ADR-0124)
    "BugGrabber", -- detection only (ADR-0022): Lightning Bug checks that it exists, never reads it
}

-- The test tool that asks the game our plans' open questions (tools/probe/README.md). Never shipped.
files["tools/probe/LustreProbe/**"] = {
    globals = { "LustreProbeDB", "LustreProbeCharDB", "SLASH_LUSTREPROBE1" },
    read_globals = { "C_CVar" },
    max_line_length = 128, -- its long texts are for the window
}
files["tools/probe/test.lua"] = { std = "luajit", globals = { "setfenv" }, self = false }

-- The Overview pages' text (scripts/overview.ts): a sentence is one string.
files["addons/*/Overview.lua"] = { max_line_length = false }
-- So are the words of the welcome and the news (scripts/welcome.ts).
files["addons/*/Welcome/Words.lua"] = { max_line_length = false }
files["addons/*/Welcome/Window.lua"] = {
    read_globals = { "C_PlayerInteractionManager", "IsPlayerMoving", "UnitIsDeadOrGhost" },
}
-- The parts scripts/overview.ts puts into each page, inside a table called Overview.
files["tools/overview/**"] = {
    globals = { "Overview" },
    read_globals = { "C_PlayerInteractionManager", "IsPlayerMoving", "UnitIsDeadOrGhost" },
}

-- The ring round the minimap follows the map's size in Edit Mode, which only this callback tells (ADR-0143).
files["addons/Lustre/DayArc/Arc.lua"] = { read_globals = { "EventRegistry" } }

-- A cast whose times the game keeps to itself, handed on to its own swipe (ADR-0155).
files["addons/Lustre/Cursor/Ring.lua"] = { read_globals = { "UnitCastingDuration", "UnitChannelDuration" } }

-- The game's own words and the name of who interrupted a cast (ADR-0160).
files["addons/Lustre/CastBar/Words.lua"] =
    { read_globals = { "CHANNELING", "INTERRUPTED", "SPELL_INTERRUPTED_BY", "UnitNameFromGUID" } }
files["addons/Lustre/CastBar/Example.lua"] = { read_globals = { "SPELL_INTERRUPTED_BY" } }
files["addons/Lustre/CastBar/Page.lua"] = { read_globals = { "SPELL_INTERRUPTED_BY" } }
files["addons/Lustre/CastBar/Schools.lua"] = { read_globals = { "C_SpellBook" } } -- is it a spell of the class

-- Packs a look into a text and back (docs/plan/presets.md).
files["addons/Lustre/Presets/Text.lua"] = { read_globals = { "C_EncodingUtil" } }

-- Writes a number the short way, a secret one too (docs/plan/combat-text.md).
files["addons/Lustre/CombatText/Lines.lua"] = { read_globals = { "AbbreviateNumbers" } }
files["addons/Lustre/CombatText/Guess.lua"] = { read_globals = { "UnitExists" } } -- a hit may be the pet's

-- Lustre's tooltips: who the card is about, and whether the game keeps it secret (docs/plan/lustre-tooltips.md).
files["addons/Lustre/Tooltips/*.lua"] = {
    read_globals = {
        "C_Secrets",
        "UnitExists",
        "UnitIsBossMob",
        "UnitIsFriend",
        "UnitIsUnit",
        "UnitIsVisible",
        "UnitReaction",
    },
}

-- What each AddOn costs, from the game's own profiler.
files["addons/!LightningBug/Profile.lua"] = { read_globals = { "C_AddOnProfiler" } }
-- The pages Globals and CVars only ask: who wrote a name, and what each setting is. issecurevariable is not in
-- Blizzard's docs (research 43 measured it).
files["addons/!LightningBug/Globals.lua"] = { read_globals = { "issecurevariable" } }
files["addons/!LightningBug/CVars.lua"] = { read_globals = { "C_CVar", "ConsoleGetAllCommands" } }

-- Sundry's helpers (docs/plan/helpers-addon.md), each with the calls only it needs. Blizzard's own code calls those
-- of macros and trades; its docs leave them out.
files["addons/Sundry/LevelPicture.lua"] = { read_globals = { "Screenshot" } }
files["addons/Sundry/Macros.lua"] = {
    read_globals = {
        "C_PlayerInfo",
        "CreateMacro",
        "EditMacro",
        "GetMacroInfo",
        "GetNumMacros",
        "ITEM_CONJURED",
        "MacroFrame",
        "PickupMacro",
    },
}
files["addons/Sundry/Riding.lua"] = {
    -- DaylightArmory: another author's AddOn. Only asked whether it saves gear by itself, never written to.
    read_globals = {
        "C_EquipmentSet",
        "CursorHasItem",
        "DaylightArmory",
        "IsInventoryItemLocked",
        "UnitIsDeadOrGhost",
    },
}
files["addons/Sundry/Invite.lua"] = { read_globals = { "Ambiguate", "IsGuildMember", "LE_PARTY_CATEGORY_HOME" } }
files["addons/Sundry/Trades.lua"] = {
    read_globals = {
        "ERR_TRADE_COMPLETE",
        "GetGameMessageInfo",
        "GetPlayerTradeMoney",
        "GetTargetTradeMoney",
        "GetTradePlayerItemInfo",
        "GetTradePlayerItemLink",
        "GetTradeTargetItemInfo",
        "GetTradeTargetItemLink",
    },
}
files["addons/Sundry/Thanks.lua"] = {
    read_globals = {
        "C_Secrets",
        "C_UnitAuras",
        "UNKNOWNOBJECT",
        "UnitInParty",
        "UnitInRaid",
        "UnitIsAFK",
        "UnitIsUnit",
        "UnitTokenFromGUID",
    },
}
files["addons/Sundry/ThanksBack.lua"] = {
    read_globals = { "C_SpellBook", "C_UnitAuras", "UnitCanAssist", "UnitIsDeadOrGhost" },
}

-- Runs the Cursor page's real Lua in plain LuaJIT, with stand-ins for the few game functions it calls.
files["scripts/cursor-sheet.lua"] = {
    std = "luajit",
    globals = { "CreateFrame", "CreateColor", "GetTime", "UnitClass", "issecretvalue" },
    self = false,
}

-- The same for the banners.
files["scripts/banner-sheet.lua"] = {
    std = "luajit",
    globals = { "CreateFrame", "CreateColor", "GetTime", "UnitClass", "issecretvalue" },
    self = false,
}
files["scripts/thanks-card-sheet.lua"] = { std = "luajit", globals = { "Harness" } }
files["scripts/scene-sheet.lua"] = {
    std = "luajit",
    globals = { "CreateFrame", "CreateColor", "issecretvalue" },
}

-- The same for Day and Night.
files["scripts/day-arc-sheet.lua"] = {
    std = "luajit",
    globals = { "CreateFrame", "CreateColor", "issecretvalue" },
    self = false,
}

-- The same for the art on the frames.
files["scripts/frame-art-sheet.lua"] = {
    std = "luajit",
    globals = { "CreateFrame", "C_Timer", "issecretvalue" },
    self = false,
}

-- Tests run in plain LuaJIT and drive the stubs, so they may use the debug and file libraries and
-- define the spec helpers.
files["tests/**"] = {
    std = "luajit",
    globals = { "describe", "it", "pending", "before_each", "after_each", "assert", "Harness", "setfenv" },
    allow_defined_top = true,
    self = false,
    max_line_length = 140,
}
