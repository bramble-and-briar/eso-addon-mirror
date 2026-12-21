-- =============================================================================
-- Kwibus Isiibus Equipped (ISI)
-- =============================================================================
-- Lightweight on-screen display of currently equipped gear sets, armor weights,
-- armor traits, and jewelry traits, with alerts for missing items or invalid skills.
--
-- Architecture:
--   - Lifecycle & events managed by KRT:DefineModule
--   - Window, dragging, anchor, scale & scene fragments managed by KRT.CreateMovableFrame
--   - Pure equipment analysis, trait formatting & sorting powered by KRT.ISI_Analyzer
--   - Single-pass, zero-allocation BAG_WORN snapshot reader in ReadEquipmentSnapshot
-- =============================================================================

KwibusRandomThings = KwibusRandomThings or {}
local KRT = KwibusRandomThings

-- =========================================================
-- SavedVariables Defaults & Module Definition
-- =========================================================

local DEFAULTS = { isi = {
    enabled = true,
    offsetX = 300,
    offsetY = 300,
    uiScale = 1.0,
    enableReposition = false,
    showArmorWeights = true,
    showArmorTraits = true,
    colorCodedTraits = true,
    hasForcedTraitColoringOnce = false,
    showJewelryTraits = true,
    colorCodedJewelryTraits = true,
    hasForcedJewelryTraitColoringOnce = false,
    showAbilityWarning = true,
    showMissingGearWarning = true,
    showLocationTags = true,
    columnSpacing = 45,
    tagSpacing = 40,
    nameSpacing = 180,
    showInMenus = true,
    hideInCombat = false,
    bgOpacity = 25,
    colorMonster = { 1, 1, 1 },
    colorMythic = { 1, 1, 1 },
    colorRegular = { 1, 1, 1 },
} }

KRT.ISI = KRT:DefineModule({
    id = "isi",
    defaults = DEFAULTS.isi,
    frame = nil,
    ui = nil,
    bg = nil,
    fragment = nil,
    wWarning = nil,
    wLight = nil,
    wMedium = nil,
    wHeavy = nil,
    wTraitsShort = nil,
    wJewelryTraits = nil,
    labels = {},
})

local function SV()
    return KRT.ISI:SV()
end

-- =========================================================
-- Color, Font & Layout Constants
-- =========================================================

-- Champion Point category colors
local CP_BLUE = { 0.36, 0.64, 1.00, 1 }
local CP_GREEN = { 0.36, 1.00, 0.36, 1 }
local CP_RED = { 1.00, 0.36, 0.36, 1 }

-- Fonts & row metrics
local ROW_FONT = "ZoFontGame"
local HEADER_FONT = "ZoFontGame"
local ROW_H = 21
local STAT_COLOR = { 0.925, 0.925, 1.000, 1 }
local GREEN = { 0.36, 1.00, 0.36, 1 }
local RED = { 1.00, 0.36, 0.36, 1 }
local DEFAULT_WHITE = { 1, 1, 1 }

local MENU_SCENES = {
    "inventory",
    "bank",
    "guildBank",
    "houseBank",
    "store",
    "tradinghouse",
    "craftingResults",
}

-- =========================================================
-- Single-Pass ESO Equipment Snapshot Reader (Zero-Alloc)
-- =========================================================

-- Persistent set metadata cache: setId -> { name = rawSetName, max = maxPieces }
local _setInfoCache = {}

-- Pre-allocated reusable snapshot, analyzer options, and report containers
local _snapshot = {
    armor = {
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = true,  isShoulder = false, slotLabel = "Head" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = true,  slotLabel = "Shoulders" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = false, slotLabel = "Chest" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = false, slotLabel = "Hands" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = false, slotLabel = "Belt" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = false, slotLabel = "Legs" },
        { hasItem = false, armorType = nil, traitType = nil, setId = nil, setName = nil, setMax = nil, isHead = false, isShoulder = false, slotLabel = "Feet" },
    },
    jewelry = {
        { hasItem = false, traitType = nil, setId = nil, setName = nil, setMax = nil, slotLabel = "Neck" },
        { hasItem = false, traitType = nil, setId = nil, setName = nil, setMax = nil, slotLabel = "Ring 1" },
        { hasItem = false, traitType = nil, setId = nil, setName = nil, setMax = nil, slotLabel = "Ring 2" },
    },
    weapons = {
        frontMain = { hasItem = false, isTwoHanded = false, setId = nil, setName = nil, setMax = nil },
        frontOff  = { hasItem = false, isTwoHanded = false, setId = nil, setName = nil, setMax = nil },
        backMain  = { hasItem = false, isTwoHanded = false, setId = nil, setName = nil, setMax = nil },
        backOff   = { hasItem = false, isTwoHanded = false, setId = nil, setName = nil, setMax = nil },
    },
    invalidFrontAbility = false,
    invalidBackAbility = false,
}

