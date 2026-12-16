local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local WHATS_NEW_ICON = P.WHATS_NEW_ICON
local DeepCopy = P.DeepCopy
local Kit = P.Kit

--------------------------------------------------
-- Saved Versions
--------------------------------------------------
local function FeatureIds(addon)
    local ids = {}
    for name, value in pairs(addon) do
        if type(value) == "table" and type(name) == "string" then
            local current = ids[value]
            if not current or name < current then ids[value] = name end
        end
    end
    return ids
end

local function ResetAccountKeys(addon, keys)
    local sv = addon.savedVariables
    for i = 1, #keys do
        local key = keys[i].key
        local default = addon.defaults[key]
        if default ~= nil then sv[key] = DeepCopy(default) end
    end
end

local function ResetCharacterKeys(cv, feature)
    local keys = feature.savedKeys or {}
    for i = 1, #keys do
        local entry = keys[i]
        local scope = entry.scope
        if scope then
            local settings = cv[scope.charKey]
            if type(settings) == "table" and settings[entry.key] ~= nil then
                settings[entry.key] = DeepCopy(scope.defaults[entry.key])
            end
        end
    end
    if type(feature.charDefaults) == "table" then
        for key, value in pairs(feature.charDefaults) do cv[key] = DeepCopy(value) end
    end
    if type(feature.charTables) == "table" then
        for i = 1, #feature.charTables do cv[feature.charTables[i]] = nil end
    end
end

function Kit:CheckSavedVersions()
    local sv, cv = self.savedVariables, self.charVariables
    if not sv then return end
    if type(sv.savedVersions) ~= "table" then sv.savedVersions = {} end
    if cv and type(cv.savedVersions) ~= "table" then cv.savedVersions = {} end
    local accountSeen, charSeen = sv.savedVersions, cv and cv.savedVersions

    local coreVersion = self.settingsVersion or 1
    if accountSeen.Settings ~= coreVersion then
        local coreKeys = {}
        for i = 1, #(self.coreKeys or {}) do coreKeys[i] = { key = self.coreKeys[i] } end
        ResetAccountKeys(self, coreKeys)
        accountSeen.Settings = coreVersion
    end

    local ids = FeatureIds(self)
    for _, feature in ipairs(self.features) do
        local id = ids[feature]
        if id then
            local version = feature.savedVersion or 1
            if accountSeen[id] ~= version then
                ResetAccountKeys(self, feature.savedKeys or {})
                accountSeen[id] = version
            end
            if charSeen and charSeen[id] ~= version then
                ResetCharacterKeys(cv, feature)
                charSeen[id] = version
            end
        end
    end
end

--------------------------------------------------
-- What's New
--------------------------------------------------
local function WhatsNewHeading(info)
    local heading = info.heading or "What's New"
    if info.version then heading = heading .. " in " .. tostring(info.version) end
    return heading
end

local function WhatsNewText(addon)
    local message = addon.whatsNew and addon.whatsNew.message
    if type(message) == "function" then message = message() end
    return tostring(message or "")
end

function Kit:MarkWhatsNewSeen()
    local sv = self.savedVariables
    if sv and self.whatsNew then sv.whatsNewSeen = self.whatsNew.version end
end

function Kit:ShowWhatsNew()
    local info = self.whatsNew
    if type(info) ~= "table" then return end
    local addon = self
    local panel = self.settingsPanel
    if panel and panel.ShowNotice then
        local shown = panel:ShowNotice({
            heading = WhatsNewHeading(info),
            text    = function() return WhatsNewText(addon) end,
            delay       = info.delay,
            onlyConfirm = info.onlyConfirm ~= false,
            onClose     = function() addon:MarkWhatsNewSeen() end,
        })
        if shown then return end
    end
    if not ZO_Dialogs_RegisterCustomDialog then return end
    local dialogName = string.upper(tostring(self.name)) .. "_WHATS_NEW"
    if not self.whatsNewDialog then
        self.whatsNewDialog = true
        ZO_Dialogs_RegisterCustomDialog(dialogName, {
            canQueue    = true,
            gamepadInfo = { dialogType = GAMEPAD_DIALOGS and GAMEPAD_DIALOGS.BASIC },
            title       = { text = function() return addon:Title() .. " " .. WhatsNewHeading(info) end },
            mainText    = { text = function() return WhatsNewText(addon) end },
            buttons     = {
                { keybind = "DIALOG_PRIMARY", text = SI_OK, callback = function() addon:MarkWhatsNewSeen() end },
            },
        })
    end
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(dialogName)
    elseif ZO_Dialogs_ShowPlatformDialog then
        ZO_Dialogs_ShowPlatformDialog(dialogName)
    elseif ZO_Dialogs_ShowDialog then
        ZO_Dialogs_ShowDialog(dialogName)
    end
end

function Kit:OpenWhatsNew()
    local info = self.whatsNew
    local panel = self.settingsPanel
    if type(info) ~= "table" or not (panel and panel.ShowNotice) then return end
    local addon = self
    self.keepPage = true
    panel:ShowNotice({
        heading     = WhatsNewHeading(info),
        text        = function() return WhatsNewText(addon) end,
        onlyConfirm = info.onlyConfirm ~= false,
        now         = true,
        onClose     = function() addon:MarkWhatsNewSeen() end,
    })
end

function Kit:WhatsNewMenu(icon)
    local addon = self
    local info = type(self.whatsNew) == "table" and self.whatsNew or {}
    local version = info.version and tostring(info.version) or nil
    return {
        type    = "submenu",
        name    = "What's New",
        icon    = icon or WHATS_NEW_ICON,
        tooltip = (version and ("What changed in version " .. version .. ".") or "What changed in this version.")
            .. "\n\nOpen it any time to read it again.",
        options = {
            { type = "header", name = WhatsNewHeading(info) },
            {
                type       = "button",
                name       = "Read What's New",
                buttonText = "Open",
                tooltip    = version and ("Opens the What's New message for version " .. version .. ".") or "Opens the What's New message.",
                func       = function() addon:OpenWhatsNew() end,
            },
        },
    }
end

function Kit:WhatsNewButton()
    local addon = self
    local info = type(self.whatsNew) == "table" and self.whatsNew or {}
    local version = info.version and tostring(info.version) or nil
    return {
        type       = "button",
        name       = WhatsNewHeading(info),
        buttonText = "Open",
        tooltip    = (version and ("What changed in version " .. version .. ".") or "What changed in this version.")
            .. "\n\nOpens the What's New message so you can read it again any time.",
        func       = function() addon:OpenWhatsNew() end,
    }
end

function Kit:WhatsNewCheck()
    local info = self.whatsNew
    local sv = self.savedVariables
    if not sv or type(info) ~= "table" or type(info.version) ~= "string" or info.version == "" then return end
    if self.freshInstall then
        self:MarkWhatsNewSeen()
        return
    end
    if sv.whatsNewSeen == info.version then return end
    self:ShowWhatsNew()
end

function Kit:StartWhatsNew()
    local addon = self
    local eventName = tostring(self.name) .. "_LibUser562WhatsNew"
    EVENT_MANAGER:RegisterForEvent(eventName, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_PLAYER_ACTIVATED)
        addon:WhatsNewCheck()
    end)
end
