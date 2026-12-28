-- Remp Emote Wheel 1.0.1
-- Register the player's available gamepad emotes; the user assigns the slots.
-- Keep the original addon and entry IDs so existing emote assignments survive.
local ADDON = "RempExpressionsTest"
local VERSION = "1.0.1"
local LABEL = "Remp Emote Wheel"
local EMPTY_ICON = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds"

local japanese = false
if type(GetCVar) == "function" then
    local ok, language = pcall(GetCVar, "language.2")
    if ok and type(language) == "string" then
        local prefix = language:lower():sub(1, 2)
        japanese = prefix == "jp" or prefix == "ja"
    end
end
local function L(ja, en) return japanese and ja or en end

local function Report(msg)
    if type(d) == "function" then
        d("[RempEmoteWheel] " .. tostring(msg))
    end
end

local function PlayEmote(id)
    local index = GetEmoteIndex(id)
    if type(index) ~= "number" or index < 1 then
        error(L("エモートを取得できません", "Emote not found"))
    end
    local collectibleId = GetEmoteCollectibleId(index)
    if collectibleId and collectibleId ~= 0 and not IsCollectibleUnlocked(collectibleId) then
        error(L("このエモートは未習得です", "This emote is locked"))
    end
    PlayEmoteByIndex(index)
end

-- Wait only after an explicit selection in screenshot mode. Normal
-- gameplay keeps the original synchronous callback. Do not change any
-- screenshot-mode timers, visibility or private game functions.
local PENDING_KEY = ADDON .. "_ScreenshotEmote"
local WAIT_LIMIT_MS = 5000
local pendingEmote

local function IsScreenshotMode()
    local scene = GAMEPAD_SCREENSHOT_MODE_SCENE
    if scene and type(scene.IsShowing) == "function" then
        local ok, showing = pcall(scene.IsShowing, scene)
        if ok and showing then return true end
    end
    local mode = SCREENSHOT_MODE_GAMEPAD
    if mode and type(mode.IsShowing) == "function" then
        local ok, showing = pcall(mode.IsShowing, mode)
        if ok and showing then return true end
    end
    return false
end

local function ExecuteEmote(id)
    local ok, err = pcall(PlayEmote, id)
    if not ok then Report(L("エモートを実行できません: ", "Could not play emote: ") .. tostring(err)) end
end

local function CancelPendingEmote()
    if not pendingEmote then return end
    pendingEmote = nil
    EVENT_MANAGER:UnregisterForUpdate(PENDING_KEY)
    if EVENT_GUI_HIDDEN then
        EVENT_MANAGER:UnregisterForEvent(PENDING_KEY, EVENT_GUI_HIDDEN)
    end
    if EVENT_PLAYER_DEACTIVATED then
        EVENT_MANAGER:UnregisterForEvent(PENDING_KEY, EVENT_PLAYER_DEACTIVATED)
    end
end

local function HiddenState()
    if type(GetGuiHidden) == "function" then
        local ok, hidden = pcall(GetGuiHidden, "ingame")
        if ok and type(hidden) == "boolean" then return hidden end
    end
    -- If the getter is not exposed, rely on the actual visibility event.
    -- Never interpret an unknown state as hidden.
    return pendingEmote and pendingEmote.hidden == true
end

local function UpdatePendingEmote()
    local request = pendingEmote
    if not request then return end
    if not IsScreenshotMode() then
        CancelPendingEmote()
        return
    end
    if GetGameTimeMilliseconds() - request.started >= WAIT_LIMIT_MS then
        CancelPendingEmote()
        Report(L("スクショモード: UIの非表示を確認できず、エモートを中止しました", "Screenshot mode: UI did not hide; canceled emote"))
        return
    end

    -- Recheck the actual UI state on an update after selection / notification,
    -- including if it was already hidden or no new event was delivered.
    if HiddenState() then
        local id = request.id
        CancelPendingEmote()
        ExecuteEmote(id)
    end
end

local function RequestEmote(id)
    CancelPendingEmote()
    if not IsScreenshotMode() then
        ExecuteEmote(id)
        return
    end
    if type(EVENT_MANAGER.RegisterForUpdate) ~= "function"
        or type(EVENT_MANAGER.UnregisterForUpdate) ~= "function"
        or type(GetGameTimeMilliseconds) ~= "function"
        or (type(GetGuiHidden) ~= "function" and not EVENT_GUI_HIDDEN) then
        Report(L("スクショモード: UIの非表示を確認するAPIがありません", "Screenshot mode: UI visibility API unavailable"))
        return
    end

    pendingEmote = {id = id, started = GetGameTimeMilliseconds()}
    if EVENT_GUI_HIDDEN then
        EVENT_MANAGER:RegisterForEvent(PENDING_KEY, EVENT_GUI_HIDDEN,
            function(_, guiName, hidden)
                if pendingEmote and guiName == "ingame" then
                    pendingEmote.hidden = hidden == true
                end
            end)
    end
    if EVENT_PLAYER_DEACTIVATED then
        EVENT_MANAGER:RegisterForEvent(PENDING_KEY, EVENT_PLAYER_DEACTIVATED, CancelPendingEmote)
    end
    -- This is a short-lived check, not an emote delay: it stops after one
    -- execution, when screenshot mode ends, or on timeout. A timeout cancels
    -- the action instead of firing while the UI may still be visible.
    EVENT_MANAGER:RegisterForUpdate(PENDING_KEY, 25, UpdatePendingEmote)
end

local function TryIcon(func, value)
    if type(func) ~= "function" or value == nil then
        return nil
    end
    local ok, icon = pcall(func, value)
    if ok and type(icon) == "string" and icon ~= "" then
        return icon
    end
end

local function GetIcon(collectibleId, category)
    -- Use a collectible's individual icon when available, otherwise a shared
    -- category icon. A missing optional icon must not prevent registration.
    if type(collectibleId) == "number" and collectibleId > 0 then
        local icon = TryIcon(GetCollectibleIcon, collectibleId)
        if icon then return icon end
    end
    return TryIcon(GetSharedEmoteIconForCategory, category) or EMPTY_ICON
end

local function RegisterEmote(id, name, icon, slashName)
    LibRadialMenu:RegisterEntry(
        ADDON,
        name,
        "emote_" .. tostring(id),
        icon,
        function()
            local ok, err = pcall(RequestEmote, id)
            if not ok then
                CancelPendingEmote()
                Report(L("エモートを実行できません: ", "Could not play emote: ") .. tostring(err))
            end
        end,
        L("エモート: ", "Emote: ") .. name .. "\n" .. slashName
    )
end


-- Optional UI features are isolated from the proven emote registration path.
local WHEEL = type(HOTBAR_CATEGORY_MAX_VALUE) == "number" and HOTBAR_CATEGORY_MAX_VALUE + 100
local DIALOG = ADDON .. "_ASSIGN"
local unpackValues = unpack or table.unpack
local function Pack(...) return {n = select("#", ...), ...} end

local function OwnEntry(id)
    local entries = LibRadialMenu.registeredEntries
    return entries and entries[ADDON] and entries[ADDON][id]
end

local function Slots()
    local vars = LibRadialMenu.vars
    local slots = LibRadialMenu.libRadialWheelEntries
    if type(vars) ~= "table" or type(slots) ~= "table" or vars.slots ~= slots
        or type(vars.numSlots) ~= "number" or vars.numSlots < 2 or vars.numSlots > 25
        or vars.numSlots ~= math.floor(vars.numSlots) then return nil end
    for i = 1, vars.numSlots do
        if type(slots[i]) ~= "table" then return nil end
    end
    if #slots ~= vars.numSlots then return nil end
    return slots, vars.numSlots
end

-- Per-character data contains only slot numbers and emote IDs. LRM remains
-- the sole owner of the actual shared wheel, its count and its position.
local settings
local function CharacterKey()
    if type(GetCurrentCharacterId) ~= "function" then return nil end
    local ok, id = pcall(GetCurrentCharacterId)
    if not ok or id == nil then return nil end
    if type(id) ~= "string" then
        if type(Id64ToString) == "function" then
            local converted, value = pcall(Id64ToString, id)
            if converted and type(value) == "string" then id = value end
        end
        if type(id) == "number" and id > 0 and id < 9007199254740992
            and id == math.floor(id) then id = string.format("%.0f", id) end
    end
    if type(id) ~= "string" or not id:match("^%d+$") or not id:match("[1-9]") then return nil end
    return "c:" .. id
