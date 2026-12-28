PBSS = PBSS or {}

local ADDON_NAME = 'PBsSoundSong'
local AUTO_UPDATE_NAME = 'PBsSoundSongAuto'
local AUTO_INTERVAL_MS = 1500
local Player = PBSS.Player
local saved

-- Every audible key of SOUNDS in name order. The position is the number shown to the player, so
-- filtering never renumbers anything: a number noted down earlier still means the same sound.
local catalog
local filter = ''
local current = 0 -- number of the sound heard last; 0 before the first one
local autoRunning = false

local function Say(text)
    CHAT_ROUTER:AddSystemMessage('[Sound Song] ' .. text)
end

local function StopAll()
    Player.Stop()
    EVENT_MANAGER:UnregisterForUpdate(AUTO_UPDATE_NAME)
    autoRunning = false
end

local function PlaySong(number)
    StopAll()
    local song = PBSS.Songs[number]
    local notes, missing = Player.Compile(song, saved.slots)
    if #missing > 0 then
        local names = {}
        for _, slot in ipairs(missing) do
            names[#names + 1] = PBSS.SlotLabels[slot] .. '(' .. slot .. ')'
        end
        Say(song.name .. '：音が未設定です → ' .. table.concat(names, ' '))
        Say('/pbs auto で試聴し、/pbs set c 番号 のように割り当ててください')
        return
    end
    Say('再生：' .. song.name)
    Player.Play(notes, function(dropped)
        if dropped > 0 then Say('処理落ちで飛ばした音：' .. dropped) end
    end)
end

local function GetCatalog()
    if not catalog then
        catalog = {}
        for key, soundId in pairs(SOUNDS) do
            if type(key) == 'string' and soundId ~= 'No_Sound' then
                catalog[#catalog + 1] = key
            end
        end
        table.sort(catalog)
    end
    return catalog
end

local function Matches(number)
    return GetCatalog()[number]:lower():find(filter, 1, true) ~= nil
end

-- A filter that matches nothing is reported and dropped, so a typo leaves the last one in place.
local function SetFilter(text)
    local previous = filter
    filter = text
    local count = 0
    for number = 1, #GetCatalog() do
        if Matches(number) then count = count + 1 end
    end
    Say(string.format('%s：%d件', text == '' and '全部の音' or text, count))
    if count == 0 then
        filter = previous
        return false
    end
    current = 0
    return true
end

-- The next matching number in the given direction, or nil past the end of the catalog.
local function FindNext(from, direction)
    local number = from + direction
    while number >= 1 and number <= #GetCatalog() do
        if Matches(number) then return number end
        number = number + direction
    end
end

local function Audition(number)
    current = number
    local key = GetCatalog()[number]
    PlaySound(SOUNDS[key])
    Say(string.format('%d %s', number, key))
end

local function Browse(direction)
    StopAll()
    local number = FindNext(current, direction)
        or FindNext(direction > 0 and 0 or #GetCatalog() + 1, direction)
    if number then Audition(number) end
end

local function ParseNumber(text)
    local number = tonumber(text)
    if number and GetCatalog()[number] then return number end
    Say('番号は 1〜' .. #GetCatalog() .. ' で指定してください')
end

local function Replay(argument)
    StopAll()
    if argument ~= '' then
        local number = ParseNumber(argument)
        if number then Audition(number) end
    elseif current > 0 then
        Audition(current)
    else
        Browse(1)
    end
end

local function AutoStep()
    local number = FindNext(current, 1)
    if number then
        Audition(number)
    else
        StopAll()
        current = 0
        Say('自動試聴：最後まで鳴らしました')
    end
end

-- No argument carries on from the last sound, a number starts there, anything else is a filter.
local function StartAuto(argument)
    StopAll()
    if argument:match('^%d+$') then
        local number = ParseNumber(argument)
        if not number then return end
        filter, current = '', number - 1
    elseif argument ~= '' and not SetFilter(argument) then
        return
    end
    Say('自動試聴を開始（/pbs で停止、/pbs auto で続きから）')
    autoRunning = true
    EVENT_MANAGER:RegisterForUpdate(AUTO_UPDATE_NAME, AUTO_INTERVAL_MS, AutoStep)
    AutoStep()
end

-- "c" takes the sound heard last, "c 123" takes that number. Neither interrupts the audition.
local function Assign(argument)
    local slot, numberText = argument:match('^(%S*)%s*(.*)$')
    if not PBSS.SlotLabels[slot] then
        Say('割り当て先：' .. table.concat(PBSS.SlotOrder, ' '))
        return
    end
    local number = current
    if numberText ~= '' then
        number = ParseNumber(numberText)
        if not number then return end
    elseif current == 0 then
        Say('番号を付けるか、先に /pbs auto で音を鳴らしてください')
        return
    end
    saved.slots[slot] = GetCatalog()[number]
    Say(string.format('%s(%s) = %d %s', PBSS.SlotLabels[slot], slot, number, saved.slots[slot]))
end

local function ShowHelp()
    Say('/pbs：リズム曲（再生中は停止）　/pbs 2：きらきら星　/pbs 3：歓喜の歌')
    Say('/pbs auto：自動試聴　/pbs auto 文字：絞り込んで試聴　/pbs auto 番号：途中から')
    Say('/pbs r 番号：その音を鳴らす　/pbs n・p：次・前の音　/pbs find 文字：絞り込み')
    Say('/pbs set c 番号：割り当て　/pbs list：割り当て一覧　/pbs reset：初期化')
end

local function OnCommand(text)
    local command, argument = text:lower():match('^%s*(%S*)%s*(.-)%s*$')
    if command == '' then
        if Player.IsPlaying() or autoRunning then StopAll() else PlaySong(1) end
    elseif PBSS.Songs[tonumber(command)] then
        PlaySong(tonumber(command))
    elseif command == 'auto' then StartAuto(argument)
    elseif command == 'n' then Browse(1)
    elseif command == 'p' then Browse(-1)
    elseif command == 'r' then Replay(argument)
    elseif command == 'find' then
        StopAll()
        if SetFilter(argument) then Browse(1) end
    elseif command == 'set' then Assign(argument)
    elseif command == 'list' then
        for _, slot in ipairs(PBSS.SlotOrder) do
            Say(slot .. ' ' .. PBSS.SlotLabels[slot] .. '：' .. (saved.slots[slot] or '未設定'))
        end
    elseif command == 'reset' then
        saved.slots = ZO_ShallowTableCopy(PBSS.DefaultSlots)
        Say('割り当てを初期化しました')
    else
        ShowHelp()
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    saved = ZO_SavedVars:NewAccountWide('PBsSoundSongSavedVariables', 1, nil, { slots = PBSS.DefaultSlots })
    SLASH_COMMANDS['/pbs'] = OnCommand
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_DEACTIVATED, StopAll)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
