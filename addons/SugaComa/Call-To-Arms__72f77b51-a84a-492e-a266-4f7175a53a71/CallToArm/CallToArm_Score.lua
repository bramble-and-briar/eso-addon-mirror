-- Campaign score window and compact HUD. Controls are created once and reused.
local CTA = CallToArm.CTA
local Score = {}
CallToArm.Score = Score

local SCENE_NAME = "CallToArmCampaignScore"
local TICK_SECONDS = 3600
local MAX_SAMPLE_AGE = 5
local HUD_WIDTH, HUD_HEIGHT = 320, 180
local HUD_INSET = 24
Score.DEFAULT_HUD_X = 96
Score.DEFAULT_HUD_Y = 13
local suffixes = {
    [ALLIANCE_ALDMERI_DOMINION] = "aldmeri",
    [ALLIANCE_DAGGERFALL_COVENANT] = "daggerfall",
    [ALLIANCE_EBONHEART_PACT] = "ebonheart",
}
local rows = {}
for alliance = 1, NUM_ALLIANCES do rows[alliance] = { alliance = alliance } end
local panel, hud, scene
local panelActive, hudActive

local function Valid(value)
    return type(value) == "number" and value >= 0
end

local function Rank(a, b)
    if a.score == b.score then return a.alliance < b.alliance end
    return a.score > b.score
end

function Score.RemainingTicks(remaining, nextTick)
    if not Valid(remaining) or remaining <= 0 or not Valid(nextTick)
        or nextTick <= 0 or nextTick > TICK_SECONDS then
        return nil
    end
    -- Count a tick scheduled exactly at campaign end.
    return math.max(0, 1 + math.floor((remaining - nextTick) / TICK_SECONDS))
end

local function Project(row, ticks)
    if ticks == 0 then return row.score end
    if Valid(row.potential) then return row.score + row.potential * ticks end
end

function Score.ProjectFinish(standings, ticks)
    if ticks == nil then return nil end
    local first = Project(standings[1], ticks)
    local second = Project(standings[2], ticks)
    local third = Project(standings[3], ticks)
    if first == nil or second == nil or third == nil then return nil end
    return first, second, third
end

-- Observed Gray Host full-map rate before campaign scoring bonuses.
local HOME_CAMPAIGN_SWEEP_RATE = 280

function Score.HomeCampaignSweepLimit(campaignId, homeCampaignId, ticks, runnerUpRate, thirdRate)
    if not homeCampaignId or homeCampaignId == 0 or campaignId ~= homeCampaignId or not ticks or ticks <= 0
        or not Valid(runnerUpRate) or not Valid(thirdRate)
        or math.max(runnerUpRate, thirdRate) > HOME_CAMPAIGN_SWEEP_RATE then
        return nil
    end
    return ticks * HOME_CAMPAIGN_SWEEP_RATE
end

local function RivalScoringBonusActive(campaignId, runnerUp, thirdPlace)
    local underdogLeader = GetCampaignUnderdogLeaderAlliance(campaignId)
    return IsUnderpopBonusEnabled(campaignId, runnerUp.alliance)
        or IsUnderpopBonusEnabled(campaignId, thirdPlace.alliance)
        or (underdogLeader ~= 0 and underdogLeader ~= nil)
end

local function IsCyrodiilScoring(campaignId)
    return type(GetCampaignRulesetId) == "function"
        and type(GetCampaignRulesetType) == "function"
        and CAMPAIGN_RULESET_TYPE_CYRODIIL ~= nil
        and GetCampaignRulesetType(GetCampaignRulesetId(campaignId)) == CAMPAIGN_RULESET_TYPE_CYRODIIL
end

