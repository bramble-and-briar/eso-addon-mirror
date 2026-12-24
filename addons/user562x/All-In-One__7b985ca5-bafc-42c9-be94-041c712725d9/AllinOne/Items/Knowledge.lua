local ME = AllinOne
local QoL = ME.QualityOfLife
local CK = {}
ME.Knowledge = CK
CK.featureName = "Character Knowledge"

--------------------------------------------------
-- Config
--------------------------------------------------
local KNOWN_HEX   = "33DD33"
local UNKNOWN_HEX = "FF4444"
local UNCHECKED_HEX = "888888"
local UNCHECKED_LABEL = "Not checked yet, log in on: "
local HEADERS = {
    grimoire = "Grimoire Known",
    script   = "Script Known",
    recipe   = "Recipe Known",
    plan     = "Furnishing Plan Known",
    motif    = "Motif Known",
}
local KNOWN_ICON = "EsoUI/Art/HUD/Gamepad/gp_radialIcon_accept_down.dds"
local UNKNOWN_ICON = "EsoUI/Art/HUD/Gamepad/gp_radialIcon_cancel_down.dds"
local MOTIF_BOOK_ID = 2166
local MOTIF_ITEM_LINK = "|H1:item:16424:4:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
local RECORD_DELAY = 1500
local RETRY_DELAY = 3000
local MAX_RETRIES = 10
local RECORD_NAME = "AllinOne_KnowledgeRecord"

local DEFAULTS = {
    ckEnabled  = false,
    ckScripts  = true,
    ckRecipes  = true,
    ckPlans    = true,
    ckMotifs   = true,
}
QoL:AddDefaults(DEFAULTS)

CK.typeChoices = {
    { name = "Scribing",         value = "ckScripts"  },
    { name = "Recipes",          value = "ckRecipes"  },
    { name = "Furnishing Plans", value = "ckPlans"    },
    { name = "Motifs",           value = "ckMotifs"   },
}

local hookedTips = {}
local recordPending = false
local retries = 0

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return QoL:Settings()
end

local function Data()
    local sv = ME.savedVariables
    if type(sv.knowledge) ~= "table" then sv.knowledge = {} end
    local data = sv.knowledge
    if type(data.characters) ~= "table" then data.characters = {} end
    data.lines = nil
    return data
end

local function IsOn()
    return SV().ckEnabled == true
end

local function Bits(count, isSet)
    local bits = {}
    for i = 1, count do bits[i] = isSet(i) and "1" or "0" end
    return table.concat(bits)
end

local function BitAt(bits, index)
    if type(bits) ~= "string" or index < 1 or index > #bits then return nil end
    return string.sub(bits, index, index) == "1"
end

local function Colorize(hex, text)
    return "|c" .. hex .. text .. "|r"
end

--------------------------------------------------
-- Characters
--------------------------------------------------
local function CurrentId()
    return GetCurrentCharacterId and tostring(GetCurrentCharacterId() or "") or ""
end

