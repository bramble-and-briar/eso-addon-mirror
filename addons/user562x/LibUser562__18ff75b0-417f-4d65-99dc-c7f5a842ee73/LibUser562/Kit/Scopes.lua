local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local CopyValue = P.CopyValue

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