local _analyzeOpts = {}
local _report = {}

local _armorSlotIds = {}
local _jewelrySlotIds = {}
local _twoHandedWeaponTypes = nil
local _slotsInitialized = false
local _slotLabelsLang = nil

local function RegisterWeaponType(tbl, weaponType)
    if weaponType ~= nil then
        tbl[weaponType] = true
    end
end

local function EnsureSlotDefinitions()
    if not _slotsInitialized and EQUIP_SLOT_HEAD ~= nil then
        _armorSlotIds[1] = EQUIP_SLOT_HEAD
        _armorSlotIds[2] = EQUIP_SLOT_SHOULDERS
        _armorSlotIds[3] = EQUIP_SLOT_CHEST
        _armorSlotIds[4] = EQUIP_SLOT_HAND
        _armorSlotIds[5] = EQUIP_SLOT_WAIST
        _armorSlotIds[6] = EQUIP_SLOT_LEGS
        _armorSlotIds[7] = EQUIP_SLOT_FEET

        _jewelrySlotIds[1] = EQUIP_SLOT_NECK
        _jewelrySlotIds[2] = EQUIP_SLOT_RING1
        _jewelrySlotIds[3] = EQUIP_SLOT_RING2

        _slotsInitialized = true
    end

    if not _twoHandedWeaponTypes and WEAPONTYPE_TWO_HANDED_AXE ~= nil then
        local tbl = {}
        RegisterWeaponType(tbl, WEAPONTYPE_TWO_HANDED_AXE)
        RegisterWeaponType(tbl, WEAPONTYPE_TWO_HANDED_HAMMER)
        RegisterWeaponType(tbl, WEAPONTYPE_TWO_HANDED_SWORD)
        RegisterWeaponType(tbl, WEAPONTYPE_BOW)
        RegisterWeaponType(tbl, WEAPONTYPE_FIRE_STAFF)
        RegisterWeaponType(tbl, WEAPONTYPE_FROST_STAFF)
        RegisterWeaponType(tbl, WEAPONTYPE_LIGHTNING_STAFF)
        RegisterWeaponType(tbl, WEAPONTYPE_HEALING_STAFF)
        _twoHandedWeaponTypes = tbl
    end
end

local function FormatEquipSlotLabel(stringId, fallbackEn, fallbackRu, isRussian)
    if stringId and GetString then
        local raw = GetString(stringId)
        if raw and raw ~= "" then
            if KRT.ISI_Analyzer and KRT.ISI_Analyzer.FormatLocalizedString then
                return KRT.ISI_Analyzer.FormatLocalizedString(raw)
            end
            return raw
        end
    end
    return isRussian and fallbackRu or fallbackEn
end

local function EnsureSlotLabels()
    local lang = (GetCVar and GetCVar("language.2")) or "en"
    if _slotLabelsLang == lang then return end
    _slotLabelsLang = lang
    local isRussian = (lang == "ru")

    local armor = _snapshot.armor
    armor[1].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT0, "Head", "Голова", isRussian)
    armor[2].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT3, "Shoulders", "Плечи", isRussian)
    armor[3].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT2, "Chest", "Нагрудник", isRussian)
    armor[4].slotLabel = isRussian and "Кисти" or "Hands"
    armor[5].slotLabel = isRussian and "Пояс" or "Belt"
    armor[6].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT8, "Legs", "Поножи", isRussian)
    armor[7].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT9, "Feet", "Обувь", isRussian)

    local jewelry = _snapshot.jewelry
    jewelry[1].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT1, "Neck", "Шея", isRussian)
    jewelry[2].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT11, "Ring 1", "Кольцо 1", isRussian)
    jewelry[3].slotLabel = FormatEquipSlotLabel(SI_EQUIPSLOT12, "Ring 2", "Кольцо 2", isRussian)
end

local function IsTwoHanded(itemLink)
    if not itemLink or itemLink == "" or not GetItemLinkWeaponType or not _twoHandedWeaponTypes then
        return false
    end
    local weaponType = GetItemLinkWeaponType(itemLink)
    return (weaponType ~= nil and _twoHandedWeaponTypes[weaponType]) or false
end

-- Resolves set metadata from a single GetItemLinkSetInfo call and caches setId -> { name, max }.
local function ResolveSetInfo(link)
    if not link or link == "" or not GetItemLinkSetInfo then
        return nil, nil, nil
    end
    local hasSet, setName, _, _, maxPieces, setId = GetItemLinkSetInfo(link, false)
    if not hasSet or not setId or setId == 0 then
        return nil, nil, nil
    end

    local info = _setInfoCache[setId]
    if not info then
        info = {
            name = setName or "",
            max = maxPieces or 0,
        }
        _setInfoCache[setId] = info
    end
    return setId, info.name, info.max
end

