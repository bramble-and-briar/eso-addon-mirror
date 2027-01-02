-- Independent read-only map identity watcher. Does not alter TCCLive, QR packets,
-- the selected map, the existing slash commands, textures or player coordinates.
local UPDATE = 'TCCMapWatch'
local enabled, lastMap, lastSummary = false, nil, nil

local function call(fn,...)
    if type(fn) ~= 'function' then return nil end
    local ok,a,b = pcall(fn,...)
    if ok then return a,b end
    return nil
end

local function positiveInteger(n)
    return type(n)=='number' and n>0 and n<2147483648 and n==math.floor(n)
end

local function observe()
    if not enabled or call(DoesCurrentMapMatchMapForPlayerLocation) ~= true then return end
    local map = call(GetCurrentMapId)
    if not positiveInteger(map) or map == lastMap then return end
    local name = call(GetMapNameById,map)
    if type(name)~='string' or name=='' then name=call(GetMapName) end
    local cols,rows = call(GetMapNumTilesForMapId,map)
    if not positiveInteger(cols) or not positiveInteger(rows) then
        cols,rows = call(GetMapNumTiles)
    end
    if type(name)~='string' or name=='' or not positiveInteger(cols) or not positiveInteger(rows) then
        return -- Retry next poll; never invent missing metadata.
    end
    -- Check the map is still the player's map after metadata queries.
    if call(DoesCurrentMapMatchMapForPlayerLocation) ~= true or call(GetCurrentMapId) ~= map then return end
    local summary = string.format('map %d | %s | %d x %d tiles',map,name,cols,rows)
    d('TCC MAP: '..summary)
    lastMap,lastSummary=map,summary
end

local function tick()
    -- Metadata failures must never interfere with the independent live tracker.
    pcall(observe)
end

local function enable()
    if enabled then return end
    enabled,lastMap=true,nil
    EVENT_MANAGER:RegisterForUpdate(UPDATE,5000,tick)
    tick()
end

local function disable()
    if not enabled then return end
    enabled=false
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
end

SLASH_COMMANDS['/tccmapwatch']=function(args)
    local mode=''
    if type(args)=='string' then mode=args:lower():match('^%s*(%a*)%s*$') end
    if mode=='status' then
        d('TCC MAP WATCH: '..(enabled and 'on' or 'off')..'; last confirmed: '..(lastSummary or 'none'))
    elseif mode=='on' then
        enable();d('TCC MAP WATCH: on')
    elseif mode=='off' then
        disable();d('TCC MAP WATCH: off')
    elseif mode=='' then
        if enabled then disable();d('TCC MAP WATCH: off') else enable();d('TCC MAP WATCH: on') end
    else
        d('TCC MAP WATCH: /tccmapwatch on | off | status')
    end
end

-- Automatically observe map changes after the add-on loads; no change to /tcclive.
enable()
