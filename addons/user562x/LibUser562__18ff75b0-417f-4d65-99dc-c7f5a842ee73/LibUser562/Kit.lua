local L = LibUser562
if not L then return end

--------------------------------------------------
-- Config
--------------------------------------------------
L.RAINBOW_COLORS = { "FF2222", "FF9900", "FFEE00", "33DD33", "00CCCC", "3399FF", "BB44EE" }

L.FONT_CHOICES = {
    { name = "Gamepad Medium",  value = "EsoUI/Common/Fonts/FTN57.otf" },
    { name = "Gamepad Bold",    value = "EsoUI/Common/Fonts/FTN87.otf" },
    { name = "Gamepad Light",   value = "EsoUI/Common/Fonts/FTN47.otf" },
    { name = "Univers Regular", value = "EsoUI/Common/Fonts/Univers57.otf" },
    { name = "Univers Light",   value = "EsoUI/Common/Fonts/univers55.otf" },
    { name = "Univers Bold",    value = "EsoUI/Common/Fonts/univers67.otf" },
    { name = "Prose Antique",   value = "EsoUI/Common/Fonts/ProseAntiquePSMT.otf" },
    { name = "Trajan Pro",      value = "EsoUI/Common/Fonts/TrajanPro-Regular.otf" },
    { name = "Handwritten",     value = "EsoUI/Common/Fonts/Handwritten_Bold.otf" },
    { name = "Arial Narrow",    value = "EsoUI/Common/Fonts/arialn.ttf" },
    { name = "Consolas",        value = "EsoUI/Common/Fonts/consola.ttf" },
}

L.WARNING_COLOR = "FF3333"

L.SAVED_ACCOUNT_TIP      = "Account-wide: the same on all your characters."
L.SAVED_CHARACTER_TIP    = "Per character: set separately on each of your characters."
L.CHARACTER_SETTINGS_TIP = "• On: this character has its own settings\n• Off: it uses your account settings"
L.TIP_GOOD_HEX          = "7FD16B"
L.TIP_WARN_HEX          = L.WARNING_COLOR

L.CONTACT = {
    xbox    = "user562",
    discord = "user562.",
}

L.MY_ADDONS = {
    {
        name        = "AllinOne",
        title       = "|cD65AD6All In One|r",
        description = "Extra features in one place, like your action bar, trackers, gear tools, trial timer and more.",
    },
    {
        name        = "PvPUA",
        title       = "|c4F81BDP|r|cC2AA49v|r|cDE5B4EP|r |cFF8800UA!|r",
        description = "Tells you when something is under attack in Cyrodiil, Imperial City and more.",
    },
    {
        name        = "WhereIsIt",
        title       = "Where Is It?",
        description = "Shows where your items and currencies are across your characters, bank, guild banks and houses.",
    },
    {
        name        = "AutoConsume",
        title       = "AutoConsume",
        description = "Uses your food and drinks, plus your XP and AP boosts, for you.",
        mergedInto  = "AllinOne",
    },
    {
        name        = "VerticalBuffsDebuffs",
        title       = "VerticalBuffsDebuffs",
        description = "Shows your buffs and debuffs in vertical lists with timers.",
        mergedInto  = "AllinOne",
    },
    {
        name        = "LibUser562",
        title       = "LibUser562",
        description = "The settings library these add-ons use.",
    },
}

local BOX_FILL   = "LibUser562/Textures/boxfill.dds"
local BOX_EDGE   = "LibUser562/Textures/boxedge.dds"
local BOX_SILVER = 0.55
local BOX_COORDS = {
    { 0,    0.25, 0,    0.25 }, { 0.25, 0.75, 0,    0.25 }, { 0.75, 1,    0,    0.25 },
    { 0,    0.25, 0.25, 0.75 }, { 0.25, 0.75, 0.25, 0.75 }, { 0.75, 1,    0.25, 0.75 },
    { 0,    0.25, 0.75, 1    }, { 0.25, 0.75, 0.75, 1    }, { 0.75, 1,    0.75, 1    },
}

local ADDONS_ENTRY_ID = "LibUser562_Addons"
local WHATS_NEW_ICON  = "EsoUI/Art/AnnounceWindow/gamepad/gp_announcement_Icon.dds"
local MANAGE_SCENE    = "gamepad_addons"

local STATUS_INSTALLED = "|c33DD33Installed|r"
local STATUS_OFF       = "|cFFAA33Turned Off|r"
local STATUS_MISSING   = "|c8C8C8CNot Installed|r"
local STATUS_UNINSTALL = "|cFF3333Uninstall|r"