local function ReadWeaponSlot(entry, slotId)
    local link = (slotId ~= nil and GetItemLink) and GetItemLink(BAG_WORN, slotId) or ""
    if link and link ~= "" then
        entry.hasItem = true
        entry.isTwoHanded = IsTwoHanded(link)
        entry.setId, entry.setName, entry.setMax = ResolveSetInfo(link)
    else
        entry.hasItem = false
        entry.isTwoHanded = false
        entry.setId = nil
        entry.setName = nil
        entry.setMax = nil
    end
end

local function HasInvalidAbilityOnBar(hotbarCategory)
    if not ACTION_BAR_ASSIGNMENT_MANAGER or not CanAbilityBeUsedFromHotbar or hotbarCategory == nil then
        return false
    end
    local hbManager = ACTION_BAR_ASSIGNMENT_MANAGER:GetHotbar(hotbarCategory)
    if not hbManager then return false end

    local firstNormal = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 0
    for i = 1, 6 do
        local slotData = hbManager:GetSlotData(firstNormal + i)
        local skillData = slotData and slotData:GetPlayerSkillData()
        if skillData then
            local progData = skillData:GetPointAllocatorProgressionData()
            if progData then
                local abilityId = progData:GetAbilityId()
                if abilityId and not CanAbilityBeUsedFromHotbar(abilityId, hotbarCategory) then
                    return true
                end
            end
        end
    end
    return false
end

-- Performs a single pass over BAG_WORN (armor, jewelry, main/back weapons) and optional
-- hotbar validation, populating the pre-allocated _snapshot table without allocations.
function KRT.ISI:ReadEquipmentSnapshot(sv)
    EnsureSlotDefinitions()
    EnsureSlotLabels()

    local armor = _snapshot.armor
    for i = 1, 7 do
        local entry = armor[i]
        local slotId = _armorSlotIds[i]
        local hasItem = (slotId ~= nil and HasItemInSlot and HasItemInSlot(BAG_WORN, slotId)) or false
        entry.hasItem = hasItem
        if hasItem then
            local at = GetItemArmorType and GetItemArmorType(BAG_WORN, slotId) or nil
            if at ~= nil and at == ARMORTYPE_LIGHT then
                entry.armorType = "light"
            elseif at ~= nil and at == ARMORTYPE_MEDIUM then
                entry.armorType = "medium"
            elseif at ~= nil and at == ARMORTYPE_HEAVY then
                entry.armorType = "heavy"
            else
                entry.armorType = nil
            end

            entry.traitType = GetItemTrait and GetItemTrait(BAG_WORN, slotId) or nil
            local link = GetItemLink and GetItemLink(BAG_WORN, slotId) or ""
            entry.setId, entry.setName, entry.setMax = ResolveSetInfo(link)
        else
            entry.armorType = nil
            entry.traitType = nil
            entry.setId = nil
            entry.setName = nil
            entry.setMax = nil
        end
    end

    local jewelry = _snapshot.jewelry
    for i = 1, 3 do
        local entry = jewelry[i]
        local slotId = _jewelrySlotIds[i]
        local hasItem = (slotId ~= nil and HasItemInSlot and HasItemInSlot(BAG_WORN, slotId)) or false
        entry.hasItem = hasItem
        if hasItem then
            entry.traitType = GetItemTrait and GetItemTrait(BAG_WORN, slotId) or nil
            local link = GetItemLink and GetItemLink(BAG_WORN, slotId) or ""
            entry.setId, entry.setName, entry.setMax = ResolveSetInfo(link)
        else
            entry.traitType = nil
            entry.setId = nil
            entry.setName = nil
            entry.setMax = nil
        end
    end

    local weapons = _snapshot.weapons
    ReadWeaponSlot(weapons.frontMain, EQUIP_SLOT_MAIN_HAND)
    ReadWeaponSlot(weapons.frontOff, EQUIP_SLOT_OFF_HAND)
    ReadWeaponSlot(weapons.backMain, EQUIP_SLOT_BACKUP_MAIN)
    ReadWeaponSlot(weapons.backOff, EQUIP_SLOT_BACKUP_OFF)

    if not sv or sv.showAbilityWarning ~= false then
        _snapshot.invalidFrontAbility = HasInvalidAbilityOnBar(HOTBAR_CATEGORY_PRIMARY)
        _snapshot.invalidBackAbility = HasInvalidAbilityOnBar(HOTBAR_CATEGORY_BACKUP)
    else
        _snapshot.invalidFrontAbility = false
        _snapshot.invalidBackAbility = false
    end

    return _snapshot
end

-- =========================================================
-- UI Creation, Anchor & Scene Fragments
-- =========================================================

function KRT.ISI:ApplyAnchor()
    if self.frame then
        self.frame:ApplyAnchor()
    end
end

function KRT.ISI:EnableDragging(enable)
    if self.frame then
        self.frame:SetRepositioning(enable == true)
    end
end

function KRT.ISI:UpdateSceneFragments()
    if not self.frame then return end
    local sv = self:SV()
    self.frame:SyncSceneFragments({
        show = sv.enabled == true,
        includeMenus = sv.showInMenus == true,
    })
