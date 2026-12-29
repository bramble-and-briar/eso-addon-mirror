-- Fury's Armory Toolset: its tiles in Fury's Command Center.

local A = FurysArmory
local I = A.setupInner
local S = I.S

-- This addon's tiles in Fury's Command Center (an optional addon), registered once every addon has
-- loaded. Each counts only while Armory Toolset is on, for the character you are on.
local ENCHANT_EVERY = 30   -- seconds between enchant checks (each one matches the whole build)

-- Whether an armory slot of this name still holds spent skill points, so loading it reads its passives.
local function SlotToRead(name)
    local low = zo_strlower(name)
    for b = 1, GetNumUnlockedArmoryBuilds() do
        local slot = zo_strlower(zo_strformat("<<1>>", GetArmoryBuildName(b)))
        local same = slot ~= "" and (low == slot or low == slot .. " (armory)")
        if same and A.SlotSkillPoints(b) > 0 then return true end
    end
    return false
end

-- "From armory" builds that still have no passives and can get them (A.KeepArmoryFull fills them in
-- when the armory build is loaded once). The others would stay here for ever.
function A.PassivesUnread()
    local list = {}
    for _, var in pairs(A.Char().vars) do
        local partial = var.fromArmory and var.snap and var.snap.partial
        if partial and SlotToRead(var.name) then list[#list + 1] = var.name end
    end
    table.sort(list)
    return list
end

local function SetupOpen()
    local s = S()
    return s ~= nil and s.started == true and not s.finished
end

local enchantKept = { at = 0 }
local function WrongEnchants()
    if A.IsLoading() then return enchantKept.list or {}, enchantKept.name end
    local now = GetTimeStamp()
    local c = A.Char()
    if now - enchantKept.at >= ENCHANT_EVERY or enchantKept.id ~= c.current then
        local var = c.current and A.Var(c.current)
        enchantKept = { at = now, id = c.current, name = var and var.name, list = var and A.EnchantFixes(A.VarSnap(var)) or {} }
    end
    return enchantKept.list, enchantKept.name
end

local function GapsTile(cc, ADDON, On)
    cc:RegisterTile({
        id = "FurysArmory.gaps", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_GAPS_NAME), order = 10,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_FINISH), tip = GetString(SI_FURYSARMORY_CC_FINISH_TIP) },
        count = function()
            local g = On() and A.Gaps()
            return g and #g.steps or 0, "warn"
        end,
        line = function()
            local g = On() and A.Gaps()
            if not g then return GetString(SI_FURYSARMORY_CC_GAPS_NONE) end
            local names = {}
            for _, step in ipairs(g.steps) do names[#names + 1] = step.name end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_GAPS_LINE), g.name, table.concat(names, ", "))
        end,
        tip = function()
            local g = On() and A.Gaps()
            if not g then return GetString(SI_FURYSARMORY_CC_GAPS_TIP) end
            local lines = { g.name }
            for _, step in ipairs(g.steps) do
                lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_GAPS_STEP), step.name, step.how or "")
            end
            lines[#lines + 1] = GetString(SI_FURYSARMORY_CC_GAPS_TIP)
            return table.concat(lines, "\n")
        end,
        open = function()
            local g = A.Gaps()
            if g then A.ShowChecklist(g.id) else A.ToggleWindow() end
        end,
        menu = function()
            if not A.Gaps() then return {} end
            return { { GetString(SI_FURYSARMORY_CC_DISMISS), function() A.ForgetGaps() cc:Changed("FurysArmory.gaps") end } }
        end,
    })
end

local function PutBackTile(cc, ADDON, On)
    cc:RegisterTile({
        id = "FurysArmory.putBack", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_BACK_NAME), order = 20,
        glyph = "EsoUI/Art/Icons/servicemappins/servicepin_bank.dds", essential = true,
        action = {
            name = function() return A.BankerOwned() and GetString(SI_FURYSARMORY_CC_CALL_BANKER) or GetString(SI_LIBFURY_W_OPEN) end,
            tip = GetString(SI_FURYSARMORY_CC_CALL_BANKER_TIP),
        },
        count = function() return On() and A.StorageOn() and A.BackWaiting() or 0, "warn" end,
        line = function()
            local n = On() and A.StorageOn() and A.BackWaiting() or 0
            if n == 0 then return GetString(SI_FURYSARMORY_CC_BACK_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_BACK_LINE), n)
        end,
        tip = GetString(SI_FURYSARMORY_CC_BACK_TIP),
        open = function()
            if A.BankerOwned() then A.SummonBanker() else A.ToggleWindow() end
        end,
    })
