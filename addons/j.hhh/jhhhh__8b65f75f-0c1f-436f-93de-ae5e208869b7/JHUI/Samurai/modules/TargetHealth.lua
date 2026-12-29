local sam = JHUI_Samurai

local white = "FFFFFF"
local red = "FF0000"
local floor = math.floor
local format = string.format

local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH
local reactions = {
	[UNIT_REACTION_HOSTILE] = true,
	[UNIT_REACTION_NEUTRAL] = true,
}

local function healthHandler(event, unitTag, powerIndex, powerType, powerValue, powerMax, powerEffectiveMax)
	if not sam.savedVars.modules.targetHealth.show or not powerMax or powerMax <= 0 or not powerValue or powerValue <= 0 then
		sam.UI.targetHealth:SetHidden(true)
		return
	end
	local value = floor((powerValue / powerMax) * 100 + 0.5)
	local color = value > 25 and white or red
	sam.UI.targetHealthText:SetText(format("|c%s%d%%|r", color, value))
	sam.UI.targetHealth:SetHidden(false)
end

function sam.refreshTargetHealth()
	if not sam.savedVars.modules.targetHealth.show or GetUnitName('reticleover') == "" then
		sam.EM:UnregisterForEvent(sam.name.."JHUI_SamuraiTargetHealth", EVENT_POWER_UPDATE)
		sam.UI.targetHealth:SetHidden(true)
	else
		if not reactions[GetUnitReaction('reticleover')] then
			sam.EM:UnregisterForEvent(sam.name.."JHUI_SamuraiTargetHealth", EVENT_POWER_UPDATE)
			sam.UI.targetHealth:SetHidden(true)
			return
		end
		sam.EM:RegisterForEvent(sam.name.."JHUI_SamuraiTargetHealth", EVENT_POWER_UPDATE, healthHandler)
		sam.EM:AddFilterForEvent(sam.name.."JHUI_SamuraiTargetHealth", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "reticleover", REGISTER_FILTER_POWER_TYPE, HEALTH)
		local current, maximum = GetUnitPower("reticleover", HEALTH)
		healthHandler(nil, "reticleover", nil, HEALTH, current, maximum)
	end
end

-- Preserve the original font and Y anchor. Layout only changes on init or settings changes.
function sam.applyTargetHealthLayout()
    local opt = sam.savedVars.modules.targetHealth
    local x = math.max(-1000, math.min(1000, tonumber(opt.offsetX) or 80))
    local scale = math.max(50, math.min(200, tonumber(opt.fontScale) or 100))
    sam.UI.targetHealth:ClearAnchors()
    sam.UI.targetHealth:SetAnchor(CENTER, GuiRoot, CENTER, x, 0)
    sam.UI.targetHealthText:SetScale(scale / 100)
end

function sam.setupTargetHealthModule()
	sam.UI.targetHealth = JHUI_SamuraiTargetHealth
	sam.UI.targetHealthText = JHUI_SamuraiTargetHealth_Text
	sam.applyTargetHealthLayout()

	sam.EM:RegisterForEvent(sam.name.."JHUI_SamuraiTargetHealth", EVENT_RETICLE_TARGET_CHANGED, sam.refreshTargetHealth)
	sam.refreshTargetHealth()
end

