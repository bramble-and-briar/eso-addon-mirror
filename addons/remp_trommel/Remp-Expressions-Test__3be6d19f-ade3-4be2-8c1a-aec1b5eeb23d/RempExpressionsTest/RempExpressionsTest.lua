-- Remp Expressions Test 0.3.0
-- Register the player's available gamepad emotes; the user assigns the slots.
-- Keep the original addon and entry IDs so existing emote assignments survive.
local ADDON = "RempExpressionsTest"
local LABEL = "新・感情表現（テスト）"
local EMPTY_ICON = "EsoUI/Art/Quickslots/quickslot_emptySlot.dds"

local function Report(msg)
    if type(d) == "function" then
        d("[" .. ADDON .. "] " .. tostring(msg))
    end
end

local function PlayEmote(id)
    local index = GetEmoteIndex(id)
    if type(index) ~= "number" or index < 1 then
        error("エモートを取得できません")
    end
    local collectibleId = GetEmoteCollectibleId(index)
    if collectibleId and collectibleId ~= 0 and not IsCollectibleUnlocked(collectibleId) then
        error("このエモートは未習得です")
    end
    PlayEmoteByIndex(index)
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
            local ok, err = pcall(PlayEmote, id)
            if not ok then Report("エモートを実行できません: " .. tostring(err)) end
        end,
        "エモート: " .. name .. "\n" .. slashName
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
    return slots, vars.numSlots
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

-- Rename only the library's shared wheel string when explicitly enabled.
local settings
local originalWheelName
local ownWheelName = "エモート"
local fallbackStringVersion = 1
local function ApplyWheelName(enabled)
    local id = WHEEL and _G["SI_HOTBARCATEGORY" .. tostring(WHEEL)]
    if type(id) ~= "number" or type(GetString) ~= "function"
        or type(SafeAddString) ~= "function" then return false end
    local current = GetString(id)
    if type(current) ~= "string" or current == "" then return false end
    if enabled and current ~= ownWheelName then
        originalWheelName = current
    elseif not enabled and (not originalWheelName or current ~= ownWheelName) then
        return true
    end
    local desired = enabled and ownWheelName or originalWheelName
    if not desired or current == desired then return true end
    -- The library creates this custom string ID. Honor its string version.
    local version = type(GetStringVersion) == "function" and GetStringVersion(id) or fallbackStringVersion
    if type(version) ~= "number" then version = fallbackStringVersion end
    fallbackStringVersion = math.max(fallbackStringVersion, version) + 1
    SafeAddString(id, desired, fallbackStringVersion)
    return GetString(id) == desired
end

local function InstallSettings()
    if not ZO_SavedVars or type(ZO_SavedVars.NewAccountWide) ~= "function" then return false end
    local lhas = LibHarvensAddonSettings
    if not lhas or type(lhas.AddAddon) ~= "function" or not lhas.ST_CHECKBOX then return false end
    settings = ZO_SavedVars:NewAccountWide("RempExpressionsTestSettings", 1, nil, {renameWheel = false})
    if settings.renameWheel and not ApplyWheelName(true) then
        Report("ホイール名を変更できません")
    end
    local panel = lhas:AddAddon("Remp Expressions Test")
    if not panel or type(panel.AddSettings) ~= "function" then return false end
    panel:AddSettings({
        {
            type = lhas.ST_CHECKBOX,
            label = "ホイール名を「エモート」にする",
            tooltip = "LibRadialMenu の共用ホイールの表示名だけを変更します。その他のアドオンの登録内容は変更しません。",
            default = false,
            getFunction = function() return settings.renameWheel end,
            setFunction = function(value)
                local ok, applied = pcall(ApplyWheelName, value == true)
                if ok and applied then settings.renameWheel = value == true
                else Report("ホイール名を変更できません") end
            end,
        },
    })
    if lhas.list and type(panel.CreateControls) == "function" then panel:CreateControls() end
    return true
end

local function SlotDescription(slot)
    if type(slot) ~= "table" or not slot.addon or not slot.entry then return "空き" end
    local entries = LibRadialMenu.registeredEntries
    local group = entries and entries[slot.addon]
    local entry = group and group[slot.entry]
    return entry and entry.name or tostring(slot.entry)
end

local function RegisterSlotDialog()
    if not GAMEPAD_DIALOGS or not GAMEPAD_DIALOGS.PARAMETRIC
        or type(ZO_Dialogs_RegisterCustomDialog) ~= "function"
        or type(ZO_Dialogs_ShowPlatformDialog) ~= "function"
        or not ZO_GamepadEntryData then return false end
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.PARAMETRIC},
        title = {text = function(dialog) return "登録先: " .. dialog.data.name end},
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
            {
                keybind = "DIALOG_PRIMARY",
                text = function(dialog)
                    local item = dialog.entryList:GetTargetData()
                    return item and item.occupied and "上書き登録" or "登録"
                end,
                callback = function(dialog)
                    local item = dialog.entryList:GetTargetData()
                    local slots, count = Slots()
                    local id = dialog.data.entryId
                    if not slots or not item or not item.slot or item.slot > count
                        or not OwnEntry(id) then return end
                    local current = slots[item.slot]
                    local currentAddon = type(current) == "table" and current.addon or nil
                    local currentEntry = type(current) == "table" and current.entry or nil
                    if currentAddon ~= item.oldAddon or currentEntry ~= item.oldEntry then
                        Report("登録先が変わりました。もう一度選んでください")
                        return
                    end
                    slots[item.slot] = {addon = ADDON, entry = id}
                    Report(string.format("スロット %d に %s を登録", item.slot, dialog.data.name))
                    local lhas = LibHarvensAddonSettings
                    if lhas and lhas.list and type(lhas.list.RefreshVisible) == "function" then
                        pcall(lhas.list.RefreshVisible, lhas.list)
                    end
                end,
            },
            {keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL or "キャンセル"},
        },
    })
    return true
