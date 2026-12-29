-- Weekly mail: makes a mail that is over the game's limit fit, one step at a time.

local Events = FurysGuildToolset.Events

local STEPS = {
    { field = "emptyDays", value = "skip", label = SI_FURYSGUILDTOOLSET_FIT_EMPTY_DAYS },
    { field = "plainDays", value = true, label = SI_FURYSGUILDTOOLSET_FIT_DAY_COLORS },
    { field = "iconId", value = "none", label = SI_FURYSGUILDTOOLSET_FIT_ICON },
}

-- build(template) -> subject, body, count of events. The saved template stays as it is.
-- Also returns a line that names what was left out, or nil.
function Events.FitMail(tpl, build)
    local subject, body, count = build(tpl)
    local trimmed, names = ZO_ShallowTableCopy(tpl), {}
    for _, step in ipairs(STEPS) do
        local length = ZoUTF8StringLength(body)
        if length <= MAIL_MAX_BODY_CHARACTERS then break end
        trimmed[step.field] = step.value
        local _, shorter = build(trimmed)
        if ZoUTF8StringLength(shorter) < length then
            body = shorter
            names[#names + 1] = GetString(step.label)
        end
    end
    local leftOut = #names > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_FIT_LEFT_OUT), table.concat(names, ", ")) or nil
    return subject, body, count, leftOut
end