function Score.WriteBriefingProjection(campaignId, standings, write)
    if #standings ~= NUM_ALLIANCES or not IsCyrodiilScoring(campaignId) then
        write("Scoring projection unavailable for this campaign.")
        return
    end
    for _, row in ipairs(standings) do
        if not Valid(row.score) then
            write("Scoring projection unavailable: current scores are incomplete.")
            return
        end
    end
    local ticks = Score.RemainingTicks(GetSecondsUntilCampaignEnd(campaignId),
        GetSecondsUntilCampaignScoreReevaluation(campaignId))
    if ticks == 0 then
        write("Scoring projection: no scoring ticks left.")
        return
    end
    table.sort(standings, Rank)
    local first, second, third = Score.ProjectFinish(standings, ticks)
    if not first then
        write("Scoring projection unavailable: scoring rates or timing are incomplete.")
        return
    end
    write(string.format("Current-rate finish (%d ticks left):", ticks))
    local finishes = { first, second, third }
    for i, row in ipairs(standings) do
        write(string.format("%s: %d + (%d x %d) = %d",
            CTA.GetPlainAllianceNameShort(row.alliance), row.score, row.potential, ticks, finishes[i]))
    end

    local leader, runnerUp, thirdPlace = standings[1], standings[2], standings[3]
    local sweep = Score.HomeCampaignSweepLimit(campaignId, GetAssignedCampaignId(), ticks,
        runnerUp.potential, thirdPlace.potential)
    if not sweep then
        write("Full-map comparison unavailable for these standings.")
        return
    end
    write(string.format("Separate full-map scenarios before bonuses: %d x %d = %d points per challenger.",
        HOME_CAMPAIGN_SWEEP_RATE, ticks, sweep))
    write(string.format("For first (%s stays at %d): %s %d + %d = %d, or %s %d + %d = %d.",
        CTA.GetPlainAllianceNameShort(leader.alliance), leader.score,
        CTA.GetPlainAllianceNameShort(runnerUp.alliance), runnerUp.score, sweep, runnerUp.score + sweep,
        CTA.GetPlainAllianceNameShort(thirdPlace.alliance), thirdPlace.score, sweep, thirdPlace.score + sweep))
    if RivalScoringBonusActive(campaignId, runnerUp, thirdPlace) then
        write("Rival scoring bonus active. The sweep figures exclude bonuses, so the outlook uses current rates.")
    elseif leader.score - runnerUp.score > sweep then
        write(string.format("For second (%s stays at %d): %s can reach %d. Second %s.",
            CTA.GetPlainAllianceNameShort(runnerUp.alliance), runnerUp.score,
            CTA.GetPlainAllianceNameShort(thirdPlace.alliance), thirdPlace.score + sweep,
            runnerUp.score - thirdPlace.score > sweep and "holds" or "remains contested"))
    end
end

function Score.GetHudOffsets(width, height, horizontal, vertical)
    local function Offset(size, controlSize, percentage, default)
        local room = math.max(0, size - controlSize)
        local inset = math.min(HUD_INSET, room / 2)
        local position = math.max(0, math.min(100, tonumber(percentage) or default))
        return math.floor(inset + (room - 2 * inset) * position / 100 + 0.5)
    end
    return Offset(width, HUD_WIDTH, horizontal, Score.DEFAULT_HUD_X),
        Offset(height, HUD_HEIGHT, vertical, Score.DEFAULT_HUD_Y)
end

local function PositionHud()
    if not hud then return end
    local settings = CallToArm.SV.ui
    local width, height = GuiRoot:GetDimensions()
    local x, y = Score.GetHudOffsets(width, height, settings.scoreHudX, settings.scoreHudY)
    hud.control:ClearAnchors()
    hud.control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function MakeLabel(view, name, x, y, width, font, alignment)
    local label = WINDOW_MANAGER:CreateControl(view.control:GetName() .. name, view.control, CT_LABEL)
    label:SetAnchor(TOPLEFT, view.control, TOPLEFT, x, y)
    label:SetWidth(width)
    label:SetFont(font)
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetMaxLineCount(1)
    return label
end