local function AccountCharacters()
    if not (GetNumCharacters and GetCharacterInfo) then return nil end
    local count = GetNumCharacters()
    if type(count) ~= "number" or count == 0 then return nil end
    local list = {}
    for i = 1, count do
        local name, _, _, _, _, _, id = GetCharacterInfo(i)
        if id ~= nil and name then
            list[#list + 1] = { id = tostring(id), name = zo_strformat("<<1>>", name) }
        end
    end
    return list
end

local function PruneDeleted()
    local list = AccountCharacters()
    if not list then return end
    local valid = {}
    for i = 1, #list do valid[list[i].id] = list[i].name end
    if not valid[CurrentId()] then return end
    local characters = Data().characters
    for id, record in pairs(characters) do
        if not valid[id] then
            characters[id] = nil
        elseif type(record) == "table" then
            record.name = valid[id]
        end
    end
end

local function OrderedCharacters()
    local list = AccountCharacters()
    if list then return list end
    list = {}
    for id, record in pairs(Data().characters) do
        list[#list + 1] = { id = id, name = record.name or id }
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

--------------------------------------------------
-- Recording
--------------------------------------------------
local function FindMotifCategory()
    local data = Data()
    if data.motifCategoryId then return end
    local categoryIndex = GetLoreBookIndicesFromBookId(MOTIF_BOOK_ID)
    if not categoryIndex and GetItemLinkItemUseType(MOTIF_ITEM_LINK) == ITEM_USE_TYPE_BOOK then
        categoryIndex = GetLoreBookIndicesFromBookId(GetItemLinkItemUseReferenceId(MOTIF_ITEM_LINK))
    end
    if categoryIndex then
        local _, _, categoryId = GetLoreCategoryInfo(categoryIndex)
        data.motifCategoryId = categoryId
    end
end

local function MotifCategory()
    pcall(FindMotifCategory)
    local categoryId = Data().motifCategoryId
    if not categoryId then return nil end
    for categoryIndex = 1, GetNumLoreCategories() do
        local _, _, id = GetLoreCategoryInfo(categoryIndex)
        if id == categoryId then return categoryIndex end
    end
    return nil
end

local function RecordRecipes(record)
    local recipes = {}
    for listIndex = 1, GetNumRecipeLists() do
        local _, numRecipes = GetRecipeListInfo(listIndex)
        recipes[listIndex] = Bits(numRecipes or 0, function(recipeIndex)
            return GetRecipeInfo(listIndex, recipeIndex) == true
        end)
    end
    record.recipes = recipes
end

local function RecordScribing(record)
    local grimoires, scripts = {}, {}
    local slots = { SCRIBING_SLOT_PRIMARY, SCRIBING_SLOT_SECONDARY, SCRIBING_SLOT_TERTIARY }
    for index = 1, GetNumCraftedAbilities() do
        local craftedAbilityId = GetCraftedAbilityIdAtIndex(index)
        if craftedAbilityId then
            if IsCraftedAbilityUnlocked(craftedAbilityId) then grimoires[craftedAbilityId] = true end
            for s = 1, #slots do
                local slot = slots[s]
                if slot then
                    for i = 1, GetNumScriptsInSlotForCraftedAbility(craftedAbilityId, slot) do
                        local scriptId = GetScriptIdAtSlotIndexForCraftedAbility(craftedAbilityId, slot, i)
                        if scriptId and IsCraftedAbilityScriptUnlocked(scriptId) then scripts[scriptId] = true end
                    end
                end
            end
        end
    end
    record.grimoires = grimoires
    record.scripts = scripts
end

local function RecordMotifs(record)
    local categoryIndex = MotifCategory()
    if not categoryIndex then return false end
    local _, numCollections = GetLoreCategoryInfo(categoryIndex)
    if not numCollections or numCollections == 0 then return false end
    local motifs = type(record.motifs) == "table" and record.motifs or {}
    local complete = true
    for collectionIndex = 1, numCollections do
        local _, _, _, totalBooks = GetLoreCollectionInfo(categoryIndex, collectionIndex)
        if totalBooks and totalBooks > 0 then
            motifs[collectionIndex] = Bits(totalBooks, function(bookIndex)
                local _, _, known = GetLoreBookInfo(categoryIndex, collectionIndex, bookIndex)
                return known == true
            end)
        else
            complete = false
        end
    end
    record.motifs = motifs
    return complete
end

function CK:Record()
    local id = CurrentId()
    if id == "" then return end
    local characters = Data().characters
    local record = characters[id] or {}
    record.name = zo_strformat("<<1>>", GetUnitName("player"))
    pcall(RecordRecipes, record)
    pcall(RecordScribing, record)
    local ok, complete = pcall(RecordMotifs, record)
    characters[id] = record
    return ok and complete == true
end

local function RecordMotifsAgain()
    local record = Data().characters[CurrentId()]
    if not record then return true end
    local ok, complete = pcall(RecordMotifs, record)
    return ok and complete == true
end

local function Retry()
    if retries >= MAX_RETRIES then return end
    retries = retries + 1
    zo_callLater(function()
        if not RecordMotifsAgain() then Retry() end
    end, RETRY_DELAY)
end

local function QueueRecord()
    if recordPending then return end
    recordPending = true
    zo_callLater(function()
        recordPending = false
        if not CK:Record() and retries == 0 then Retry() end
    end, RECORD_DELAY)
end

function CK:RegisterRecording()
    if self.recordingRegistered then return end
    self.recordingRegistered = true
    local events = {
        EVENT_RECIPE_LEARNED,
        EVENT_MULTIPLE_RECIPES_LEARNED,
        EVENT_STYLE_LEARNED,
        EVENT_LORE_BOOK_LEARNED,
        EVENT_LORE_LIBRARY_INITIALIZED,
        EVENT_CRAFTED_ABILITY_LOCK_STATE_CHANGED,
        EVENT_CRAFTED_ABILITY_SCRIPT_LOCK_STATE_CHANGED,
    }
    for i = 1, #events do
        if events[i] then
            EVENT_MANAGER:RegisterForEvent(RECORD_NAME .. i, events[i], QueueRecord)
        end
    end
end

--------------------------------------------------
-- Lookup
--------------------------------------------------
local function MotifIndices(itemLink)
    if GetItemLinkItemUseType(itemLink) ~= ITEM_USE_TYPE_BOOK then return nil end
    local bookId = GetItemLinkItemUseReferenceId(itemLink)
    if not bookId or bookId == 0 then return nil end
    local categoryIndex, collectionIndex, bookIndex = GetLoreBookIndicesFromBookId(bookId)
    if not categoryIndex then return nil end
    local _, _, categoryId = GetLoreCategoryInfo(categoryIndex)
    local data = Data()
    if data.motifCategoryId ~= categoryId then
        data.motifCategoryId = categoryId
        QueueRecord()
    end
    return collectionIndex, bookIndex
end

local function Checker(itemLink)
    local sv = SV()
    local useType = GetItemLinkItemUseType(itemLink)

    if useType == ITEM_USE_TYPE_CRAFTED_ABILITY and sv.ckScripts then
        local id = GetItemLinkItemUseReferenceId(itemLink)
        return function(record) return record.grimoires and record.grimoires[id] == true end, HEADERS.grimoire
    end
    if useType == ITEM_USE_TYPE_CRAFTED_ABILITY_SCRIPT and sv.ckScripts then
        local id = GetItemLinkItemUseReferenceId(itemLink)
        return function(record) return record.scripts and record.scripts[id] == true end, HEADERS.script
    end

    local listIndex, recipeIndex = GetItemLinkGrantedRecipeIndices(itemLink)
    if listIndex and recipeIndex then
        local isPlan = IsItemLinkFurnitureRecipe(itemLink)
        if (isPlan and not sv.ckPlans) or (not isPlan and not sv.ckRecipes) then return nil end
        return function(record)
            return record.recipes and BitAt(record.recipes[listIndex], recipeIndex)
        end, isPlan and HEADERS.plan or HEADERS.recipe
    end

    if GetItemLinkItemType(itemLink) == ITEMTYPE_RACIAL_STYLE_MOTIF and sv.ckMotifs then
        local collectionIndex, bookIndex = MotifIndices(itemLink)
        if not collectionIndex then return nil end
        return function(record)
            return record.motifs and BitAt(record.motifs[collectionIndex], bookIndex)
        end, HEADERS.motif
    end

    return nil
end

local function KnowledgeLine(itemLink)
    local check, header = Checker(itemLink)
    if not check then return nil end
    local hidden = SV().ckHidden or {}
    local characters = Data().characters
    local known, unknown, unchecked = {}, {}, {}
    for _, character in ipairs(OrderedCharacters()) do
        if not hidden[character.id] then
            local record = characters[character.id]
            local result = record and check(record)
            if result == true then
                known[#known + 1] = character.name
            elseif result == false then
                unknown[#unknown + 1] = character.name
            else
                unchecked[#unchecked + 1] = character.name
            end
        end
    end
    local lines = {}
    if #known > 0 then
        lines[#lines + 1] = zo_iconFormat(KNOWN_ICON, "100%", "100%") .. " " .. Colorize(KNOWN_HEX, table.concat(known, ", "))
    end
    if #unknown > 0 then
        lines[#lines + 1] = zo_iconFormat(UNKNOWN_ICON, "100%", "100%") .. " " .. Colorize(UNKNOWN_HEX, table.concat(unknown, ", "))
    end
    if #unchecked > 0 then
        lines[#lines + 1] = Colorize("FFFFFF", UNCHECKED_LABEL) .. Colorize(UNCHECKED_HEX, table.concat(unchecked, ", "))
    end
    if #lines == 0 then return nil end
    return lines, header
end

--------------------------------------------------
-- Tooltips
--------------------------------------------------
local function AddKnowledge(tooltip, itemLink)
    if not IsOn() or type(itemLink) ~= "string" or itemLink == "" then return end
    local lines, title = KnowledgeLine(itemLink)
    if not lines then return end
    local header = tooltip:AcquireSection(tooltip:GetStyle("bodyHeader"))
    header:AddLine(title or "Characters")
    tooltip:AddSection(header)
    for i = 1, #lines do
        local body = tooltip:AcquireSection(tooltip:GetStyle("bodySection"))
        body:AddLine(lines[i], tooltip:GetStyle("bodyDescription"))
        tooltip:AddSection(body)
    end
end

local SKIP_TIP_PREFIX = "LibUser562"

local function HookTooltip(tooltip)
    if not tooltip or hookedTips[tooltip] or type(tooltip.LayoutItem) ~= "function" then return end
    local name = type(tooltip.GetName) == "function" and tooltip:GetName() or ""
    if name:sub(1, #SKIP_TIP_PREFIX) == SKIP_TIP_PREFIX then return end
    hookedTips[tooltip] = true

    if type(tooltip.AddItemTitle) == "function" then
        local addItemTitle = tooltip.AddItemTitle
        tooltip.AddItemTitle = function(self, itemLink, ...)
            local results = { addItemTitle(self, itemLink, ...) }
            if self.allInOneKnowledgeAdded ~= true then
                if self.allInOneKnowledgeAdded == false then self.allInOneKnowledgeAdded = true end
                pcall(AddKnowledge, self, itemLink)
            end
            return unpack(results)
        end
    end

    local layoutItem = tooltip.LayoutItem
    tooltip.LayoutItem = function(self, itemLink, ...)
        self.allInOneKnowledgeAdded = false
        local results = { layoutItem(self, itemLink, ...) }
        if not self.allInOneKnowledgeAdded then pcall(AddKnowledge, self, itemLink) end
        self.allInOneKnowledgeAdded = nil
        return unpack(results)
    end
end

function ME:CharacterKnowledge(itemLink)
    if not IsOn() or type(itemLink) ~= "string" or itemLink == "" then return nil end
    local ok, lines, title = pcall(KnowledgeLine, itemLink)
    if ok and type(lines) == "table" and #lines > 0 then return lines, title end
    return nil
end

function CK:HookTooltips()
    local manager = GAMEPAD_TOOLTIPS
    if not manager or self.tooltipsHooked or type(manager.GetAndInitializeTooltipContainerTip) ~= "function" then return end
    self.tooltipsHooked = true

    local getTip = manager.GetAndInitializeTooltipContainerTip
    manager.GetAndInitializeTooltipContainerTip = function(self, ...)
        local tip = getTip(self, ...)
        if tip and tip.tooltip then pcall(HookTooltip, tip.tooltip) end
        return tip
    end

    if ZO_ScrollTooltip_Gamepad and type(ZO_ScrollTooltip_Gamepad.Initialize) == "function" then
        SecurePostHook(ZO_ScrollTooltip_Gamepad, "Initialize", function(_, control)
            if type(control) == "table" and control.tooltip then pcall(HookTooltip, control.tooltip) end
        end)
    end

    if type(manager.tooltips) == "table" then
        for _, info in pairs(manager.tooltips) do
            local container = info.control and info.control.container
            local tip = container and container.tip
            if tip and tip.initialized and tip.tooltip then pcall(HookTooltip, tip.tooltip) end
        end
    end
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function TypeValues()
    local sv = SV()
    local values = {}
    for i = 1, #CK.typeChoices do
        local key = CK.typeChoices[i].value
        if sv[key] then values[#values + 1] = key end
    end
    return values
end

local function SaveTypes(values)
    local sv = SV()
    local set = {}
    for i = 1, #(values or {}) do set[values[i]] = true end
    for i = 1, #CK.typeChoices do
        local key = CK.typeChoices[i].value
        sv[key] = set[key] == true
    end
end

local function CharacterChoices()
    local choices = {}
    for _, character in ipairs(OrderedCharacters()) do
        choices[#choices + 1] = { name = character.name, value = character.id }
    end
    return choices
end

local function CharacterValues()
    local hidden = SV().ckHidden or {}
    local values = {}
    for _, character in ipairs(OrderedCharacters()) do
        if not hidden[character.id] then values[#values + 1] = character.id end
    end
    return values
end

local function SaveCharacters(values)
    local shown = {}
    for i = 1, #(values or {}) do shown[values[i]] = true end
    local hidden = {}
    for _, character in ipairs(OrderedCharacters()) do
        if not shown[character.id] then hidden[character.id] = true end
    end
    SV().ckHidden = hidden
end

function CK:Options()
    local function IsCkOff() return not IsOn() end
    local allTypes = {}
    for i = 1, #CK.typeChoices do allTypes[i] = CK.typeChoices[i].value end
    return {
        {
            type     = "toggle",
            name     = "Enabled",
            preset   = "YES_NO",
            default  = DEFAULTS.ckEnabled,
            tooltip  = "Adds your characters to item tooltips, so you can see who already knows a recipe, motif or plan:\n" .. AllinOne:Bullets({
                        zo_iconFormat(KNOWN_ICON, "100%", "100%") .. " " .. AllinOne:TipGood("Green") .. ": they know it",
                        zo_iconFormat(UNKNOWN_ICON, "100%", "100%") .. " " .. AllinOne:TipWarn("Red") .. ": they don't",
                        "Grey: not checked yet",
                    }) .. "\n\nLog in once on each character so it can be checked.\n\n" .. AllinOne:DefaultTip("No"),
            getFunc  = function() return SV().ckEnabled end,
            setFunc  = function(val) SV().ckEnabled = val end,
        },
        {
            type     = "checklist",
            name     = "Item Types",
            choices  = CK.typeChoices,
            default  = allTypes,
            disabled = IsCkOff,
            details  = "Which item tooltips show your characters:\n" .. AllinOne:Bullets({
                        "Scribing: grimoires and scripts",
                        "Recipes: food and drink recipes",
                        "Furnishing Plans: plans for every crafting type",
                        "Motifs: crafting motifs and their chapters",
                    }) .. "\n\n" .. AllinOne:DefaultTip("All of them"),
            getFunc  = TypeValues,
            setFunc  = SaveTypes,
        },
        {
            type     = "checklist",
            name     = "Characters",
            choices  = CharacterChoices,
            disabled = IsCkOff,
            details  = "Which of your characters show in item tooltips.\n\n" .. AllinOne:DefaultTip("All of them"),
            getFunc  = CharacterValues,
            setFunc  = SaveCharacters,
        },
    }
end

function CK:SubmenuOption()
    return {
        type    = "submenu",
        name    = "Character Knowledge",
        tooltip = "Shows in an item's tooltip which of your characters know it.",
        options = self:Options(),
    }
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function CK:Init()
    self:RegisterRecording()
    self:HookTooltips()
end

function CK:OnPlayerActivated()
    self:RegisterRecording()
    self:HookTooltips()
    if not self.recordedThisSession then
        self.recordedThisSession = true
        PruneDeleted()
        QueueRecord()
    end
end

ME:RegisterFeature(CK)
