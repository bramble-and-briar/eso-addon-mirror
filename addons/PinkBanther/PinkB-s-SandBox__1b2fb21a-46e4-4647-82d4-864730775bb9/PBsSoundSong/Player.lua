PBSS = PBSS or {}

local Player = {}
PBSS.Player = Player

local UPDATE_NAME = 'PBsSoundSongPlayer'
-- After a hitch, a note this late is dropped. Otherwise every missed note would fire at once.
local MAX_LATE_MS = 120

-- Returns the notes in time order, and the slots the song needs that have no usable sound.
function Player.Compile(song, slots)
    local notes, missing, seen = {}, {}, {}
    for _, track in ipairs(song.tracks) do
        local step = 0
        for char in track:gsub('%s', ''):gmatch('.') do
            if char ~= '.' then
                if not slots[char] then char = PBSS.FallbackSlots[char] or char end
                local soundId = slots[char] and SOUNDS[slots[char]]
                if soundId then
                    notes[#notes + 1] = { at = step * song.stepMs, soundId = soundId, order = #notes }
                elseif not seen[char] then
                    seen[char] = true
                    missing[#missing + 1] = char
                end
            end
            step = step + 1
        end
    end
    table.sort(notes, function(a, b)
        if a.at ~= b.at then return a.at < b.at end
        return a.order < b.order
    end)
    return notes, missing
end

function Player.IsPlaying()
    return Player.notes ~= nil
end

function Player.Stop()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    Player.notes = nil
end

local function OnUpdate()
    -- Measured from the start of the song, so frame-rate error never accumulates.
    local elapsed = GetGameTimeMilliseconds() - Player.startedAt
    local notes = Player.notes
    while notes[Player.nextNote] and notes[Player.nextNote].at <= elapsed do
        local note = notes[Player.nextNote]
        Player.nextNote = Player.nextNote + 1
        if elapsed - note.at <= MAX_LATE_MS then
            PlaySound(note.soundId)
        else
            Player.dropped = Player.dropped + 1
        end
    end
    if not notes[Player.nextNote] then
        local onDone, dropped = Player.onDone, Player.dropped
        Player.Stop()
        if onDone then onDone(dropped) end
    end
end

function Player.Play(notes, onDone)
    Player.Stop()
    if #notes == 0 then return end
    Player.notes = notes
    Player.nextNote = 1
    Player.dropped = 0
    Player.onDone = onDone
    Player.startedAt = GetGameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, OnUpdate)
end
