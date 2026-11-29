FastReset.cmd = {Commands={}}
local F=FastReset
function F.cmd.run(args)
    args=(args or ''):lower():gsub('%s+',' '):match('^%s*(.-)%s*$')
    if args=='enable' or args=='on' then F.enable()
    elseif args=='disable' or args=='off' then F.disable()
    elseif args=='toggle' then F.toggle()
    elseif args=='status' or args=='version' then F.platform.Status()
    elseif args=='ulti' then F.Shared.PortToUltiHouse()
    elseif args=='leader' then JumpToGroupLeader()
    elseif args=='pb' or args=='portback' then F.portToLastValidZone()
    elseif args=='leave' then
        if CanExitInstanceImmediately() then ExitInstanceImmediately() else F.debug(GetString(FASTRESET_ERROR_NOTININSTANCE)) end
    elseif args=='reset' then F.Leader.ResetInstance()
    elseif args=='set ulti' then F.SetUltiHome()
    elseif args:match('^set deaths ') then
        local n=tonumber(args:match('^set deaths (.+)$'))
        if not n or n%1~=0 or n<1 or n>48 then d('[FastReset] Todesgrenze: ganze Zahl von 1 bis 48.'); return end
        if not IsUnitGroupLeader('player') then F.debug(GetString(FASTRESET_ERROR_NOT_LEADER)); return end
        F.Share.MAXDEATHCOUNT.VALUE=n; F.savedVariables.maxDeathCount=n
    elseif args=='' then F.Leader.RequestGroupReset()
    else d('[FastReset] /fr enable, disable, status, reset, ulti, leader, leave, pb, set ulti, set deaths 1-48') end
end
function F.cmd.createSlashCommands()
    SLASH_COMMANDS['/fr']=F.cmd.run
    SLASH_COMMANDS['/fastreset']=F.cmd.run
end
