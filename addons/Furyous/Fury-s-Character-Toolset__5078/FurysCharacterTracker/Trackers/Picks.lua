-- shared
-- What only you know about a character: role, the gear you have farmed, a planned race, a note.
-- Nothing is read from the game here; the cells are yours to fill (click a blue one).
local CT = FurysCharacterTracker
local F = CT.Roster.FIELDS

local function Pick(key, width, field, tip)
    return { key = key, title = F[field].title, width = width, value = function(e) return e.m[field] or "" end,
             display = function(v) return CT.Roster.PickText(v) end,
             pick = { field = field, values = F[field].values }, tip = tip,
             head = string.format(GetString(SI_FURYSCHARACTERTRACKER_PICK_HEADER_YOUR_OWN_PICK), F[field].title, tip) }
end

CT.Track({
    id = "picks",
    columns = {
        -- The role as plain text, for the tabs where it is not the point.
        { key = "role", title = GetString(SI_FURYSCHARACTERTRACKER_ROLE_2), width = 88, fit = true,
          value = function(e) return e.m.role or "" end,
          display = function(v) return CT.Roster.PickText(v) end,
          head = GetString(SI_FURYSCHARACTERTRACKER_ROLE_YOUR_OWN_PICK_CHANGE_IT),
              tip = function(e) return CT.Roster.PickText(e.m.role) end },
        Pick("rolePick", 108, "role", GetString(SI_FURYSCHARACTERTRACKER_THE_ROLE_S_YOU_PLAY_THIS)),
        Pick("dpsGear", 108, "dpsGear", GetString(SI_FURYSCHARACTERTRACKER_THE_DPS_GEAR_YOU_HAVE_FARMED)),
        Pick("roleGear", 124, "roleGear", GetString(SI_FURYSCHARACTERTRACKER_THE_TANK_OR_HEALER_GEAR_YOU)),
        Pick("plannedRace", 100, "plannedRace", GetString(SI_FURYSCHARACTERTRACKER_A_RACE_CHANGE_YOU_PLAN_BLANK)),
        { key = "note", title = GetString(SI_FURYSCHARACTERTRACKER_NOTE_3), width = 96, align = "left", note = true,
            value = function(e) return e.m.note or "" end,
          head = GetString(SI_FURYSCHARACTERTRACKER_NOTE_ANYTHING_YOU_WANT_TO_REMEMBER),
          tip = function(e) return (e.m.note or GetString(SI_FURYSCHARACTERTRACKER_NO_NOTE_YET))
              .. GetString(SI_FURYSCHARACTERTRACKER_CLICK_TO_EDIT) end },
    },
    sections = function(e)
        local m = e.m
        local section = { title = GetString(SI_FURYSCHARACTERTRACKER_YOUR_PICKS), items = {
            { GetString(SI_FURYSCHARACTERTRACKER_ROLE_2), CT.Roster.PickText(m.role) or "-" },
                { GetString(SI_FURYSCHARACTERTRACKER_DPS_GEAR), CT.Roster.PickText(m.dpsGear) or "-" },
            { GetString(SI_FURYSCHARACTERTRACKER_TANK_HEALER_GEAR), CT.Roster.PickText(m.roleGear) or "-" },
                { GetString(SI_FURYSCHARACTERTRACKER_PLANNED_RACE), CT.Roster.PickText(m.plannedRace) or "-" } } }
        if m.note then
            section.lines = { string.format(GetString(SI_FURYSCHARACTERTRACKER_NOTE_TEXT), m.note) }
        end
        return { section }
    end,
    export = {
        { "Role", function(e) return e.m.role end }, { "DPS gear", function(e) return e.m.dpsGear end },
        { "Tank/healer gear", function(e) return e.m.roleGear end }, { "Planned race", function(e) return e.m.plannedRace end },
        { "Note", function(e) return e.m.note end },
    },
})
