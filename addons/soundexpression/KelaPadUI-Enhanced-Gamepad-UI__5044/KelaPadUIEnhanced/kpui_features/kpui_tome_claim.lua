-- Claims Tamriel Tomes challenges (the timed activities) as soon as they complete, so the
-- game's "ready to claim" prompt does not stay on screen, and says in system chat what was
-- claimed, how much, and whether a new Tome level came with it.

local KelaPadUI = KelaPadUI

local EVENT_NAMESPACE = "KelaPadUI_TomeClaim"
local ACTIVATED_NAMESPACE = "KelaPadUI_TomeClaimActivated"
-- Let the game's own manager see the progress update before the claim is made.
local CLAIM_DELAY_MS = 300
local LOGIN_SWEEP_DELAY_MS = 1000
-- Claims made close together are reported together, once the Tome points have arrived.
local REPORT_DELAY_MS = 2000
-- A challenge with several levels is claimable again once a claim has gone through, so the next
-- sweep follows the claim quickly. The same level is not claimed twice within this time.
local RECLAIM_COOLDOWN_MS = 10000
local FOLLOW_UP_SWEEP_MS = 1000

local claimedAt = {}
local reports = {}
local tierBefore = nil
local reportQueued = false

-- The current page of the active Tome, or nil when it cannot be read yet.
local function GetTomeTier()
	local manager = TAMRIEL_TOMES_MANAGER
	if not manager then
		return nil
	end
	local tomeId = manager:GetActiveTomeId()
	if not tomeId or tomeId == 0 then
		return nil
	end
	local tome = ZO_TamrielTomeData:New(tomeId)
	if tome.tamrielTomeIndex == nil or tome.rewardTrackId == nil then
		return nil
	end
	return tome:GetCurrentTier()
end

local function Report()
	reportQueued = false
	-- A local system message in your own chat window; never sent to anyone.
	for _, report in ipairs(reports) do
		local text = report.text
		-- "Claimed: x / y" as the Tome challenges list shows it (the game's own string, so it is
		-- translated), read now that the claim has gone through.
		local activity = TIMED_ACTIVITIES_MANAGER and TIMED_ACTIVITIES_MANAGER:GetActivityDataByIndex(report.index)
		if activity and activity:GetTotalNumTimesClaimable() > 0 then
			local total = activity:IsEffectivelyInfinitelyClaimable()
				and zo_iconFormatInheritColor("EsoUI/Art/TamrielTomes/infinity_loop.dds", 22, 22)
				or tostring(activity:GetTotalNumTimesClaimable())
			text = text .. "  " .. zo_strformat(SI_TIMED_ACTIVITY_CLAIMED_PROGRESS, activity:GetNumTimesClaimed(), total)
		end
		CHAT_ROUTER:AddSystemMessage(KelaPadUI.Const.ChatLine(text))
	end
	reports = {}
	local before, after = tierBefore, GetTomeTier()
	tierBefore = nil
	if before and after and after > before then
		CHAT_ROUTER:AddSystemMessage(KelaPadUI.Const.ChatLine(string.format(GetString(KELA_TOME_CLAIM_LEVEL), after), KelaPadUI.Const.Colors.COLOR_GOLD))
	end
end

local ClaimReady

local function Claim(activity)
	local index = activity:GetIndex()
	local now = GetGameTimeMilliseconds()
	-- Keyed by the number of claims already made, so each new level is a new claim.
	local key = index .. ":" .. activity:GetNumTimesClaimed()
	if claimedAt[key] and now - claimedAt[key] < RECLAIM_COOLDOWN_MS then
		return
	end
	claimedAt[key] = now

	if tierBefore == nil then
		tierBefore = GetTomeTier()
	end
	local currencyType, amount = activity:GetCurrencyRewardInfo()
	local reward = ""
	if currencyType and amount and amount > 0 then
		-- The amount and one currency icon. The currency's name is left out: it carries icon markup
		-- of its own, which showed as a texture path and a second icon in chat.
		reward = ZO_CurrencyControl_FormatAndLocalizeCurrency(amount) .. " " .. zo_iconFormat(ZO_Currency_GetPlatformCurrencyIcon(currencyType), 24, 24)
	end
	local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, activity:GetName())
	if reward ~= "" then
		-- string.format, not zo_strformat: the reward holds icon markup that zo_strformat can mangle.
		reports[#reports + 1] = { index = index, text = string.format(GetString(KELA_TOME_CLAIM_DONE_REWARD), name, reward) }
	else
		reports[#reports + 1] = { index = index, text = string.format(GetString(KELA_TOME_CLAIM_DONE), name) }
	end
	activity:Claim()
	-- Another level may be ready once this one is claimed.
	zo_callLater(ClaimReady, FOLLOW_UP_SWEEP_MS)

	if not reportQueued then
		reportQueued = true
		zo_callLater(Report, REPORT_DELAY_MS)
	end
end

-- Claims every completed challenge that can be claimed. The game's "excluded from the HUD claim
-- prompt" flag is not checked: a challenge that never shows the prompt (the daily login challenge,
-- claimable again after every reset and never fully claimed) must still be claimed.
function ClaimReady()
	local manager = TIMED_ACTIVITIES_MANAGER
	if not manager then
		return
	end
	for _, activity in manager:ActivitiesIterator() do
		if activity:CanClaim() and not activity:IsLocked() then
			Claim(activity)
		end
	end
end

-- One sweep at a time: login fires several of the events below within seconds.
local sweepQueued = false
local function QueueSweep(delayMs)
	if sweepQueued then
		return
	end
	sweepQueued = true
	zo_callLater(function()
		sweepQueued = false
		ClaimReady()
	end, delayMs)
end

local function OnProgressUpdated()
	-- Every progress step can open a claim (the game's prompt appears then), not only the last one.
	QueueSweep(CLAIM_DELAY_MS)
end

-- Challenges finished while you were logged out are claimed once the character has loaded (login,
-- reload, and each zone change), and again when the game fills in its challenge list, which can
-- come after the character is active.
local function OnPlayerActivated()
	QueueSweep(LOGIN_SWEEP_DELAY_MS)
end

local function OnActivitiesUpdated()
	QueueSweep(CLAIM_DELAY_MS)
end

function KelaPadUI.SetupTomeClaim()
	if KelaPadUI.TomeClaimInitialized then
		return
	end
	KelaPadUI.TomeClaimInitialized = true
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED, OnProgressUpdated)
	EVENT_MANAGER:RegisterForEvent(ACTIVATED_NAMESPACE, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
	EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE .. "_Updated", EVENT_TIMED_ACTIVITIES_UPDATED, OnActivitiesUpdated)
end