local function MakeView(name, compact)
    local control = WINDOW_MANAGER:CreateTopLevelWindow(name)
    control:SetHidden(true)
    control:SetMouseEnabled(false)
    control:SetDimensions(compact and HUD_WIDTH or 760, compact and HUD_HEIGHT or 460)
    if not compact then
        control:SetAnchor(CENTER, GuiRoot, CENTER)
    end
    local background = WINDOW_MANAGER:CreateControl(name .. "Background", control, CT_BACKDROP)
    background:SetAnchorFill(control)
    background:SetCenterColor(0.035, 0.042, 0.055, compact and 0.84 or 0.97)
    background:SetEdgeColor(0.48, 0.40, 0.26, 0.85)
    background:SetEdgeTexture("EsoUI/Art/Miscellaneous/Gamepad/gp_toolTip_edge_semiTrans_16.dds", 128, 16, 8, 0)

    local view = { control = control, rows = {}, compact = compact }
    view.title = MakeLabel(view, "Title", 18, 10, compact and 284 or 724, compact and "ZoFontGamepad22" or "ZoFontGamepad34")
    view.title:SetColor(1, 0.83, 0.53, 1)
    if compact then
        view.outlook = MakeLabel(view, "Outlook", 18, 144, 284, "ZoFontGamepad22")
    else
        view.time = MakeLabel(view, "Time", 18, 54, 724, "ZoFontGamepad22")
        view.current = MakeLabel(view, "Current", 387, 96, 155, "ZoFontGamepad22", TEXT_ALIGN_RIGHT)
        view.current:SetText("Current score")
        view.next = MakeLabel(view, "Next", 557, 96, 175, "ZoFontGamepad22", TEXT_ALIGN_RIGHT)
        view.next:SetText("Next scoring tick")
        view.outlook = MakeLabel(view, "Outlook", 18, 308, 724, "ZoFontGamepad27")
        view.detail = MakeLabel(view, "Detail", 18, 348, 724, "ZoFontGamepad22")
        view.detail:SetMaxLineCount(3)
    end
    for rank = 1, NUM_ALLIANCES do
        local y = compact and (42 + (rank - 1) * 33) or (130 + (rank - 1) * 55)
        local size = compact and 29 or 48
        local art = WINDOW_MANAGER:CreateControl(name .. "Icon" .. rank, control, CT_TEXTURE)
        art:SetDimensions(size, size)
        art:SetAnchor(TOPLEFT, control, TOPLEFT, 18, y - 3)
        local font = compact and "ZoFontGamepad22" or "ZoFontGamepad27"
        view.rows[rank] = {
            art = art,
            name = MakeLabel(view, "Alliance" .. rank, compact and 52 or 76, y, compact and 76 or 310, font),
            score = MakeLabel(view, "Score" .. rank, compact and 124 or 387, y, compact and 92 or 155, font, TEXT_ALIGN_RIGHT),
            potential = MakeLabel(view, "Potential" .. rank, compact and 221 or 557, y, compact and 83 or 175, font, TEXT_ALIGN_RIGHT),
        }
    end
    return view
end

local function RenderRows(view, available, settings)
    local showNext = settings.scoreShowNext ~= false
    if view.next then view.next:SetHidden(not showNext) end
    for rank, controls in ipairs(view.rows) do
        local row = rows[rank]
        local alliance = row.alliance
        local showIcon = available and settings.scoreIcon ~= "None"
        controls.art:SetHidden(not showIcon)
        controls.name:SetHidden(not available)
        controls.score:SetHidden(not available)
        controls.potential:SetHidden(not available or not showNext)
        if available then
            if showIcon then
                if settings.scoreIcon == "Keep" then
                    controls.art:SetTexture("EsoUI/Art/Campaign/overview_keepIcon_" .. suffixes[alliance] .. ".dds")
                else
                    controls.art:SetTexture("EsoUI/Art/Campaign/Gamepad/gp_overview_allianceIcon_" .. suffixes[alliance] .. ".dds")
                end
            end
            controls.name:SetText(view.compact and CTA.GetPlainAllianceNameShort(alliance) or GetAllianceName(alliance))
            local r, g, b = CTA.GetAllianceRGB(alliance)
            controls.name:SetColor(r, g, b, 1)
            controls.score:SetText(tostring(row.score))
            if showNext then
                controls.potential:SetText(Valid(row.potential) and ("+" .. row.potential) or "N/A")
            end
        end
    end
