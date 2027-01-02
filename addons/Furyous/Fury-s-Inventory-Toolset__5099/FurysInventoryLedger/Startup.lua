-- What the other files ask through, and the start of the addon.

local FIL = FurysInventoryLedger
local I = FIL.inner
local ACCOUNT_OWNER, Msg, FormatTime, Drop, Seal, Items = I.ACCOUNT_OWNER, I.Msg, I.FormatTime, I.Drop, I.Seal, I.Items
local CollectibleLabel, ApplyGuildBanks, HouseBankBags = I.CollectibleLabel, I.ApplyGuildBanks, I.HouseBankBags
local HasPending, AtStation, FlushPending, Mark, OnSlotUpdate = I.HasPending, I.AtStation, I.FlushPending, I.Mark, I.OnSlotUpdate
local OnOpenBank, OnCloseBank, OnPlayerActivated = I.OnOpenBank, I.OnCloseBank, I.OnPlayerActivated
local OnFurnitureChanged, LinkBase, LinkInfo, SaveBeforeExit = I.OnFurnitureChanged, I.LinkBase, I.LinkInfo, I.SaveBeforeExit
local OnDeactivated, BuildSettings, Slash = I.OnDeactivated, I.BuildSettings, I.Slash

-- Shared with Summary.lua
FIL.ACCOUNT_OWNER = ACCOUNT_OWNER
FIL.Items = Items
FIL.HouseBankBags = HouseBankBags
FIL.CollectibleLabel = CollectibleLabel
FIL.LinkInfo      = LinkInfo
FIL.LinkBase      = LinkBase
FIL.FormatTime    = FormatTime
-- A time as it is shown on screen and in chat, "Dec 2 3:05 PM" (or 15:05 with the 24-hour clock picked
-- in Fury's Command Center). The copy window and the Excel file keep FormatTime.
function FIL.ShowTime(ts)
    if not ts then return "" end
    return FIL.Theme.DateTime(ts)
end

-- The other files ask through this. At a crafting station it reads nothing and they show what was
-- known. Leaving the game (SaveBeforeExit) still reads everything.
FIL.FlushPending  = function() if I.worldReady and not AtStation() and not IsUnitInCombat("player") then FlushPending() end end
FIL.HasPending    = HasPending
FIL.Msg           = Msg
function FIL.GetAccount() return I.acct end
function FIL.GetAllAccounts() return I.SV.accounts end
function FIL.TooltipWanted() return I.SV.settings.tooltip end
function FIL.GetSettings() return I.SV.settings end
function FIL.GetSV() return I.SV end

-- Init
local function SealOld(cont)
    if not cont.p and cont.items then Seal(cont) end
end

local function SealUnbound(cont)
    if cont.p or not cont.items then return end
    for _, it in ipairs(cont.items) do it.b = nil end
    Seal(cont)
end

-- The newest copy of each companion's gear is kept on the account, the others are dropped.
local function CompanionToAccount(a, ch, key, cont)
    local have = a.shared[key]
    if not have or (cont.updated or 0) > (have.updated or 0) then
        cont.owner = ACCOUNT_OWNER
        Drop(have)
        a.shared[key] = cont
    else
        Drop(cont)
    end
    ch.containers[key] = nil
end

local function CompanionsToAccount(a)
    a.shared = a.shared or {}
    for _, ch in pairs(a.chars or {}) do
        for key, cont in pairs(ch.containers or {}) do
            if key:find("^companion_") then CompanionToAccount(a, ch, key, cont) end
        end
    end
end

-- Saved data of older builds put right, once, and the settings made ready.
local function TidySaved(newInstall)
    -- Version 2: items packed one line each. Containers saved by an older build are packed here once;
    -- Seal checks every line and leaves a container alone if it cannot.
    local unpacked = (I.SV.dataVersion or 1) < 2 and I.SV.accounts or {}
    for _, a in pairs(unpacked) do
        for _, ch in pairs(a.chars or {}) do
            for _, cont in pairs(ch.containers or {}) do SealOld(cont) end
        end
        for _, cont in pairs(a.shared or {}) do SealOld(cont) end
    end
    I.SV.dataVersion = 2
    -- Guild banks read by earlier builds had every item marked bound (the largest stack size sat in
    -- that place) and so were never packed. Put right once, here.
    for _, a in pairs(I.SV.accounts or {}) do
        for _, cont in pairs(a.guild or {}) do SealUnbound(cont) end
    end
    -- Companion gear saved per character by earlier builds moves to the account, once: the newest copy
    -- of each companion is kept, the others are dropped.
    for _, a in pairs(I.SV.accounts or {}) do CompanionsToAccount(a) end
    I.SV.settings = I.SV.settings or { sep = "tab" }
    -- "Keep the Excel file ready" is gone. Where it was on, the list it kept leaves the saved file
    -- now; Prepare the Excel file makes one when it is wanted.
    if I.SV.settings.autoExport then I.SV.export, I.SV.exportBuilt = nil, nil end
    I.SV.settings.autoExport = nil
    -- The Start here walkthrough opens with the summary the first time, on a new install only.
    if newInstall then I.SV.walkthroughPending = true end
    FIL.Theme.KeepGuide(newInstall)
    -- A list prepared by hand is dropped a day later, so it does not stay in the file for good.
    if I.SV.export and GetTimeStamp() - (I.SV.exportBuilt or 0) > 86400 then
        I.SV.export, I.SV.exportBuilt = nil, nil
    end
    I.SV.accounts = I.SV.accounts or {}
    -- The Excel list is only built by Prepare the Excel file (and again at logout if something
    -- changed after it was prepared in this session).
    I.exportDirty = false
end

local function OnLoaded(_, addonName)
    if addonName ~= FIL.name then return end
    EVENT_MANAGER:UnregisterForEvent(FIL.name, EVENT_ADD_ON_LOADED)

    local newInstall
    I.SV, newInstall = FIL.Theme.SavedVars("FurysInventoryLedger_SV")
    TidySaved(newInstall)

    local acctKey = GetDisplayName() .. " (" .. GetWorldName() .. ")"
    FIL.accountKey = acctKey
    I.SV.accounts[acctKey] = I.SV.accounts[acctKey] or { chars = {}, shared = {} }
    I.acct = I.SV.accounts[acctKey]

    local charId = GetCurrentCharacterId()
    I.acct.chars[charId] = I.acct.chars[charId] or { containers = {} }
    I.charRec = I.acct.chars[charId]
    I.charRec.name = zo_strformat("<<1>>", GetUnitName("player"))

    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
    -- Only real item changes (added, removed, stack size). Skips durability, charge and other updates
    -- that fire constantly in combat and never change what you own.
    EVENT_MANAGER:AddFilterForEvent(FIL.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON,
        INVENTORY_UPDATE_REASON_DEFAULT)
    -- Gold, AP, Tel Var, vouchers and the rest: keep the wallet current for the summary's running totals.
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_CURRENCY_UPDATE, function() Mark("cur") end)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_OPEN_BANK, OnOpenBank)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_CLOSE_BANK, OnCloseBank)
    ApplyGuildBanks()   -- only when Read guild banks is on
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_HOUSING_FURNITURE_PLACED, OnFurnitureChanged)
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_HOUSING_FURNITURE_REMOVED, OnFurnitureChanged)
    -- Daily totals, and the saved Excel list when it is wanted, but only if something changed.
    EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_PLAYER_DEACTIVATED, OnDeactivated)
    -- The game writes saved data only when you leave it, so that is when the list is built.
    SecurePostHook("Logout", function() SaveBeforeExit() end)
    SecurePostHook("Quit", function() SaveBeforeExit() end)
    ZO_PreHook("ReloadUI", function() SaveBeforeExit() end)

    FIL.CreateScene(FIL.COPY_SCENE, FurysInventoryLedgerWindow)
    FIL.CreateScene(FIL.SUMMARY_SCENE, FurysInventoryLedgerSummary)
    FIL.Theme.Window(FurysInventoryLedgerWindow)
    FIL.Theme.Window(FurysInventoryLedgerSummary)
    -- Fury Night buttons and text boxes in both windows.
    FIL.Theme.SkinAll(FurysInventoryLedgerWindow)
    FIL.Theme.SkinAll(FurysInventoryLedgerSummary)
    -- Both windows resize by dragging any edge or corner. Never smaller than before, never bigger than
    -- the screen; the sizes are remembered.
    FIL.copyResize = FIL.Theme.Resizable(FurysInventoryLedgerWindow, {
        minW = 900, minH = 620,
        get = function() return I.SV.copySize end,
        save = function(w, h) I.SV.copySize = { w = w, h = h } end,
        onSize = function() FurysInventoryLedgerWindowInfo:SetWidth(FurysInventoryLedgerWindow:GetWidth() - 40) end,
    })
    FIL.summaryResize = FIL.Theme.Resizable(FurysInventoryLedgerSummary, {
        minW = 980, minH = 760,
        get = function() return I.SV.summarySize end,
        save = function(w, h) I.SV.summarySize = { w = w, h = h } end,
        onSize = function()
            if SCENE_MANAGER:IsShowing(FIL.SUMMARY_SCENE) then FIL.RefreshSummary() end
        end,
    })
    FIL.copyResize:Fit()
    FIL.summaryResize:Fit()
    -- The version sits beside each window title, so a build can be told apart at a glance. The same
    -- header as every Fury addon (LibFury): title and version, Start here after them, the gear and
    -- close button at the right, each with a hover tip.
    local T = FIL.Theme
    T.SetTitle(FurysInventoryLedgerWindow, zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_ADDON_EXPORT_COPY_TITLE), FIL.title), FIL.version)
    T.SetTitle(FurysInventoryLedgerSummary, FIL.title, FIL.version)
    T.StartButton(FurysInventoryLedgerSummary, FIL.ShowWalkthrough,
        GetString(SI_FURYSINVENTORYLEDGER_NEW_HERE_A_SHORT_GUIDE_THROUGH))
    T.CloseTip(FurysInventoryLedgerWindow:GetNamedChild("Close"))
    T.CloseTip(FurysInventoryLedgerSummary:GetNamedChild("Close"))
    -- The other Fury addons, one click each, in the title bar (LibFury).
    T.TitleIcons(FurysInventoryLedgerSummary, FurysInventoryLedgerSummary:GetNamedChild("Settings"))

    FIL.HookTooltips()
    FurysInventoryLedgerSummary:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText(
        GetString(SI_FURYSINVENTORYLEDGER_FIND_AN_ITEM_OR_SET))

    FIL.Theme.Slash(Slash, "/furyledger", "/fledger", "/ledger",
        "/finv")   -- /ledger only when it is free; /finv (Inventory Toolset name), also only when free
    BuildSettings()
    FIL.newInstall = newInstall
end

EVENT_MANAGER:RegisterForEvent(FIL.name, EVENT_ADD_ON_LOADED, OnLoaded)
