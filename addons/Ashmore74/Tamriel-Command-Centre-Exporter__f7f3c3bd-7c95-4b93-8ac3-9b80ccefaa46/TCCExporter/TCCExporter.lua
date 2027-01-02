local atlasCurrent, atlasEscape
local atlasSuffix = ""
local atlasMap = nil
local active, seq = false, 0
local status, lastNotice, lastTime = 'Idle', nil, 0
local function report(msg, force)
    status = msg
    local now = GetFrameTimeMilliseconds()
    if force or (msg ~= lastNotice and now-lastTime >= 3000) then
        d('TCC: '..msg); lastNotice=msg; lastTime=now
    end
end
local function stop()
    active=false
    EVENT_MANAGER:UnregisterForUpdate('TCCLive')
    report('Stopped; close native QR window manually',true)
end
local function render(packet)
    local cmd=SLASH_COMMANDS['/qrcode']
    assert(type(cmd)=='function','LibQRC /qrcode unavailable')
    cmd(packet)
end
local function tick()
    local stage='map check'
    local ok,err=pcall(function()
        if not DoesCurrentMapMatchMapForPlayerLocation() then
            report('Paused: current map does not match player location'); return
        end
        stage='coordinates'
        local x,y,h=GetMapPlayerPosition('player')
        local map=GetCurrentMapId()
        local zone=GetZoneId(GetUnitZoneIndex('player'))
        assert(type(x)=='number' and type(y)=='number' and x>0 and x<1 and y>0 and y<1,'Invalid coordinates: '..tostring(x)..', '..tostring(y))
        assert(type(map)=='number' and map>0 and type(zone)=='number' and zone>0,'Invalid map or zone')
        if type(h)~='number' then h=GetPlayerCameraHeading() end
        assert(type(h)=='number','Heading unavailable')
        stage='QR render'
        seq=seq+1
        if atlasMap~=map or atlasSuffix=='' then
            atlasSuffix=''; atlasMap=map
            pcall(function()
                local id,c,r,first,last=atlasCurrent()
                local prefix=first:lower():match('^(art/maps/[%w_/%-]+)_0%.dds$')
                if id~=map or not prefix or c*r>65536 or last:lower()~=prefix..'_'..(c*r-1)..'.dds' then return end
                for i=1,c*r do
                    local fn=GetMapTileTextureForMapId or GetMapTileTexture
                    local value
                    if GetMapTileTextureForMapId then value=fn(map,i) else value=fn(i) end
                    if type(value)~='string' or value:lower()~=prefix..'_'..(i-1)..'.dds' then return end
                end
                atlasSuffix=string.format('|%d|%d|%s',c,r,prefix)
            end)
        end
        render(string.format('TCC9|%d|%d|%.5f|%.5f|%.4f|%d',zone,map,x,y,h,seq)..atlasSuffix)
        status=string.format('Live: zone %d map %d X %.5f Y %.5f heading %.4f',zone,map,x,y,h)
        if lastNotice~='Live' then d('TCC: '..status); lastNotice='Live' end
    end)
    if not ok then
        report(stage..': '..tostring(err))
    end
end
SLASH_COMMANDS['/tcclive']=function()
    if active then stop(); return end
    active=true; lastNotice=nil; lastTime=-3000
    report('Starting v0.2.3',true)
    lastTime=-3000
    tick()
    EVENT_MANAGER:RegisterForUpdate('TCCLive',5000,tick)
end
SLASH_COMMANDS['/tccstop']=stop
SLASH_COMMANDS['/tccstatus']=function() d('TCC v0.2.3: '..status) end
SLASH_COMMANDS['/tcctest']=function()
    stop()
    local ok,err=pcall(render,'TCC-TEST-023')
    if ok then report('Native static QR requested',true) else report('QR error: '..tostring(err),true) end
end
SLASH_COMMANDS['/tccqrcheck']=SLASH_COMMANDS['/tcctest']

-- Atlas evidence commands (additive; the original live TCC9 protocol is unchanged).
-- Per-map diagnostic avoids inaccessible Xbox catalogue SavedVariables.
local function atlasCall(fn,...)
    if type(fn)~='function' then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
    return nil
end
atlasEscape=function(value)
    return (tostring(value or ''):gsub('([^%w%-%_%.%~%/])',function(c) return string.format('%%%02X',string.byte(c)) end))
end
atlasCurrent=function()
    local map=atlasCall(GetCurrentMapId)
    assert(type(map)=='number' and map>0,'No valid current map')
    local cols,rows=atlasCall(GetMapNumTilesForMapId,map)
    if type(cols)~='number' or type(rows)~='number' or cols<1 or rows<1 then cols,rows=atlasCall(GetMapNumTiles) end
    assert(type(cols)=='number' and type(rows)=='number' and cols>=1 and rows>=1,'Map tile dimensions unavailable')
    local first=atlasCall(GetMapTileTextureForMapId,map,1)
    if type(first)~='string' or first=='' then first=atlasCall(GetMapTileTexture,1) end
    local last=atlasCall(GetMapTileTextureForMapId,map,cols*rows)
    if type(last)~='string' or last=='' then last=atlasCall(GetMapTileTexture,cols*rows) end
    assert(type(first)=='string' and first~='','Map texture identity unavailable')
    local name=atlasCall(GetMapNameById,map)
    if type(name)~='string' or name=='' then name=atlasCall(GetMapName) end
    return map,cols,rows,first,last or '',name or ''
end
SLASH_COMMANDS['/tccatlasdump']=function(args)
    local ok,err=pcall(function()
        local map,cols,rows,first,last,name=atlasCurrent()
        local packet=string.format('TCCA1|%d|%d|%d|%s|%s|%s',map,cols,rows,atlasEscape(name),atlasEscape(first),atlasEscape(last))
        d(string.format('TCC ATLAS: map %d | %s | %d x %d tiles',map,name,cols,rows))
        d('TCC ATLAS: first '..first)
        d('TCC ATLAS: last '..last)
        if type(args)=='string' and args:lower():match('^%s*qr%s*$') then
            if active then d('TCC ATLAS: live tracking is running; use /tccstop before requesting the diagnostic QR.');return end
            render(packet)
            d('TCC ATLAS: diagnostic QR ready. Use /tcclive to resume tracking.')
        end
    end)
    if not ok then d('TCC ATLAS ERROR: '..tostring(err)) end
end