--------------------------------------------------
-- Copies
--------------------------------------------------
function L.CopyValue(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = v end
    return copy
end

function L.DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for k, v in pairs(value) do copy[k] = L.DeepCopy(v) end
    return copy
end

local CopyValue = L.CopyValue
local DeepCopy = L.DeepCopy

--------------------------------------------------
-- Text
--------------------------------------------------
function L.RainbowText(text)
    text = tostring(text or "")
    local out = {}
    local idx = 1
    for ch in string.gmatch(text, "[%z\1-\127\194-\244][\128-\191]*") do
        if ch == " " then
            out[#out + 1] = ch
        else
            out[#out + 1] = "|c" .. L.RAINBOW_COLORS[((idx - 1) % #L.RAINBOW_COLORS) + 1] .. ch .. "|r"
            idx = idx + 1
        end
    end
    return table.concat(out)
end

function L.Colored(hex, text)
    return "|c" .. tostring(hex) .. tostring(text or "") .. "|r"
end

function L.Warning(text)
    return L.Colored(L.WARNING_COLOR, text)
end

function L:Icon(texture)
    if type(texture) ~= "string" or texture == "" then return "" end
    return zo_iconFormat(texture, "100%", "100%") .. " "
end

--------------------------------------------------
-- Chat
--------------------------------------------------
local function ShowOnScreenChat(text)
    local chat = GAMEPAD_CHAT_SYSTEM
    local container = chat and chat.primaryContainer
    if not (container and container.currentBuffer and container.AddMessageToWindow) then return end
    local window = container.currentBuffer:GetParent()
    if not window then return end
    local category = CHAT_CATEGORY_SYSTEM or 0
    if IsChatContainerTabCategoryEnabled and window.tab and window.tab.index
        and IsChatContainerTabCategoryEnabled(container.id, window.tab.index, category) then
        return
    end
    container:AddMessageToWindow(window, text, 1, 1, 1, category)
    if container.windowContainer and container.windowContainer.SetHidden then
        container.windowContainer:SetHidden(false)
    end
    if chat.StartVisibilityTimer then chat:StartVisibilityTimer() end
end

function L:Chat(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(text)
    elseif CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(text)
    else
        d(text)
        return
    end
    pcall(ShowOnScreenChat, text)
end

--------------------------------------------------
-- Game Calls
--------------------------------------------------
function L:CallGame(name, ...)
    if IsPrivateFunction and IsPrivateFunction(name) then return false end
    if IsProtectedFunction and IsProtectedFunction(name) then
        if type(CallSecureProtected) ~= "function" then return false end
        local ok, done = pcall(CallSecureProtected, name, ...)
        return ok and done ~= false
    end
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then return false end
    return (pcall(fn, ...))
end

--------------------------------------------------
-- Round Box
--------------------------------------------------
local RoundBox = {}
RoundBox.__index = RoundBox

local function BoxPieces(name, parent, file, level)
    local pieces = {}
    for i = 1, #BOX_COORDS do
        local piece = WINDOW_MANAGER:CreateControl(name .. i, parent, CT_TEXTURE)
        local c = BOX_COORDS[i]
        piece:SetTexture(file)
        piece:SetTextureCoords(c[1], c[2], c[3], c[4])
        piece:SetDrawLevel(level)
        pieces[i] = piece
    end
    return pieces
end

local function PlacePieces(pieces, box, r)
    for i = 1, #pieces do pieces[i]:ClearAnchors() end
    pieces[1]:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
    pieces[1]:SetDimensions(r, r)
    pieces[3]:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 0)
    pieces[3]:SetDimensions(r, r)
    pieces[7]:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
    pieces[7]:SetDimensions(r, r)
    pieces[9]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
    pieces[9]:SetDimensions(r, r)
    pieces[2]:SetAnchor(TOPLEFT, box, TOPLEFT, r, 0)
    pieces[2]:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, -r, r)
    pieces[8]:SetAnchor(TOPLEFT, box, BOTTOMLEFT, r, -r)
    pieces[8]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -r, 0)
    pieces[4]:SetAnchor(TOPLEFT, box, TOPLEFT, 0, r)
    pieces[4]:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, r, -r)
    pieces[6]:SetAnchor(TOPLEFT, box, TOPRIGHT, -r, r)
    pieces[6]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -r)
    pieces[5]:SetAnchor(TOPLEFT, box, TOPLEFT, r, r)
    pieces[5]:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -r, -r)
end

local function TintPieces(pieces, r, g, b, a)
    for i = 1, #pieces do pieces[i]:SetColor(r, g, b, a) end
end

function L:CreateRoundBox(name, parent, level)
    level = level or 0
    local control = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local box = setmetatable({ control = control, corner = 0 }, RoundBox)
    box.fill = BoxPieces(name .. "Fill", control, BOX_FILL, level)
    box.edge = BoxPieces(name .. "Edge", control, BOX_EDGE, level + 1)
    TintPieces(box.edge, BOX_SILVER, BOX_SILVER, BOX_SILVER, 1)
    box:SetCorner(12)
    return box
end

function RoundBox:SetCorner(r)
    r = math.max(2, zo_floor(r))
    if r == self.corner then return end
    self.corner = r
    PlacePieces(self.fill, self.control, r)
    PlacePieces(self.edge, self.control, r)
end

function RoundBox:SetFillColor(r, g, b, a)
    TintPieces(self.fill, r, g, b, a)
end

function RoundBox:SetEdgeColor(r, g, b, a)
    TintPieces(self.edge, r, g, b, a)
end

function RoundBox:SetHidden(hidden)
    self.control:SetHidden(hidden)
end

