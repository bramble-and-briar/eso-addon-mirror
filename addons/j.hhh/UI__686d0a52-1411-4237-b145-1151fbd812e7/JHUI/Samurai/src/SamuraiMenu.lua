local sam = JHUI_Samurai

local function GetNoSubtitlesZoneIdsAndNames()
    local ids = {}
    local names = {}
    for zoneId, _ in pairs(sam.savedVars.subtitlesIgnoredZones) do
        table.insert(ids, zoneId)
        table.insert(names, string.format("%s (%d)", GetZoneNameById(zoneId), zoneId))
    end
    return ids, names
end

function sam.buildMenu()
	local ignoredIds, ignoredNames = GetNoSubtitlesZoneIdsAndNames()
	local generalNotis = {
		{
			type = "description",
			text = "Alerts available in all locations",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Taking Aim",
			tooltip = "Archer taking aim alert",
			width = "half",
			getFunc = function() return sam.savedVars.notis.TakingAim end,
			setFunc = function(value) sam.savedVars.notis.TakingAim = value end,
		},
		{
			type = "checkbox",
			name = "Heavy Attack",
			tooltip = "General heavy attack notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.HeavyAttack end,
			setFunc = function(value) sam.savedVars.notis.HeavyAttack = value end,
		},
		{
			type = "checkbox",
			name = "Heavy Slash",
			tooltip = "General heavy slash notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.HeavySlash end,
			setFunc = function(value) sam.savedVars.notis.HeavySlash = value end,
		},
		{
			type = "checkbox",
			name = "Heavy Strike",
			tooltip = "General heavy strike notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.HeavyStrike end,
			setFunc = function(value) sam.savedVars.notis.HeavyStrike = value end,
		},
		{
			type = "checkbox",
			name = "Bash",
			tooltip = "General bash attack notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Bash end,
			setFunc = function(value) sam.savedVars.notis.Bash = value end,
		},
		{
			type = "checkbox",
			name = "Uppercut",
			tooltip = "General uppercut notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.UpperCut end,
			setFunc = function(value) sam.savedVars.notis.UpperCut = value end,
		},
		{
			type = "checkbox",
			name = "Anvil Cracker",
			tooltip = "General anvil cracker notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.AnvilCracker end,
			setFunc = function(value) sam.savedVars.notis.AnvilCracker = value end,
		},
		{
			type = "checkbox",
			name = "Crushing Blow",
			tooltip = "General crushing blow notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.CrushingBlow end,
			setFunc = function(value) sam.savedVars.notis.CrushingBlow = value end,
		},
		{
			type = "checkbox",
			name = "Boulder",
			tooltip = "General boulder notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Boulder end,
			setFunc = function(value) sam.savedVars.notis.Boulder = value end,
		},
		{
			type = "checkbox",
			name = "Slam",
			tooltip = "General slam notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Slam end,
			setFunc = function(value) sam.savedVars.notis.Slam = value end,
		},
		{
			type = "checkbox",
			name = "Power Bash",
			tooltip = "General Power Bash notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.PowerBash end,
			setFunc = function(value) sam.savedVars.notis.PowerBash = value end,
		},
		{
			type = "checkbox",
			name = "Shield Bash",
			tooltip = "General Shield Bash notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ShieldBash end,
			setFunc = function(value) sam.savedVars.notis.ShieldBash = value end,
		},
		{
			type = "checkbox",
			name = "Lava Whip",
			tooltip = "General lava whip notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.LavaWhip end,
			setFunc = function(value) sam.savedVars.notis.LavaWhip = value end,
		},
		{
			type = "checkbox",
			name = "Toppling Blow",
			tooltip = "General toppling blow notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.TopplingBlow end,
			setFunc = function(value) sam.savedVars.notis.TopplingBlow = value end,
		},
		{
			type = "checkbox",
			name = "Clash of Bones",
			tooltip = "General clash of bones notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ClashofBones end,
			setFunc = function(value) sam.savedVars.notis.ClashofBones = value end,
		},
		{
			type = "checkbox",
			name = "Drain Resource",
			tooltip = "General drain resource notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.DrainResource end,
			setFunc = function(value) sam.savedVars.notis.DrainResource = value end,
		},
		{
			type = "checkbox",
			name = "Lava Geyser",
			tooltip = "General lava geyser notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.LavaGeyser end,
			setFunc = function(value) sam.savedVars.notis.LavaGeyser = value end,
		},
		{
			type = "checkbox",
			name = "Javelin",
			tooltip = "General Javelin notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Javelin end,
			setFunc = function(value) sam.savedVars.notis.Javelin = value end,
		},
		{
			type = "checkbox",
			name = "Chomp",
			tooltip = "General Chomp notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Chomp end,
			setFunc = function(value) sam.savedVars.notis.Chomp = value end,
		},
		{
			type = "checkbox",
			name = "Rake",
			tooltip = "General hackwing rake notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Rake end,
			setFunc = function(value) sam.savedVars.notis.Rake = value end,
		},
	}

	local mawNotis = {
		{
			type = "description",
			text = "Alerts available in Maw of Lorkhaj",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Eclipse (Self)",
			tooltip = "Eclipse notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawEclipse end,
			setFunc = function(value) sam.savedVars.notis.mawEclipse = value end,
		},
		{
			type = "checkbox",
			name = "Eclipse (All)",
			tooltip = "Eclipse notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawEclipseAll end,
			setFunc = function(value) sam.savedVars.notis.mawEclipseAll = value end,
		},
		{
			type = "checkbox",
			name = "Dark Fissure (All)",
			tooltip = "Pillar notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawDarkFissure end,
			setFunc = function(value) sam.savedVars.notis.mawDarkFissure = value end,
		},
		{
			type = "checkbox",
			name = "Shatter",
			tooltip = "Shatter notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawShatter end,
			setFunc = function(value) sam.savedVars.notis.mawShatter = value end,
		},
		{
			type = "checkbox",
			name = "Shatter Debuff",
			tooltip = "Shatter Debuff notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawShatterEffect end,
			setFunc = function(value) sam.savedVars.notis.mawShatterEffect = value end,
		},
		{
			type = "checkbox",
			name = "Swing",
			tooltip = "Swing notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawSwing end,
			setFunc = function(value) sam.savedVars.notis.mawSwing = value end,
		},
		{
			type = "checkbox",
			name = "Void Rush",
			tooltip = "Void Rush notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawVoidRush end,
			setFunc = function(value) sam.savedVars.notis.mawVoidRush = value end,
		},
		{
			type = "checkbox",
			name = "Shadow Slash",
			tooltip = "Shadow Slash notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawShadowSlash end,
			setFunc = function(value) sam.savedVars.notis.mawShadowSlash = value end,
		},
		{
			type = "checkbox",
			name = "Slam",
			tooltip = "Slam notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawSlam end,
			setFunc = function(value) sam.savedVars.notis.mawSlam = value end,
		},
		{
			type = "checkbox",
			name = "Savage Onslaught",
			tooltip = "Savage Onslaught notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawSavageOnslaught end,
			setFunc = function(value) sam.savedVars.notis.mawSavageOnslaught = value end,
		},
		{
			type = "checkbox",
			name = "Savage Onslaught Interrupt",
			tooltip = "Savage Onslaught Interrupt notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.mawSavageOnslaughtInterrupt end,
			setFunc = function(value) sam.savedVars.notis.mawSavageOnslaughtInterrupt = value end,
		},
	}

	local kynesNotis = {
		{
			type = "description",
			text = "Alerts available in Kyne's Aegis",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Wrath of Tides",
			tooltip = "Wrath of tides notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.WrathofTides end,
			setFunc = function(value) sam.savedVars.notis.WrathofTides = value end,
		},
		{
			type = "checkbox",
			name = "Shaman Meteors",
			tooltip = "Wrath of tides notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.kaMeteor end,
			setFunc = function(value) sam.savedVars.notis.kaMeteor = value end,
		},
		{
			type = "checkbox",
			name = "Crashing Wave",
			tooltip = "Crashing wave notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.CrashingWave end,
			setFunc = function(value) sam.savedVars.notis.CrashingWave = value end,
		},
		--{
		--	type = "checkbox",
		--	name = "Chaurus Totem Poison",
		--	tooltip = "Alert for an incoming poison from the Chaurus totem (EXPERIMENTAL)",
		--	width = "half",
		--	--disabled = true,
		--	getFunc = function() return sam.savedVars.notis.kaPoison end,
		--	setFunc = function(value)
		--		sam.savedVars.notis.kaPoison = value
		--		sam.savedVars.notis.kaPoisonInc = value
		--	end,
		--},
		{
			type = "checkbox",
			name = "Poison Totem (Self)",
			tooltip = "Alert for an incoming poison",
			width = "half",
			getFunc = function() return sam.savedVars.notis.kaPoison end,
			setFunc = function(value) sam.savedVars.notis.kaPoison = value end,
		},
		{
			type = "checkbox",
			name = "Gargoyle Totem Stone Curse",
			tooltip = "Alert for an incoming stone curse from the gargoyle totem",
			width = "half",
			getFunc = function() return sam.savedVars.notis.kaStone end,
			setFunc = function(value) sam.savedVars.notis.kaStone = value end,
		},
		{
			type = "checkbox",
			name = "Blood Cleave",
			tooltip = "Alert for an incoming Blood Cleave from Lieutenant Njordal",
			width = "half",
			getFunc = function() return sam.savedVars.notis.BloodCleave end,
			setFunc = function(value) sam.savedVars.notis.BloodCleave = value end,
		},
		{
			type = "checkbox",
			name = "Toxic Tide",
			tooltip = "Alert for an incoming Toxic Tide from Yandir the Butcher",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ToxicTide end,
			setFunc = function(value) sam.savedVars.notis.ToxicTide = value end,
		},
	}

	local cloudrestNotis = {
		{
			type = "description",
			text = "Alerts available in Cloudrest",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Shocking Smash",
			tooltip = "Shocking smash notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ShockingSmash end,
			setFunc = function(value) sam.savedVars.notis.ShockingSmash = value end,
		},
		{
			type = "checkbox",
			name = "Direct Current",
			tooltip = "Direct current notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.DirectCurrent end,
			setFunc = function(value) sam.savedVars.notis.DirectCurrent = value end,
		},
		{
			type = "checkbox",
			name = "Nocturnal's Favor",
			tooltip = "Nocturnal's favor (HA) notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.NocturnalsFavor end,
			setFunc = function(value) sam.savedVars.notis.NocturnalsFavor = value end,
		},
		{
			type = "checkbox",
			name = "Creeper Spawn",
			tooltip = "Creeper spawn notification",
			width = "half",
			getFunc = function() return sam.savedVars.notis.Creeper end,
			setFunc = function(value) sam.savedVars.notis.Creeper = value end,
		},
		{
			type = "checkbox",
			name = "Icy Teleport",
			tooltip = "Notification for when Galenwe teleports onto you",
			width = "half",
			getFunc = function() return sam.savedVars.notis.IcyTeleport end,
			setFunc = function(value) sam.savedVars.notis.IcyTeleport = value end,
		},
	}

	local sunspireNotis = {
		{
			type = "description",
			text = "Alerts available in Sunspire",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Portal Negate",
			tooltip = "Alert for an incoming negate on you in the Navi portal",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ssNegate end,
			setFunc = function(value) sam.savedVars.notis.ssNegate = value end,
		},
		{
			type = "checkbox",
			name = "Portal Gale",
			tooltip = "Alert for an incoming Gale (knockback) on you in the Navi portal",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ssGale end,
			setFunc = function(value) sam.savedVars.notis.ssGale = value end,
		},
		{
			type = "checkbox",
			name = "Portal Ice",
			tooltip = "Alert for an incoming ice comet on you in the Navi portal",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ssIce end,
			setFunc = function(value) sam.savedVars.notis.ssIce = value end,
		},
		{
			type = "checkbox",
			name = "Translation Apocalypse",
			tooltip = "Alert to interrupt the Translation Apocalypse channel in the Navi portal",
			width = "half",
			getFunc = function() return sam.savedVars.notis.transApoc end,
			setFunc = function(value) sam.savedVars.notis.transApoc = value end,
		},
	}

	local asylumNotis = {
		{
			type = "description",
			text = "Alerts available in Asylum Sanctorium",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Boss Protected",
			tooltip = "Alert for the boss becoming invulnerable from an Ordinated Protector",
			width = "half",
			getFunc = function() return sam.savedVars.notis.asBossProtected end,
			setFunc = function(value) sam.savedVars.notis.asBossProtected = value end,
		},
	}


	local hofNotis = {
		{
			type = "description",
			text = "Alerts available in the Halls of Fabrication",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Shock Lash",
			tooltip = "Alert for incoming shock lash attacks from the raptors",
			width = "half",
			getFunc = function() return sam.savedVars.notis.ShockLash end,
			setFunc = function(value) sam.savedVars.notis.ShockLash = value end,
		},
	}

	local sanityNotis = {
		{
			type = "description",
			text = "Alerts available in Sanity's Edge",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Wamasu Charge",
			tooltip = "watch out!1!111!!!1!1",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seWamasuCharge end,
			setFunc = function(value) sam.savedVars.notis.seWamasuCharge = value end,
		},
		--{
		--	type = "checkbox",
		--	name = "True Shot",
		--	tooltip = "shows if anyone is getting targetted, doesn't show from where",
		--	width = "half",
		--	getFunc = function() return sam.savedVars.notis.seTrueShot end,
		--	setFunc = function(value) sam.savedVars.notis.seTrueShot = value end,
		--},
		{
			type = "checkbox",
			name = "Butcher's Butcher",
			tooltip = "butcher's heavy",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seButcher end,
			setFunc = function(value) sam.savedVars.notis.seButcher = value end,
		},
		--{
		--	type = "checkbox",
		--	name = "Enforcer Jump",
		--	tooltip = "where he at",
		--	width = "half",
		--	getFunc = function() return sam.savedVars.notis.seEnforcerJump end,
		--	setFunc = function(value) sam.savedVars.notis.seEnforcerJump = value end,
		--},
		--{
		--	type = "checkbox",
		--	name = "Frost Bomb",
		--	tooltip = "only shows Frost Bomb alert whenever 2 start spawning at the same time",
		--	width = "half",
		--	getFunc = function() return sam.savedVars.notis.seFrostBomb end,
		--	setFunc = function(value) sam.savedVars.notis.seFrostBomb = value end,
		--},
		{
			type = "checkbox",
			name = "Sunburst",
			tooltip = "meteor about to go brrr",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seSunburst end,
			setFunc = function(value) sam.savedVars.notis.seSunburst = value end,
		},
		--{
			--type = "checkbox",
			--name = "Wrathstorm",
			--tooltip = "inferno debuff brrr",
			--width = "half",
			--getFunc = function() return sam.savedVars.notis.seWrathstorm end,
			--setFunc = function(value) sam.savedVars.notis.seWrathstorm = value end,
		--},
		{
			type = "checkbox",
			name = "Green Portal",
			tooltip = "go to your green marker my guy",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seGreenPortal end,
			setFunc = function(value) sam.savedVars.notis.seGreenPortal = value end,
		},
		{
			type = "checkbox",
			name = "Red Portal",
			tooltip = "go to your red marker my guy",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seRedPortal end,
			setFunc = function(value) sam.savedVars.notis.seRedPortal = value end,
		},
		{
			type = "checkbox",
			name = "Blue Portal",
			tooltip = "go to your blue marker my guy",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seBluePortal end,
			setFunc = function(value) sam.savedVars.notis.seBluePortal = value end,
		},
		{
			type = "checkbox",
			name = "Inferno",
			tooltip = "flame atro bash?",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seInferno end,
			setFunc = function(value) sam.savedVars.notis.seInferno = value end,
		},
		{
			type = "checkbox",
			name = "Execute",
			tooltip = "bash timer?",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seExecute end,
			setFunc = function(value) sam.savedVars.notis.seExecute = value end,
		},
		{
			type = "checkbox",
			name = "Execute Alert",
			tooltip = "bash now",
			width = "half",
			getFunc = function() return sam.savedVars.notis.seExecuteN end,
			setFunc = function(value) sam.savedVars.notis.seExecuteN = value end,
		},
		{
			type = "checkbox",
			name = "Poisoned Mind",
			tooltip = "Not too sure?",
			width = "half",
			getFunc = function() return sam.savedVars.notis.sePoisonedMind end,
			setFunc = function(value) sam.savedVars.notis.sePoisonedMind = value end,
		},
	}

	local lucentNotis = {
		{
			type = "description",
			text = "Alerts available in the Lucent Citadel",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Javelin",
			tooltip = "Mantikora Javelin",
			width = "half",
			getFunc = function() return sam.savedVars.notis.lcJavelin end,
			setFunc = function(value) sam.savedVars.notis.lcJavelin = value end,
		},
	}

	local bossTimers = {
		{
			type = "divider",
		},
		{
			type = "description",
			text = "This adds a timer for the spawn in time before a boss is tangible to a number of trial bosses. This no longer requires subtitles to be enabled!"
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Boss Timers",
			tooltip = "Display a timer counting down to when a spawning boss can be hit",
			width = "half",
			getFunc = function() return sam.savedVars.bossTimers end,
			setFunc = function(value)
				sam.savedVars.bossTimers = value
			end,
		},
		{
			type = "checkbox",
			name = "Show subtitles in chat",
			tooltip = "Show NPC dialogue subtitles in chat. The color formatting will be weird if there are multiple lines",
			getFunc = function() return sam.savedVars.showSubtitles end,
			setFunc = function(value)
				sam.savedVars.showSubtitles = value
			end,
			width = "full",
		},
		{
			type = "dropdown",
			name = "No-subtitles zones",
			tooltip = "Subtitles will not be displayed in chat while in these zones. Select one from this dropdown to remove it",
			choices = ignoredNames,
			choicesValues = ignoredIds,
			getFunc = function()
				local ids, names = GetNoSubtitlesZoneIdsAndNames()
				if JHUI_Samurai_NoSubtitlesZones then JHUI_Samurai_NoSubtitlesZones:UpdateChoices(names, ids) end
			end,
			setFunc = function(value)
				if not value then return end
				sam.savedVars.subtitlesIgnoredZones[value] = nil
				sam.chat(string.format("Removed %s(%d) from subtitles ignored zones.", GetZoneNameById(value), value))
				local ids, names = GetNoSubtitlesZoneIdsAndNames()
				if JHUI_Samurai_NoSubtitlesZones then JHUI_Samurai_NoSubtitlesZones:UpdateChoices(names, ids) end
			end,
			width = "full",
			reference = "JHUI_Samurai_NoSubtitlesZones",
			disabled = function() return not sam.savedVars.showSubtitles end,
		},
		{
			type = "editbox",
			name = "Add no-subtitles zone ID",
			tooltip = "Enter a zone ID to add to the ignore list",
			getFunc = function()
				return ""
			end,
			setFunc = function(value)
				local zoneId = tonumber(value)
				local zoneName = zoneId and GetZoneNameById(zoneId)
				if (not zoneId or not zoneName or zoneName == "") then
					sam.chat(value .. " is not a valid zone ID!")
					return
				end
				sam.savedVars.subtitlesIgnoredZones[zoneId] = true
				local ids, names = GetNoSubtitlesZoneIdsAndNames()
				if JHUI_Samurai_NoSubtitlesZones then JHUI_Samurai_NoSubtitlesZones:UpdateChoices(names, ids) end
				sam.chat(string.format("Added %s(%d) to subtitles ignored zones.", zoneName, zoneId))
			end,
			isMultiline = false,
			isExtraWide = false,
			width = "full",
			disabled = function() return not sam.savedVars.showSubtitles end,
		},
	}

	local generalOptions = {
		{
			type = "divider",
		},
		{
			type = "description",
			text = "Use JH UI Move Frames to position notifications with a controller.",
		},
		{
			type = "header",
			name = "General Display Options",
		},
        {type="description",text="All Samurai settings are account-wide. Open JH UI Move Frames to preview both notification types."},
        {type="checkbox",name="Additional CrutchAlerts Mechanics",
         tooltip="Zone-specific mechanics from CrutchAlerts, with Samurai's existing display.",
         getFunc=function() return sam.savedVars.crutchAlerts end,
         setFunc=function(v) sam.savedVars.crutchAlerts=v;sam.clearNotifications();sam.refreshCrutch() end},
        {type="checkbox",name="Additional Personal Enemy Casts",
         tooltip="Also show hostile casts and selected timed effects targeting you.",
         getFunc=function() return sam.savedVars.crutchPersonal end,
         setFunc=function(v) sam.savedVars.crutchPersonal=v;sam.clearNotifications();sam.refreshCrutch() end},
        {type="checkbox",name="Predictive Mechanic Timers",
         tooltip="Estimated next mechanic times from CrutchAlerts; not guaranteed exact boss cast times.",
         getFunc=function() return sam.savedVars.crutchPredictions end,
         setFunc=function(v) sam.savedVars.crutchPredictions=v;sam.clearNotifications();sam.refreshCrutch() end},
		{
			type = "divider",
		},
		{
			type = "submenu",
			name = "Boss Timers",
			controls = bossTimers,
		},
		{
			type = "divider",
		},
		{
			type = "header",
			name = "Notifications",
		},
		{
			type = "submenu",
			name = "General",
			controls = generalNotis,
		},
		{
			type = "submenu",
			name = "Kynes Aegis",
			controls = kynesNotis,
		},
		{
			type = "submenu",
			name = "Maw of Lorkhaj",
			controls = mawNotis,
		},
		{
			type = "submenu",
			name = "Cloudrest",
			controls = cloudrestNotis,
		},
		{
			type = "submenu",
			name = "Sunspire",
			controls = sunspireNotis,
		},
		{
			type = "submenu",
			name = "Asylum Sanctorium",
			controls = asylumNotis,
		},
		{
			type = "submenu",
			name = "Halls of Fabrication",
			controls = hofNotis, 
		},
		{
			type = "submenu",
			name = "Sanity's Edge",
			controls = sanityNotis, 
		},
		{
			type = "submenu",
			name = "Lucent Citadel",
			controls = lucentNotis, 
		},
	}

	local potionOptions = {
		{
			type = "description",
			text = "Options to change how potions are displayed (currently, more to come)\nChanges to these settings will take effect on the next zone change.",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Rename Heroism Potions",
			tooltip = "Stop heroism potions from being named generic potion names like 'Essence of Magicka'",
			width = "half",
			getFunc = function() return sam.savedVars.modules.potions.renameHeroism end,
			setFunc = function(value) sam.savedVars.modules.potions.renameHeroism = value end,
		},
		{
			type = "checkbox",
			name = "Rename Tri-Pots",
			tooltip = "Potions that give health, magicka, and stamina back will be renamed to Essence of Tri-Restoration",
			width = "half",
			getFunc = function() return sam.savedVars.modules.potions.renameTri end,
			setFunc = function(value) sam.savedVars.modules.potions.renameTri = value end,
		},
		{
			type = "checkbox",
			name = "Rename Vitality Potions",
			tooltip = "Potions that give health and major vitality will be renamed to Essence of Vitality",
			width = "half",
			getFunc = function() return sam.savedVars.modules.potions.renameVitality end,
			setFunc = function(value) sam.savedVars.modules.potions.renameVitality = value end,
		},
	}

	local targetHealthOptions = {
		{
			type = "description",
			text = "Target health display module (this pretty much duplicates what Combat Metronome displays)",
		},
		{
			type = "divider",
		},
		{
			type = "checkbox",
			name = "Show Target Health",
			tooltip = "Displays the current target's health as a percentage next to the reticle",
			getFunc = function() return sam.savedVars.modules.targetHealth.show end,
			setFunc = function(value) sam.savedVars.modules.targetHealth.show = value; sam.refreshTargetHealth() end,
		},
        {
            type = "slider",
            name = "Target Health X Position",
            tooltip = "Horizontal offset from screen center. Negative = left; positive = right.",
            min = -1000, max = 1000, step = 1, default = 80,
            getFunc = function() return sam.savedVars.modules.targetHealth.offsetX or 80 end,
            setFunc = function(value)
                sam.savedVars.modules.targetHealth.offsetX = value
                sam.applyTargetHealthLayout()
            end,
        },
        {
            type = "slider",
            name = "Target Health Font Scale",
            tooltip = "Size of the target health percentage relative to the original Samurai font (100%).",
            min = 50, max = 200, step = 5, default = 100,
            getFunc = function() return sam.savedVars.modules.targetHealth.fontScale or 100 end,
            setFunc = function(value)
                sam.savedVars.modules.targetHealth.fontScale = value
                sam.applyTargetHealthLayout()
            end,
        },
	}

	local moduleOptions = {
		{
			type = "divider",
		},
		{
			type = "description",
			text = "Individual module options will be accessible here as more are added",
		},
		{
			type = "header",
			name = "Module Options",
		},
		{
			type = "submenu",
			name = "Potions",
			controls = potionOptions, 
		},
		{
			type = "submenu",
			name = "Target Health",
			controls = targetHealthOptions,
		},
	}

	local function append(name, options)
        local controls = {}
        for _, option in ipairs(options) do
            if option.type == "submenu" then
                controls[#controls+1] = {type="header", name=option.name}
                for _, child in ipairs(option.controls) do controls[#controls+1] = child end
            else
                controls[#controls+1] = option
            end
        end
        MyUIMover.extraOptions[#MyUIMover.extraOptions+1] = {type="submenu", name=name, controls=controls}
    end
    append("Samurai - Notifications", generalOptions)
    append("Samurai - Modules", moduleOptions)
end
