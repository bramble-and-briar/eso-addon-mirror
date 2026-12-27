-- KelaPadUI event schedule
-- Written by _tools/event_schedule.py from the dates in ESO's official news. A daily job on
-- GitHub updates it, and DownloadEventDates.bat / DownloadEventDates.sh fetch the newest copy.
-- Read by kpui_features/mainmenu/kpui_seasonal_events.lua. Installed add-ons of any version
-- download this file, so only add fields; never rename or remove one.

local KelaPadUI = KelaPadUI

KelaPadUI.EventSchedule =
{
	{ name = "New Life Festival", startsAt = 1797433200, endsAt = 1799247600 }, -- 2026-12-16 10:00 to 2027-01-06 10:00 ET
}

-- End of event schedule