end

local visibleCampaign, visibleSequence
local observedEnd
local function Refresh()
    if not panelActive and not hudActive then return end
    local campaignId, hasDetails, index = CTA.GetScoreContext()
    local sequence = campaignId and GetCampaignSequenceId(campaignId)
    local valid = campaignId and (hasDetails or index ~= nil)
    local remaining, nextTick
    if campaignId ~= visibleCampaign or sequence ~= visibleSequence then
        visibleCampaign, visibleSequence, observedEnd = campaignId, sequence, nil
    end
    if valid then
        if hasDetails then
            remaining = GetSecondsUntilCampaignEnd(campaignId)
            nextTick = GetSecondsUntilCampaignScoreReevaluation(campaignId)
        else
            local _, secondsUntilEnd = GetSelectionCampaignTimes(index)
            remaining = secondsUntilEnd
        end
        -- Suppress clinch results during rollover even if the old score is still cached.
        local now = GetTimeStamp()
        if Valid(remaining) and remaining > 0 then
            if not observedEnd or now + remaining < observedEnd then observedEnd = now + remaining end
            if now >= observedEnd then remaining = nil end
        end
        for _, row in ipairs(rows) do
            if hasDetails then
                row.score = GetCampaignAllianceScore(campaignId, row.alliance)
                row.potential = GetCampaignAlliancePotentialScore(campaignId, row.alliance)
            else
                row.score = GetSelectionCampaignAllianceScore(index, row.alliance)
                row.potential = nil
            end
            if not Valid(row.score) then valid = false end
        end
        if valid then table.sort(rows, Rank) end
    end

    local name = campaignId and GetCampaignName(campaignId)
    if not name or name == "" then name = "Campaign scores" end
    local settings = CallToArm.SV.ui
    if hudActive then
        hud.title:SetText(valid and name or "Campaign scores unavailable")
        hud.control:SetDimensions(HUD_WIDTH, valid and HUD_HEIGHT or 76)
        RenderRows(hud, valid, settings)
        hud.outlook:SetHidden(false)
        hud.outlook:ClearAnchors()
        hud.outlook:SetAnchor(TOPLEFT, hud.control, TOPLEFT, 18, valid and 144 or 41)
    end
    if panelActive then
        panel.title:SetText(name)
        RenderRows(panel, valid, settings)
        local ends = CallToArm.Status.FormatCampaignRemaining(remaining) or "unavailable"
        local tick = CallToArm.Status.FormatCampaignRemaining(nextTick) or "unavailable"
        panel.time:SetText("Ends in " .. ends .. "   |   Scores in " .. tick)
    end

    local outlook, compactOutlook = "No dispatch from the front yet, Soldier", "Awaiting dispatch"
    local detail = "Campaign scores unavailable. Select an assigned or current campaign."
    local r, g, b = 1, 0.83, 0.53
    if valid then
        local playerAlliance = GetUnitAlliance("player")
        local leader, runnerUp, thirdPlace = rows[1], rows[2], rows[3]
        local gap = leader.score - runnerUp.score
        local ticks
        if hasDetails and IsCyrodiilScoring(campaignId) then
            ticks = Score.RemainingTicks(remaining, nextTick)
        end
        local first, second, third = Score.ProjectFinish(rows, ticks)
        detail = ""
        if ticks == 0 then
            if gap == 0 then
                outlook, compactOutlook = "The last tally ends in a deadlock, Soldier", "Final tally tied"
            elseif playerAlliance == leader.alliance then
                outlook, compactOutlook = "The last tally is ours, Soldier", "Final tally: we lead"
                r, g, b = 0.52, 0.89, 0.59
            else
                outlook, compactOutlook = "The final tally is in, Soldier", "Final tally in"
            end
            detail = "No scoring ticks left"
        elseif first then
            local sweepLimit = Score.HomeCampaignSweepLimit(campaignId, GetAssignedCampaignId(), ticks, runnerUp.potential, thirdPlace.potential)
            local bonusActive = sweepLimit and RivalScoringBonusActive(campaignId, runnerUp, thirdPlace)
            local rivalIsThird = third > second
            local rival = rivalIsThird and thirdPlace or runnerUp
            local rivalFinish = math.max(second, third)
            local rivalName = CTA.GetPlainAllianceNameShort(rival.alliance)
            if first == rivalFinish or (rivalFinish > first and second == third) then
                outlook, compactOutlook = "A deadlock at the finish, if this pace holds", "Deadlock at this pace"
            elseif first > rivalFinish then
                if playerAlliance == leader.alliance then
                    outlook, compactOutlook = "Hold the line, Soldier. We win at this pace", "We win at this pace"
                    r, g, b = 0.52, 0.89, 0.59
                else
                    local leaderName = CTA.GetPlainAllianceNameShort(leader.alliance)
                    outlook, compactOutlook = leaderName .. " holds the lead at this pace, Soldier", leaderName .. " holds its lead"
                end
            elseif playerAlliance == rival.alliance then
                outlook, compactOutlook = "Keep pressing, Soldier. We take the lead at this pace", "We overtake at this pace"
                r, g, b = 0.52, 0.89, 0.59
            elseif playerAlliance == leader.alliance then
                outlook, compactOutlook = "Rally, Soldier. " .. rivalName .. " overtakes us at this pace", rivalName .. " overtakes us"
            else
                outlook, compactOutlook = rivalName .. " takes the lead at this pace, Soldier", rivalName .. " overtakes"
            end
            if sweepLimit and gap > sweepLimit and not bonusActive then
                local leaderName = CTA.GetPlainAllianceNameShort(leader.alliance)
                local runnerName = CTA.GetPlainAllianceNameShort(runnerUp.alliance)
                local thirdName = CTA.GetPlainAllianceNameShort(thirdPlace.alliance)
                outlook = "Hold Aloft the Banners of Victory"
                detail = leaderName .. " holds first against a full-map sweep before bonuses."
                if runnerUp.score - thirdPlace.score > sweepLimit then
                    compactOutlook = "First holds | Second holds"
                    detail = detail .. "\n" .. runnerName .. " also holds second against a sweep."
                else
                    compactOutlook = "First holds | Second contested"
                    detail = detail .. "\nSecond remains contested between " .. runnerName .. " and " .. thirdName .. "."
                end
                if playerAlliance == leader.alliance then
                    r, g, b = 0.52, 0.89, 0.59
                end
            else
                detail = bonusActive and "A rival scoring bonus is active. Outlook follows current rates."
                    or "Outlook based on current scoring rates."
                if gap == 0 and first ~= rivalFinish and not (rivalFinish > first and second == third) then
                    detail = "First place is currently tied. Outlook follows current rates."
                end
            end
        else
            outlook, compactOutlook = "No reliable forecast yet, Soldier", "Forecast unavailable"
            if gap == 0 then
                outlook, compactOutlook = "The front is deadlocked, Soldier", "Tied for first"
            end
            detail = "Scoring rate projection unavailable."
        end
    end
    if hudActive then
        hud.outlook:SetColor(r, g, b, 1)
        hud.outlook:SetText(compactOutlook)
    end
    if panelActive then
        panel.outlook:SetColor(r, g, b, 1)
        panel.outlook:SetText(outlook)
        panel.detail:SetText(detail)
    end