end

local function EmoteID(entry)
    if type(entry) ~= "string" then return nil end
    local id = tonumber(entry:match("^emote_(%d+)$"))
    if id and id > 0 and id <= 2147483647 and id == math.floor(id) then return id end
end

local function Snapshot(slots, count)
    local profile = {initialized = true}
    for i = 1, count do
        local slot = slots[i]
        if type(slot) == "table" and slot.addon == ADDON then
            profile[i] = EmoteID(slot.entry)
        end
    end
    return profile
end

local function ClearOwn(slots, count)
    local removed = 0
    for i = 1, count do
        local slot = slots[i]
        if type(slot) == "table" and slot.addon == ADDON then
            slots[i] = {}
            removed = removed + 1
        end
    end
    return removed
end

local function ApplyProfile(slots, count, profile, unlockedOnly)
    if type(profile) ~= "table" then return false end
    ClearOwn(slots, count)
    local skipped = 0
    for i = 1, count do
        local id = profile[i]
        if type(id) == "number" and id > 0 and id <= 2147483647 and id == math.floor(id) then
            local entry = "emote_" .. tostring(id)
            local slot = slots[i]
            -- Never displace other addons while automatically switching profiles.
            if type(slot) == "table" and next(slot) == nil
                and (not unlockedOnly or OwnEntry(entry)) then
                slots[i] = {addon = ADDON, entry = entry}
            else
                skipped = skipped + 1
            end
        end
    end
    if skipped > 0 then
        Report(string.format(L("%d 件のエモートを未登録にしました（未習得または使用中のスロット）",
            "%d emotes left unassigned (unavailable or occupied slots)"), skipped))
    end
    return true
end

local RefreshPreviewIfVisible
local function RefreshSlotSettings()
    local lhas = LibHarvensAddonSettings
    if lhas and lhas.list and type(lhas.list.RefreshVisible) == "function" then
        pcall(lhas.list.RefreshVisible, lhas.list)
    end
    if RefreshPreviewIfVisible then RefreshPreviewIfVisible() end
end

local function ProfileReady()
    if not settings or not settings.characterMode then return true end
    local key = CharacterKey()
    return key ~= nil and type(settings.profiles) == "table"
        and type(settings.sharedProfile) == "table" and settings.activeCharacter == key
end

local function SaveActiveProfile()
    if not settings or not settings.characterMode then return end
    local slots, count = Slots()
    if slots and ProfileReady() then
        settings.profiles[settings.activeCharacter] = Snapshot(slots, count)
    end
end

local function StartCharacterProfile()
    if not settings.characterMode then return true end
    local key = CharacterKey()
    local slots, count = Slots()
    if not key or not slots or type(settings.profiles) ~= "table"
        or type(settings.sharedProfile) ~= "table" then return false end
    local previous = settings.activeCharacter
    -- LRM's account-wide slots retain the previous character's latest
    -- edits, even edits made directly through LRM. Snapshot before replacing.
    if type(previous) == "string" and previous:match("^c:%d+$") then
        settings.profiles[previous] = Snapshot(slots, count)
    end
    local profile = settings.profiles[key]
    if type(profile) ~= "table" then profile = settings.sharedProfile end
    if not ApplyProfile(slots, count, profile, true) then return false end
    settings.activeCharacter = key
    settings.profiles[key] = Snapshot(slots, count)
    return true
end

local function SetCharacterMode(enabled)
    enabled = enabled == true
    if enabled == (settings.characterMode == true) then return true end
    local key = CharacterKey()
    local slots, count = Slots()
    if not key or not slots then return false end
    if enabled then
        -- A copy of the shared wheel is the initial profile for every
        -- character that has never had its own profile, including new ones.
        settings.sharedProfile = Snapshot(slots, count)
        if type(settings.profiles) ~= "table" then settings.profiles = {} end
        settings.activeCharacter = nil
        settings.characterMode = true
        if not StartCharacterProfile() then
            settings.characterMode = false
            return false
        end
    else
        if not ProfileReady() or type(settings.sharedProfile) ~= "table" then return false end
        SaveActiveProfile()
        -- In shared mode retain IDs even if this character has not unlocked them.
        if not ApplyProfile(slots, count, settings.sharedProfile, false) then return false end
        settings.activeCharacter = nil
        settings.characterMode = false
        settings.sharedProfile = nil
    end
    RefreshSlotSettings()
    return true
end

local function RegisterDialog(name, definition)
    if type(ZO_Dialogs_RegisterCustomDialog) == "function" then
        ZO_Dialogs_RegisterCustomDialog(name, definition)
    elseif type(ESO_Dialogs) == "table" then
        ESO_Dialogs[name] = definition
    else return false end
    return true
end

local CLEAR_DIALOG = ADDON .. "_CLEAR"
local function RegisterClearDialog()
    if not GAMEPAD_DIALOGS or not GAMEPAD_DIALOGS.BASIC
        or type(ZO_Dialogs_ShowPlatformDialog) ~= "function" then return false end
    return RegisterDialog(CLEAR_DIALOG, {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.BASIC},
        title = {text = L("エモートを一括登録解除", "Clear all emotes")},
        mainText = {text = function(dialog)
            return dialog.data.characterMode
                and L("このキャラクターの追加ホイールのエモート登録をすべて解除します。他のキャラクターと他のアドオンの登録は変更しません。",
                    "Clear this character's emotes from the extra wheel? Other characters and addons are unaffected.")
                or L("共通の追加ホイールのエモート登録をすべて解除します。他のアドオンの登録は変更しません。",
                    "Clear the shared emotes from the extra wheel? Other addons are unaffected.")
        end},
        buttons = {
            {keybind = "DIALOG_PRIMARY", text = L("一括解除", "Clear all"),
                callback = function(dialog)
                    if not ProfileReady() or dialog.data.characterMode ~= (settings.characterMode == true)
                        or (settings.characterMode and dialog.data.key ~= CharacterKey()) then return end
                    local slots, count = Slots()
                    if not slots then return end
                    ClearOwn(slots, count)
                    SaveActiveProfile()
                    RefreshSlotSettings()
                end},
            {keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL or L("キャンセル", "Cancel")},
        },
    })
end

local function InstallLabelHook()
    local class = ZO_UtilityWheel_Shared
    if not WHEEL or type(class) ~= "table" or type(class.PopulateMenu) ~= "function" then
        return false
    end
    local original = class.PopulateMenu
    class.PopulateMenu = function(self, ...)
        local menu = self.menu
        if self:GetHotbarCategory() ~= WHEEL or type(menu) ~= "table"
            or type(menu.AddEntry) ~= "function" then
            return original(self, ...)
        end
        local raw = rawget(menu, "AddEntry")
        local add = menu.AddEntry
        menu.AddEntry = function(m, name, icon, selectedIcon, callback, data, ...)
            local slots = LibRadialMenu.libRadialWheelEntries
            local slot = type(data) == "table" and slots and slots[data.slotNum]
            local entry = type(slot) == "table" and slot.addon == ADDON and OwnEntry(slot.entry)
            if entry and callback == entry.callback and type(entry.name) == "string" then
                name = entry.name
                data.name = name
            end
            return add(m, name, icon, selectedIcon, callback, data, ...)
        end
        local result = Pack(pcall(original, self, ...))
        rawset(menu, "AddEntry", raw)
        if not result[1] then error(result[2], 0) end
        return unpackValues(result, 2, result.n)
    end
    return true
end

-- Rename only the shared wheel's string. If another addon changed it, do not
-- restore a stale value over that addon's choice.
local originalWheelName, appliedWheelName
local fallbackStringVersion = 1
local function DefaultWheelName() return L("エモート", "Emotes") end
local function DesiredWheelName()
    return type(settings.wheelName) == "string" and settings.wheelName ~= ""
        and settings.wheelName or DefaultWheelName()