end

function KRT.ISI:EnsureOverlay()
    if self.frame then return end

    local uiAdapter = KRT.Overlay and KRT.Overlay.GetUIAdapter and KRT.Overlay.GetUIAdapter()
    local C = (uiAdapter and uiAdapter.constants) or {}
    local sv = self:SV()

    self.frame = KRT.CreateMovableFrame({
        name = "KwibusIsiibusUI",
        getSV = function() return self:SV() end,
        svKeys = { x = "offsetX", y = "offsetY", reposition = "enableReposition", scale = "uiScale" },
        anchorMode = "TOPLEFT",
        defaultX = 300,
        defaultY = 300,
        width = 300,
        height = 200,
        drawLayer = DL_OVERLAY or C.DL_OVERLAY,
        drawTier = DT_HIGH or C.DT_HIGH,
        drawLevel = 1,
        sceneFragment = {
            type = "hudFade",
            scenes = { "hud", "hudui" },
            menuScenes = MENU_SCENES,
        },
        detachFragmentOnReposition = false,
        onRepositionChanged = function() self:UpdateOverlay() end,
        enabled = sv.enabled == true,
    })

    local win = self.frame:GetControl()
    self.ui = win
    self.fragment = self.frame:GetFragment()
    if not win then return end

    local createCtrl = (uiAdapter and uiAdapter.createControl) or function(name, parent, controlType)
        return WINDOW_MANAGER and WINDOW_MANAGER:CreateControl(name, parent, controlType)
    end

    local CT_BACKDROP_C = C.CT_BACKDROP or CT_BACKDROP or 1
    local CT_LABEL_C = C.CT_LABEL or CT_LABEL or 3
    local TOPLEFT_C = C.TOPLEFT or TOPLEFT or 3
    local LEFT_C = LEFT or 2
    local RIGHT_C = RIGHT or 8
    local ALIGN_LEFT_C = C.TEXT_ALIGN_LEFT or TEXT_ALIGN_LEFT or 0
    local WRAP_ELLIPSIS_C = C.TEXT_WRAP_MODE_ELLIPSIS or TEXT_WRAP_MODE_ELLIPSIS or 1

    local bg = createCtrl(nil, win, CT_BACKDROP_C)
    if bg then
        if bg.SetAnchorFill then bg:SetAnchorFill(win) end
        if bg.SetCenterColor then bg:SetCenterColor(0, 0, 0, 0.25) end
        if bg.SetEdgeColor then bg:SetEdgeColor(0, 0, 0, 0) end
        if bg.SetEdgeTexture then bg:SetEdgeTexture("", 1, 1, 1) end
    end
    self.bg = bg

    local wWarning = createCtrl(nil, win, CT_LABEL_C)
    if wWarning then
        wWarning:SetFont(ROW_FONT)
        wWarning:SetColor(1, 0, 0, 1)
        wWarning:SetHorizontalAlignment(ALIGN_LEFT_C)
        wWarning:SetAnchor(TOPLEFT_C, win, TOPLEFT_C, 0, 0)
        wWarning:SetHidden(true)
    end
    self.wWarning = wWarning

    local wLight = createCtrl(nil, win, CT_LABEL_C)
    local wMedium = createCtrl(nil, win, CT_LABEL_C)
    local wHeavy = createCtrl(nil, win, CT_LABEL_C)
    local wTraitsShort = createCtrl(nil, win, CT_LABEL_C)

    for _, lbl in ipairs({ wLight, wMedium, wHeavy, wTraitsShort }) do
        if lbl then
            lbl:SetFont(HEADER_FONT)
            lbl:SetHorizontalAlignment(ALIGN_LEFT_C)
        end
    end

    if wLight then wLight:SetAnchor(TOPLEFT_C, win, TOPLEFT_C, 0, 0) end
    if wMedium and wLight then wMedium:SetAnchor(LEFT_C, wLight, RIGHT_C, 10, 0) end
    if wHeavy and wMedium then wHeavy:SetAnchor(LEFT_C, wMedium, RIGHT_C, 10, 0) end
    if wTraitsShort and wHeavy then wTraitsShort:SetAnchor(LEFT_C, wHeavy, RIGHT_C, 20, 0) end

    self.wLight = wLight
    self.wMedium = wMedium
    self.wHeavy = wHeavy
    self.wTraitsShort = wTraitsShort

    local wJewelryTraits = createCtrl(nil, win, CT_LABEL_C)
    if wJewelryTraits then
        wJewelryTraits:SetFont(ROW_FONT)
        wJewelryTraits:SetHeight(ROW_H)
        wJewelryTraits:SetHorizontalAlignment(ALIGN_LEFT_C)
        wJewelryTraits:SetHidden(true)
    end
    self.wJewelryTraits = wJewelryTraits

    for i = 1, 7 do
        local countLabel = createCtrl(nil, win, CT_LABEL_C)
        local tagLabel = createCtrl(nil, win, CT_LABEL_C)
        local nameLabel = createCtrl(nil, win, CT_LABEL_C)

        if countLabel then
            countLabel:SetFont(ROW_FONT)
            countLabel:SetHeight(ROW_H)
            countLabel:SetHorizontalAlignment(ALIGN_LEFT_C)
            countLabel:SetAnchor(TOPLEFT_C, win, TOPLEFT_C, 0, 0)
        end

        if tagLabel then
            tagLabel:SetFont(ROW_FONT)
            tagLabel:SetHeight(ROW_H)
            tagLabel:SetHorizontalAlignment(ALIGN_LEFT_C)
            if countLabel then tagLabel:SetAnchor(LEFT_C, countLabel, RIGHT_C, 0, 0) end
        end

        if nameLabel then
            nameLabel:SetFont(ROW_FONT)
            nameLabel:SetHeight(ROW_H)
            nameLabel:SetHorizontalAlignment(ALIGN_LEFT_C)
            if tagLabel then nameLabel:SetAnchor(LEFT_C, tagLabel, RIGHT_C, 0, 0) end
            if nameLabel.SetWrapMode then nameLabel:SetWrapMode(WRAP_ELLIPSIS_C) end
        end

        self.labels[i] = {
            count = countLabel,
            tag = tagLabel,
            name = nameLabel,
        }
    end
