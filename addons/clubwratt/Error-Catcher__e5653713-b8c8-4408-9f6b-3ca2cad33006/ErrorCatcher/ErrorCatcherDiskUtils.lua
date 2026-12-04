-- ErrorCatcherDiskUtils.lua: writes of the saved variables seen, counted and worded (pure)
--
-- A crash leaves what the game last wrote, and what makes a console write in play is not known. The game
-- gives the room the saved variables take on disk; a reading that differs from the one before is a write
-- that came in between. Each is counted by what came just before it: a loading screen, a scene shown, or
-- neither; and whether a priority save request came shortly before.
local DiskUtils = {}

-- A write this soon after a scene was shown is counted to that scene, seconds: one reading and a little.
DiskUtils.SCENE_SECONDS = 6
-- A write this soon after a priority save request is counted as following it, seconds.
DiskUtils.ASK_SECONDS = 15

---What a record keeps of the writes seen.
---@return ErrorCatcherDiskTally
function DiskUtils.NewTally()
    return { n = 0, loading = 0, scene = 0, play = 0, ask = 0 }
end

---What a write is counted as.
---@param loading boolean A loading screen, or the seconds after an arrival
---@param sinceScene number|nil Seconds since a scene was last shown
---@return string kind "loading" | "scene" | "play"
function DiskUtils.Kind(loading, sinceScene)
    if loading then
        return "loading"
    end
    if type(sinceScene) == "number" and sinceScene <= DiskUtils.SCENE_SECONDS then
        return "scene"
    end
    return "play"
end

---Count one write.
---@param tally ErrorCatcherDiskTally
---@param kind string
---@param sinceAsk number|nil Seconds since the last priority save request
---@param age number Seconds into the UI load
function DiskUtils.Count(tally, kind, sinceAsk, age)
    tally.n = tally.n + 1
    tally[kind] = (tally[kind] or 0) + 1
    if type(sinceAsk) == "number" and sinceAsk <= DiskUtils.ASK_SECONDS then
        tally.ask = (tally.ask or 0) + 1
    end
    tally.lastAge = age
end

---@param seconds number
---@return string
local function Whole(seconds)
    return string.format("%d", math.floor(seconds + 0.5))
end

---What came before a write, in words.
---@param sinceScene number|nil
---@param sceneName string|nil
---@param sinceAsk number|nil
---@return string
function DiskUtils.Before(sinceScene, sceneName, sinceAsk)
    local scene
    if type(sinceScene) ~= "number" then
        scene = string.format("no scene shown in the %d s before", DiskUtils.SCENE_SECONDS)
    elseif sinceScene <= DiskUtils.SCENE_SECONDS then
        scene = string.format("%s s after scene %s was shown", Whole(sinceScene), tostring(sceneName or "?"))
    else
        scene = string.format("no scene shown in the %d s before (the last was %s, %s s before)", DiskUtils.SCENE_SECONDS,
            tostring(sceneName or "?"), Whole(sinceScene))
    end
    local ask = type(sinceAsk) == "number" and string.format("%s s after the last priority save request", Whole(sinceAsk))
        or "no priority save request made yet"
    return scene .. ", " .. ask
end

---The writes seen, in words.
---@param tally ErrorCatcherDiskTally
---@param when string "before that save" | "so far"
---@return string
function DiskUtils.Words(tally, when)
    if tally.still == true then
        return "saved variables written to disk could not be seen: the figure on disk is not read live"
    end
    local count = type(tally.n) == "number" and tally.n or 0
    if count == 0 then
        return string.format("no saved variables were seen written to disk %s (the figure on disk never moved)", when)
    end
    return string.format("saved variables were seen written to disk %d time%s %s (the figure on disk moved): %d at a loading screen, %d within %d s of a scene being shown, %d at neither; %d of the %d within %d s of a priority save request%s",
        count, count == 1 and "" or "s", when, tally.loading or 0, tally.scene or 0, DiskUtils.SCENE_SECONDS, tally.play or 0,
        tally.ask or 0, count, DiskUtils.ASK_SECONDS,
        type(tally.lastAge) == "number" and string.format("; the last of them %d s in", tally.lastAge) or "")
end

---What a record kept of the writes seen, as a line; nil for a record that kept nothing of them.
---@param record ErrorCatcherSessionRecord
---@return string|nil
function DiskUtils.RecordLine(record)
    if type(record.disk) ~= "table" then
        return nil
    end
    return DiskUtils.Words(record.disk, "before that save")
end

ErrorCatcher.DiskUtils = DiskUtils
