-- shared
-- Riding: speed + stamina + carry capacity, and when the next lesson can be bought.
--   c.riding, c.ridingMax    the three skills added up, and their top (180)
--   c.ridingReadyAt          the moment the next lesson can be taken (0 = now); nil once riding is maxed
local CT = FurysCharacterTracker
local U = CT.Util

CT.Track({
    id = "riding",
    read = function(c)
        local carry, carryMax, stamina, staminaMax, speed, speedMax = GetRidingStats()
        c.riding, c.ridingMax = carry + stamina + speed, carryMax + staminaMax + speedMax
        if c.riding >= c.ridingMax then
            c.ridingReadyAt = nil
        else
            local ms = GetTimeUntilCanBeTrained()
            c.ridingReadyAt = ms > 0 and (GetTimeStamp() + math.ceil(ms / 1000)) or 0
        end
    end,
    events = { EVENT_RIDING_SKILL_IMPROVEMENT },
    columns = {
        { key = "riding", title = GetString(SI_FURYSCHARACTERTRACKER_RIDING_2), width = 72,
            max = function(e) return e.c.ridingMax or CT.RIDING_MAX end,
          value = function(e) return e.c.riding or 0 end, tip = GetString(SI_FURYSCHARACTERTRACKER_SPEED_STAMINA_CARRY_CAPACITY),
          head = string.format(GetString(SI_FURYSCHARACTERTRACKER_RIDING_SPEED_STAMINA_CARRY_CAPACITY_OUT_OF_N), CT.RIDING_MAX) },
        { key = "ridingLesson", title = GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON), width = 110,
          head = GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON_TIME_UNTIL_THIS_CHARACTER),
          value = function(e)
              if not e.c.ridingReadyAt then return -1 end
              return math.max(0, e.c.ridingReadyAt - GetTimeStamp())
          end,
          display = function(v) return v < 0 and (GetString(SI_FURYSCHARACTERTRACKER_MAXED))
              or (v == 0 and (GetString(SI_FURYSCHARACTERTRACKER_READY_2)) or U.Duration(v)) end,
          gold = function(v) return v < 0 end,
          tip = function(e)
              local c = e.c
              if not c.ridingReadyAt then
                  return string.format(GetString(SI_FURYSCHARACTERTRACKER_RIDING_MAXED_N_OF_N), c.riding or 0, c.ridingMax or CT.RIDING_MAX)
              end
              if c.ridingReadyAt <= GetTimeStamp() then
                  return GetString(SI_FURYSCHARACTERTRACKER_A_RIDING_LESSON_IS_READY_VISIT)
              end
              return string.format(GetString(SI_FURYSCHARACTERTRACKER_NEXT_RIDING_LESSON_AT_TIME), U.DayTime(c.ridingReadyAt))
          end },
    },
    summary = function(e) return { CT.Trackers.Progress(GetString(SI_FURYSCHARACTERTRACKER_RIDING_2), e.c.riding, e.c.ridingMax
        or CT.RIDING_MAX) } end,
    sections = function(e)
        local readyAt = e.c.ridingReadyAt
        if not readyAt then return {} end
        local ready = readyAt <= GetTimeStamp()
        return { { title = GetString(SI_FURYSCHARACTERTRACKER_DAILY), id = "daily",
            items = { { GetString(SI_FURYSCHARACTERTRACKER_RIDING_LESSON), ready and (GetString(SI_FURYSCHARACTERTRACKER_READY_2))
                or string.format(GetString(SI_FURYSCHARACTERTRACKER_AT_TIME), U.DayTime(readyAt)), done = not ready } } } }
    end,
    export = { { "Riding", function(e) return e.c.riding end } },
})
