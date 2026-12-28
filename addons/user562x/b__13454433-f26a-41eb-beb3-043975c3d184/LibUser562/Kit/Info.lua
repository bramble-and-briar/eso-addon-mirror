local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local MANAGE_SCENE = P.MANAGE_SCENE
local STATUS_INSTALLED = P.STATUS_INSTALLED
local STATUS_OFF = P.STATUS_OFF
local STATUS_MISSING = P.STATUS_MISSING
local STATUS_UNINSTALL = P.STATUS_UNINSTALL
local Kit = P.Kit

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