end

local function UpdateMonitoring()
    EVENT_MANAGER:UnregisterForUpdate(SCENE_NAME)
    if panelActive or hudActive then
        Refresh()
        EVENT_MANAGER:RegisterForUpdate(SCENE_NAME, MAX_SAMPLE_AGE * 1000, Refresh)
    end
end

local hudFragment, previewScene

function Score.GetHudMode()
    local settings = CallToArm.SV.ui
    return settings.scoreHudMode or (settings.scorePinned and "Always On" or "Off")
end

function Score.ShouldShowHud(mode, inAvA, current, home)
    return mode == "Always On" or (mode == "Home Campaign Only" and inAvA
        and home ~= nil and home ~= 0 and current == home)
end

function Score.ApplySettings()
    local mode = Score.GetHudMode()
    local showHud = Score.ShouldShowHud(mode, IsPlayerInAvAWorld(), GetCurrentCampaignId(), GetAssignedCampaignId())
    if mode ~= "Off" and not hudFragment then
        hud = MakeView("CallToArmScoreHUD", true)
        hud.control:SetDrawTier(DT_HIGH)
        hudFragment = ZO_SimpleSceneFragment:New(hud.control)
        hudFragment:RegisterCallback("StateChange", function(_, state)
            if state == SCENE_FRAGMENT_SHOWING or state == SCENE_FRAGMENT_HIDING then
                hudActive = state == SCENE_FRAGMENT_SHOWING
                UpdateMonitoring()
            end
        end)
    end
    if hudFragment then
        if mode == "Off" and previewScene then
            previewScene:RemoveTemporaryFragment(hudFragment)
            previewScene = nil
        end
        PositionHud()
        for _, hudScene in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
            if showHud then
                if not hudScene:HasFragment(hudFragment) then hudScene:AddFragment(hudFragment) end
            elseif hudScene:HasFragment(hudFragment) then
                hudScene:RemoveFragment(hudFragment)
            end
        end
    end
    Refresh()