end

local function ToMakeTile(cc, ADDON, On)
    local function MakeCounts()
        if not On() then return 0, 0 end
        return A.CraftPending(), #(A.Char().glyphs or {})
    end
    cc:RegisterTile({
        id = "FurysArmory.toMake", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_MAKE_NAME), order = 30,
        glyph = "EsoUI/Art/Inventory/inventory_tabIcon_crafting_up.dds",
        count = function()
            local craft, glyphs = MakeCounts()
            return craft + glyphs, "good"
        end,
        line = function()
            local craft, glyphs = MakeCounts()
            if craft + glyphs == 0 then return GetString(SI_FURYSARMORY_CC_MAKE_NONE) end
            local parts = {}
            if craft > 0 then
                parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_MAKE_CRAFT), craft)
            end
            if glyphs > 0 then
                parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_CC_MAKE_GLYPHS), glyphs)
            end
            return table.concat(parts, "; ")
        end,
        tip = GetString(SI_FURYSARMORY_CC_MAKE_TIP),
    })
end

local function SetupTile(cc, ADDON, On)
    cc:RegisterTile({
        id = "FurysArmory.setup", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_SETUP_NAME), order = 40,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_RESUME), tip = GetString(SI_FURYSARMORY_CC_SETUP_TIP) },
        count = function() return (On() and SetupOpen()) and 1 or 0, "warn" end,
        line = function()
            if On() and SetupOpen() then return GetString(SI_FURYSARMORY_CC_SETUP_LINE) end
            return GetString(SI_FURYSARMORY_CC_SETUP_NONE)
        end,
        tip = GetString(SI_FURYSARMORY_CC_SETUP_TIP),
        open = function() A.ShowSetup() end,
    })
end

local function PassivesTile(cc, ADDON, On)
    cc:RegisterTile({
        id = "FurysArmory.passives", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_PASS_NAME), order = 5,
        glyph = "EsoUI/Art/Armory/newBuild_Icon.dds", essential = true,
        action = { name = GetString(SI_FURYSARMORY_CC_FIX), tip = GetString(SI_FURYSARMORY_CC_PASS_ACTION_TIP) },
        count = function() return On() and #A.PassivesUnread() or 0, "bad" end,
        line = function()
            local list = On() and A.PassivesUnread() or {}
            if #list == 0 then return GetString(SI_FURYSARMORY_CC_PASS_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_PASS_LINE), #list, table.concat(list, ", "))
        end,
        tip = GetString(SI_FURYSARMORY_CC_PASS_TIP),
        open = function() A.ShowSetup() end,
    })
end

local function EnchantsTile(cc, ADDON, On)
    cc:RegisterTile({
        id = "FurysArmory.enchants", addon = ADDON, name = GetString(SI_FURYSARMORY_CC_ENCH_NAME), order = 50,
        glyph = "EsoUI/Art/Crafting/enchantment_tabIcon_potency_up.dds",
        action = { name = GetString(SI_FURYSARMORY_ENCHANT_FIX_YES), tip = GetString(SI_FURYSARMORY_CC_ENCH_ACTION_TIP) },
        count = function()
            if not On() then return 0 end
            return #(WrongEnchants()), "good"
        end,
        line = function()
            local list, name = WrongEnchants()
            if not On() or #list == 0 then return GetString(SI_FURYSARMORY_CC_ENCH_NONE) end
            return zo_strformat(GetString(SI_FURYSARMORY_CC_ENCH_LINE), name or "", #list)
        end,
        tip = function()
            local list = WrongEnchants()
            if not On() or #list == 0 then return GetString(SI_FURYSARMORY_CC_ENCH_TIP) end
            return A.EnchantFixText(list) .. "\n" .. GetString(SI_FURYSARMORY_CC_ENCH_TIP)
        end,
        open = function()
            local list = WrongEnchants()
            if #list > 0 then
                A.FixEnchants(list)
                enchantKept.at = 0
            else
                A.ToggleWindow()
            end
        end,
    })
end

function A.RegisterTiles(cc)
    if A.tilesDone then return end
    A.tilesDone = true
    local ADDON = A.Theme.MENU_NAME
    local function On() return A.IsOn() end
    GapsTile(cc, ADDON, On)
    PutBackTile(cc, ADDON, On)
    ToMakeTile(cc, ADDON, On)
    SetupTile(cc, ADDON, On)
    PassivesTile(cc, ADDON, On)
    EnchantsTile(cc, ADDON, On)
end