end
local function ApplyWheelName(enabled)
    local id = WHEEL and _G["SI_HOTBARCATEGORY" .. tostring(WHEEL)]
    if type(id) ~= "number" or type(GetString) ~= "function"
        or type(SafeAddString) ~= "function" then return false end
    local current = GetString(id)
    if type(current) ~= "string" or current == "" then return false end
    local desired
    if enabled then
        if current ~= appliedWheelName then originalWheelName = current end
        desired = DesiredWheelName()
    else
        if not appliedWheelName or current ~= appliedWheelName or not originalWheelName then
            originalWheelName, appliedWheelName = nil, nil
            return true
        end
        desired = originalWheelName
    end
    if current ~= desired then
        local version = type(GetStringVersion) == "function" and GetStringVersion(id) or fallbackStringVersion
        if type(version) ~= "number" then version = fallbackStringVersion end
        fallbackStringVersion = math.max(fallbackStringVersion, version) + 1
        SafeAddString(id, desired, fallbackStringVersion)
        if GetString(id) ~= desired then return false end
    end
    if enabled then appliedWheelName = desired
    else originalWheelName, appliedWheelName = nil, nil end
    return true
end

local function WheelNameError()
    Report(L("ホイール名を変更できません", "Could not change the wheel name"))
end

local function ProfileError()
    Report(L("キャラクター別登録を読み込めません。登録内容は変更していません。",
        "Could not load character assignments. Existing slots were not changed."))
end

-- Read-only preview. The settings scene owns its lifetime; do not Show(),
-- Activate(), or reuse the live utility wheel (they own gameplay input).
local previewPanel, previewScene, previewSelected, previewLibrary
local previewWindow, previewRoot, previewMenu, previewTitle
local previewBroken = false
local function Probe(obj, method, ...)
    if obj == nil then return "?" end
    local ok, a, b, c, d = pcall(function(...)
        if type(obj[method]) == "function" then return obj[method](obj, ...) end
    end, ...)
    if not ok or a == nil then return "?" end
    return a, b, c, d
end
local function PreviewFailure(reason)
    previewBroken = true
    if previewWindow then pcall(previewWindow.SetHidden, previewWindow, true) end
    if previewRoot then
        pcall(previewRoot.SetHidden, previewRoot, true)
        pcall(previewRoot.SetHandler, previewRoot, "OnUpdate", nil)
    end
    pcall(Report, L("ホイールプレビューを表示できません: ", "Wheel preview unavailable: ") .. tostring(reason))
end
local function HidePreview()
    if previewWindow then pcall(previewWindow.SetHidden, previewWindow, true) end
    if previewRoot then pcall(previewRoot.SetHidden, previewRoot, true) end
end

local function CreatePreview()
    if not WINDOW_MANAGER or not GuiRoot or not ZO_RadialMenu
        or type(ZO_RadialMenu.New) ~= "function" then
        error("radial preview API unavailable")
    end
    local name = ADDON .. "Preview"
    -- Ordinary controls under GuiRoot are not rendered reliably in ESO.
    -- Own a real top-level window; all preview controls stay beneath it.
    if type(WINDOW_MANAGER.CreateTopLevelWindow) ~= "function" then
        error("top-level window API unavailable")
    end
    previewWindow = WINDOW_MANAGER:CreateTopLevelWindow(name .. "Window")
    previewWindow:SetHidden(true)
    previewWindow:SetMouseEnabled(false)
    previewWindow:ClearAnchors()
    local width, height = GuiRoot:GetDimensions()
    previewWindow:SetDimensions(width, height)
    previewWindow:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    -- Use the game's own radial HUD background and layout. The small entry
    -- template contains only a passive icon; it has no button handlers.
    previewRoot = WINDOW_MANAGER:CreateControlFromVirtual(name, previewWindow, "ZO_RadialMenuHUDSize_Gamepad")
    previewRoot:SetHidden(true)
    previewRoot:SetMouseEnabled(false)
    previewRoot:ClearAnchors()
    previewRoot:SetScale(1)
    local baseWidth, baseHeight = previewRoot:GetDimensions()
    if type(baseWidth) ~= "number" or type(baseHeight) ~= "number"
        or baseWidth < 1 or baseHeight < 1 then error("invalid radial template size") end
    previewMenu = ZO_RadialMenu:New(previewRoot, "RempExpressionsTestPreviewEntry",
        nil, nil, nil, nil, false, false, false)
    -- The native constructor installs an update handler. This preview never
    -- participates in pointer/controller updates or the native active menu.
    previewRoot:SetHandler("OnUpdate", nil)
    if type(previewMenu.SetActivateOnShow) == "function" then
        previewMenu:SetActivateOnShow(false)
    end
    if type(previewMenu.ResetData) ~= "function" or type(previewMenu.AddEntry) ~= "function"
        or type(previewMenu.PerformLayout) ~= "function" then error("radial layout unavailable") end
    local scale = math.min(1.28, width * 0.23 / baseWidth, height * 0.55 / baseHeight)
    previewRoot:SetAnchor(CENTER, previewWindow, CENTER, width * 0.02, 0)
    previewRoot:SetScale(scale)

    local action = previewRoot:GetNamedChild("Action")
    if action then action:SetHidden(true) end
    previewTitle = WINDOW_MANAGER:CreateControl(name .. "Title", previewRoot, CT_LABEL)
    previewTitle:SetFont("ZoFontGamepad34")
    previewTitle:SetColor(0.86, 0.82, 0.70, 1)
    previewTitle:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    previewTitle:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    previewTitle:SetDimensions(baseWidth * 0.76, 52)
    previewTitle:SetAnchor(CENTER, previewRoot, CENTER, 0, -baseHeight * 0.20)
    previewTitle:SetMouseEnabled(false)
end

local function PreviewSceneVisible()
    if not previewScene then return false end
    local state = Probe(previewScene, "GetState")
    if state ~= "?" then
        if state == SCENE_HIDING or state == SCENE_HIDDEN then return false end
        if state == SCENE_SHOWN then return true end
    end
    return Probe(previewScene, "IsShowing") == true
end

local function DrawPreview()
    if previewBroken then HidePreview(); return end
    if not previewSelected then
        HidePreview(); return
    end
    if not PreviewSceneVisible() then
        HidePreview(); return
    end
    local slots, count = Slots()
    if not slots or not ProfileReady() then
        HidePreview(); return
    end
    if not previewRoot then CreatePreview() end
    previewRoot:SetHidden(true)
    previewMenu:ResetData()
    local entries = LibRadialMenu.registeredEntries
    local names = LibRadialMenu.addonNames
    for i = 1, count do
        local slot = slots[i]
        local group = entries and entries[slot.addon]
        local entry = group and group[slot.entry]
        local name = ZO_UTILITY_SLOT_EMPTY_STRING or ""
        local icon = ZO_UTILITY_SLOT_EMPTY_TEXTURE or EMPTY_ICON
        if entry and names and names[slot.addon] then
            name = entry.name or slot.entry
            icon = entry.icon or ""
        end
        -- All callbacks are nil, including actions supplied by other addons.
        previewMenu:AddEntry(name, icon, icon, nil, {slotNum = i})
    end
    previewMenu:PerformLayout()
    local selected = previewRoot:GetNamedChild("SelectedBackground")
    local unselected = previewRoot:GetNamedChild("UnselectedBackground")
    if selected then selected:SetHidden(true) end
    if unselected then unselected:SetHidden(false) end
    local id = WHEEL and _G["SI_HOTBARCATEGORY" .. tostring(WHEEL)]
    local title = type(id) == "number" and GetString(id) or DesiredWheelName()
    previewTitle:SetText(title)
    previewTitle:SetHidden(false)
    previewRoot:SetHidden(false)
    previewWindow:SetHidden(false)
end

RefreshPreviewIfVisible = function()
    local ok, reason = pcall(DrawPreview)
    if not ok and not previewBroken then PreviewFailure(reason) end
end

