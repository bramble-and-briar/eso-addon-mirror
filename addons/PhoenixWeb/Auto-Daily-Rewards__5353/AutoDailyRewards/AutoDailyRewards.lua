local ADDON_NAME = "AutoDailyTomeRewards"
local claimPending = false

local function GetActivityName(activity)
	if type(activity.GetName) == "function" then
		local name = activity:GetName()
		if type(name) == "string" and name ~= "" then
			return name
		end
	end
	return GetString(ADR_UNNAMED_ACTIVITY)
end

local function IsClaimTarget(activity)
	local isDailyActivity = type(activity.IsDailyActivity) == "function"
		and activity:IsDailyActivity()
	local isLoginActivity = GetActivityName(activity):lower() == GetString(ADR_DAILY_LOGIN_ACTIVITY_NAME):lower()
	return isDailyActivity or isLoginActivity
end

local function GetActivities()
	local includeAllActivities = function()
		return true
	end
	return TIMED_ACTIVITIES_MANAGER:ActivitiesIterator({ includeAllActivities })
end

local function PrintStatus()
	if not TIMED_ACTIVITIES_MANAGER
		or type(TIMED_ACTIVITIES_MANAGER.ActivitiesIterator) ~= "function" then
		d(GetString(ADR_ACTIVITY_DATA_UNAVAILABLE))
		return
	end

	local total, claimable = 0, 0
	for _, activity in GetActivities() do
		if IsClaimTarget(activity) then
			total = total + 1
			local canClaim = type(activity.CanClaim) == "function" and activity:CanClaim()
			local progress = type(activity.GetProgress) == "function" and activity:GetProgress()
			local maxProgress = type(activity.GetMaxProgress) == "function" and activity:GetMaxProgress()
			local timesClaimed = type(activity.GetNumTimesClaimed) == "function" and activity:GetNumTimesClaimed()
			local timesClaimable = type(activity.GetTotalNumTimesClaimable) == "function" and activity:GetTotalNumTimesClaimable()

			if canClaim then
				claimable = claimable + 1
			end

			d(zo_strformat(
				GetString(ADR_ACTIVITY_STATUS),
				GetActivityName(activity),
				tostring(progress),
				tostring(maxProgress),
				tostring(timesClaimed),
				tostring(timesClaimable),
				GetString(canClaim and ADR_CLAIMABLE or ADR_NOT_CLAIMABLE)
			))
		end
	end

	d(zo_strformat(GetString(ADR_STATUS_SUMMARY), total, claimable))

	if total == 0 then
		d(GetString(ADR_NO_ACTIVITIES))
	end
end

local function ClaimDailyTomeRewards(reportStatus)
	if claimPending then
		if reportStatus then
			d(GetString(ADR_CLAIM_CHECK_IN_PROGRESS))
		end
		return
	end
	if not TIMED_ACTIVITIES_MANAGER
		or type(TIMED_ACTIVITIES_MANAGER.ActivitiesIterator) ~= "function" then
		if reportStatus then
			d(GetString(ADR_ACTIVITY_DATA_UNAVAILABLE))
		end
		return
	end

	claimPending = true
	zo_callLater(function()
		claimPending = false
	end, 2000)

	local claimsRequested = 0
	for _, activity in GetActivities() do
		if IsClaimTarget(activity)
			and type(activity.CanClaim) == "function"
			and activity:CanClaim()
			and type(activity.Claim) == "function" then
			activity:Claim()
			claimsRequested = claimsRequested + 1
			d(zo_strformat(GetString(ADR_CLAIM_REQUESTED), GetActivityName(activity)))
		end
	end

	if claimsRequested > 0 then
		d(zo_strformat(GetString(ADR_CLAIMS_REQUESTED), claimsRequested))
	elseif reportStatus then
		d(GetString(ADR_NO_CLAIMABLE_ACTIVITIES))
	end
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME .. "Activated", EVENT_PLAYER_ACTIVATED, function()
	zo_callLater(function()
		ClaimDailyTomeRewards(false)
	end, 1000)
end)

if EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED then
	EVENT_MANAGER:RegisterForEvent(
		ADDON_NAME .. "Progress",
		EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED,
		function()
			ClaimDailyTomeRewards(false)
		end
	)
end

if TIMED_ACTIVITIES_MANAGER
	and type(TIMED_ACTIVITIES_MANAGER.RegisterCallback) == "function" then
	TIMED_ACTIVITIES_MANAGER:RegisterCallback("OnActivitiesUpdated", function()
		ClaimDailyTomeRewards(false)
	end)
end

SLASH_COMMANDS["/adt"] = function(argument)
	local command = argument and argument:lower():match("^%s*(%S+)") or ""
	if command == "status" or command == "debug" then
		PrintStatus()
	else
		ClaimDailyTomeRewards(true)
	end
end