end

-- =========================================================
-- Thin Overlay Presenter
-- =========================================================

function KRT.ISI:UpdateOverlay()
    local sv = self:SV()
    if not sv.enabled then
        self:UpdateSceneFragments()
        if self.frame then
            self.frame:SetHidden(true)
        end
        return
    end

    self:EnsureOverlay()

    local inCombat = (IsUnitInCombat and IsUnitInCombat("player")) or false
    if sv.hideInCombat and inCombat and not sv.enableReposition then
        if self.frame then
            self.frame:SetHiddenForReason("combat", true)
        end
        return
    else
        if self.frame then
            self.frame:SetHiddenForReason("combat", false)
            if sv.enableReposition then
                self.frame:SetHidden(false)
            end
        end
    end

    -- Background opacity (0 = transparent, 100 = solid black) & green reposition border
    local opacity = (sv.bgOpacity ~= nil) and sv.bgOpacity or 25
    local alpha = math.max(0, math.min(1, opacity / 100))
    if self.bg then
        self.bg:SetCenterColor(0, 0, 0, alpha)
        if sv.enableReposition then
            self.bg:SetEdgeColor(0, 1, 0, 0.8)
        else
            self.bg:SetEdgeColor(0, 0, 0, 0)
        end
    end

    -- Single-pass snapshot read + pure equipment analysis
    local snapshot = self:ReadEquipmentSnapshot(sv)

    _analyzeOpts.showArmorTraits = (sv.showArmorTraits ~= false)
    _analyzeOpts.colorCodedTraits = (sv.colorCodedTraits ~= false)
    _analyzeOpts.showJewelryTraits = (sv.showJewelryTraits ~= false)
    _analyzeOpts.colorCodedJewelryTraits = (sv.colorCodedJewelryTraits ~= false)
    _analyzeOpts.showLocationTags = (sv.showLocationTags ~= false)
    _analyzeOpts.showMissingGearWarning = (sv.showMissingGearWarning ~= false)
    _analyzeOpts.showAbilityWarning = (sv.showAbilityWarning ~= false)

    local report = KRT.ISI_Analyzer.AnalyzeEquipment(snapshot, _analyzeOpts, _report)

    local uiAdapter = KRT.Overlay and KRT.Overlay.GetUIAdapter and KRT.Overlay.GetUIAdapter()
    local anchorTopLeft = (uiAdapter and uiAdapter.constants and uiAdapter.constants.TOPLEFT) or TOPLEFT or 3
    local y = 0

    -- 1. Warnings (invalid abilities / missing gear)
    local warningCount = report.warnings and #report.warnings or 0
    if warningCount > 0 and report.warningText ~= "" then
        if self.wWarning then
            self.wWarning:SetText(report.warningText)
            self.wWarning:SetHidden(false)
        end
        y = 20 * warningCount + 5
    else
        if self.wWarning then
            self.wWarning:SetHidden(true)
        end
    end

    -- 2. Armor weights & armor traits header row
    if sv.showArmorWeights then
        local weights = report.weights
        if self.wLight then
            self.wLight:ClearAnchors()
            self.wLight:SetAnchor(anchorTopLeft, self.ui, anchorTopLeft, 0, y)
            self.wLight:SetText(tostring(weights.light))
            self.wLight:SetColor(unpack(CP_BLUE))
            self.wLight:SetHidden(false)
        end
        if self.wMedium then
            self.wMedium:SetText(tostring(weights.medium))
            self.wMedium:SetColor(unpack(CP_GREEN))
            self.wMedium:SetHidden(false)
        end
        if self.wHeavy then
            self.wHeavy:SetText(tostring(weights.heavy))
            self.wHeavy:SetColor(unpack(CP_RED))
            self.wHeavy:SetHidden(false)
        end

        local armorTraitsTxt = (sv.showArmorTraits ~= false) and (report.armorTraitsText or "") or ""
        if self.wTraitsShort then
            if armorTraitsTxt ~= "" then
                self.wTraitsShort:SetText(armorTraitsTxt)
                self.wTraitsShort:SetColor(unpack(STAT_COLOR))
                self.wTraitsShort:SetHidden(false)
            else
                self.wTraitsShort:SetHidden(true)
            end
        end
        y = y + 25
    else
        if self.wLight then self.wLight:SetHidden(true) end
        if self.wMedium then self.wMedium:SetHidden(true) end
        if self.wHeavy then self.wHeavy:SetHidden(true) end
        if self.wTraitsShort then self.wTraitsShort:SetHidden(true) end
    end

    -- 3. Equipped sets rows (up to 7)
    local colWidth = sv.columnSpacing or 45
    local tagWidth = (sv.showLocationTags ~= false) and (sv.tagSpacing or 40) or 0
    local nameWidth = sv.nameSpacing or 180
    local colorMonster = sv.colorMonster or DEFAULT_WHITE
    local colorMythic = sv.colorMythic or DEFAULT_WHITE
    local colorRegular = sv.colorRegular or DEFAULT_WHITE

    local sets = report.sets
    for i = 1, 7 do
        local entry = sets and sets[i] or nil
        local row = self.labels[i]
        local countLabel = row and row.count
        local tagLabel = row and row.tag
        local nameLabel = row and row.name

        if entry and countLabel and tagLabel and nameLabel then
            if countLabel.ClearAnchors then countLabel:ClearAnchors() end
            countLabel:SetAnchor(anchorTopLeft, self.ui, anchorTopLeft, 0, y)
            countLabel:SetText(entry.countText or "0/0")
            countLabel:SetColor(unpack(entry.isGreen and GREEN or RED))
            countLabel:SetWidth(colWidth)
            countLabel:SetHidden(false)

            tagLabel:SetText(entry.formattedTag or "")
            tagLabel:SetWidth(tagWidth)
            tagLabel:SetHidden(false)

            local nameColor = colorRegular
            if entry.sortCategory == 1 then
                nameColor = colorMonster
            elseif entry.sortCategory == 2 then
                nameColor = colorMythic
            end

            nameLabel:SetText(entry.name or "")
            nameLabel:SetColor(unpack(nameColor))
            nameLabel:SetWidth(nameWidth)
            nameLabel:SetHidden(false)

            y = y + ROW_H
        else
            if countLabel then countLabel:SetHidden(true) end
            if tagLabel then tagLabel:SetHidden(true) end
            if nameLabel then nameLabel:SetHidden(true) end
        end
    end

    -- 4. Jewelry traits footer row
    local jewelryTraitsTxt = (sv.showJewelryTraits ~= false) and (report.jewelryTraitsText or "") or ""
    if jewelryTraitsTxt ~= "" then
        if self.wJewelryTraits then
            self.wJewelryTraits:ClearAnchors()
            self.wJewelryTraits:SetAnchor(anchorTopLeft, self.ui, anchorTopLeft, 0, y)
            self.wJewelryTraits:SetText(jewelryTraitsTxt)
            self.wJewelryTraits:SetColor(unpack(STAT_COLOR))
            self.wJewelryTraits:SetHidden(false)
        end
        y = y + ROW_H
    else
        if self.wJewelryTraits then
            self.wJewelryTraits:SetHidden(true)
        end
    end

    -- 5. Overlay & backdrop dimensions with minimum reposition hitbox height
    local totalWidth = colWidth + tagWidth + nameWidth + 10
    local totalHeight = math.max(y, sv.enableReposition and 40 or 0)
    if self.frame then self.frame:SetDimensions(totalWidth, totalHeight) end
    if self.bg then self.bg:SetDimensions(totalWidth, totalHeight) end
