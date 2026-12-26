-- shared
-- Progress over time: what each character gained in the last 7 and 30 days. Nothing is read from
-- the game here; it compares today's numbers with the daily lines kept by Core/History.lua.
local CT = FurysCharacterTracker
local U = CT.Util
local H = CT.History

local FIELDS = {
    { field = "gold", title = GetString(SI_LIBFURY_W_GOLD), what = GetString(SI_FURYSCHARACTERTRACKER_GOLD_CARRIED), width = 96,
        short = true },
    { field = "playedHours", title = GetString(SI_FURYSCHARACTERTRACKER_HOURS_2), what = GetString(SI_FURYSCHARACTERTRACKER_HOURS_PLAYED),
        width = 76 },
    { field = "skillPoints", title = GetString(SI_FURYSCHARACTERTRACKER_SKILL_PTS),
        what = GetString(SI_FURYSCHARACTERTRACKER_SKILL_POINTS_EARNED), width = 88 },
    { field = "achievementPoints", title = GetString(SI_FURYSCHARACTERTRACKER_ACH_PTS),
        what = GetString(SI_FURYSCHARACTERTRACKER_ACHIEVEMENT_POINTS_3), width = 92 },
    { field = "research", title = GetString(SI_FURYSCHARACTERTRACKER_TRAITS), what = GetString(SI_FURYSCHARACTERTRACKER_TRAITS_RESEARCHED),
        width = 76 },
}

local function Delta(e, field, days)
    return H.Delta(CT.Data(), e.id, e.c, field, days)
end

-- "+1,234", "+45k" for the wide ones, "-" for no change.
local function Change(v, short)
    if v == 0 then return "-" end
    if short then return (v > 0 and "+" or "") .. U.Short(v) end
    return U.Signed(v)
end

local function Column(def, days)
    return { key = string.format("delta.%s.%d", def.field, days),
        title = string.format(GetString(SI_FURYSCHARACTERTRACKER_D), def.title, days), width = def.width, sum = true,
             head = string.format(GetString(SI_FURYSCHARACTERTRACKER_THE_CHANGE_OVER_THE_LAST_DAYS), def.what, days),
             value = function(e) return Delta(e, def.field, days) or 0 end,
             display = function(v) return Change(v, def.short) end, total = function(sum) return Change(sum, def.short) end,
             dim = function(v) return v == 0 end,
             tip = function(e)
                 local delta, day = Delta(e, def.field, days)
                 if not delta then
                     return GetString(SI_FURYSCHARACTERTRACKER_NOTHING_TO_COMPARE_WITH_YET_A)
                 end
                 return string.format(GetString(SI_FURYSCHARACTERTRACKER_SINCE_NOW), def.what, U.Signed(delta), H.DayText(day),
                     U.Comma(e.c[def.field]))
             end }
end

local columns = {}
for _, def in ipairs(FIELDS) do
    columns[#columns + 1] = Column(def, 7)
    columns[#columns + 1] = Column(def, 30)
end
columns[#columns + 1] = {
    key = "trackedSince", title = GetString(SI_FURYSCHARACTERTRACKER_TRACKED_SINCE), width = 112,
    head = GetString(SI_FURYSCHARACTERTRACKER_TRACKED_SINCE_THE_FIRST_DAY_THIS),
    value = function(e) local day = H.Since(CT.Data(), e.id); return day and H.DayText(day) or "" end,
    display = function(v) return v == "" and "-" or v end, dim = function(v) return v == "" end,
    tip = function(e)
        local list = CT.Data().history[e.id]
        if not list or #list == 0 then
            return GetString(SI_FURYSCHARACTERTRACKER_TRACKING_STARTS_THE_NEXT_TIME_YOU)
        end
        return (#list == 1 and GetString(SI_FURYSCHARACTERTRACKER_N1_DAY_SAVED_ONE_FOR_EVERY_DAY)
            or string.format(GetString(SI_FURYSCHARACTERTRACKER_N_DAYS_SAVED_ONE_FOR_EVERY_DAY), #list))
    end }

CT.Track({
    id = "progress",
    columns = columns,
    sections = function(e)
        local items = {}
        for _, def in ipairs(FIELDS) do
            for _, days in ipairs({ 7, 30 }) do
                local delta = Delta(e, def.field, days)
                if delta then
                    items[#items + 1] = { string.format(GetString(SI_FURYSCHARACTERTRACKER_DAYS), def.what, days), U.Signed(delta),
                        dim = delta == 0 }
                end
            end
        end
        if #items == 0 then return nil end
        return { { title = GetString(SI_FURYSCHARACTERTRACKER_PROGRESS_OVER_TIME), items = items } }
    end,
})