--------------------------------------------------
-- HUD
--------------------------------------------------
local hudState = { hud = false, hudui = false }
local hudWatchers = {}
local hudHooked = {}

local function HookHud()
    if not SCENE_MANAGER then return end
    local names = { "hud", "hudui" }
    for i = 1, #names do
        local sceneName = names[i]
        local scene = not hudHooked[sceneName] and SCENE_MANAGER:GetScene(sceneName)
        if scene then
            hudHooked[sceneName] = true
            hudState[sceneName] = scene:IsShowing()
            scene:RegisterCallback("StateChange", function(_, newState)
                hudState[sceneName] = newState == SCENE_SHOWING or newState == SCENE_SHOWN
                for j = 1, #hudWatchers do pcall(hudWatchers[j]) end
            end)
        end
    end
end

function L:IsHudShowing()
    HookHud()
    return hudState.hud or hudState.hudui
end

function L:WatchHud(callback)
    HookHud()
    if type(callback) == "function" then hudWatchers[#hudWatchers + 1] = callback end
end

--------------------------------------------------
-- Accounts
--------------------------------------------------
local function PlainAccount(name)
    local plain = tostring(name or "")
    plain = plain:gsub("^@", "")
    plain = plain:gsub("%s", "")
    return plain:lower()
end

function L:IsAllowedAccount(list)
    if type(list) ~= "table" then return true end
    if type(GetDisplayName) ~= "function" then return false end
    local mine = PlainAccount(GetDisplayName())
    if mine == "" then return false end
    for i = 1, #list do
        if PlainAccount(list[i]) == mine then return true end
    end
    return false
end

--------------------------------------------------
-- Main Menu
--------------------------------------------------
local function EntryText(entry)
    local text = entry.text
    if (text == nil or text == "") and entry.data then text = entry.data.name end
    if type(text) == "function" then text = text() end
    return text
end

local function AddonsEntryIndex()
    for i = 1, #ZO_MENU_ENTRIES do
        if ZO_MENU_ENTRIES[i].id == ADDONS_ENTRY_ID then return i end
    end
    local title = GetString(SI_GAME_MENU_ADDONS)
    for i = 1, #ZO_MENU_ENTRIES do
        local entry = ZO_MENU_ENTRIES[i]
        if type(entry.subMenu) == "table" and EntryText(entry) == title then return i end
    end
    return nil
end

function L:KeepBeforeAddons(entryId)
    if type(ZO_MENU_ENTRIES) ~= "table" then return end
    local own
    for i = 1, #ZO_MENU_ENTRIES do
        if ZO_MENU_ENTRIES[i].id == entryId then own = i break end
    end
    if not own then return end
    local addons = AddonsEntryIndex()
    if not addons or own == addons - 1 then return end
    local entry = table.remove(ZO_MENU_ENTRIES, own)
    if own < addons then addons = addons - 1 end
    table.insert(ZO_MENU_ENTRIES, addons, entry)
    if MAIN_MENU_GAMEPAD and MAIN_MENU_GAMEPAD.UpdateEntryEnabledStates then
        MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
    end
end

function L:KeepBeforeAddonsSoon(entryId)
    zo_callLater(function() zo_callLater(function() L:KeepBeforeAddons(entryId) end, 0) end, 0)
end

local watchedEntries = {}

function L:WatchMainMenu(entryId)
    if watchedEntries[entryId] or not MAIN_MENU_GAMEPAD_SCENE then return end
    watchedEntries[entryId] = true
    MAIN_MENU_GAMEPAD_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then L:KeepBeforeAddonsSoon(entryId) end
    end)
end

--------------------------------------------------
-- Scopes
--------------------------------------------------
local Scope = {}
Scope.__index = Scope

function L:NewScope(owner, charKey, legacyKey)
    local scope = setmetatable({
        owner     = owner,
        charKey   = charKey,
        legacyKey = legacyKey,
        defaults  = {},
        groups    = {},
    }, Scope)
    scope.proxy = setmetatable({}, {
        __index    = function(_, key) return scope:Store(key)[key] end,
        __newindex = function(_, key, value) scope:Store(key)[key] = value end,
    })
    return scope
end