end

-- =========================================================
-- Lifecycle Hooks & Event Handlers
-- =========================================================

local function TriggerDebouncedUpdate()
    if not KRT.ISI:IsEnabled() then return end
    KRT.ISI:UpdateOverlay()
end

local function OnInventoryUpdate()
    if not KRT.ISI:IsEnabled() then return end
    if KRT.DebounceNextFrame then
        KRT.DebounceNextFrame("IsiibusUpdate", TriggerDebouncedUpdate)
    else
        TriggerDebouncedUpdate()
    end
end

local function OnCombatStateChanged(_, inCombat)
    local sv = KRT.ISI:SV()
    if not sv.enabled then return end
    if sv.hideInCombat and not sv.enableReposition then
        if inCombat then
            if KRT.ISI.frame then
                KRT.ISI.frame:SetHiddenForReason("combat", true)
            end
        else
            if KRT.ISI.frame then
                KRT.ISI.frame:SetHiddenForReason("combat", false)
            end
            KRT.ISI:UpdateOverlay()
        end
    end
end

function KRT.ISI:OnInitialize(sv)
    if not sv.hasForcedTraitColoringOnce then
        sv.colorCodedTraits = true
        sv.hasForcedTraitColoringOnce = true
    end
    if not sv.hasForcedJewelryTraitColoringOnce then
        sv.colorCodedJewelryTraits = true
        sv.hasForcedJewelryTraitColoringOnce = true
    end
