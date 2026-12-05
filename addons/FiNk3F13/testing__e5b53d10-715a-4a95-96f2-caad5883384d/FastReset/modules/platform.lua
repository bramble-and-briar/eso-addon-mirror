-- Console/controller adaptation of m00nyONE's FastReset; no LAM/LSC required.
FastReset.platform = {}
local P=FastReset.platform
local dialogName='FASTRESET_PLATFORM_CONFIRM'
local pending

function P.Initialize()
    ZO_Dialogs_RegisterCustomDialog(dialogName,{
        title={text=function(dialog) return dialog.data.title end},
        mainText={text=function(dialog) return dialog.data.text end},
        buttons={
            {text=SI_DIALOG_YES,callback=function(dialog)
                local request=dialog.data
                if pending~=request then return end
                EVENT_MANAGER:UnregisterForUpdate(FastReset.name.."ConfirmWait")
                request.accepted=true
            end},
            {text=SI_DIALOG_NO,callback=function(dialog) P.Cancel(dialog.data) end},
        },
        finishedCallback=function(dialog)
                local request=dialog.data
                if pending~=request or not request.accepted then return end
                pending=nil
                if request.zone~=GetUnitZoneIndex('player') or request.leader~=GetGroupLeaderUnitTag() then
                    if request.cancel then request.cancel() end
                    return
                end
                request.accept()
        end,
        noChoiceCallback=function(dialog) P.Cancel(dialog.data) end,
        canQueue=false,allowShowOnDead=true,
        gamepadInfo={dialogType=GAMEPAD_DIALOGS.BASIC},
    })
end
function P.Cancel(request)
    if pending~=request then return end
    pending=nil
    EVENT_MANAGER:UnregisterForUpdate(FastReset.name.."ConfirmWait")
    if request.cancel then request.cancel() end
end
function P.IsPending() return pending~=nil end
function P.Confirm(title,text,accept,cancel,waitDuration)
    if pending then
        d('[FastReset] Eine Bestaetigung wartet bereits.')
        return false
    end
    local request={title=title,text=text,accept=accept,cancel=cancel,zone=GetUnitZoneIndex('player'),leader=GetGroupLeaderUnitTag()}
    pending=request
    local deadline=GetGameTimeMilliseconds()+(waitDuration or 5000)
    local function showWhenReady()
        if pending~=request then return end
        if request.zone~=GetUnitZoneIndex('player') or request.leader~=GetGroupLeaderUnitTag() then
            P.Cancel(request)
            return
        end
        if ZO_Dialogs_IsShowingDialog() then
            if GetGameTimeMilliseconds()>=deadline then
                P.Cancel(request)
                d('[FastReset] Bestaetigung blockiert: anderen Dialog schliessen und Reset erneut starten.')
            else
                EVENT_MANAGER:RegisterForUpdate(FastReset.name..'ConfirmWait',250,showWhenReady)
            end
            return
        end
        EVENT_MANAGER:UnregisterForUpdate(FastReset.name..'ConfirmWait')
        ZO_Dialogs_ShowPlatformDialog(dialogName,request)
    end
    showWhenReady()
    return true
end
function P.CancelPending()
    if pending then P.Cancel(pending) end
end

function P.Status()
    local sv=FastReset.savedVariables
    local current,cost,maximum=FastReset.util.getUltimateCost()
    local _,target=FastReset.util.getUltimateTarget()
    d('[FastReset '..FastReset.version..'] '..(sv.enabled and 'AN' or 'AUS')
        ..' | Todesgrenze '..tostring(FastReset.Share.MAXDEATHCOUNT.VALUE)
        ..' | Ulti-Haus '..(sv.autoPortToUltiHouseEnabled and 'AN' or 'AUS')
        ..' | Schnell '..(sv.speedyMode and 'AN' or 'AUS')
        ..' | Rolle '..(IsUnitGroupLeader('player') and 'Leader' or 'Mitglied')
        ..' | Direktreise '..(type(FastTravelToNode)=='function' and 'verfuegbar' or 'nicht verfuegbar'))
    d('[FastReset] Ulti '..tostring(current)..' | Ziel '..tostring(target or 'unbekannt')
        ..' | Maximum '..tostring(maximum)..' | Faehigkeitskosten '..tostring(cost)
        ..' | Bis 400 auffuellen '..(sv.autoPortToUltiHouseWithMaxUltimate and 'AN' or 'AUS'))
    local phase,reason=FastReset.ResetQueue.GetStatus()
    d('[FastReset] Reset: '..phase..' '..reason)
    d('[FastReset] Rueckreise: '..(FastReset.Shared.needUltiPreperation and 'Ulti-Vorbereitung laeuft' or (FastReset.Member.returnState or 'nicht gestartet'))
        ..' | Instanz '..tostring(FastReset.ZoneID)..' | Reset bestaetigt '..tostring(FastReset.Share.RESETREADY.VALUE==1))
    if CanPlayerChangeGroupDifficulty then
        local allowed,reason=CanPlayerChangeGroupDifficulty()
        if not allowed then
            d('[FastReset] ESO sperrt den Schwierigkeitswechsel: '..tostring(GetString('SI_GROUPDIFFICULTYCHANGEREASON',reason)))
        end
    end
end

function P.RegisterRadial()
    if not LibRadialMenu then return end
    LibRadialMenu:RegisterAddon('fastreset','FastReset')
    local icon='/esoui/art/guild/gamepad/gp_guild_menuicon_leaveguild.dds'
    local function entry(name,id,callback,description)
        LibRadialMenu:RegisterEntry('fastreset',name,id,icon,callback,description or name)
    end
    entry('FastReset AN/AUS','toggle',FastReset.toggle)
    entry('Gemeinsamen Reset starten (Lead)','run',function() FastReset.cmd.run('') end,
        'Lead fordert alle aktivierten FastReset-Teilnehmer zum Verlassen auf. Danach Reset und Rueckreise.')
    entry('Instanz verlassen (nur ich)','leave',function() FastReset.cmd.run('leave') end)
    entry('Instanz zuruecksetzen (Lead)','reset',FastReset.Leader.ResetInstance)
    entry('Zum Gruppenleiter reisen','leader',JumpToGroupLeader)
    entry('Zum gespeicherten Raid reisen','back',FastReset.portToLastValidZone)
    entry('Zum Ulti-Haus reisen','ulti',FastReset.Shared.PortToUltiHouse)
    entry('Aktuelles Haus als Ulti-Haus','sethome',FastReset.SetUltiHome)
    entry('Status anzeigen','status',P.Status)
end
