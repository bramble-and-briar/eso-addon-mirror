-- Keeps the subtitles in step with the NPC's voice, and keeps merchants from greeting you twice.
-- The game tells when a voice starts and stops, but not where in the text it is. So every line gets an
-- estimated speaking time, and the estimate is corrected by how fast this NPC turned out to speak.

local SD = SoulsDialog
local Voice = {}
SD.Voice = Voice

local LETTER_MS, STOP_MS, COMMA_MS, WIDE_MS = 60, 330, 150, 90     -- WIDE: extra for Japanese and Chinese characters
local START_WAIT_MS = 1500      -- no voice by then: this text has none
local MISSED_START_MS = 400     -- a voice is playing, but its start was not announced
local LEARN_AFTER_MS = 500      -- a voice cut off by walking away must not count

local count, total = 0, 0       -- lines, and their estimated time
local starts, lengths = {}, {}  -- of every line: its estimated start, and its letters
local talk, npc = "", ""        -- talk: who says what
local textAt, startedAt, endedAt = 0, nil, nil
local pace = 1                  -- real time per estimated time
local saidAll, learned = false, false
local paceByName, timeByTalk = {}, {}   -- this session only

------------------------------------------------------------------------
-- Following the voice
------------------------------------------------------------------------

function Voice.Measure(lines)
    count, total = #lines, 0
    for i = 1, count do
        local line = lines[i]:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
        starts[i], lengths[i] = total, SD.Length(line)
        if line:sub(1, 1) ~= "<" then       -- <stage directions> are not read out
            local _, stops = line:gsub("[%.!%?]+", "")
            local _, commas = line:gsub("[,;:%-]%s", "")
            local _, wide = line:gsub("[\227-\233]", "")
            total = total + lengths[i] * LETTER_MS + stops * STOP_MS + commas * COMMA_MS + wide * WIDE_MS
        end
    end
end

function Voice.Start(text, lines)
    -- An opening store announces itself like a new talk, right when the repeated greeting begins.
    local interactType = GetInteractionType()
    if interactType == INTERACTION_CONVERSATION or interactType == INTERACTION_QUEST then Voice.Unmute() end
    npc = GetUnitName("interact") or ""
    talk = npc .. text
    textAt, startedAt, endedAt = GetFrameTimeMilliseconds(), nil, nil
    saidAll, learned = false, false
    Voice.Measure(lines)
    pace = timeByTalk[talk] and timeByTalk[talk] / total or paceByName[npc] or SD.settings.voicePace
end

function Voice.Stop()
    startedAt, endedAt = nil, nil
end

local function Learn()
    learned = true
    if not saidAll or total < 2000 then return end
    timeByTalk[talk] = endedAt - startedAt
    local measured = timeByTalk[talk] / total
    paceByName[npc] = paceByName[npc] and (paceByName[npc] + measured) / 2 or measured
    SD.settings.voicePace = SD.settings.voicePace * 0.9 + measured * 0.1
end

EVENT_MANAGER:RegisterForEvent("SoulsDialogVoice", EVENT_INTERACT_VO_PLAYING_STATE_UPDATED, function()
    local now = GetFrameTimeMilliseconds()
    if IsInteractVOPlaying() then
        if not startedAt or endedAt then startedAt, endedAt = now, nil end
    elseif startedAt and not endedAt then
        endedAt = now
        local measured = total > 0 and (now - startedAt) / total or 0
        saidAll = measured > 0.55 and measured < 1.8        -- some NPCs only voice a short greeting
    end
end)

local function IsReadingTimeOver(now, index, shownAt)
    return now >= shownAt + 900 + 1000 * lengths[index] / SD.settings.readingSpeed
end

-- Whether the line on screen has had its time.
function Voice.IsLineOver(index, shownAt)
    if count == 0 then return true end      -- some merchants say nothing at all
    local now = GetFrameTimeMilliseconds()
    if not startedAt then
        if now < textAt + MISSED_START_MS then return false end
        if IsInteractVOPlaying() then
            startedAt = textAt
        elseif now < textAt + START_WAIT_MS then
            return false
        else
            return IsReadingTimeOver(now, index, shownAt)
        end
    end
    if not endedAt then
        -- The last line stays until the voice stops.
        return index < count and now - startedAt >= starts[index + 1] * pace
    end
    if not learned and now > endedAt + LEARN_AFTER_MS then Learn() end
    if not saidAll then return IsReadingTimeOver(now, index, shownAt) end
    if index == count then return now > endedAt + LEARN_AFTER_MS end
    return now >= shownAt + 600 + lengths[index] * 12       -- faster than expected: catch up, but leave time for a glance
end

-- After a fast voice the last line may have only just come up. Before a talk closes it also gets time to be read.
function Voice.IsLastLineRead(shownAt)
    return Voice.IsLineOver(count, shownAt) and GetFrameTimeMilliseconds() >= shownAt + 900 + lengths[count] * 35
end

------------------------------------------------------------------------
-- Greeting only once
------------------------------------------------------------------------

-- The game plays the greeting again when a store opens, and nothing can stop a voice. So voices are off until
-- it is over. The change is never saved to the game's settings. Ours remember the real volume, in case the
-- game is interrupted before it is back.
local MUTE_NAME = "SoulsDialogMute"
local QUIET_MS = 2000           -- the store may take a moment to open
local silentUntil = 0

local function SetVoices(volume, enabled)
    SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME, volume, SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
    SetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_ENABLED, enabled, SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
end

function Voice.Unmute()
    local volume = SD.settings.mutedVolume
    if not volume then return end
    SD.settings.mutedVolume = nil
    EVENT_MANAGER:UnregisterForUpdate(MUTE_NAME)
    SetVoices(volume, "1")
end

local function WhileMuted()
    local now = GetFrameTimeMilliseconds()
    if IsInteractVOPlaying() then
        silentUntil = now + QUIET_MS
    elseif now > silentUntil then
        Voice.Unmute()
    end
end

function Voice.Mute()
    silentUntil = GetFrameTimeMilliseconds() + QUIET_MS
    local volume = GetSetting(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_VOLUME)
    if SD.settings.mutedVolume or tonumber(volume) == 0 or not GetSetting_Bool(SETTING_TYPE_AUDIO, AUDIO_SETTING_VO_ENABLED) then return end
    SD.settings.mutedVolume = volume
    SetVoices("0", "0")
    EVENT_MANAGER:RegisterForUpdate(MUTE_NAME, 100, WhileMuted)
end