end

function Score.PreviewHudPosition()
    if Score.GetHudMode() == "Off" or not hudFragment then return end
    PositionHud()
    local currentScene = SCENE_MANAGER:GetCurrentScene()
    if currentScene and not currentScene:HasFragment(hudFragment) then
        previewScene = currentScene
        currentScene:AddTemporaryFragment(hudFragment)
    end
end

function Score.Open()
    if not scene then
        panel = MakeView("CallToArmScoreWindow", false)
        scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
        scene:AddFragment(ZO_SimpleSceneFragment:New(panel.control))
        local keys = { alignment = KEYBIND_STRIP_ALIGN_LEFT }
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(keys, GAME_NAVIGATION_TYPE_BUTTON)
        scene:RegisterCallback("StateChange", function(_, state)
            if state == SCENE_SHOWING then
                panelActive = true
                UpdateMonitoring()
                KEYBIND_STRIP:AddKeybindButtonGroup(keys)
            elseif state == SCENE_HIDING then
                panelActive = false
                KEYBIND_STRIP:RemoveKeybindButtonGroup(keys)
                UpdateMonitoring()
            end
        end)
    end
    if SCENE_MANAGER:GetCurrentSceneName() ~= SCENE_NAME then SCENE_MANAGER:Push(SCENE_NAME) end
end

function Score.Init()
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_PLAYER_ACTIVATED, Score.ApplySettings)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_ASSIGNED_CAMPAIGN_CHANGED, Score.ApplySettings)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_SCREEN_RESIZED, PositionHud)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_CAMPAIGN_SCORE_DATA_CHANGED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_KEEP_ALLIANCE_OWNER_CHANGED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_OBJECTIVES_UPDATED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_CAMPAIGN_UNDERPOP_BONUS_CHANGE_NOTIFICATION, Refresh)
    Score.ApplySettings()
end

