local ADDON_NAME = "AppearanceRoulette"
local TITLE_TEXT = "|cE8D59EAppearanceRoulette!|r"
local LANG = string.lower(GetCVar("Language.2") or GetCVar("language.2") or "")
local IS_JA = (LANG == "ja" or LANG == "jp")

local STRINGS = IS_JA and {
    description = "選んだ部位をランダムに試着（「なし」も含む）。□で確定、閉じると元に戻ります。",
    spin = "ルーレット！",
    toggle = "オン／オフ",
    apply = "確定して閉じる",
    cancel = "元に戻して閉じる",
    prevRow = "上の項目",
    nextRow = "下の項目",
    stateOn = "● オン",
    stateOff = "○ オフ",
    emptySuffix = "（外すのみ）",
    slots = {
        hideHelm = "兜を非表示",
        costume = "コスチューム",
        hat = "帽子",
        bodyMarking = "ボディタトゥー",
        headMarking = "ヘッドタトゥー",
        hair = "髪型",
        facialHair = "髭",
        personality = "個性",
        majorAdornment = "装飾（大）",
        minorAdornment = "装飾（小）",
        skin = "スキン",
    },
} or {
    description = "Randomly previews selected slots (including None). Square keeps; closing reverts.",
    spin = "Spin!",
    toggle = "Toggle",
    apply = "Keep & Close",
    cancel = "Revert & Close",
    prevRow = "Up",
    nextRow = "Down",
    stateOn = "● ON",
    stateOff = "○ OFF",
    emptySuffix = " (None only)",
    slots = {
        hideHelm = "Hide Your Helm",
        costume = "Costume",
        hat = "Hat",
        bodyMarking = "Body Markings",
        headMarking = "Head Markings",
        hair = "Hair Style",
        facialHair = "Facial Hair",
        personality = "Personality",
        majorAdornment = "Major Adornment",
        minorAdornment = "Minor Adornment",
        skin = "Skin",
    },
}

local SLOT_DEFS = {
    { key = "hideHelm", isHideHelm = true, defaultEnabled = false },
    { key = "costume", categoryType = COLLECTIBLE_CATEGORY_TYPE_COSTUME, defaultEnabled = true },
    { key = "hat", categoryType = COLLECTIBLE_CATEGORY_TYPE_HAT, defaultEnabled = true },
    { key = "hair", categoryType = COLLECTIBLE_CATEGORY_TYPE_HAIR, defaultEnabled = true },
    { key = "headMarking", categoryType = COLLECTIBLE_CATEGORY_TYPE_HEAD_MARKING, defaultEnabled = true },
    { key = "bodyMarking", categoryType = COLLECTIBLE_CATEGORY_TYPE_BODY_MARKING, defaultEnabled = true },
    { key = "facialHair", categoryType = COLLECTIBLE_CATEGORY_TYPE_FACIAL_HAIR_HORNS, defaultEnabled = false },
    { key = "personality", categoryType = COLLECTIBLE_CATEGORY_TYPE_PERSONALITY, defaultEnabled = false },
    { key = "majorAdornment", categoryType = COLLECTIBLE_CATEGORY_TYPE_FACIAL_ACCESSORY, defaultEnabled = false },
    { key = "minorAdornment", categoryType = COLLECTIBLE_CATEGORY_TYPE_PIERCING_JEWELRY, defaultEnabled = false },
    { key = "skin", categoryType = COLLECTIBLE_CATEGORY_TYPE_SKIN, defaultEnabled = false },
}

local NONE_CHOICE = 0

local AR = {
    enabled = {},
    initialActive = {},
    currentApplied = {},
    ownedCache = {},
    hideHelmId = nil,
    selectedIndex = 1,
    isOpen = false,
    hasSpun = false,
    queue = {},
    queueIndex = 0,
    queueToken = 0,
    waitingUseResult = false,
    keybindStateId = nil,
    inAppearanceView = false,
    dismissedInCurrentView = false,
}

for _, slot in ipairs(SLOT_DEFS) do
    AR.enabled[slot.key] = slot.defaultEnabled
end
local function IsHideHelmName(name)
    if not name or name == "" then
        return false
    end
    local lower = string.lower(name)
    if string.find(lower, "hide", 1, true) and string.find(lower, "helm", 1, true) then
        return true
    end
    if string.find(name, "兜", 1, true) and string.find(name, "非表示", 1, true) then
        return true
    end
    return false
