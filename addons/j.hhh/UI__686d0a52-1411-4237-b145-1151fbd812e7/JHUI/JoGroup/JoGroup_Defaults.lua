JHUI_JoGroup = JHUI_JoGroup or {}
local Jo = JHUI_JoGroup

Jo.defaults = {
	position = {
		offsetX = 32,
		offsetY = 32,
	},
	opacity = {
		oorAlpha = 0.5,
		glossAlpha = 1,
		bgAlpha = 0.8,
	},
	text = {
		fontSize = 13,
		fontFam = "BOLD_FONT",
	},
	ordening = {
		sort = "index",
		padding = 5,
		unitsPerColumn = 6,
		directionX = "right",
		directionY = "down",
	},
	colours = {
		tankColour = "red",
		healerColour = "brightgreen",
		dpsColour = "blue",
		customColour = false,
		customTankColour = {1, 1, 1, 1},
		customHealerColour = {1, 1, 1, 1},
		customDpsColour = {1, 1, 1, 1},
        shield = {1, 0.49, 0.13, 0.88},
        trauma = {0.8, 0.8, 0.8, 0.6},
		warHorn = {0.2, 0.75, 0.15, 1},
		crShade = {0.36, 0.13, 0.75, .8},
	},
	show = {
		defaultFrames = false,
		notifications = true,
		healthValues = true,
		foodBuffs = true,
		regen = true,
		warHorn = true,
		crShade = true,
		diffIndicator = true,
	},
	frameWidth = 145,
	barHeight = 0, -- migrate the old font-derived height on first load
	
}
-- Native gradients where present, portable fallback colours otherwise.
local gradients=ZO_POWER_BAR_GRADIENT_COLORS or {}
local function gradient(r,g,b) return {ZO_ColorDef:New(r*.6,g*.6,b*.6,1),ZO_ColorDef:New(r,g,b,1)} end
Jo.barColour = {
    blue=gradients[COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA or -1] or gradient(.1,.45,1),
    red=gradients[COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH or -1] or gradient(.95,.12,.1),
    green=gradients[COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA or -1] or gradient(.15,.7,.25),
    yellow=ZO_SKILL_XP_BAR_GRADIENT_COLORS or gradient(1,.8,.15),
    orange=(ZO_CP_BAR_GRADIENT_COLORS or {})[ATTRIBUTE_HEALTH or -1] or gradient(1,.45,.1),
    brightgreen=ZO_AVA_RANK_GRADIENT_COLORS or gradient(.2,.9,.15),
    silverblue=ZO_CONDITION_GRADIENT_COLORS or gradient(.6,.75,.9),
}
Jo.capacity = math.max(12, tonumber(MAX_GROUP_SIZE_THRESHOLD) or 0,tonumber(GROUP_SIZE_MAX) or 0)
Jo.frameHeight = 60
Jo.leaderIconSize = 28
Jo.indicatorSize = 18
Jo.deadIconSize = 48
Jo.statusBarHeight = 20
Jo.innerBarHeight = 16
Jo.statusBorder = 2
Jo.arrowSize = 16


function Jo.Scale()
    local ok,value=pcall(GetSetting,SETTING_TYPE_UI,UI_SETTING_CUSTOM_SCALE)
    return 1/math.max(.1,ok and tonumber(value) or 1)
end