local function AttachPreviewScene()
    local scene = previewLibrary and previewLibrary.scene
    if not scene and SCENE_MANAGER and type(SCENE_MANAGER.GetScene) == "function" then
        scene = SCENE_MANAGER:GetScene("LibHarvensAddonSettingsScene")
    end
    if not scene then return end
    if scene == previewScene then return end
    if type(scene.RegisterCallback) ~= "function" then error("scene callback unavailable") end
    scene:RegisterCallback("StateChange", function(oldState, newState)
        if scene ~= previewScene then return end
        local state = newState or oldState
        if state == SCENE_SHOWN or state == SCENE_SHOWING then
            RefreshPreviewIfVisible()
        elseif state == SCENE_HIDING or state == SCENE_HIDDEN then
            HidePreview()
        end
    end)
    previewScene = scene
end

local function InstallPreview(lhas, panel)
    previewPanel, previewLibrary = panel, lhas
    if not CALLBACK_MANAGER or type(CALLBACK_MANAGER.RegisterCallback) ~= "function" then
        return
    end
    CALLBACK_MANAGER:RegisterCallback("LibHarvensAddonSettings_AddonSelected", function(_, selectedPanel)
        local ok, reason = pcall(function()
            previewSelected = selectedPanel == previewPanel
            if not previewSelected then HidePreview(); return end
            AttachPreviewScene()
            RefreshPreviewIfVisible()
        end)
        if not ok and not previewBroken then
            PreviewFailure(reason)
        end
    end)
end

local function InstallSettings()
    if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then return false end
    settings = ZO_SavedVars:NewAccountWide("RempExpressionsTestSettings", 1, nil,
        {renameWheel = false, characterMode = false})
    if not StartCharacterProfile() then ProfileError() end
    if settings.renameWheel then
        local ok, applied = pcall(ApplyWheelName, true)
        if not ok or not applied then WheelNameError() end
    end
    local lhas = LibHarvensAddonSettings
    if not lhas or type(lhas.AddAddon) ~= "function" or not lhas.ST_CHECKBOX then return false end
    local panel = lhas:AddAddon(LABEL .. " " .. VERSION, {allowRefresh = true})
    if not panel or type(panel.AddSettings) ~= "function" then return false end
    local options = {
        {
            type = lhas.ST_CHECKBOX,
            label = L("キャラクター別に登録する", "Character-specific assignments"),
            tooltip = L("【オフ】\n全キャラクター共通\n【オン】\nキャラクター別\n\n初回は切り替え直前の共通登録を引き継ぎます。\nオフに戻してもキャラクター別の登録内容は保持され、再度オンにすると復元されます。",
                "[Off]\nShared across all characters\n[On]\nCharacter-specific assignments\n\nNew profiles inherit the shared assignments from just before switching on.\nSwitching off preserves individual character assignments, which are restored when switched on again."),
            default = false,
            getFunction = function() return settings.characterMode == true end,
            setFunction = function(value)
                if not SetCharacterMode(value) then ProfileError() end
            end,
        },
        {
            type = lhas.ST_CHECKBOX,
            label = L("ホイール名を変更する", "Override the wheel name"),
            tooltip = L("追加ホイールの表示名を変更します。",
                "Changes the display name of the extra wheel."),
            default = false,
            getFunction = function() return settings.renameWheel == true end,
            setFunction = function(value)
                local ok, applied = pcall(ApplyWheelName, value == true)
                if ok and applied then settings.renameWheel = value == true
                else WheelNameError() end
                if RefreshPreviewIfVisible then RefreshPreviewIfVisible() end
            end,
        },
    }
    if lhas.ST_EDIT then
        options[#options + 1] = {
            type = lhas.ST_EDIT,
            label = L("ホイール名", "Wheel name"),
            tooltip = L("空欄で言語に合わせた初期名に戻ります。32文字まで。",
                "Leave blank for the localized default. Up to 32 characters."),
            maxChars = 32,
            default = "",
            getFunction = DesiredWheelName,
            setFunction = function(value)
                if type(value) ~= "string" then return end
                value = value:match("^%s*(.-)%s*$")
                -- Keep the ESO label plain, single-line and bounded.
                local _, chars = value:gsub("[^\128-\191]", "")
                if #value > 128 or chars > 32 or value:find("[%c|]") then
                    Report(L("使用できないホイール名です", "Invalid wheel name"))
                    return
                end
                local previous = settings.wheelName
                settings.wheelName = value ~= "" and value or nil
                if settings.renameWheel then
                    local ok, applied = pcall(ApplyWheelName, true)
                    if not ok or not applied then
                        settings.wheelName = previous
                        WheelNameError()
                    end
                end
                if RefreshPreviewIfVisible then RefreshPreviewIfVisible() end
            end,
        }
    else
        Report(L("ホイール名の文字入力に対応していません", "Wheel name editing is unavailable"))
    end
    if lhas.ST_BUTTON and RegisterClearDialog() then
        options[#options + 1] = {
            type = lhas.ST_BUTTON,
            label = L("エモートを一括登録解除", "Clear all emote assignments"),
            buttonText = L("一括解除", "Clear all"),
            tooltip = L("登録したエモートをすべて解除します。キャラクター別設定の場合は、現在のキャラクターのみが対象です。他のアドオンの登録内容には影響しません。",
                "Clears all assigned emotes. In character-specific mode, only the current character is affected. Other addons' assignments are unaffected."),
            clickHandler = function()
                if Slots() and ProfileReady() then
                    ZO_Dialogs_ShowPlatformDialog(CLEAR_DIALOG,
                        {characterMode = settings.characterMode == true, key = CharacterKey()})
                else ProfileError() end
            end,
        }
    else
        Report(L("一括解除の操作画面を利用できません", "Clear-all confirmation is unavailable"))
    end
    panel:AddSettings(options)
    if lhas.list and type(panel.CreateControls) == "function" then panel:CreateControls() end
    -- Optional, isolated from the settings and existing registration paths.
    local previewOK, previewReason = pcall(InstallPreview, lhas, panel)
    if not previewOK then
        PreviewFailure(previewReason)
    end
    return true
end

local function Selected(owner)
    if not owner or owner.mode ~= 2 then return nil end
    local grid = owner.emoteListGrid
    if not grid or grid.mode ~= 0 then return nil end
    if owner.currentData and ACTION_TYPE_EMOTE ~= nil
        and owner.currentData.type ~= ACTION_TYPE_EMOTE then return nil end
    if type(grid.GetNumEmoteEntries) == "function" and grid:GetNumEmoteEntries() < 1 then
        return nil
    end
    local entry = grid:GetCurrentSelectedEmote()
    if not entry or type(entry.GetEntryType) ~= "function" or entry:GetEntryType() ~= 1
        or type(entry.GetId) ~= "function" then return nil end
    local emoteId = entry:GetId()
    if type(emoteId) ~= "number" or emoteId < 1 then return nil end
    local id = "emote_" .. tostring(emoteId)
    if OwnEntry(id) then return id end
end


local function SlotDescription(slot)
    if type(slot) ~= "table" or not slot.addon or not slot.entry then return L("空き", "Empty") end
    local entries = LibRadialMenu.registeredEntries
    local group = entries and entries[slot.addon]
    local entry = group and group[slot.entry]
    return entry and entry.name or tostring(slot.entry)
end

-- This dedicated, inherited key layer exists only while this addon dialog
-- is visible. The native dialog blocks the ordinary shoulder/trigger actions.
local FOCUS_LAYER = ADDON .. "_AssignmentFocus"
local FOCUS_KEYS = {"REMP_EXPRESSIONS_TEST_FOCUS_LEFT", "REMP_EXPRESSIONS_TEST_FOCUS_RIGHT",
    "REMP_EXPRESSIONS_TEST_PAGE_LEFT", "REMP_EXPRESSIONS_TEST_PAGE_RIGHT"}
local activeDialog

local function RightFocused(dialog)
    return activeDialog == dialog and dialog.rempFocus == "right"
end

local function AssignmentTitle(dialog)
    local prefix = RightFocused(dialog) and L("選択中: ", "Selecting: ") or L("登録先: ", "Assign: ")
    local title = prefix .. (dialog.data.name or L("エモートを選択", "Select an emote"))
    return title
end

