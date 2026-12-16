-- BetterCharacterOverview.lua: the namespace, defaults, shared state, small helpers, the debug log and Guard.
-- See ARCHITECTURE.md.
BetterCharacterOverview = {}
local BCO = BetterCharacterOverview

-- Helpers a later file needs: each file exports its own at its end and
-- imports what it uses at its top.
BCO.internal = {}
local I = BCO.internal

BCO.name = "BetterCharacterOverview"
BCO.version = "2.3.3"
BCO.savedVarVersion = 2


BCO.defaults = {
    characters = {},
    shared = {
        bank = { items = {}, updated = 0 },
        storage = {},
        houses = {},
        guildListings = {},
        currencies = {
            bank = {},
            updated = 0,
        },
    },
    settings = {
        categoryIndex = 1,
        -- Furnishing section headers: "Category - Subcategory" (true) or
        -- the top-level furniture category only (false). /bcosub toggles.
        furnishingSubcategories = true,
        -- BCO's row of counts on every item tooltip. /bcotips toggles; it
        -- takes effect at the next UI load.
        tooltipCounts = true,
        -- R1 past the Inventory's last tab opens All Inventories. /bcotab
        -- toggles, at once.
        tabDoorway = true,
    },
}

BCO.categories = {
    { key = "all", name = "ALL ITEMS" },
    { key = "currencies", name = "CURRENCIES" },
    { key = "supplies", name = "SUPPLIES" },
    { key = "slottable", name = "SLOTTABLE ITEMS" },
    { key = "furnishings", name = "FURNISHINGS" },
    { key = "companion", name = "COMPANION ITEMS" },
    { key = "quest", name = "QUEST ITEMS" },
    { key = "weapons", name = "WEAPONS" },
    { key = "apparel", name = "APPAREL" },
    { key = "materials", name = "MATERIALS" },
    { key = "misc", name = "MISCELLANEOUS" },
}

BCO.categoryIcons = {
    -- All Items is a BCO-only category, so it keeps ESO's general inventory bag icon.
    all = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_all.dds",
    currencies = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_currencies.dds",

    -- These paths match ESO's native gamepad Inventory category list.
    supplies = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_all.dds",
    materials = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_materials.dds",
    slottable = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_quickslot.dds",
    furnishings = "EsoUI/Art/Crafting/Gamepad/gp_crafting_menuIcon_furnishings.dds",
    companion = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_companionItems.dds",
    quest = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_quest.dds",
    weapons = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_weapons.dds",
    apparel = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_apparel.dds",

    -- Miscellaneous is a BCO category rather than a native root category,
    -- but ESO provides this matching inventory icon.
    misc = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_miscellaneous.dds",
}

BCO.active = false
BCO.bankOpen = false
BCO.activeBankBag = nil
BCO.scanPending = false
BCO.houseScanToken = 0
BCO.houseScanScheduled = false
BCO.tradingHouseOpen = false
BCO.listingScanScheduled = false
BCO.indexToken = 0
BCO.indexReady = false
BCO.indexDirty = true
BCO.indexBuilding = false
BCO.aggregatedItems = {}
BCO.filteredItems = {}
BCO.selectedCategoryKey = "all"
BCO.selectedCategoryName = "ALL ITEMS"
BCO.tooltipRefreshGeneration = 0
BCO.currencyTooltipGeneration = 0
BCO.renderedItemTooltipKey = nil
BCO.indexRebuildGeneration = 0
BCO.searchText = ""
BCO.searchRefreshGeneration = 0
BCO.locationViewExpanded = false
BCO.expandedLocationItemKey = nil
BCO.previewingFurnishingItemLink = nil
BCO.previewingFurnishingItemKey = nil
BCO.furnishingPreviewConfirmed = false
BCO.lastSelectedItemData = nil
BCO.firstItemEntryData = nil
BCO.itemSelectionGeneration = 0
BCO.previewSelectionGeneration = 0
BCO.furnishingPreviewSettleMS = 90
BCO.collapsedLocationRows = 2
BCO.collapsedLocationBodyRows = 3

-- Square cycles the source used by the read-only account inventory list.
-- Character Items includes both backpack and equipped locations.
-- Storage includes housing storage chests/coffers, the Furnishing Vault,
-- and furnishings placed in owned houses.
-- Listed shows the player's own guild store sell listings per guild.
BCO.inventoryFilters = {
    {
        key = "all",
        keybindName = "All",
    },
    {
        key = "bank",
        keybindName = "Banked",
    },
    {
        key = "backpack",
        keybindName = "Characters",
    },
    {
        key = "storage",
        keybindName = "Storage",
    },
    {
        key = "listings",
        keybindName = "Listed",
    },
}
BCO.inventoryFilterIndex = 1

-- ZO_SharedGamepadEntry_OnSetup only ipairs() this, so every BCO row can
-- share one empty table instead of allocating its own per list refresh.
local EMPTY_STATUS_INDICATOR_ICONS = {}

local function Msg(text)
    if d then
        d(string.format(
            "|c66CCFF[Better Character Overview]|r %s",
            tostring(text)
        ))
    end
end

local function Lower(text)
    text = tostring(text or "")
    return zo_strlower and zo_strlower(text) or string.lower(text)
end


local function Trim(text)
    text = tostring(text or "")
    return text:match("^%s*(.-)%s*$") or ""
end

