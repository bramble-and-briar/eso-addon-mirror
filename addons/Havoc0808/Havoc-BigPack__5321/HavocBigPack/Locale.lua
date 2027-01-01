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

-- A physical-reference layout for Havoc's own HUD, independent of ESO's input-mode scale.
-- Native menu and input settings are not changed. Positions remain in the original UI's units.
local stable={}
HavocBigPack.StableUI=stable
local tracked,reference,current,logicalW,logicalH,pending={},nil,nil,nil,nil,false
local function validScale(v) return type(v)=="number" and v>0 and v<10 end
local function actualScale()
    local v=GetUIGlobalScale()
    return validScale(v) and v or 1
end
local function ratio() return reference/current end
local function init()
    if reference then return end
    local profile=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"StableUI",{})
    current=actualScale()
    reference=validScale(profile.referenceScale) and profile.referenceScale or current
    profile.referenceScale=reference
    logicalW,logicalH=GuiRoot:GetWidth()/ratio(),GuiRoot:GetHeight()/ratio()
end
local function apply(control,record)
    if record.scale then control:SetScale(record.scale*ratio()) end
    if record.point then
        local factor=record.relative==GuiRoot and ratio() or 1
        control:ClearAnchors()
        control:SetAnchor(record.point,record.relative,record.relativePoint,record.x*factor,record.y*factor)
    end
end
local function refresh(bounds)
    init();current=actualScale()
    if bounds then logicalW,logicalH=GuiRoot:GetWidth()/ratio(),GuiRoot:GetHeight()/ratio() end
    for control,record in pairs(tracked) do apply(control,record) end
end
local function changed()
    refresh(false)
    if pending then return end
    pending=true
    -- Some engine builds apply the new root dimensions after the mode event.
    zo_callLater(function() pending=false;refresh(true) end,50)
end
function stable.Ratio() init();return ratio() end
function stable.Width() init();return logicalW end
function stable.Height() init();return logicalH end
function stable.Mouse()
    local x,y=GetUIMousePosition();local r=stable.Ratio()
    return x and x/r,y and y/r
end
function stable.Left(c) return c:GetLeft()/stable.Ratio() end
function stable.Top(c) return c:GetTop()/stable.Ratio() end
function stable.Center(c)
    local x,y=c:GetCenter();local r=stable.Ratio()
    return x and x/r,y and y/r
end
function stable.Create(manager,name)
    init();local c=manager:CreateTopLevelWindow(name)
    local record={scale=1};tracked[c]=record;apply(c,record);return c
end
function stable.SetScale(c,scale)
    init();local record=tracked[c] or {};tracked[c]=record;record.scale=scale;apply(c,record)
end
function stable.Anchor(c,point,relative,relativePoint,x,y)
    init();local record=tracked[c] or {};tracked[c]=record
    record.point,record.relative,record.relativePoint,record.x,record.y=point,relative,relativePoint,x,y
    apply(c,record)
end
function stable.Forget(c) tracked[c]=nil end
for _,event in ipairs({EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,EVENT_SCREEN_RESIZED,EVENT_ALL_GUI_SCREENS_RESIZED}) do
    EM:RegisterForEvent(A.."StableUI"..tostring(event),event,changed)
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