-- ESO sorts controller keybinds by gamepadOrder before the array order.
-- Only override the two live descriptors in our dialog; they may be pooled.
local function RestoreDialogOrder(dialog)
    local saved = dialog.rempKeyOrder
    dialog.rempKeyOrder = nil
    if saved then
        for descriptor, item in pairs(saved) do
            if descriptor.keybind == item.key and descriptor.gamepadOrder == item.forced then
                descriptor.gamepadOrder = item.original
            end
        end
    end
end

local function ApplyDialogOrder(dialog)
    if activeDialog ~= dialog or not KEYBIND_STRIP
        or type(KEYBIND_STRIP.GetButtonOrEtherealDescriptorForKeybind) ~= "function"
        or type(KEYBIND_STRIP.UpdateAnchors) ~= "function" then return end
    local saved = dialog.rempKeyOrder or {}
    dialog.rempKeyOrder = saved
    local changed = false
    for key, order in pairs({DIALOG_NEGATIVE = 1, DIALOG_PRIMARY = 2}) do
        local button = KEYBIND_STRIP:GetButtonOrEtherealDescriptorForKeybind(key)
        local descriptor = button and button.keybindButtonDescriptor
        if descriptor and descriptor.keybind == key then
            if not saved[descriptor] then
                saved[descriptor] = {key = key, original = descriptor.gamepadOrder, forced = order}
            end
            if descriptor.gamepadOrder ~= order then
                descriptor.gamepadOrder = order
                changed = true
            end
        end
    end
    if changed then KEYBIND_STRIP:UpdateAnchors() end
end

local function RefreshDialogKeys(dialog)
    if type(dialog.TryRefreshKeybinds) == "function" then
        dialog:TryRefreshKeybinds()
    elseif type(ZO_GenericGamepadDialog_RefreshKeybinds) == "function" then
        ZO_GenericGamepadDialog_RefreshKeybinds(dialog)
    end
    if not pcall(ApplyDialogOrder, dialog) then pcall(RestoreDialogOrder, dialog) end
end

-- Keep the left slot selection at native brightness. Dim only the
-- selected frame in the right pane when the left pane has focus.
local function RestoreFocusAppearance(dialog)
    local control, alpha = dialog.rempDimControl, dialog.rempDimAlpha
    dialog.rempDimControl, dialog.rempDimAlpha = nil, nil
    if control then pcall(control.SetAlpha, control, alpha) end
end

local function ApplyFocusAppearance(dialog)
    if activeDialog ~= dialog or not dialog.rempFocus then return end
    local control
    if not RightFocused(dialog) then
        local grid = dialog.rempGrid
        local entry = grid and grid:GetCurrentSelectedEmote()
        control = entry and entry.highlight
    end
    if control == dialog.rempDimControl then return end
    RestoreFocusAppearance(dialog)
    if not control or type(control.GetAlpha) ~= "function"
        or type(control.SetAlpha) ~= "function" then return end
    local alpha = control:GetAlpha()
    if type(alpha) ~= "number" then return end
    -- Record before changing so even a failed update can be restored.
    dialog.rempDimControl, dialog.rempDimAlpha = control, alpha
    control:SetAlpha(alpha * 0.3)
end

-- The pager belongs to the underlying native grid. Use its standard
-- enabled/disabled appearance, and restore the current page boundaries.
local function RestorePageGuide(dialog)
    local saved = dialog.rempPageGuide
    dialog.rempPageGuide = nil
    if not saved then return end
    local page, count = saved.grid:GetCurrentPage(), saved.grid:GetNumPages()
    if type(page) == "number" and type(count) == "number" then
        saved.previous:SetEnabled(page > 1)
        saved.next:SetEnabled(page < count)
    end
end

local function ApplyPageGuide(dialog)
    if activeDialog ~= dialog or not dialog.rempFocus then return end
    local grid = dialog.rempGrid
    local footer = grid and grid.footer
    if RightFocused(dialog) or not footer or type(grid.GetNumPages) ~= "function"
        or type(grid.GetCurrentPage) ~= "function" or grid:GetNumPages() <= 1 then
        RestorePageGuide(dialog)
        return
    end
    local previous, nextButton = footer.previousControl, footer.nextControl
    if not previous or not nextButton or type(previous.SetEnabled) ~= "function"
        or type(nextButton.SetEnabled) ~= "function" then return end
    if not dialog.rempPageGuide then
        dialog.rempPageGuide = {grid = grid, previous = previous, next = nextButton}
    end
    if not previous.IsEnabled or previous:IsEnabled() then previous:SetEnabled(false) end
    if not nextButton.IsEnabled or nextButton:IsEnabled() then nextButton:SetEnabled(false) end
end

-- Native dialog titles are bottom-anchored and therefore move up when
-- wrapped. Anchor this dialog's title to the top of its existing container
-- instead; keep the native minimum height and grow below the title only.
local function ReadAnchor(control, index)
    local valid, point, relativeTo, relativePoint, x, y = control:GetAnchor(index)
    if not valid then return nil end
    return {point, relativeTo, relativePoint, x, y}
end

local function SetSavedAnchor(control, anchor)
    control:SetAnchor(anchor[1], anchor[2], anchor[3], anchor[4], anchor[5])
end

local function RestoreAssignmentHeader(dialog)
    local saved = dialog.rempHeader
    dialog.rempHeader = nil
    if not saved then return end
    saved.title:ClearAnchors()
    SetSavedAnchor(saved.title, saved.first)
    SetSavedAnchor(saved.title, saved.second)
    saved.title:SetVerticalAlignment(saved.alignment)
    SetSavedAnchor(saved.container, saved.containerBottom)
end

local function ApplyAssignmentHeader(dialog)
    if activeDialog ~= dialog or not dialog.rempFocus or not dialog.header then return end
    local saved = dialog.rempHeader
    if not saved then
        local container = dialog.header:GetNamedChild("TitleContainer")
        local title = container and container:GetNamedChild("Title")
        if not title or TEXT_ALIGN_TOP == nil then return end
        local first, second = ReadAnchor(title, 0), ReadAnchor(title, 1)
        local bottom = ReadAnchor(container, 1)
        if not first or not second or not bottom or first[1] ~= BOTTOMLEFT
            or second[1] ~= BOTTOMRIGHT or bottom[1] ~= BOTTOMRIGHT
            or bottom[3] ~= TOPRIGHT then return end
        local height, alignment = container:GetHeight(), title:GetVerticalAlignment()
        if type(height) ~= "number" or height <= 0 or alignment == nil then return end
        saved = {container = container, title = title, first = first, second = second,
            alignment = alignment, containerBottom = bottom, height = height}
        dialog.rempHeader = saved
        title:ClearAnchors()
        title:SetAnchor(TOPLEFT, container, TOPLEFT, first[4], 0)
        title:SetAnchor(TOPRIGHT, container, TOPRIGHT, second[4], 0)
        title:SetVerticalAlignment(TEXT_ALIGN_TOP)
    end
    local height = saved.title:GetHeight()
    if type(saved.title.GetTextHeight) == "function" then
        local textHeight = saved.title:GetTextHeight()
        if type(textHeight) == "number" then height = math.max(height, textHeight) end
    end
    local a = saved.containerBottom
    saved.container:SetAnchor(a[1], a[2], a[3], a[4], a[5] + math.max(0, height - saved.height))
end

local function RefreshAssignmentHeader(dialog)
    if not pcall(ApplyAssignmentHeader, dialog) then
        pcall(RestoreAssignmentHeader, dialog)
    end
end

local function RefreshFocusAppearance(dialog)
    -- This is cosmetic only. An unsupported control must not disable
    -- assignment or the already working two-pane input routing.
    if not pcall(ApplyFocusAppearance, dialog) then
        RestoreFocusAppearance(dialog)
    end
    if not pcall(ApplyPageGuide, dialog) then
        pcall(RestorePageGuide, dialog)
    end
end

local function RefreshFocus(dialog)
    if dialog.headerData and dialog.header
        and type(ZO_GamepadGenericHeader_Refresh) == "function" then
        dialog.headerData.titleText = AssignmentTitle(dialog)
        ZO_GamepadGenericHeader_Refresh(dialog.header, dialog.headerData)
        RefreshAssignmentHeader(dialog)
    end
    RefreshDialogKeys(dialog)
    if dialog.rempKeyGroup then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(dialog.rempKeyGroup, dialog.rempKeyState)
    end
    RefreshFocusAppearance(dialog)
