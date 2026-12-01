-- Guild Weekly Report - key binding names and default templates
-- The texts themselves live in lang/<language>.lua.

local GWR = GuildWeeklyReport
local L = GWR.L

ZO_CreateStringId("SI_BINDING_NAME_GUILDWEEKLYREPORT_TOGGLE", L.BINDING_TOGGLE)
ZO_CreateStringId("SI_BINDING_NAME_GUILDWEEKLYREPORT_BIDS", L.BINDING_BIDS)

GWR.DEFAULT_MOTD_TEMPLATE = L.DEFAULT_MOTD_TEMPLATE
GWR.DEFAULT_CHAT_TEMPLATE = L.DEFAULT_CHAT_TEMPLATE

-- placeholder descriptions (for the settings and the help)
GWR.PLACEHOLDERS = L.PLACEHOLDERS
