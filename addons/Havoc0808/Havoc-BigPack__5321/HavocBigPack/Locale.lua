local type = type
-- Havoc BigPack: one shared language preference, independent of game language.
local A="HavocBigPack"
local EM=EVENT_MANAGER
local cfg
HavocBigPack={}
HavocBigPack.Locale={}
-- Server-specific account-wide profiles. The first server inherits the old settings once.
-- The old Default profile stays untouched for rollback; each server then saves independently.
local function copySaved(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, entry in pairs(value) do result[key] = copySaved(entry) end
    return result
end
function HavocBigPack.NewWorldSavedVars(var, version, namespace, defaults)
    local world, account = GetWorldName(), GetDisplayName()
    if type(world) ~= "string" or world == "" or type(account) ~= "string" or account == "" then
        return ZO_SavedVars:NewAccountWide(var,version,namespace,defaults)
    end
    local profile = "World:" .. world
    local raw = _G[var]
    local legacy = type(raw) == "table" and raw.Default and raw.Default[account]
    if type(legacy) == "table" and type(legacy["$AccountWide"]) == "table" then
        local owner = legacy["$HavocWorldMigration"]
        if owner == nil then
            raw[profile] = raw[profile] or {}
            raw[profile][account] = raw[profile][account] or {}
            if raw[profile][account]["$AccountWide"] == nil then
                raw[profile][account]["$AccountWide"] = copySaved(legacy["$AccountWide"])
            end
            legacy["$HavocWorldMigration"] = profile
        end
    end
    -- Initialise the account parent before namespace modules so later root settings cannot erase them.
    if namespace then ZO_SavedVars:NewAccountWide(var,version,nil,{},profile,account) end
    return ZO_SavedVars:NewAccountWide(var,version,namespace,defaults,profile,account)
end
-- Older personal imports must never populate a different megaserver.
function HavocBigPack.IsLegacyWorld(var)
    local world, account = GetWorldName(), GetDisplayName()
    local raw = _G[var]
    local legacy = type(raw) == "table" and raw.Default and raw.Default[account]
    local owner = type(legacy) == "table" and legacy["$HavocWorldMigration"]
    return not owner or type(world) ~= "string" or world == "" or owner == "World:" .. world
end
function HavocBigPack.Locale.IsGerman()
    local lang=cfg and cfg.language or "auto"
    if lang=="auto" then lang=GetCVar("language.2") end
    return lang=="de"
end
function HavocBigPack.Locale.CanEditHUD() return not (cfg and cfg.lockHUD) end
function HavocBigPack.Locale.Get() return cfg and cfg.language or "auto" end
function HavocBigPack.Locale.Set(lang)
    if cfg and (lang=="de" or lang=="en" or lang=="auto") then
        cfg.language=lang
        d(HavocBigPack.Locale.IsGerman() and "BigPack: Sprache gespeichert. /reloadui zum Anwenden." or "BigPack: Language saved. /reloadui to apply.")
    end
end
EM:RegisterForEvent(A.."Locale",EVENT_ADD_ON_LOADED,function(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A.."Locale",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Locale",{language="auto",lockHUD=false})
    SLASH_COMMANDS["/havocbigpacklanguage"]=HavocBigPack.Locale.Set
    SLASH_COMMANDS["/havocbigpackhudlock"]=function(arg)cfg.lockHUD=arg=="an" or (arg~="aus" and not cfg.lockHUD)end
end)