end

local function UpdateFocusTarget(dialog)
    if not RightFocused(dialog) then return end
    local id = Selected(dialog.data.owner)
    local entry = id and OwnEntry(id)
    local name = entry and entry.name or nil
    if dialog.data.entryId ~= id or dialog.data.name ~= name then
        dialog.data.entryId, dialog.data.name = id, name
        RefreshFocus(dialog)
    end
end

local function FocusPane(dialog, pane)
    if activeDialog ~= dialog or dialog.rempFocus == pane then return end
    local owner, grid = dialog.data.owner, dialog.rempGrid
    if not owner or owner.mode ~= 2 or owner.emoteListGrid ~= grid then return end
    if pane == "right" then
        -- The native emote grid is already listening underneath this modal.
        -- Do not invoke its UpdateDirectionalInput from addon code: the
        -- native movement controller polls keys that are private on console.
        -- Let the engine dispatch to its existing native listener instead.
        if not DIRECTIONAL_INPUT:IsListening(grid) then
            error("native emote grid is not listening")
        end
        RestoreFocusAppearance(dialog)
        dialog.entryList:Deactivate()
        dialog.rempFocus = "right"
        dialog.directionalInputEaters = dialog.rempRightEaters
        grid:SetAllowHighlight(true)
        UpdateFocusTarget(dialog)
    else
        -- Capture the selected emote, then restore normal modal blocking
        -- before reactivating the slot list.
        UpdateFocusTarget(dialog)
        RestoreFocusAppearance(dialog)
        dialog.directionalInputEaters = dialog.rempOriginalEaters
        dialog.rempFocus = "left"
        -- Keep the selected emote visible in the background while choosing
        -- a slot. The restored modal input blocking prevents it from moving.
        grid:SetAllowHighlight(true)
        dialog.entryList:Activate()
    end
    RefreshFocus(dialog)
end

local function PageFocus(dialog, direction)
    if not RightFocused(dialog) then return end
    local grid = dialog.rempGrid
    if direction < 0 then
        grid:PreviousPage()
    else
        grid:NextPage()
    end
    UpdateFocusTarget(dialog)
    RefreshFocus(dialog)
end

local function EndFocus(dialog)
    if activeDialog ~= dialog then return end
    -- Close may come from a scene transition, not only from Circle.
    RestoreFocusAppearance(dialog)
    pcall(RestorePageGuide, dialog)
    pcall(RestoreAssignmentHeader, dialog)
    pcall(RestoreDialogOrder, dialog)
    dialog.rempFocus = nil
    if dialog.rempOriginalEaters then
        if dialog.directionalInputEaters == dialog.rempRightEaters then
            dialog.directionalInputEaters = dialog.rempOriginalEaters
        end
        dialog.rempOriginalEaters, dialog.rempRightEaters = nil, nil
    end
    if dialog.rempLayer then
        dialog.rempLayer = nil
        pcall(RemoveActionLayerByName, FOCUS_LAYER)
    end
    if dialog.rempKeyGroup then
        pcall(KEYBIND_STRIP.RemoveKeybindButtonGroup, KEYBIND_STRIP, dialog.rempKeyGroup, dialog.rempKeyState)
        dialog.rempKeyGroup, dialog.rempKeyState = nil, nil
    end
    local owner, grid = dialog.data.owner, dialog.rempGrid
    dialog.rempGrid = nil
    if owner and owner.mode == 2 and owner.emoteListGrid == grid and grid then
        pcall(grid.SetAllowHighlight, grid, true)
    end
    activeDialog = nil
end

local function FallbackFocus(dialog, reason)
    local wasRight = RightFocused(dialog)
    EndFocus(dialog)
    if wasRight then pcall(dialog.entryList.Activate, dialog.entryList) end
    dialog.data.focusDiagnostic = "FAIL"
    pcall(RefreshFocus, dialog)
    Report(VERSION .. " FOCUS FAIL: " .. tostring(reason or "unknown"))
    Report(L("左右切り替えは利用できません。従来の登録画面を使用します。",
        "Pane switching unavailable; using the original assignment dialog."))
end

local function RunFocus(dialog, callback, ...)
    if activeDialog ~= dialog then return end
    local ok, err = pcall(callback, dialog, ...)
    if not ok then FallbackFocus(dialog, "callback: " .. tostring(err)) end
end

local function BeginFocus(dialog)
    local owner = dialog.data.owner
    local grid = owner and owner.emoteListGrid
    if not owner then return false, "no owner" end
    if owner.mode ~= 2 then return false, "owner.mode=" .. tostring(owner.mode) end
    if not grid then return false, "no emoteListGrid" end
    if not dialog.entryList then return false, "no entryList" end
    if not KEYBIND_STRIP then return false, "no KEYBIND_STRIP" end
    if not DIRECTIONAL_INPUT or type(DIRECTIONAL_INPUT.IsListening) ~= "function" then
        return false, "no native directional listener API"
    end
    if type(dialog.directionalInputEaters) ~= "table" or ZO_DI_LEFT_STICK == nil
        or ZO_DI_DPAD == nil or ZO_DI_RIGHT_STICK == nil then
        return false, "native modal directional blocking unavailable"
    end
    if not DIRECTIONAL_INPUT:IsListening(grid) then
        return false, "native emote grid is not listening"
    end
    local required = {
        {"grid.SetAllowHighlight", grid.SetAllowHighlight},
        {"grid.PreviousPage", grid.PreviousPage},
        {"grid.NextPage", grid.NextPage},
        {"entryList.Activate", dialog.entryList.Activate},
        {"entryList.Deactivate", dialog.entryList.Deactivate},
        {"PushActionLayerByName", PushActionLayerByName},
        {"RemoveActionLayerByName", RemoveActionLayerByName},
        {"GetActionIndicesFromName", GetActionIndicesFromName},
        {"KEYBIND_STRIP.AddKeybindButtonGroup", KEYBIND_STRIP.AddKeybindButtonGroup},
        {"KEYBIND_STRIP.RemoveKeybindButtonGroup", KEYBIND_STRIP.RemoveKeybindButtonGroup},
        {"KEYBIND_STRIP.GetTopKeybindStateIndex", KEYBIND_STRIP.GetTopKeybindStateIndex},
        {"KEYBIND_STRIP.UpdateKeybindButtonGroup", KEYBIND_STRIP.UpdateKeybindButtonGroup},
    }
    for _, method in ipairs(required) do
        if type(method[2]) ~= "function" then return false, "missing " .. method[1] end
    end
    dialog.data.focusDiagnostic = "BIND"
    for i, key in ipairs(FOCUS_KEYS) do
        local layerIndex, categoryIndex, actionIndex = GetActionIndicesFromName(key)
        if not layerIndex then return false, "action not loaded: " .. key end
        if type(GetHighestPriorityActionBindingInfoFromName) == "function"
            and type(IsKeyCodeGamepadKey) == "function" then
            local code = GetHighestPriorityActionBindingInfoFromName(key, true)
            if not code or not IsKeyCodeGamepadKey(code) then
                return false, "no gamepad binding: " .. key .. ", code=" .. tostring(code)
            end
        end
    end
    dialog.data.focusDiagnostic = "INIT"
    -- ESO's dialog pushes a new keybind group state before OnShownCallback.
    -- Without an explicit state index, Add/Update/Remove operate on the
    -- bottom (suspended) screen's state, not the visible dialog.
    local state = KEYBIND_STRIP:GetTopKeybindStateIndex()
    if type(state) ~= "number" or state < 2 then
        return false, "dialog keybind state unavailable: " .. tostring(state)
    end

    activeDialog = dialog
    dialog.rempFocus, dialog.rempGrid = "left", grid
    -- Preserve the game's shared read-only eater table; replace only the
    -- dialog instance's reference during right focus. The native callback
    -- continues to run unchanged, still consuming the right stick.
    dialog.rempOriginalEaters = dialog.directionalInputEaters
    dialog.rempRightEaters = { ZO_DI_RIGHT_STICK }

    local group = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {keybind = FOCUS_KEYS[1], name = L("スロットへ", "Slots"),
            callback = function() RunFocus(dialog, FocusPane, "left") end},
        {keybind = FOCUS_KEYS[2], name = L("エモートへ", "Emotes"),
            callback = function() RunFocus(dialog, FocusPane, "right") end},
        {keybind = FOCUS_KEYS[3], ethereal = true,
            callback = function() RunFocus(dialog, PageFocus, -1) end},
        {keybind = FOCUS_KEYS[4], ethereal = true,
            callback = function() RunFocus(dialog, PageFocus, 1) end},
    }
    dialog.data.focusDiagnostic = "LAYER"
    dialog.rempLayer = true
    PushActionLayerByName(FOCUS_LAYER)
    if type(IsActionLayerActiveByName) == "function"
        and not IsActionLayerActiveByName(FOCUS_LAYER) then
        return false, "layer not active"
    end
    dialog.data.focusDiagnostic = "GROUP"
    dialog.rempKeyGroup, dialog.rempKeyState = group, state
    if KEYBIND_STRIP:AddKeybindButtonGroup(group, state) == false then
        return false, "could not add dialog keybind group"
    end
    -- Check the live strip, not merely whether the group was stored.
    if type(KEYBIND_STRIP.GetButtonOrEtherealDescriptorForKeybind) == "function" then
        for _, key in ipairs(FOCUS_KEYS) do
            if not KEYBIND_STRIP:GetButtonOrEtherealDescriptorForKeybind(key) then
                return false, "key absent from visible strip: " .. key
            end
        end
    end
    dialog.data.focusDiagnostic = "READY"
    -- Show the initial target even before switching to the emote pane.
    grid:SetAllowHighlight(true)
    RefreshFocus(dialog)
    return true
