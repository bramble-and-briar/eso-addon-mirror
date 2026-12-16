local ME = AllinOne
local AR = ME.Antiquity
local Shared = AR.share

--------------------------------------------------
-- Config
--------------------------------------------------
local OWNED_ICON     = ZO_TIMER_ICON_64 or "EsoUI/Art/Miscellaneous/timer_64.dds"
local DUG_ICON       = ZO_CHECK_ICON_64 or "EsoUI/Art/Miscellaneous/check_icon_64.dds"
local HOOK_TRIES     = 20
local HOOK_RETRY_MS  = 500
local SHOW_MISSING   = "Show Missing"
local SHOW_ALL       = "Show All"

Shared.MARK_OWNED_ICON = OWNED_ICON
Shared.MARK_DUG_ICON   = DUG_ICON

local missingOnly  = false
local vendorTries  = 0
local journalTries = 0
local vendorHooked = false
local journalHooked = false

--------------------------------------------------
-- Vendor Marks
--------------------------------------------------
local function MarksOn()
    return Shared.SV().antiquityVendorMarks == true
end

local function MissingOn()
    return Shared.SV().antiquityShowMissing == true
end

local function MarkEntry(data)
    if not data or not data.slotIndex or data.entryType ~= STORE_ENTRY_TYPE_ANTIQUITY_LEAD then return end
    data.overrideStatusIndicatorIcons = nil
    if not MarksOn() then return end
    local antiquityId = GetStoreEntryAntiquityId(data.slotIndex)
    if not antiquityId or antiquityId == 0 then return end
    local failure = data.buyStoreFailure
    local owned = DoesAntiquityHaveLead(antiquityId) or failure == STORE_FAILURE_ALREADY_HAVE_ANTIQUITY_LEAD
    local dug = (GetNumAntiquitiesRecovered(antiquityId) or 0) > 0 or failure == STORE_FAILURE_ALREADY_UNEARTHED_ANTIQUITY
    local icons
    if owned then
        icons = { { iconTexture = OWNED_ICON } }
    end
    if dug then
        icons = icons or {}
        icons[#icons + 1] = { iconTexture = DUG_ICON, iconTint = ZO_SUCCEEDED_TEXT }
    end
    data.overrideStatusIndicatorIcons = icons
end

local function InstallVendorHook()
    if vendorHooked then return end
    local component = STORE_WINDOW_GAMEPAD and STORE_WINDOW_GAMEPAD.components
        and STORE_WINDOW_GAMEPAD.components[ZO_MODE_STORE_BUY]
    local list = component and component.list
    if not list or not list.AddItems then
        vendorTries = vendorTries + 1
        if vendorTries < HOOK_TRIES then zo_callLater(InstallVendorHook, HOOK_RETRY_MS) end
        return
    end
    ZO_PreHook(list, "AddItems", function(_, items)
        if type(items) ~= "table" then return end
        for i = 1, #items do MarkEntry(items[i]) end
    end)
    vendorHooked = true
end

--------------------------------------------------
-- Show Missing
--------------------------------------------------
local function IsScryable(categoryData)
    return categoryData ~= nil and ZO_IsAntiquityScryableSubcategory(categoryData)
end

local function NeverFound(antiquityData)
    if not antiquityData then return false end
    local lore = antiquityData.GetNumLoreEntries and antiquityData:GetNumLoreEntries() or 0
    if lore > 0 and antiquityData.GetNumUnlockedLoreEntries then
        return antiquityData:GetNumUnlockedLoreEntries() == 0
    end
    if antiquityData.GetNumRecovered then return antiquityData:GetNumRecovered() == 0 end
    return true
end

local function ShowToggle()
    local list = ANTIQUITY_JOURNAL_LIST_GAMEPAD
    return MissingOn() and list ~= nil and IsScryable(list:GetCurrentSubcategoryData())
end

local function RefreshJournal()
    if ANTIQUITY_JOURNAL_GAMEPAD and ANTIQUITY_JOURNAL_GAMEPAD.RefreshAntiquityList then
        ANTIQUITY_JOURNAL_GAMEPAD:RefreshAntiquityList()
    elseif ANTIQUITY_JOURNAL_LIST_GAMEPAD then
        ANTIQUITY_JOURNAL_LIST_GAMEPAD:RefreshAntiquities()
    end
end

local function InstallJournalHook()
    if journalHooked then return end
    local list = ANTIQUITY_JOURNAL_LIST_GAMEPAD
    if not list or not list.keybindStripDescriptor or not list.RefreshAntiquities or not ZO_Antiquity then
        journalTries = journalTries + 1
        if journalTries < HOOK_TRIES then zo_callLater(InstallJournalHook, HOOK_RETRY_MS) end
        return
    end

    table.insert(list.keybindStripDescriptor, {
        order    = 35,
        keybind  = "UI_SHORTCUT_RIGHT_STICK",
        name     = function() return missingOnly and SHOW_ALL or SHOW_MISSING end,
        visible  = ShowToggle,
        callback = function()
            missingOnly = not missingOnly
            RefreshJournal()
            if list.UpdateKeybinds then list:UpdateKeybinds() end
        end,
    })

    local original = list.RefreshAntiquities
    list.RefreshAntiquities = function(self, ...)
        if not (missingOnly and MissingOn() and IsScryable(self:GetCurrentSubcategoryData())) then
            return original(self, ...)
        end
        local isVisible = ZO_Antiquity.IsVisible
        ZO_Antiquity.IsVisible = function(antiquityData, ...)
            return isVisible(antiquityData, ...) and NeverFound(antiquityData)
        end
        local ok, err = pcall(original, self, ...)
        ZO_Antiquity.IsVisible = isVisible
        if not ok then error(err) end
    end

    local journal = ANTIQUITY_JOURNAL_GAMEPAD
    if journal and journal.ViewCategory then
        ZO_PreHook(journal, "ViewCategory", function(_, categoryData)
            if categoryData and not ZO_IsAntiquityScryableCategory(categoryData) then missingOnly = false end
        end)
    end
    journalHooked = true
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AR:InstallLeadMarks()
    InstallVendorHook()
    InstallJournalHook()
end

function AR:RefreshLeadMarks()
    if not MissingOn() then missingOnly = false end
end