-- ESO item-name APIs can return localization grammar markers such as ^p and
-- ^n. Native inventory screens resolve those markers through the tooltip item
-- name formatter before putting the text into a list entry.
local function FormatItemName(name)
    name = Trim(name)

    if name == "" then
        return "Unknown Item"
    end

    if zo_strformat then
        if SI_TOOLTIP_ITEM_NAME then
            local ok, formattedName = pcall(
                zo_strformat,
                SI_TOOLTIP_ITEM_NAME,
                name
            )

            if ok
                and type(formattedName) == "string"
                and formattedName ~= ""
            then
                return formattedName
            end
        end

        -- This also resolves grammar markers on older API builds where the
        -- tooltip formatter constant is not exposed at addon load time.
        local ok, formattedName = pcall(
            zo_strformat,
            "<<1>>",
            name
        )

        if ok
            and type(formattedName) == "string"
            and formattedName ~= ""
        then
            return formattedName
        end
    end

    return name
end

local function Now()
    return GetTimeStamp and GetTimeStamp() or 0
end

local function CharacterId()
    return GetCurrentCharacterId and tostring(GetCurrentCharacterId()) or nil
end

local function CharacterName()
    local name = GetUnitName and GetUnitName("player") or "Unknown Character"
    return zo_strformat and zo_strformat("<<1>>", name) or name
end

-- The LibConsoleLogger logger while /bcolog is on and that library is
-- installed, else nil.
local function DebugLogger()
    local settings = BCO.savedVars and BCO.savedVars.settings

    if not settings or settings.listingLog ~= true then
        return nil
    end

    local lib = rawget(_G, "LibConsoleLogger")

    if type(lib) ~= "table" or type(lib.For) ~= "function" then
        return nil
    end

    local okLogger, logger = pcall(lib.For, lib, BCO.name)

    if okLogger
        and type(logger) == "table"
        and type(logger.Buffer) == "function"
    then
        return logger
    end

    return nil
end

-- Lines for a LibConsoleLogger export, written only while /bcolog is on
-- and that library is installed.
local function DebugLog(prefix, fmt, ...)
    local logger = DebugLogger()

    if not logger then
        return
    end

    local okText, text = pcall(string.format, fmt, ...)

    if okText then
        pcall(logger.Buffer, logger, prefix .. text)
    end
end

local function ListingLog(fmt, ...)
    DebugLog("listings: ", fmt, ...)
end

-- True while /bcolog is on: the test a caller makes before it gathers
-- anything for a line, so a log that is off costs two table reads.
local function LogOn()
    local settings = BCO.savedVars and BCO.savedVars.settings

    return settings ~= nil and settings.listingLog == true
end

local function TooltipLog(fmt, ...)
    DebugLog("tooltip: ", fmt, ...)
end

local function HeldLog(fmt, ...)
    DebugLog("held: ", fmt, ...)
end

local function MemoryLog(fmt, ...)
    DebugLog("memory: ", fmt, ...)
end

-- The add-on memory pool every console add-on shares, in MB; nil where the
-- game gives no figure (PC).
local function PoolMB()
    local getUsed = rawget(_G, "GetTotalUserAddOnMemoryPoolUsageMB")

    if type(getUsed) ~= "function" then
        return nil
    end

    local ok, used = pcall(getUsed)

    return ok and type(used) == "number" and used or nil
end

-- The whole Lua heap in MB, the game's own UI included.
local function HeapMB()
    local ok, kilobytes = pcall(collectgarbage, "count")

    return ok and type(kilobytes) == "number" and kilobytes / 1024 or nil
end

local function MemoryFigure(megabytes)
    return megabytes and string.format("%.1f", megabytes) or "?"
end

local function GameMs()
    return GetGameTimeMilliseconds and GetGameTimeMilliseconds() or 0
end

-- One line a step of the way into and out of All Inventories, with the
-- game's clock, the scene and the memory at that moment, written only while
-- /bcolog is on: where the UI goes away, or the pool jumps, the last line
-- says how far it got. Scaffolding of the tab doorway's probe.
local function StepLog(fmt, ...)
    if not LogOn() then
        return
    end

    local okText, text = pcall(string.format, fmt, ...)
    local manager = rawget(_G, "SCENE_MANAGER")
    local scene = manager and manager:GetCurrentScene()

    DebugLog(
        "step: ",
        "%s | game clock %d ms, scene %s, add-on pool %s MB, Lua heap %s MB",
        okText and text or tostring(fmt),
        GameMs(),
        scene and scene:GetName() or "none",
        MemoryFigure(PoolMB()),
        MemoryFigure(HeapMB())
    )
end

-- Errors on the console raise nothing the player sees, and one thrown from a
-- callback the game makes (a scene's state change, a keybind, a hook) ends
-- the game's own work at that point. Every such entry point of BCO's goes
-- through Guard: the error is kept for /bcostatus and the debug log, and
-- the game carries on.
BCO.errors = { count = 0, last = nil }

---@param name string what the function is, for the error line
---@param fn function
---@return function guarded returns fn's first two results, or nil after an error
local function Guard(name, fn)
    return function(...)
        local ok, first, second = pcall(fn, ...)

        if ok then
            return first, second
        end

        BCO.errors.count = BCO.errors.count + 1
        BCO.errors.last = name .. ": " .. tostring(first)
        DebugLog("error: ", "%s", BCO.errors.last)
        return nil
    end
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.CharacterId = CharacterId
I.CharacterName = CharacterName
I.DebugLog = DebugLog
I.DebugLogger = DebugLogger
I.EMPTY_STATUS_INDICATOR_ICONS = EMPTY_STATUS_INDICATOR_ICONS
I.FormatItemName = FormatItemName
I.GameMs = GameMs
I.Guard = Guard
I.HeapMB = HeapMB
I.HeldLog = HeldLog
I.ListingLog = ListingLog
I.LogOn = LogOn
I.Lower = Lower
I.MemoryFigure = MemoryFigure
I.MemoryLog = MemoryLog
I.Msg = Msg
I.Now = Now
I.PoolMB = PoolMB
I.StepLog = StepLog
I.TooltipLog = TooltipLog
I.Trim = Trim