function Scope:AddDefaults(list, group)
    local owner = self.owner
    for key, value in pairs(list) do
        if owner.pendingKeys then owner.pendingKeys[#owner.pendingKeys + 1] = { key = key, scope = self } end
        self.defaults[key] = value
        owner.defaults[key] = value
        local keyGroup = group
        if type(group) == "function" then keyGroup = group(key) end
        self.groups[key] = keyGroup
    end
end

function Scope:Flags()
    local cv = self.owner.charVariables
    if not cv then return nil end
    local name = self.charKey .. "Scopes"
    if type(cv[name]) ~= "table" then
        cv[name] = {}
        if self.legacyKey and cv[self.legacyKey] == true then cv[name].all = true end
    end
    return cv[name]
end

function Scope:UsesCharacter(group)
    if not group then return false end
    local flags = self:Flags()
    if not flags then return false end
    if flags[group] ~= nil then return flags[group] == true end
    return flags.all == true
end

function Scope:CharTable()
    local cv = self.owner.charVariables
    if type(cv[self.charKey]) ~= "table" then cv[self.charKey] = {} end
    local settings = cv[self.charKey]
    if type(settings.seededGroups) ~= "table" then settings.seededGroups = {} end
    return settings
end

function Scope:Seed(group)
    local settings = self:CharTable()
    local account = self.owner.savedVariables or {}
    for key, keyGroup in pairs(self.groups) do
        if keyGroup == group then
            local value = account[key]
            if value == nil then value = self.defaults[key] end
            settings[key] = CopyValue(value)
        end
    end
    settings.seededGroups[group] = true
end

function Scope:Store(key)
    local owner = self.owner
    local group = self.groups[key]
    if group and owner.charVariables and self:UsesCharacter(group) then
        local settings = self:CharTable()
        if not (settings.seeded or settings.seededGroups[group]) then self:Seed(group) end
        if settings[key] == nil and self.defaults[key] ~= nil then
            local value = owner.savedVariables and owner.savedVariables[key]
            if value == nil then value = self.defaults[key] end
            settings[key] = CopyValue(value)
        end
        return settings
    end
    return owner.savedVariables
end

function Scope:SetUsesCharacter(group, value)
    local flags = self:Flags()
    if not flags or not group then return end
    value = value == true
    flags[group] = value
    if value then
        local settings = self:CharTable()
        if not (settings.seeded or settings.seededGroups[group]) then self:Seed(group) end
    end
end

function Scope:Settings()
    return self.proxy
end

function Scope:ResetSkipKeys()
    local keys = {}
    for key, group in pairs(self.groups) do
        if group and self:UsesCharacter(group) then keys[#keys + 1] = key end
    end
    return keys
end

function Scope:ResetCharacter()
    if not self.owner.charVariables then return end
    local settings = self:CharTable()
    for key, group in pairs(self.groups) do
        if group and self:UsesCharacter(group) then
            settings[key] = CopyValue(self.defaults[key])
        end
    end
end

--------------------------------------------------
-- Addon Kit
--------------------------------------------------
local Kit = {}

function Kit:AccentHex()
    local sv = self.savedVariables
    if sv and sv.settingsHighlight == "Default" and type(self.brandColor) == "string" and self.brandColor ~= "" then
        return self.brandColor
    end
    if sv and sv.settingsHighlight == "Custom" and type(sv.settingsHighlightColor) == "table" then
        local c = sv.settingsHighlightColor
        return ZO_ColorDef:New(c.r or 1, c.g or 1, c.b or 1):ToHex()
    end
    local color = GetAllianceColor(GetUnitAlliance("player"))
    if color then return color:ToHex() end
    return "FFFFFF"
end

function Kit:Accent(text)
    return L.Colored(self:AccentHex(), text)
end

function Kit:BrandHex()
    if type(self.brandColor) == "string" and self.brandColor ~= "" then return self.brandColor end
    return self:AccentHex()
end

function Kit:Brand(text)
    return L.Colored(self:BrandHex(), text)
end

function Kit:Title()
    return self:Brand(self.displayName or self.name)
end

L.ACCENT_TOKEN = "|cACCENT"

function Kit:TipName(text)
    return L.ACCENT_TOKEN .. text .. "|r"
end

function Kit:TipGood(text)
    return L.Colored(L.TIP_GOOD_HEX, text)
end

function Kit:TipWarn(text)
    return L.Colored(L.TIP_WARN_HEX, text)
end

function Kit:Bullets(lines)
    local out = {}
    for i = 1, #lines do out[i] = "• " .. lines[i] end
    return table.concat(out, "\n")
end

function Kit:DefaultTip(value)
    return self:TipGood("Default is " .. tostring(value) .. ".")
end

function Kit:MoveTip()
    return self:Bullets({
        "Left stick: moves it",
        "Right stick up and down: makes it bigger or smaller",
        "Right stick left and right: makes it wider or narrower",
    })
end

function Kit:PreviewTip(what)
    return "Shows " .. what .. " here so you can see your changes.\n\nStays on until you turn it off or leave the settings."
end

function Kit:FontTip(default)
    return "Some fonts look bigger or smaller than others, so you may need to change the size too.\n\n"
        .. self:DefaultTip(default or "Gamepad Medium")
end

function Kit:Icon(texture)
    return L:Icon(texture)
end

function Kit:Chat(text)
    L:Chat(text)
end

function Kit:ChatTagHex()
    local accent = self:AccentHex()
    local light = self.brandLightColor
    if type(light) == "string" and light ~= "" and accent:upper() == self:BrandHex():upper() then return light end
    return accent
end

function Kit:ChatPrefix(feature, icon)
    local prefix = self:Brand(self.displayName or self.name)
    if feature and feature ~= "" then prefix = prefix .. " " .. L:Icon(icon) .. L.Colored(self:ChatTagHex(), "[" .. feature .. "]") end
    return prefix .. ": "
end

function Kit:CallGame(name, ...)
    return L:CallGame(name, ...)
end

function Kit:CreateRoundBox(name, parent, level)
    return L:CreateRoundBox(name, parent, level)
end

function Kit:ApplyStretch(control, percent, originX, originY)
    L:ApplyStretch(control, percent, originX, originY)
end

function Kit:RegisterFeature(feature)
    self.features[#self.features + 1] = feature
    local owned, seen = {}, {}
    for i = 1, #self.pendingKeys do
        local entry = self.pendingKeys[i]
        if not seen[entry.key] then
            seen[entry.key] = true
            owned[#owned + 1] = entry
        end
    end
    if type(feature.defaults) == "table" then
        for key, value in pairs(feature.defaults) do
            self.defaults[key] = value
            if not seen[key] then
                seen[key] = true
                owned[#owned + 1] = { key = key }
            end
        end
    end
    feature.savedKeys = owned
    self.pendingKeys = {}
    if type(feature.charDefaults) == "table" then
        for key, value in pairs(feature.charDefaults) do
            self.charDefaults[key] = value
        end
    end
end

function Kit:CallFeatures(method, ...)
    for _, feature in ipairs(self.features) do
        if type(feature[method]) == "function" then
            pcall(feature[method], feature, ...)
        end
    end
end

function Kit:NewScope(charKey, legacyKey)
    return L:NewScope(self, charKey, legacyKey)
end

function Kit:CharacterOption(scope, group, onChange)
    local addon = self
    return {
        type    = "toggle",
        name    = "Character Settings",
        tooltip = L.CHARACTER_SETTINGS_TIP,
        getFunc = function() return scope:UsesCharacter(group) end,
        setFunc = function(val)
            scope:SetUsesCharacter(group, val)
            if onChange then onChange() end
            local panel = addon.settingsPanel
            if panel and panel.Refresh then panel:Refresh() end
        end,
    }
end

function Kit:SavedTip(scope, group)
    if scope:UsesCharacter(group) then return L.SAVED_CHARACTER_TIP end
    return L.SAVED_ACCOUNT_TIP
end

function Kit:PanelCall(method)
    local panel = self.settingsPanel
    if panel and panel[method] then panel[method](panel) end
end

function Kit:ResetSettings()
    if not self.savedVariables then return end
    local skip = {}
    for _, feature in ipairs(self.features) do
        if type(feature.ResetSkipKeys) == "function" then
            local ok, keys = pcall(feature.ResetSkipKeys, feature)
            if ok and type(keys) == "table" then
                for i = 1, #keys do skip[keys[i]] = true end
            end
        end
    end
    for key, value in pairs(self.defaults) do
        if not skip[key] then self.savedVariables[key] = CopyValue(value) end
    end
    self.savedVariables.settingsLastPage = nil
    self:CallFeatures("OnReset")
    self:PanelCall("ApplyTextSize")
    self:PanelCall("ApplyFont")
    self:PanelCall("ApplyOpacity")
    self:PanelCall("ApplyAccent")
end

--------------------------------------------------
-- Accent
--------------------------------------------------
local function HexToRGB(hex)
    hex = tostring(hex or "")
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return nil end
    return r / 255, g / 255, b / 255
end

function Kit:AccentRGB()
    local r, g, b = HexToRGB(self:AccentHex())
    if not r then return 1, 1, 1 end
    return r, g, b
end

function Kit:MenuAccentRGB()
    local sv = self.savedVariables
    if not sv then return nil end
    if sv.settingsHighlight == "Default" and type(self.brandColor) == "string" and self.brandColor ~= "" then
        return HexToRGB(self.brandColor)
    end
    if sv.settingsHighlight ~= "Custom" then return nil end
    local c = sv.settingsHighlightColor
    if type(c) ~= "table" then return nil end
    return c.r or 1, c.g or 1, c.b or 1
end

function Kit:MigrateAccentDefault()
    local sv = self.savedVariables
    if not sv or sv.settingsAccentDefault then return end
    local r, g, b = HexToRGB(self.brandColor)
    local c = sv.settingsHighlightColor
    if r and sv.settingsHighlight == "Custom" and type(c) == "table"
        and zo_round((c.r or 0) * 255) == zo_round(r * 255)
        and zo_round((c.g or 0) * 255) == zo_round(g * 255)
        and zo_round((c.b or 0) * 255) == zo_round(b * 255) then
        sv.settingsHighlight = "Default"
    end
    sv.settingsAccentDefault = true
end

--------------------------------------------------
-- Pages
--------------------------------------------------
function Kit:ScopedPage(submenu, scope, group, onChange)
    if not submenu or type(submenu.options) ~= "table" then return submenu end
    table.insert(submenu.options, 1, self:CharacterOption(scope, group, onChange))
    local addon = self
    local description = submenu.tooltip
    submenu.tooltip = function()
        local text = type(description) == "function" and description() or description or ""
        return text .. "\n\n" .. addon:SavedTip(scope, group)
    end
    return submenu
end

function Kit:AnyMoving()
    for _, feature in ipairs(self.features) do
        if feature.moving then return true end
    end
    return false
end

function Kit:SettingsPreviewControls()
    local controls = {}
    for _, feature in ipairs(self.features) do
        if type(feature.GetPreviewControls) == "function" then
            local list = feature:GetPreviewControls()
            for i = 1, #list do controls[#controls + 1] = list[i] end
        end
    end
    return controls
end

function Kit:OpenPage(option, row)
    local panel = self.settingsPanel
    if not (panel and panel.Open) then return false end
    local categories = panel.categories
    if type(categories) ~= "table" then return false end
    local index
    for i = 1, #categories do
        if categories[i] == option then
            index = i
            break
        end
    end
    if not index then return false end
    self.forcedPage = { cat = index, pane = 2, rows = { row or 1 } }
    panel:Open()
    return true
end

--------------------------------------------------
-- Appearance Options
--------------------------------------------------
function Kit:FontOption(option)
    option.type    = "dropdown"
    option.name    = option.name or "Font"
    option.tooltip = option.tooltip or self:FontTip()
    option.choices = option.choices or self.FONT_CHOICES
    return option
end

function Kit:BackgroundOption(option)
    option.type   = "toggle"
    option.name   = option.name or "Background"
    option.preset = option.preset or "YES_NO"
    if option.tooltip == nil and option.what then
        option.tooltip = "Puts a black box behind " .. option.what .. " so "
            .. (option.plural and "they're" or "it's") .. " easier to read."
    end
    option.what, option.plural = nil, nil
    return option
end

function Kit:BackgroundOpacityOption(option)
    option.type    = "slider"
    option.name    = option.name or "Background Opacity"
    option.min     = option.min or 0
    option.max     = option.max or 100
    option.step    = option.step or 5
    option.tooltip = option.tooltip or ("How see-through the black box is:\n" .. self:Bullets({ "0: fully clear", "100: fully solid" }) .. "\n\n" .. self:DefaultTip(option.default))
    return option
end

--------------------------------------------------
-- Settings Page
--------------------------------------------------
L.DEFAULT_FONT_FILE = "EsoUI/Common/Fonts/FTN57.otf"
L.SETTINGS_ICON     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"

function Kit:SettingsMenu(icon, keeps)
    local addon = self
    local defaults = self.defaults
    local name = self:Brand(self.displayName or self.name)
    local hasBrand = type(self.brandColor) == "string" and self.brandColor ~= ""
    local brandWord = self.brandColorName or "color"
    local accentChoices = hasBrand and { "Default", "Alliance", "Custom" } or { "Alliance", "Custom" }
    local colorDefault = defaults.settingsHighlightColor or { r = 1, g = 1, b = 1 }
    local function SV() return addon.savedVariables end
    local resetText = "Sets your " .. name .. " settings back to default, including positions and sizes."
    if type(keeps) == "table" and #keeps > 0 then
        resetText = resetText .. "\n\nThese are kept:\n" .. self:Bullets(keeps)
    end
    resetText = resetText .. "\n\n" .. self:TipWarn("This can't be undone.")
    return {
        type    = "submenu",
        name    = "Settings",
        icon    = icon or L.SETTINGS_ICON,
        tooltip = "Changes how this menu looks:\n" .. self:Bullets({ "Font size", "Font", "Opacity", "Accent color" })
            .. "\n\nAlso has " .. self:TipName("Remember Last Page") .. " and " .. self:TipName("Reset All") .. ".\n\n" .. self.SAVED_ACCOUNT_TIP,
        options = {
            {
                type    = "slider",
                name    = "Font Size",
                min     = 18, max = 44, step = 1,
                default = defaults.settingsFontSize,
                tooltip = "How big the text is in this menu.\n\n" .. self:DefaultTip(tostring(defaults.settingsFontSize)),
                getFunc = function() return SV().settingsFontSize end,
                setFunc = function(val)
                    SV().settingsFontSize = val
                    addon:PanelCall("ApplyTextSize")
                end,
            },
            {
                type    = "dropdown",
                name    = "Font",
                choices = self.FONT_CHOICES,
                default = defaults.settingsFont,
                tooltip = "Some fonts look bigger or smaller than others, so you may need to change " .. self:TipName("Font Size") .. " too.\n\n"
                    .. self:DefaultTip("Gamepad Medium"),
                getFunc = function() return SV().settingsFont end,
                setFunc = function(val)
                    SV().settingsFont = val
                    addon:PanelCall("ApplyFont")
                end,
            },
            {
                type    = "slider",
                name    = "Opacity",
                min     = 0, max = 100, step = 5,
                default = defaults.settingsOpacity,
                tooltip = "How see-through this menu's background is:\n" .. self:Bullets({ "0: fully clear", "100: fully solid" }) .. "\n\n" .. self:DefaultTip(tostring(defaults.settingsOpacity)),
                getFunc = function() return SV().settingsOpacity end,
                setFunc = function(val)
                    SV().settingsOpacity = val
                    addon:PanelCall("ApplyOpacity")
                end,
            },
            {
                type         = "stylecolor",
                name         = L.RainbowText("Accent Color"),
                choices      = accentChoices,
                customValue  = "Custom",
                default      = defaults.settingsHighlight,
                colorDefault = { r = colorDefault.r or 1, g = colorDefault.g or 1, b = colorDefault.b or 1 },
                details      = function()
                    local mode = SV().settingsHighlight
                    local color = mode == "Custom" and "the color you pick"
                        or (mode == "Default" and hasBrand) and (name .. "'s " .. brandWord)
                        or "your alliance color"
                    local choices = {}
                    if hasBrand then choices[#choices + 1] = "Default: " .. name .. "'s " .. brandWord end
                    choices[#choices + 1] = "Alliance: your character's alliance color"
                    choices[#choices + 1] = "Custom: any color you pick"
                    local text = "Colors these with " .. color .. ":\n" .. addon:Bullets({
                        "Highlights in this menu",
                        "Setting names in details",
                        "The feature name in chat, like [Builds]",
                    }) .. "\n\n" .. addon:Bullets(choices)
                    if hasBrand and type(addon.brandLightColor) == "string" then
                        text = text .. "\n\nWhen it's the same " .. brandWord .. " as " .. name
                            .. ", the feature name in chat uses a lighter " .. brandWord .. " so it stands out."
                    end
                    return text
                end,
                getFunc  = function() return SV().settingsHighlight end,
                setFunc  = function(val)
                    SV().settingsHighlight = val
                    addon:PanelCall("ApplyAccent")
                end,
                getColor = function()
                    local c = SV().settingsHighlightColor
                    if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                    return 1, 1, 1
                end,
                setColor = function(r, g, b)
                    SV().settingsHighlightColor = { r = r, g = g, b = b, a = 1 }
                    addon:PanelCall("ApplyAccent")
                end,
            },
            {
                type    = "toggle",
                name    = "Remember Last Page",
                preset  = "YES_NO",
                default = defaults.settingsRemember,
                tooltip = "Opens this menu on the page where you left off.\n\n" .. self:DefaultTip(defaults.settingsRemember and "Yes" or "No"),
                getFunc = function() return SV().settingsRemember end,
                setFunc = function(val) SV().settingsRemember = val end,
            },
            {
                type       = "button",
                name       = "|cFF3333Reset All|r",
                buttonText = "Reset All",
                details    = resetText,
                confirm    = "Reset every " .. (self.displayName or self.name) .. " setting to its default? This can't be undone.",
                func       = function() addon:ResetSettings() end,
            },
        },
    }
end

function Kit:RegisterAddonSettings(menu)
    local addon = self
    local sv = self.savedVariables
    menu.version         = menu.version or self.version
    menu.title           = menu.title or function() return addon:Title() end
    menu.menuTitle       = menu.menuTitle or menu.title
    menu.previewControls = menu.previewControls or function() return addon:SettingsPreviewControls() end
    menu.textSize        = menu.textSize or function() return sv.settingsFontSize end
    menu.textFont        = menu.textFont or function()
        local font = sv.settingsFont
        if type(font) ~= "string" or font == "" or font == L.DEFAULT_FONT_FILE then return nil end
        return font
    end
    menu.windowOpacity   = menu.windowOpacity or function() return sv.settingsOpacity end
    menu.rememberPage    = menu.rememberPage or function()
        return addon.forcedPage ~= nil or sv.settingsRemember == true
            or addon.keepPage == true or addon:AnyMoving()
    end
    menu.lastPage        = menu.lastPage or function()
        if addon.forcedPage then return addon.forcedPage end
        if type(sv.settingsLastPage) ~= "table" then sv.settingsLastPage = {} end
        return sv.settingsLastPage
    end
    menu.accentColor     = menu.accentColor or function() return addon:MenuAccentRGB() end
    self.settingsPanel = L:RegisterSettings(menu)
    if not self.settingsPanel then
        self.settingsUnavailable = true
        return nil
    end
    local scene = self.settingsPanel.scene
    if scene then
        scene:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_HIDDEN and addon:AnyMoving() then
                addon.keepPage = true
                return
            end
            if newState == SCENE_SHOWN then addon.keepPage = nil end
            if newState == SCENE_SHOWN or newState == SCENE_HIDDEN then addon.forcedPage = nil end
            addon:CallFeatures("OnSettingsState", newState)
        end)
    end
    return self.settingsPanel
end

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

--------------------------------------------------
-- Info Page
--------------------------------------------------
local function PlainName(text)
    local plain = tostring(text or "")
    plain = plain:gsub("|c%x%x%x%x%x%x", "")
    plain = plain:gsub("|r", "")
    plain = plain:gsub("[^%w]", "")
    return plain:lower()
end

local function FindAddOn(entry)
    if type(GetAddOnManager) ~= "function" then return nil end
    local manager = GetAddOnManager()
    if not manager then return nil end
    local wantName, wantTitle = PlainName(entry.name), PlainName(entry.title)
    for i = 1, manager:GetNumAddOns() do
        local name, title, _, _, enabled = manager:GetAddOnInfo(i)
        if PlainName(name) == wantName or PlainName(title) == wantTitle then
            return title, enabled == true
        end
    end
    return nil
end

local function ManageAvailable()
    if type(DoesPlatformSupportModBrowser) ~= "function" or not DoesPlatformSupportModBrowser() then return false end
    if type(AreUserAddOnsSupported) == "function" and not AreUserAddOnsSupported() then return false end
    return SCENE_MANAGER:GetScene(MANAGE_SCENE) ~= nil
end

local function OpenManage()
    if not ManageAvailable() then return end
    SCENE_MANAGER:Push(MANAGE_SCENE)
end

local function MyAddOn(name)
    for i = 1, #L.MY_ADDONS do
        if L.MY_ADDONS[i].name == name then return L.MY_ADDONS[i] end
    end
    return nil
end

local function MergedTitle(entry)
    local target = MyAddOn(entry.mergedInto)
    return target and target.title or entry.mergedInto
end

local function MergedTargetInstalled(addon, entry)
    if addon.name == entry.mergedInto then return true end
    local target = MyAddOn(entry.mergedInto)
    return target ~= nil and FindAddOn(target) ~= nil
end

local function AddOnRow(addon, entry)
    local function State()
        if entry.name == addon.name then return "installed", addon:Title() end
        local title, enabled = FindAddOn(entry)
        if entry.mergedInto then
            if not title then return "merged", entry.title end
            if MergedTargetInstalled(addon, entry) then
                return "uninstall", title ~= "" and title or entry.title
            end
        end
        if not title then return "missing", entry.title end
        if title == "" then title = entry.title end
        return enabled and "installed" or "off", title
    end

    local function Action()
        local state = State()
        if (state == "off" or state == "uninstall") and ManageAvailable() then
            return OpenManage, "Manage My Add-Ons"
        end
        return nil
    end

    local row = {
        type       = "button",
        name       = function()
            local state, title = State()
            if state == "missing" then return title .. "   " .. STATUS_MISSING end
            if state == "off" then return title .. "   " .. STATUS_OFF end
            if state == "merged" then return title .. "   |c8C8C8CPart of|r " .. MergedTitle(entry) end
            if state == "uninstall" then return title .. "   " .. STATUS_UNINSTALL end
            return title .. "   " .. STATUS_INSTALLED
        end,
        detailsTitle = function()
            local _, title = State()
            return title
        end,
        buttonText = function()
            local _, text = Action()
            return text
        end,
        tooltip    = function()
            local state = State()
            if state == "merged" then
                local text = entry.description .. "\n\nThis is now part of " .. MergedTitle(entry)
                if MergedTargetInstalled(addon, entry) then return text .. ", so you don't need it." end
                return text .. ". Get " .. MergedTitle(entry) .. " instead."
            end
            if state == "uninstall" then
                local text = entry.description .. "\n\nThis is now part of " .. MergedTitle(entry) .. ".\n\n"
                    .. L.Warning("Uninstall it, or it runs twice.")
                if ManageAvailable() then text = text .. "\n\nManage My Add-Ons opens so you can uninstall it." end
                return text
            end
            if state == "off" and ManageAvailable() then
                return entry.description .. "\n\nManage My Add-Ons opens so you can turn it back on."
            end
            return entry.description
        end,
    }
    return setmetatable(row, {
        __index = function(_, key)
            if key == "func" then return (Action()) end
        end,
    })
end

function Kit:InfoMenu(icon, withWhatsNew)
    local options = {}
    if withWhatsNew then options[1] = self:WhatsNewButton() end
    local contact = {
        { type = "header", name = "Contact" },
        {
            type    = "button",
            name    = "Xbox: " .. L.CONTACT.xbox,
            tooltip = "My gamertag. Send me a message or a friend request.",
        },
        {
            type    = "button",
            name    = "Discord: " .. L.CONTACT.discord,
            tooltip = "My Discord name. The period at the end is part of the name, so make sure you add it.",
        },
        { type = "header", name = "My Add-Ons" },
    }
    for i = 1, #contact do options[#options + 1] = contact[i] end
    for i = 1, #L.MY_ADDONS do
        options[#options + 1] = AddOnRow(self, L.MY_ADDONS[i])
    end
    return {
        type    = "submenu",
        name    = "Info",
        icon    = icon or self.infoIcon,
        tooltip = "Has:\n" .. (withWhatsNew and "• What's New in this version\n" or "") .. "• How to contact me\n• My other add-ons",
        options = options,
    }
end

--------------------------------------------------
-- API
--------------------------------------------------
function L:MakeAddon(addon)
    if type(addon) ~= "table" then return addon end
    addon.defaults      = addon.defaults or {}
    addon.charDefaults  = addon.charDefaults or {}
    addon.features      = addon.features or {}
    addon.pendingKeys   = addon.pendingKeys or {}
    for name, fn in pairs(Kit) do
        if addon[name] == nil then addon[name] = fn end
    end
    if addon.SAVED_ACCOUNT_TIP == nil then addon.SAVED_ACCOUNT_TIP = L.SAVED_ACCOUNT_TIP end
    if addon.SAVED_CHARACTER_TIP == nil then addon.SAVED_CHARACTER_TIP = L.SAVED_CHARACTER_TIP end
    if addon.CHARACTER_SETTINGS_TIP == nil then addon.CHARACTER_SETTINGS_TIP = L.CHARACTER_SETTINGS_TIP end
    if addon.FONT_CHOICES == nil then addon.FONT_CHOICES = L.FONT_CHOICES end
    if addon.RainbowText == nil then addon.RainbowText = L.RainbowText end
    return addon
end