end

local function StartFocus(dialog)
    local ok, result, reason = pcall(BeginFocus, dialog)
    if not ok or not result then
        local stage = dialog.data.focusDiagnostic or "START"
        FallbackFocus(dialog, stage .. ": " .. tostring(ok and reason or result))

    end
end

-- Check both the selected row snapshot and the live slot before removing it.
-- Only this addon's slots may be removed from this screen.
local function RemovableSlot(dialog)
    if RightFocused(dialog) then return nil end
    local item = dialog.entryList:GetTargetData()
    local slots, count = Slots()
    if not ProfileReady() or not slots or not item or type(item.slot) ~= "number"
        or item.slot < 1 or item.slot > count
        or item.oldAddon ~= ADDON or not item.oldEntry then return nil end
    local current = slots[item.slot]
    if type(current) == "table" and current.addon == ADDON
        and current.entry == item.oldEntry then return slots, item.slot end
end

-- Registration and removal are committed immediately. Refresh the same
-- dialog and retain the selected slot instead of closing it.
local function RefreshSlotDialog(dialog, index)
    dialog.info.setup(dialog)
    if type(dialog.entryList.SetSelectedIndexWithoutAnimation) == "function" then
        dialog.entryList:SetSelectedIndexWithoutAnimation(index)
    elseif type(dialog.entryList.SetSelectedIndex) == "function" then
        dialog.entryList:SetSelectedIndex(index)
    end
    RefreshAssignmentHeader(dialog)
    RefreshDialogKeys(dialog)
end

local function RegisterSlotDialog()
    if not GAMEPAD_DIALOGS or not GAMEPAD_DIALOGS.PARAMETRIC
        or type(ZO_Dialogs_ShowPlatformDialog) ~= "function"
        or not ZO_GamepadEntryData or type(ZO_GamepadEntryData.New) ~= "function"
        or type(ZO_SharedGamepadEntry_OnSetup) ~= "function"
        or type(ZO_Dialogs_ReleaseDialogOnButtonPress) ~= "function" then
        return false, L("登録ダイアログのAPIが見つかりません", "Assignment dialog API unavailable")
    end
    local definition = {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.PARAMETRIC},
        blockDialogReleaseOnPress = true,
        title = {text = AssignmentTitle},
        OnShownCallback = StartFocus,
        onHidingCallback = EndFocus,
        setup = function(dialog)
            dialog.info.parametricList = {}
            local slots, count = Slots()
            if slots then
                for i = 1, count do
                    local slot = slots[i]
                    local name = string.format("%02d: %s", i, SlotDescription(slot))
                    local entry = ZO_GamepadEntryData:New(name)
                    entry.setup = ZO_SharedGamepadEntry_OnSetup
                    entry.slot = i
                    entry.oldAddon = type(slot) == "table" and slot.addon or nil
                    entry.oldEntry = type(slot) == "table" and slot.entry or nil
                    entry.occupied = entry.oldAddon ~= nil and entry.oldEntry ~= nil
                    table.insert(dialog.info.parametricList, {
                        template = "ZO_GamepadMenuEntryTemplate", entryData = entry,
                    })
                end
            end
            dialog:setupFunc()
        end,
        buttons = {
            {keybind = "DIALOG_NEGATIVE", text = L("閉じる", "Close"),
                callback = function() ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG) end},
            {
                keybind = "DIALOG_PRIMARY",
                text = function(dialog)
                    local item = dialog.entryList:GetTargetData()
                    return item and item.occupied and L("上書き登録", "Replace") or L("登録", "Assign")
                end,
                visible = function(dialog)
                    return not RightFocused(dialog)
                end,
                enabled = function(dialog)
                    return not RightFocused(dialog) and dialog.data.entryId ~= nil
                        and OwnEntry(dialog.data.entryId) ~= nil
                end,
                callback = function(dialog)
                    -- The game disallows playing emotes from this modal.
                    -- The right pane only selects a target; never execute
                    -- or assign an emote while that pane has focus.
                    if RightFocused(dialog) then return end
                    local item = dialog.entryList:GetTargetData()
                    local slots, count = Slots()
                    local id = dialog.data.entryId
                    if not ProfileReady() or not slots or not item or not item.slot or item.slot > count
                        or not OwnEntry(id) then return end
                    local current = slots[item.slot]
                    local currentAddon = type(current) == "table" and current.addon or nil
                    local currentEntry = type(current) == "table" and current.entry or nil
                    if currentAddon ~= item.oldAddon or currentEntry ~= item.oldEntry then
                        Report(L("登録先が変わりました。もう一度選んでください", "Slot changed. Select it again."))
                        return
                    end
                    slots[item.slot] = {addon = ADDON, entry = id}
                    SaveActiveProfile()
                    RefreshSlotSettings()
                    RefreshSlotDialog(dialog, item.slot)
                end,
            },
            {
                keybind = "DIALOG_SECONDARY",
                text = L("登録解除", "Remove"),
                visible = function(dialog) return RemovableSlot(dialog) ~= nil end,
                enabled = function(dialog) return RemovableSlot(dialog) ~= nil end,
                callback = function(dialog)
                    local slots, index = RemovableSlot(dialog)
                    if not slots then return end
                    -- Same empty-slot representation as LibRadialMenu's UI.
                    -- Never use nil: the library iterates the array with ipairs.
                    slots[index] = {}
                    SaveActiveProfile()
                    RefreshSlotSettings()
                    RefreshSlotDialog(dialog, index)
                end,
            },
        },
    }
    if type(ZO_Dialogs_RegisterCustomDialog) == "function" then
        ZO_Dialogs_RegisterCustomDialog(DIALOG, definition)
    elseif type(ESO_Dialogs) == "table" then
        ESO_Dialogs[DIALOG] = definition
    else
        return false, L("ダイアログの登録APIが見つかりません", "Dialog registration API unavailable")
    end
    return true
end


