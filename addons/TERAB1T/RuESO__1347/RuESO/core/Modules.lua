--[[
    Module system.

    A module declares which options control it and installs its hooks lazily,
    only once at least one of those options is enabled. Hooks are never removed:
    when an option goes back to Russian-only they simply stop changing anything,
    so options can be toggled without reloading the UI.

    Module definition fields:
        options          - list of option keys;
        requiresDatabase - whether an up-to-date names database is required;
        Install(self, fromOptionChange) - one-time hook installation;
                           fromOptionChange is true when an option was just
                           turned on (Refresh follows right away, so Install
                           need not redraw anything itself);
        Refresh(self, key, value, oldValue) - UI refresh after an option change.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks

local modules = {}
local modulesByName = {}
RuESO.modules = modulesByName

local Module = {}
Module.__index = Module

function RuESO:NewModule(name, definition)
    assert(not modulesByName[name], "Duplicate module " .. name)
    local module = setmetatable(definition, Module)
    module.name = name
    module.installed = false
    modules[#modules + 1] = module
    modulesByName[name] = module
    return module
end

function Module:IsWanted()
    for _, key in ipairs(self.options) do
        if Util.IsEnabled(RuESO:GetOption(key)) then
            return true
        end
    end
    return false
end

function Module:CanRun()
    if not RuESO.IsRussianClient() then
        return false
    end
    if self.requiresDatabase and not RuESO.Database:IsReady() then
        return false
    end
    return true
end

function Module:TryInstall(fromOptionChange)
    if self.installed or not self:IsWanted() or not self:CanRun() then
        return self.installed
    end
    -- The flag is set up front: on error some hooks may already be in place,
    -- and installing again would hook them twice.
    self.installed = true
    self:Install(fromOptionChange == true)
    return true
end

function Module:Install()
end

function Module:Refresh()
end

-- Subscribes all modules to option changes, then installs the required ones.
-- A failed install does not stop the others; the first error is raised after
-- all of them.
function RuESO:InitializeModules()
    for _, module in ipairs(modules) do
        for _, key in ipairs(module.options) do
            self:OnOptionChanged(key, function(changedKey, value, oldValue)
                -- Also refresh right after the first install: windows that are
                -- already open were drawn without the hooks.
                if module:TryInstall(true) then
                    module:Refresh(changedKey, value, oldValue)
                end
            end)
        end
    end
    local firstError
    for _, module in ipairs(modules) do
        local ok, err = Hooks.ProtectedCall(module.TryInstall, module)
        if not ok and not firstError then
            firstError = err
        end
    end
    if firstError then
        error(firstError, 0)
    end
end