end

local function IsCollectibleReadyToUse(id)
    if not id or id == 0 then
        return false
    end
    if not IsCollectibleUnlocked(id) or not IsCollectibleUsable(id) then
        return false
    end
    if IsCollectibleBlocked and IsCollectibleBlocked(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER) then
        return false
    end
    return true
end

function AR:RefreshOwnedCache()
    self.hideHelmId = nil
    for _, slot in ipairs(SLOT_DEFS) do
        self.ownedCache[slot.key] = {}
    end
    local seen = {}
    local numCategories = GetNumCollectibleCategories() or 0
    local function InspectId(id)
        if not id or id == 0 or seen[id] or not IsCollectibleReadyToUse(id) then
            return
        end
        seen[id] = true
        local catType = GetCollectibleCategoryType(id)
        local name = GetCollectibleName and GetCollectibleName(id) or ""
        if catType == COLLECTIBLE_CATEGORY_TYPE_HAT and IsHideHelmName(name) then
            self.hideHelmId = id
            return
        end
        for _, slot in ipairs(SLOT_DEFS) do
            if slot.categoryType and slot.categoryType == catType then
                local list = self.ownedCache[slot.key]
                list[#list + 1] = id
                break
            end
        end
    end
    for c = 1, numCategories do
        local _, numSub, numCol = GetCollectibleCategoryInfo(c)
        for i = 1, (numCol or 0) do
            InspectId(GetCollectibleId(c, nil, i))
        end
        for sc = 1, (numSub or 0) do
            local _, subNum = GetCollectibleSubCategoryInfo(c, sc)
            for i = 1, (subNum or 0) do
                InspectId(GetCollectibleId(c, sc, i))
            end
        end
    end
end

function AR:CaptureInitialActive()
    self.initialActive = {}
    self.currentApplied = {}
    for _, slot in ipairs(SLOT_DEFS) do
        if not slot.isHideHelm then
            local activeId = nil
            if slot.categoryType and GetActiveCollectibleByType then
                local id = GetActiveCollectibleByType(slot.categoryType, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
                if id and id ~= 0 then
                    activeId = id
                end
            end
            self.initialActive[slot.key] = activeId
            self.currentApplied[slot.key] = activeId
        end
    end
end

function AR:ProcessNextInQueue(token)
    if token ~= self.queueToken then
        return
    end
    local entry = self.queue[self.queueIndex]
    if not entry then
        self.waitingUseResult = false
        return
    end
    local id = entry.id
    if not IsCollectibleReadyToUse(id) then
        self.queueIndex = self.queueIndex + 1
        self:ProcessNextInQueue(token)
        return
    end
    local remain = 0
    if GetCollectibleCooldownAndDuration then
        remain = GetCollectibleCooldownAndDuration(id) or 0
    end
    if remain > 0 then
        zo_callLater(function()
            self:ProcessNextInQueue(token)
        end, remain + 140)
        return
    end
    local isActiveNow = IsCollectibleActive and IsCollectibleActive(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    if entry.mode == "equip" and isActiveNow then
        self.queueIndex = self.queueIndex + 1
        self:ProcessNextInQueue(token)
        return
    end
    if entry.mode == "clear" and not isActiveNow then
        self.queueIndex = self.queueIndex + 1
        self:ProcessNextInQueue(token)
        return
    end
    self.waitingUseResult = true
    UseCollectible(id, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
    local expectedIndex = self.queueIndex
    zo_callLater(function()
        if token == self.queueToken and self.waitingUseResult and self.queueIndex == expectedIndex then
            self.waitingUseResult = false
            self.queueIndex = self.queueIndex + 1
            self:ProcessNextInQueue(token)
        end
    end, 950)
end

function AR:RunQueue(entries)
    self.queueToken = self.queueToken + 1
    self.queue = entries or {}
    self.queueIndex = 1
    self.waitingUseResult = false
    if #self.queue > 0 then
        self:ProcessNextInQueue(self.queueToken)
    end
end

local function PickWithNone(ownedList, prevId)
    local candidates = { NONE_CHOICE }
    for _, id in ipairs(ownedList or {}) do
        candidates[#candidates + 1] = id
    end
    if #candidates == 1 then
        return NONE_CHOICE
    end
    local filtered = {}
    local compareId = prevId or NONE_CHOICE
    for _, id in ipairs(candidates) do
        if id ~= compareId then
            filtered[#filtered + 1] = id
        end
    end
    if #filtered > 0 then
        return filtered[math.random(1, #filtered)]
    end
    return candidates[math.random(1, #candidates)]
end

function AR:Spin()
    local entries = {}
    local hideHelmOn = self.enabled.hideHelm
    if hideHelmOn and self.hideHelmId then
        local alreadyHidden = IsCollectibleActive and IsCollectibleActive(self.hideHelmId, GAMEPLAY_ACTOR_CATEGORY_PLAYER)
        self.currentApplied.hat = self.hideHelmId
        if not alreadyHidden then
            entries[#entries + 1] = { id = self.hideHelmId, mode = "equip" }
        end
    end
    for _, slot in ipairs(SLOT_DEFS) do
        if not slot.isHideHelm and self.enabled[slot.key] then
            if not (slot.key == "hat" and hideHelmOn) then
                local prevId = self.currentApplied[slot.key]
                local chosen = PickWithNone(self.ownedCache[slot.key], prevId)
                if chosen == NONE_CHOICE then
                    if prevId and prevId ~= 0 then
                        entries[#entries + 1] = { id = prevId, mode = "clear" }
                    end
                    self.currentApplied[slot.key] = nil
                else
                    self.currentApplied[slot.key] = chosen
                    entries[#entries + 1] = { id = chosen, mode = "equip" }
                end
            end
        end
    end
    if #entries > 0 then
        self.hasSpun = true
        self:RunQueue(entries)
    end
    self:RefreshRows()
end

function AR:RevertToInitial()
    if not self.hasSpun then
        return
    end
    local entries = {}
    for _, slot in ipairs(SLOT_DEFS) do
        if not slot.isHideHelm then
            local origId = self.initialActive[slot.key]
            local liveId = slot.categoryType and GetActiveCollectibleByType and GetActiveCollectibleByType(slot.categoryType, GAMEPLAY_ACTOR_CATEGORY_PLAYER) or nil
            if liveId == 0 then
                liveId = nil
            end
            local nowId = liveId or self.currentApplied[slot.key]
            if origId and origId ~= 0 and origId ~= liveId then
                entries[#entries + 1] = { id = origId, mode = "equip" }
            elseif (not origId or origId == 0) and nowId and nowId ~= 0 then
                entries[#entries + 1] = { id = nowId, mode = "clear" }
            end
        end
    end
    self:RunQueue(entries)
end
function AR:ToggleCurrentSlot()
    local slot = SLOT_DEFS[self.selectedIndex]
    if not slot then
        return
    end
    self.enabled[slot.key] = not self.enabled[slot.key]
    self:RefreshRows()
end

function AR:MoveSelection(delta)
    self.selectedIndex = ((self.selectedIndex - 1 + delta) % #SLOT_DEFS) + 1
    self:RefreshRows()
end

function AR:EnsureUI()
    if self.control then
        return
    end
    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow("AppearanceRouletteTopLevel")
    tlw:SetDimensions(480, 720)
    tlw:SetAnchor(LEFT, GuiRoot, LEFT, 520, 0)
    tlw:SetClampedToScreen(true)
    tlw:SetHidden(true)
    tlw:SetDrawLayer(DL_OVERLAY)

    local outer = wm:CreateControl("$(parent)OuterFrame", tlw, CT_BACKDROP)
    outer:SetAnchorFill(tlw)
    outer:SetCenterColor(0.06, 0.06, 0.06, 0.58)
    outer:SetEdgeColor(0.84, 0.68, 0.34, 0.98)
    outer:SetEdgeTexture("", 1, 1, 5)

    local inner = wm:CreateControl("$(parent)InnerFrame", tlw, CT_BACKDROP)
    inner:SetAnchor(TOPLEFT, tlw, TOPLEFT, 10, 10)
    inner:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, -10, -10)
    inner:SetCenterColor(0, 0, 0, 0)
    inner:SetEdgeColor(0.95, 0.85, 0.56, 0.88)
    inner:SetEdgeTexture("", 1, 1, 2)

    local title = wm:CreateControl("$(parent)Title", tlw, CT_LABEL)
    title:SetFont("ZoFontGamepad36")
    title:SetAnchor(TOPLEFT, tlw, TOPLEFT, 26, 22)
    title:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -26, 22)
    title:SetText(TITLE_TEXT)

    local divider = wm:CreateControl("$(parent)Divider", tlw, CT_BACKDROP)
    divider:SetHeight(2)
    divider:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 8)
    divider:SetAnchor(TOPRIGHT, title, BOTTOMRIGHT, 0, 8)
    divider:SetCenterColor(0.84, 0.68, 0.34, 0.85)
    divider:SetEdgeColor(0, 0, 0, 0)

    local desc = wm:CreateControl("$(parent)Description", tlw, CT_LABEL)
    desc:SetFont("ZoFontGamepad22")
    desc:SetColor(0.92, 0.90, 0.85, 1)
    desc:SetAnchor(TOPLEFT, divider, BOTTOMLEFT, 0, 10)
    desc:SetAnchor(TOPRIGHT, divider, BOTTOMRIGHT, 0, 10)
    desc:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    desc:SetText(STRINGS.description)

    self.rows = {}
    local prev = desc
    for i = 1, #SLOT_DEFS do
        local row = wm:CreateControl("$(parent)Row" .. i, tlw, CT_BACKDROP)
        row:SetDimensions(428, 44)
        row:SetAnchor(TOPLEFT, prev, BOTTOMLEFT, 0, i == 1 and 16 or 6)
        row:SetEdgeTexture("", 1, 1, 2)

        local nameLabel = wm:CreateControl("$(parent)Name", row, CT_LABEL)
        nameLabel:SetFont("ZoFontGamepad27")
        nameLabel:SetAnchor(LEFT, row, LEFT, 14, 0)

        local stateLabel = wm:CreateControl("$(parent)State", row, CT_LABEL)
        stateLabel:SetFont("ZoFontGamepad22")
        stateLabel:SetAnchor(RIGHT, row, RIGHT, -14, 0)

        row.nameLabel = nameLabel
        row.stateLabel = stateLabel
        self.rows[i] = row
        prev = row
    end

    self.control = tlw
    self.keybindStripDescriptor = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = STRINGS.prevRow,
            keybind = "UI_SHORTCUT_LEFT_SHOULDER",
            callback = function()
                self:MoveSelection(-1)
            end,
        },
        {
            name = STRINGS.nextRow,
            keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
            callback = function()
                self:MoveSelection(1)
            end,
        },
        {
            name = STRINGS.toggle,
            keybind = "UI_SHORTCUT_PRIMARY",
            callback = function()
                self:ToggleCurrentSlot()
            end,
        },
        {
            name = STRINGS.spin,
            keybind = "UI_SHORTCUT_TERTIARY",
            callback = function()
                self:Spin()
            end,
        },
        {
            name = STRINGS.apply,
            keybind = "UI_SHORTCUT_SECONDARY",
            callback = function()
                self:Close(false, true)
            end,
        },
        {
            name = STRINGS.cancel,
            keybind = "UI_SHORTCUT_NEGATIVE",
            callback = function()
                self:Close(true, true)
            end,
        },
    }
end

function AR:RefreshRows()
    if not self.rows then
        return
    end
    for i, slot in ipairs(SLOT_DEFS) do
        local row = self.rows[i]
        if i == self.selectedIndex then
            row:SetCenterColor(0.24, 0.20, 0.11, 0.72)
            row:SetEdgeColor(0.95, 0.85, 0.56, 1)
        else
            row:SetCenterColor(0.08, 0.08, 0.08, 0.42)
            row:SetEdgeColor(0.62, 0.50, 0.26, 0.50)
        end
        local label = STRINGS.slots[slot.key] or slot.key
        if not slot.isHideHelm and #(self.ownedCache[slot.key] or {}) == 0 then
            label = label .. STRINGS.emptySuffix
        end
        row.nameLabel:SetText(label)
        if self.enabled[slot.key] then
            row.stateLabel:SetText(STRINGS.stateOn)
            row.stateLabel:SetColor(0.95, 0.85, 0.56, 1)
        else
            row.stateLabel:SetText(STRINGS.stateOff)
            row.stateLabel:SetColor(0.68, 0.68, 0.68, 1)
        end
    end
end

function AR:Open()
    if self.isOpen then
        return
    end
    self:EnsureUI()
    self:RefreshOwnedCache()
    self:CaptureInitialActive()
    self.selectedIndex = 1
    self.isOpen = true
    self.hasSpun = false
    self:RefreshRows()
    self.control:SetHidden(false)
    if KEYBIND_STRIP.PushKeybindGroupState then
        self.keybindStateId = KEYBIND_STRIP:PushKeybindGroupState()
        KEYBIND_STRIP:AddKeybindButtonGroup(self.keybindStripDescriptor, self.keybindStateId)
    else
        KEYBIND_STRIP:AddKeybindButtonGroup(self.keybindStripDescriptor)
    end
end

function AR:Close(shouldRevert, markDismissed)
    if not self.isOpen then
        return
    end
    if markDismissed then
        self.dismissedInCurrentView = true
    end
    if shouldRevert then
        self:RevertToInitial()
    end
    self.isOpen = false
    self.hasSpun = false
    if self.control then
        self.control:SetHidden(true)
    end
    if self.keybindStripDescriptor then
        if self.keybindStateId and KEYBIND_STRIP.PopKeybindGroupState then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybindStripDescriptor, self.keybindStateId)
            KEYBIND_STRIP:PopKeybindGroupState()
            self.keybindStateId = nil
        else
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybindStripDescriptor)
        end
    end
end

local function IsAppearanceCategoryType(catType)
    if not catType then
        return false
    end
    for _, slot in ipairs(SLOT_DEFS) do
        if slot.categoryType and slot.categoryType == catType then
            return true
        end
    end
    return false
end

local function IsAppearanceTitleText(text)
    if type(text) ~= "string" or text == "" then
        return false
    end
    if string.find(text, "外見", 1, true) then
        return true
    end
    local lower = string.lower(text)
    if string.find(lower, "appearance", 1, true) then
        return true
    end
    return false
end

local function IsInAppearanceSubView()
    local book = GAMEPAD_COLLECTIONS_BOOK
    if type(book) ~= "table" then
        return false
    end
    local catData = book.currentCategoryData or book.categoryData
    if type(catData) == "table" then
        if IsAppearanceCategoryType(catData.categoryType) then
            return true
        end
        if IsAppearanceTitleText(catData.name) then
            return true
        end
    end
    local headerData = book.headerData
    if type(headerData) == "table" and IsAppearanceTitleText(headerData.titleText) then
        return true
    end
    return false
end

local function PollCollectionsView()
    local nowInView = IsInAppearanceSubView()
    if nowInView and not AR.inAppearanceView then
        AR.inAppearanceView = true
        if not AR.dismissedInCurrentView then
            AR:Open()
        end
    elseif not nowInView and AR.inAppearanceView then
        AR.inAppearanceView = false
        AR.dismissedInCurrentView = false
        if AR.isOpen then
            AR:Close(true, false)
        end
    end
end

local function OnCollectibleUseResult(_, result)
    if not AR.waitingUseResult then
        return
    end
    AR.waitingUseResult = false
    local token = AR.queueToken
    local currentEntry = AR.queue[AR.queueIndex]
    if result and COLLECTIBLE_USAGE_BLOCK_REASON_ON_COOLDOWN and result == COLLECTIBLE_USAGE_BLOCK_REASON_ON_COOLDOWN and currentEntry then
        zo_callLater(function()
            AR:ProcessNextInQueue(token)
        end, 350)
        return
    end
    AR.queueIndex = AR.queueIndex + 1
    zo_callLater(function()
        AR:ProcessNextInQueue(token)
    end, 60)
end

local function WatchCollectionsScene()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetScene("gamepadCollectionsBook")
    if not scene or scene._arSceneWatched then
        return
    end
    scene._arSceneWatched = true
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN then
            AR.inAppearanceView = false
            AR.dismissedInCurrentView = false
            EVENT_MANAGER:RegisterForUpdate(ADDON_NAME .. "_ViewPoll", 200, PollCollectionsView)
            PollCollectionsView()
        elseif newState == SCENE_HIDDEN then
            EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME .. "_ViewPoll")
            AR.inAppearanceView = false
            AR.dismissedInCurrentView = false
            AR:Close(true, false)
        end
    end)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
    math.randomseed(GetTimeStamp())
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "_UseResult", EVENT_COLLECTIBLE_USE_RESULT, OnCollectibleUseResult)
    WatchCollectionsScene()
end)