-- The game defers creation of its grid until first opening the emote scene.
-- Install on the screen's mode transition, NOT on the grid at login.
-- The native group categoryKeybindStripDescriptor belongs to mode 2, the
-- emote-selection screen with Use / Back / Assign. Never alter mode 3.
local function InstallDirectAssign()
    local screen = GAMEPAD_PLAYER_EMOTE
    local class = ZO_GamepadPlayerEmote
    local host = type(screen) == "table" and type(screen.SelectMode) == "function" and screen or class
    local strip = KEYBIND_STRIP
    if type(host) ~= "table" or type(host.SelectMode) ~= "function"
        or type(host.DeselectCurrentMode) ~= "function" then
        return false, L("感情表現画面のモード切り替えAPIがありません", "Emote screen mode API unavailable")
    end
    if not strip or type(strip.UpdateKeybindButtonGroup) ~= "function" then
        return false, L("操作ガイド更新APIがありません", "Keybind refresh API unavailable")
    end
    local okDialog, dialogReason = RegisterSlotDialog()
    if not okDialog then return false, dialogReason end

    local activeScreen, activeGroup
    local attached = setmetatable({}, {__mode = "k"})
    local hookedGrids = setmetatable({}, {__mode = "k"})
    local notices = {}
    local function NoticeOnce(message)
        if not notices[message] then
            notices[message] = true
            Report(L("標準画面: ", "Emote screen: ") .. message)
        end
    end

    local function CanAssign(owner)
        local ok, id = pcall(Selected, owner)
        return ok and id ~= nil and Slots() ~= nil and ProfileReady()
    end

    local function Refresh(owner, group)
        if activeScreen == owner and activeGroup == group and owner.mode == 2 then
            local ok, err = pcall(strip.UpdateKeybindButtonGroup, strip, group)
            if not ok then NoticeOnce(L("操作ガイドを更新できません: ", "Could not refresh keybinds: ") .. tostring(err)) end
        end
    end

    local function Attach(owner)
        local grid = owner.emoteListGrid
        local group = owner.categoryKeybindStripDescriptor
        if type(grid) ~= "table" or type(grid.GetCurrentSelectedEmote) ~= "function" then
            return nil, L("一覧画面の初期化を確認できません", "Emote list not initialized")
        end
        if type(group) ~= "table" then return nil, L("一覧画面の操作グループがありません", "Emote list keybind group unavailable") end

        local descriptor = attached[group]
        -- Never overwrite another addon using the same shortcut.
        local present, conflict = false, false
        for _, item in ipairs(group) do
            if item == descriptor then present = true end
            if type(item) == "table" and item.keybind == "UI_SHORTCUT_TERTIARY" and item ~= descriptor then
                conflict = true
            end
        end
        if conflict then
            if descriptor then
                for i = #group, 1, -1 do
                    if group[i] == descriptor then table.remove(group, i) end
                end
                attached[group] = nil
            end
            return nil, L("△が既に使われています", "Triangle is already in use")
        end
        if not present then
            descriptor = {
                name = L("追加ホイールに登録", "Assign to extra wheel"),
                keybind = "UI_SHORTCUT_TERTIARY",
                alignment = KEYBIND_STRIP_ALIGN_LEFT,
                visible = function() return CanAssign(owner) end,
                enabled = function() return CanAssign(owner) end,
                callback = function()
                    local ok, err = pcall(function()
                        local id = Selected(owner)
                        local entry = id and OwnEntry(id)
                        if entry and Slots() and ProfileReady() then
                            ZO_Dialogs_ShowPlatformDialog(DIALOG, {entryId = id, name = entry.name, owner = owner})
                        end
                    end)
                    if not ok then NoticeOnce(L("登録画面を開けません: ", "Could not open assignment dialog: ") .. tostring(err)) end
                end,
            }
            table.insert(group, descriptor)
            attached[group] = descriptor
        end

        if not hookedGrids[grid] and type(grid.RefreshGridHighlight) == "function" then
            local original = grid.RefreshGridHighlight
            grid.RefreshGridHighlight = function(self, ...)
                local result = Pack(original(self, ...))
                if activeDialog and activeDialog.data.owner == owner then
                    if RightFocused(activeDialog) then
                        RunFocus(activeDialog, UpdateFocusTarget)
                    else
                        RefreshFocusAppearance(activeDialog)
                    end
                else
                    Refresh(owner, owner.categoryKeybindStripDescriptor)
                end
                return unpackValues(result, 1, result.n)
            end
            hookedGrids[grid] = true
        end
        return group
    end

    local selectMode, deselectMode = host.SelectMode, host.DeselectCurrentMode
    host.SelectMode = function(self, mode, ...)
        local group
        if mode == 2 then
            local ok, result, reason = pcall(Attach, self)
            if ok then
                group = result
                if not group then NoticeOnce(reason or L("追加登録ボタンを準備できません", "Could not prepare assignment button")) end
            else
                NoticeOnce(L("追加登録ボタンの準備に失敗: ", "Assignment button setup failed: ") .. tostring(result))
            end
        end
        -- Let the native screen register the complete group and process modes.
        local result = Pack(selectMode(self, mode, ...))
        if mode == 2 and group then
            activeScreen, activeGroup = self, group
            Refresh(self, group)
        elseif activeScreen == self then
            activeScreen, activeGroup = nil, nil
        end
        return unpackValues(result, 1, result.n)
    end
    host.DeselectCurrentMode = function(self, ...)
        -- The game's deselect code removes the group before hiding highlights.
        if activeScreen == self then activeScreen, activeGroup = nil, nil end
        if activeDialog and activeDialog.data.owner == self then
            local dialog = activeDialog
            EndFocus(dialog)
            ZO_Dialogs_ReleaseDialogOnButtonPress(DIALOG)
        end
        return deselectMode(self, ...)
    end
    return true
end

local function OptionalFeature(name, installer)
    local ok, result, reason = pcall(installer)
    if not ok or not result then
        local detail = ok and reason or result
        Report(name .. L("は利用できません。従来の登録方法は使えます", " unavailable. Standard assignment remains available")
            .. (detail and " (" .. tostring(detail) .. ")" or "") .. L("。", "."))
    end
end

local function Initialize()
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED)

    if not LibRadialMenu
        or type(LibRadialMenu.RegisterAddon) ~= "function"
        or type(LibRadialMenu.RegisterEntry) ~= "function" then
        Report(L("LibRadialMenu が読み込まれていません", "LibRadialMenu is not loaded"))
        return
    end

    if type(GetNumEmotes) ~= "function"
        or type(GetEmoteInfo) ~= "function"
        or type(GetEmoteCollectibleId) ~= "function"
        or type(IsCollectibleUnlocked) ~= "function"
        or type(GetEmoteIndex) ~= "function"
        or type(PlayEmoteByIndex) ~= "function" then
        Report(L("必要なエモート API がありません", "Required emote API unavailable"))
        return
    end

    local total = GetNumEmotes()
    if type(total) ~= "number" or total < 1 then
        Report(L("エモート一覧を取得できません。UIを再読み込みしてください。", "No emotes found. Reload the UI."))
        return
    end

    LibRadialMenu:RegisterAddon(ADDON, LABEL)
    local seen = {}
    local count = 0
    for index = 1, total do
        local slashName, category, id, displayName, showInGamepadUI = GetEmoteInfo(index)

        -- Match the gamepad emote list: exclude hidden actions, empty
        -- commands and unowned collectible emotes.
        if showInGamepadUI == true
            and type(slashName) == "string" and slashName ~= ""
            and type(id) == "number" and id > 0
            and not seen[id] then
            local collectibleId = GetEmoteCollectibleId(index)
            if not collectibleId or collectibleId == 0 or IsCollectibleUnlocked(collectibleId) then
                local name = displayName
                if type(name) ~= "string" or name == "" then name = slashName end
                RegisterEmote(id, name, GetIcon(collectibleId, category), slashName)
                seen[id] = true
                count = count + 1
            end
        end
    end

    Report("v" .. VERSION .. string.format(L(" 登録候補: エモート %d 件", " Available emotes: %d"), count))
    OptionalFeature(L("ホイールの提供元表示変更", "Wheel entry label adjustment"), InstallLabelHook)
    OptionalFeature(L("ホイール名設定", "Addon settings"), InstallSettings)
    OptionalFeature(L("標準画面からの追加登録", "Assignment from emote screen"), InstallDirectAssign)
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
    local ok, err = pcall(Initialize)
    if not ok then Report(L("初期化失敗: ", "Initialization failed: ") .. tostring(err)) end
end)