end

-- Add a separate shortcut only on the native emote-selection grid.
-- Never override the game's existing assign/play bindings or quick-chat actions.
local function InstallDirectAssign()
    local screen = GAMEPAD_PLAYER_EMOTE
    local grid = screen and screen.emoteListGrid
    local strip = KEYBIND_STRIP
    if type(grid) ~= "table" or type(grid.Activate) ~= "function"
        or type(grid.Deactivate) ~= "function" or type(grid.GetCurrentSelectedEmote) ~= "function"
        or not strip or type(strip.AddKeybindButtonGroup) ~= "function"
        or type(strip.RemoveKeybindButtonGroup) ~= "function"
        or type(strip.UpdateKeybindButtonGroup) ~= "function" then return false end
    if not RegisterSlotDialog() then return false end

    local active = false
    local function Selected()
        if not active or grid.mode ~= 0 then return nil end
        if screen.mode ~= nil and screen.mode ~= 2 then return nil end
        local entry = grid:GetCurrentSelectedEmote()
        if not entry or type(entry.GetEntryType) ~= "function" or entry:GetEntryType() ~= 1
            or type(entry.GetId) ~= "function" then return nil end
        local id = "emote_" .. tostring(entry:GetId())
        if OwnEntry(id) then return id end
    end
    local function CanAssign()
        local ok, id = pcall(Selected)
        return ok and id ~= nil and Slots() ~= nil
    end
    -- Examine descriptors on this screen and grid before adding a shortcut.
    -- Skip unavailable shortcuts rather than displacing existing actions.
    local function HasBinding(object, key)
        for _, value in pairs(object) do
            if type(value) == "table" then
                if value.keybind == key then return true end
                for _, descriptor in ipairs(value) do
                    if type(descriptor) == "table" and descriptor.keybind == key then return true end
                end
            end
        end
        return false
    end
    local key
    for _, candidate in ipairs({"UI_SHORTCUT_TERTIARY", "UI_SHORTCUT_QUATERNARY"}) do
        if not HasBinding(screen, candidate) and not HasBinding(grid, candidate) then
            key = candidate
            break
        end
    end
    if not key then return false end
    local group = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name = "追加ホイールに登録",
            keybind = key,
            visible = CanAssign,
            enabled = CanAssign,
            callback = function()
                local ok, err = pcall(function()
                    local id = Selected()
                    local entry = id and OwnEntry(id)
                    if entry and Slots() then
                        ZO_Dialogs_ShowPlatformDialog(DIALOG, {entryId = id, name = entry.name})
                    end
                end)
                if not ok then Report("登録画面を開けません: " .. tostring(err)) end
            end,
        },
    }
    local activate, deactivate = grid.Activate, grid.Deactivate
    grid.Activate = function(self, ...)
        local result = Pack(activate(self, ...))
        if not active then
            active = true
            local ok, err = pcall(strip.AddKeybindButtonGroup, strip, group)
            if not ok then
                active = false
                pcall(strip.RemoveKeybindButtonGroup, strip, group)
                Report("追加登録ボタンを表示できません: " .. tostring(err))
            end
        end
        return unpackValues(result, 1, result.n)
    end
    grid.Deactivate = function(self, ...)
        if active then
            active = false
            pcall(strip.RemoveKeybindButtonGroup, strip, group)
        end
        return deactivate(self, ...)
    end
    if type(grid.RefreshGridHighlight) == "function" then
        local refresh = grid.RefreshGridHighlight
        grid.RefreshGridHighlight = function(self, ...)
            local result = Pack(refresh(self, ...))
            if active then pcall(strip.UpdateKeybindButtonGroup, strip, group) end
            return unpackValues(result, 1, result.n)
        end
    end
    return true
end

local function OptionalFeature(name, installer)
    local ok, result = pcall(installer)
    if not ok or not result then Report(name .. "は利用できません。従来の登録方法は使えます。") end
end

local function Initialize()
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED)

    if not LibRadialMenu
        or type(LibRadialMenu.RegisterAddon) ~= "function"
        or type(LibRadialMenu.RegisterEntry) ~= "function" then
        Report("LibRadialMenu が読み込まれていません")
        return
    end

    if type(GetNumEmotes) ~= "function"
        or type(GetEmoteInfo) ~= "function"
        or type(GetEmoteCollectibleId) ~= "function"
        or type(IsCollectibleUnlocked) ~= "function"
        or type(GetEmoteIndex) ~= "function"
        or type(PlayEmoteByIndex) ~= "function" then
        Report("必要なエモート API がありません")
        return
    end

    local total = GetNumEmotes()
    if type(total) ~= "number" or total < 1 then
        Report("エモート一覧を取得できません。UIを再読み込みしてください。")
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

    Report("v0.3.0 登録候補: エモート " .. tostring(count) .. " 件")
    OptionalFeature("ホイールの提供元表示変更", InstallLabelHook)
    OptionalFeature("ホイール名設定", InstallSettings)
    OptionalFeature("標準画面からの追加登録", InstallDirectAssign)
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, function()
    local ok, err = pcall(Initialize)
    if not ok then Report("初期化失敗: " .. tostring(err)) end
end)
