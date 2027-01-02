-- Small read-only diagnostic for inspecting a chosen raw API tile reference.
-- Does not enumerate a catalogue, calculate placements, load any images,
-- change selected maps, or alter live QR/map-watch timers and commands.
local function call(fn,...)
    if type(fn)~='function' then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return a,b end
    return nil
end

local function integer(n)
    return type(n)=='number' and n>0 and n<2147483648 and n==math.floor(n)
end

local function currentMap()
    if call(DoesCurrentMapMatchMapForPlayerLocation)~=true then return nil end
    local id=call(GetCurrentMapId)
    if integer(id) then return id end
    return nil
end

local function inspect(args)
    local index=type(args)=='string' and args:match('^%s*(%d+)%s*$') or nil
    index=index and tonumber(index)
    if not integer(index) then
        d('TCC TILE: usage /tcctileinfo <API index>');return
    end
    local map=currentMap()
    if not map then d('TCC TILE: player map not confirmed');return end
    local cols,rows=call(GetMapNumTilesForMapId,map)
    if not integer(cols) or not integer(rows) then cols,rows=call(GetMapNumTiles) end
    if not integer(cols) or not integer(rows) then
        d('TCC TILE: tile count unavailable');return
    end
    if index>cols*rows then d('TCC TILE: index outside current tile count');return end
    local filename=call(GetMapTileTextureForMapId,map,index)
    if type(filename)~='string' or filename=='' then
        filename=call(GetMapTileTexture,index)
    end
    if currentMap()~=map then d('TCC TILE: map changed; retry');return end
    if type(filename)~='string' or filename=='' then
        d('TCC TILE: raw filename unavailable');return
    end
    d(string.format('TCC TILE: map %d | API index %d | %s',map,index,filename))
end

SLASH_COMMANDS['/tcctileinfo']=function(args)
    local ok=pcall(inspect,args)
    if not ok then d('TCC TILE: diagnostic unavailable') end
end
