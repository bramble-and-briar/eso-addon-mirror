-- Shared console-addon settings/profile conventions for Not My Crown.
local F = {
    id = "NotMyCrown",
    savedPrefix = "NotMyCrown",
    displayName = "Tea & Toast - Not My Crown",
    version = "0.1.3",
    accountOnly = false,
    defaultAccountWide = true,
}
_G.NotMyCrown_Framework = F

local function Copy(value)
    if type(value) ~= "table" then return value end
    local meta = getmetatable(value)
    if meta and type(meta.__index) == "table" then value = meta.__index end
    local result = {}
    for key, item in pairs(value) do
        if type(item) ~= "function" then result[key] = Copy(item) end
    end
    return result
end

function F:ReadScope()
    if not self.scope then
        self.scope = ZO_SavedVars:NewCharacterIdSettings(
            self.savedPrefix .. "_FrameworkScopeSV", 1, nil,
            { accountWide = self.defaultAccountWide }
        )
        self.activeAccountWide = self.scope.accountWide ~= false
    end
    return self.scope
end

function F:NewScopedSettings(name, version, defaults)
    self:ReadScope()
    local account = ZO_SavedVars:NewAccountWide(name, version, nil, defaults)
    if self.activeAccountWide then return account end
    return ZO_SavedVars:NewCharacterIdSettings(name, version, nil, Copy(account))
end

function F:AddProfileControls(menu)
    local L = LibHarvensAddonSettings
    if not L or not menu or menu._notMyCrownProfileAdded then return end
    menu._notMyCrownProfileAdded = true
    self:ReadScope()
    menu:AddSetting({ type = L.ST_SECTION, subMenu = false, label = "Settings Profile" })
    menu:AddSetting({ type = L.ST_LABEL, label = self.displayName .. " " .. self.version })
    menu:AddSetting({
        type = L.ST_CHECKBOX,
        label = "Use Account-wide Settings",
        tooltip = "On shares crown preferences across characters. Off gives this character its own copy. Choose Apply Settings Profile to activate a change.",
        getFunction = function() return self.scope.accountWide ~= false end,
        setFunction = function(value) self.scope.accountWide = value == true end,
        default = true,
    })
    menu:AddSetting({
        type = L.ST_LABEL,
        label = function()
            return self.activeAccountWide == (self.scope.accountWide ~= false)
                and "Settings profile is active."
                or "Profile change pending: apply or reload to activate."
        end,
    })
    menu:AddSetting({
        type = L.ST_BUTTON,
        label = "Apply Settings Profile (Reload UI)",
        buttonText = "Apply and Reload",
        clickHandler = function() if ReloadUI then ReloadUI("ingame") end end,
    })
end

function F:RemoveFooter(menu)
    if not menu or type(menu.settings) ~= "table" then return end
    for index = #menu.settings, 1, -1 do
        local setting = menu.settings[index]
        local label = setting.labelText or setting.label
        local tooltip = setting.tooltipText or setting.tooltip
        local isSignature = self.signature ~= nil and label == self.signature
        local isContact = self.contact ~= nil and label == "Contact" and tooltip == self.contact
        if isSignature or isContact then
            if menu.RemoveSettings then menu:RemoveSettings(index, 1) else table.remove(menu.settings, index) end
        end
    end
end

function F:AddFooter(menu)
    local L = LibHarvensAddonSettings
    if not L or not menu then return end
    self:RemoveFooter(menu)
    self.signature = "|cFFD700Built on tea, toast and ADHD – tested live on PS5.|r\n" ..
        "|cB427D3Su|c546D6Aga|c889764Co|cDA34CDma|r"
    self.contact = "Found an error or need to contact me about Tea & Toast - Not My Crown?\n\n" ..
        "PlayStation User / PSN: SugaComa\n" ..
        "Email: eso.addons@rik-sprint.co.uk or use the contact form at www.rik-sprint.co.uk/contact"
    menu:AddSetting({ type = L.ST_SECTION, subMenu = false, label = self.signature })
    menu:AddSetting({ type = L.ST_LABEL, label = "Contact", tooltip = self.contact })
end
