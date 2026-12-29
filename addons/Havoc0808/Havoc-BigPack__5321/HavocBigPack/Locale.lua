-- Havoc BigPack: one shared language preference, independent of game language.
local A="HavocBigPack"
local EM=EVENT_MANAGER
local cfg
HavocBigPackLocale={}
function HavocBigPackLocale.IsGerman()
    local lang=cfg and cfg.language or "auto"
    if lang=="auto" then lang=GetCVar("language.2") end
    return lang=="de"
end
function HavocBigPackLocale.CanEditHUD() return not (cfg and cfg.lockHUD) end
function HavocBigPackLocale.Get() return cfg and cfg.language or "auto" end
function HavocBigPackLocale.Set(lang)
    if cfg and (lang=="de" or lang=="en" or lang=="auto") then
        cfg.language=lang
        d(HavocBigPackLocale.IsGerman() and "BigPack: Sprache gespeichert. /reloadui zum Anwenden." or "BigPack: Language saved. /reloadui to apply.")
    end
end
EM:RegisterForEvent(A.."Locale",EVENT_ADD_ON_LOADED,function(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A.."Locale",EVENT_ADD_ON_LOADED)
    cfg=ZO_SavedVars:NewAccountWide("HavocBigPackSettings",1,"Locale",{language="auto",lockHUD=false})
    SLASH_COMMANDS["/havocbigpacklanguage"]=HavocBigPackLocale.Set
    SLASH_COMMANDS["/havocbigpackhudlock"]=function(arg)cfg.lockHUD=arg=="an" or (arg~="aus" and not cfg.lockHUD)end
end)