end

function KRT.ISI:OnActivate(sv)
    self:EnsureOverlay()
    if self.frame then
        self.frame:SetEnabled(true)
        self.frame:ApplyAnchor()
    end
    self:UpdateSceneFragments()

    self:RegisterEvent(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, {
        { REGISTER_FILTER_BAG_ID, BAG_WORN },
        { REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT },
    }, OnInventoryUpdate)
    self:RegisterEvent(EVENT_INVENTORY_FULL_UPDATE, OnInventoryUpdate)
    self:RegisterEvent(EVENT_ACTION_SLOTS_FULL_UPDATE, OnInventoryUpdate)
    self:RegisterEvent(EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)

    if self.frame and sv.enableReposition then
        self.frame:SetRepositioning(true)
    else
        self:UpdateOverlay()
    end
end

function KRT.ISI:OnDeactivate()
    if KRT.CancelDebounce then
        KRT.CancelDebounce("IsiibusUpdate")
    end
    if self.frame then
        self.frame:SetEnabled(false)
    end
end

-- =========================================================
-- Settings Menu (LibAddonMenu)
-- =========================================================

function KRT.ISI:GetLAMSubmenu()
    return {
        type = "submenu",
        name = "Isiibus Equipped",
        controls = {
            {
                type = "checkbox",
                name = "Enable Module",
                tooltip = "Shows equipped sets and armor weights on the screen.",
                getFunc = function() return SV().enabled end,
                setFunc = function(value)
                    self:SetEnabled(value)
                end,
                default = DEFAULTS.isi.enabled,
            },
            {
                type = "checkbox",
                name = "Enable Repositioning (Drag)",
                tooltip = "Shows a background box allowing you to move the overlay.",
                getFunc = function() return SV().enableReposition end,
                setFunc = function(value)
                    SV().enableReposition = value
                    if self.frame then
                        self.frame:SetRepositioning(value)
                    else
                        self:UpdateOverlay()
                    end
                end,
                default = DEFAULTS.isi.enableReposition,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "button",
                name = "Reset Horizontal Position",
                func = function()
                    if self.frame then
                        self.frame:ResetHorizontal()
                    end
                end,
                width = "half",
                disabled = function() return not SV().enabled or not SV().enableReposition end,
            },
            {
                type = "button",
                name = "Reset Vertical Position",
                func = function()
                    if self.frame then
                        self.frame:ResetVertical()
                    end
                end,
                width = "half",
                disabled = function() return not SV().enabled or not SV().enableReposition end,
            },
            {
                type = "slider",
                name = "UI Scale (%)",
                min = 10,
                max = 200,
                step = 1,
                decimals = 0,
                getFunc = function() return math.floor((SV().uiScale or 1.0) * 100 + 0.5) end,
                setFunc = function(value)
                    SV().uiScale = value / 100.0
                    self:ApplyAnchor()
                end,
                default = math.floor((DEFAULTS.isi.uiScale or 1.0) * 100 + 0.5),
                disabled = function() return not SV().enabled end,
            },
            {
                type = "slider",
                name = "Background Opacity (%)",
                tooltip = "Adjusts background opacity from 0 (fully transparent) to 100 (solid black).",
                min = 0,
                max = 100,
                step = 1,
                getFunc = function() return (SV().bgOpacity ~= nil) and SV().bgOpacity or 25 end,
                setFunc = function(value)
                    SV().bgOpacity = value
                    self:UpdateOverlay()
                end,
                default = DEFAULTS.isi.bgOpacity,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "slider",
                name = "Count Column Width",
                tooltip = "Adjusts the gap between the piece counts and the tags.",
                min = 20,
                max = 100,
                step = 1,
                getFunc = function() return SV().columnSpacing or 45 end,
                setFunc = function(value) SV().columnSpacing = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.columnSpacing,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "slider",
                name = "Tag Column Width",
                tooltip = "Adjusts the width of the location tags column.",
                min = 10,
                max = 50,
                step = 1,
                getFunc = function() return SV().tagSpacing or 40 end,
                setFunc = function(value) SV().tagSpacing = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.tagSpacing,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "slider",
                name = "Set Name Column Width",
                tooltip = "Adjusts the max width allowed for set names before truncation.",
                min = 100,
                max = 200,
                step = 1,
                getFunc = function() return SV().nameSpacing or 180 end,
                setFunc = function(value) SV().nameSpacing = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.nameSpacing,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show in Inventory/Bank",
                tooltip = "Displays the overlay while interacting with your inventory, bank, or storage chests.",
                getFunc = function() return SV().showInMenus end,
                setFunc = function(value) SV().showInMenus = value; self:UpdateSceneFragments() end,
                default = DEFAULTS.isi.showInMenus,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Hide in Combat",
                tooltip = "Automatically hides the overlay when you enter combat.",
                getFunc = function() return SV().hideInCombat end,
                setFunc = function(value) SV().hideInCombat = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.hideInCombat,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Armor Weights",
                getFunc = function() return SV().showArmorWeights end,
                setFunc = function(value) SV().showArmorWeights = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showArmorWeights,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Armor Traits",
                tooltip = "Displays armor traits alongside your armor weights.",
                getFunc = function() return SV().showArmorTraits end,
                setFunc = function(value) SV().showArmorTraits = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showArmorTraits,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Jewelry Traits",
                tooltip = "Displays jewelry traits at the bottom of the overlay.",
                getFunc = function() return SV().showJewelryTraits end,
                setFunc = function(value) SV().showJewelryTraits = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showJewelryTraits,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Missing Gear Warning",
                tooltip = "Displays a red warning if you are missing armor, jewelry, or weapons.",
                getFunc = function() return SV().showMissingGearWarning end,
                setFunc = function(value) SV().showMissingGearWarning = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showMissingGearWarning,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Invalid Ability Warning",
                tooltip = "Displays a red warning if you have a weapon ability slotted but are holding the wrong weapon.",
                getFunc = function() return SV().showAbilityWarning end,
                setFunc = function(value) SV().showAbilityWarning = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showAbilityWarning,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "checkbox",
                name = "Show Set Location Tags",
                tooltip = "Shows (b), (fb), or (bb) to indicate where a set is equipped.",
                getFunc = function() return SV().showLocationTags end,
                setFunc = function(value) SV().showLocationTags = value; self:UpdateOverlay() end,
                default = DEFAULTS.isi.showLocationTags,
                disabled = function() return not SV().enabled end,
            },
            {
                type = "submenu",
                name = "Color Options",
                controls = {
                    {
                        type = "checkbox",
                        name = "Color-Coded Armor Traits",
                        tooltip = "Applies distinct thematic colors to equipped armor trait labels.",
                        getFunc = function() return SV().colorCodedTraits end,
                        setFunc = function(value)
                            SV().colorCodedTraits = value
                            self:UpdateOverlay()
                        end,
                        default = DEFAULTS.isi.colorCodedTraits,
                        disabled = function() return not SV().enabled or not SV().showArmorTraits end,
                    },
                    {
                        type = "checkbox",
                        name = "Color-Coded Jewelry Traits",
                        tooltip = "Applies distinct thematic colors to equipped jewelry trait labels.",
                        getFunc = function() return SV().colorCodedJewelryTraits end,
                        setFunc = function(value)
                            SV().colorCodedJewelryTraits = value
                            self:UpdateOverlay()
                        end,
                        default = DEFAULTS.isi.colorCodedJewelryTraits,
                        disabled = function() return not SV().enabled or not SV().showJewelryTraits end,
                    },
                    {
                        type = "colorpicker",
                        name = "Monster Set Color",
                        tooltip = "Color for Monster set names (Head / Shoulders).",
                        getFunc = function() return unpack(SV().colorMonster or DEFAULT_WHITE) end,
                        setFunc = function(r, g, b)
                            SV().colorMonster = { r, g, b }
                            self:UpdateOverlay()
                        end,
                        default = DEFAULTS.isi.colorMonster,
                        disabled = function() return not SV().enabled end,
                    },
                    {
                        type = "colorpicker",
                        name = "Mythic Item Color",
                        tooltip = "Color for Mythic item names.",
                        getFunc = function() return unpack(SV().colorMythic or DEFAULT_WHITE) end,
                        setFunc = function(r, g, b)
                            SV().colorMythic = { r, g, b }
                            self:UpdateOverlay()
                        end,
                        default = DEFAULTS.isi.colorMythic,
                        disabled = function() return not SV().enabled end,
                    },
                    {
                        type = "colorpicker",
                        name = "Regular Set Color",
                        tooltip = "Color for standard 3-piece and 5-piece set names.",
                        getFunc = function() return unpack(SV().colorRegular or DEFAULT_WHITE) end,
                        setFunc = function(r, g, b)
                            SV().colorRegular = { r, g, b }
                            self:UpdateOverlay()
                        end,
                        default = DEFAULTS.isi.colorRegular,
                        disabled = function() return not SV().enabled end,
                    },
                },
            },
        },
    }
end
