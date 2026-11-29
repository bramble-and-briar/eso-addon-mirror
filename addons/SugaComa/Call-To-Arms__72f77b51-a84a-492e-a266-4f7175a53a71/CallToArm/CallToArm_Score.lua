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

function Score.CatchupLimit(remaining, nextTick, boardPerTick)
    if not Valid(remaining) or remaining <= 0 or not Valid(nextTick)
        or nextTick <= 0 or nextTick > TICK_SECONDS then
        return nil
    end
    -- A tick scheduled exactly at campaign end is included.
    local ticks = math.max(0, 1 + math.floor((remaining - nextTick) / TICK_SECONDS))
    if ticks == 0 then return 0, 0 end
    if not Valid(boardPerTick) or boardPerTick <= 0 then return ticks, nil end
    return ticks, ticks * boardPerTick
end

local function IsCyrodiilScoring(campaignId)
    return type(GetCampaignRulesetId) == "function"
        and type(GetCampaignRulesetType) == "function"
        and CAMPAIGN_RULESET_TYPE_CYRODIIL ~= nil
        and GetCampaignRulesetType(GetCampaignRulesetId(campaignId)) == CAMPAIGN_RULESET_TYPE_CYRODIIL
end

local function GetBoardPointsPerTick()
    local total = 0
    for _, row in ipairs(rows) do
        if not Valid(row.potential) then return nil end
        total = total + row.potential
    end
    return total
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

    local outlook, detail = "It’s not over yet, Soldier", "Campaign scores unavailable. Select an assigned or current campaign for details."
    local compactOutlook = outlook
    local r, g, b = 1, 0.83, 0.53
    if valid then
        local gap = rows[1].score - rows[2].score
        local thirdGap = rows[1].score - rows[3].score
        local ticks, ceiling, boardPerTick
        if hasDetails and IsCyrodiilScoring(campaignId) then
            boardPerTick = GetBoardPointsPerTick()
            ticks, ceiling = Score.CatchupLimit(remaining, nextTick, boardPerTick)
        end
        local spread = string.format("Lead over second / third: %d / %d pts", gap, thirdGap)
        if gap == 0 then
            outlook = "First place tied"
            compactOutlook = outlook
        elseif ceiling and gap > ceiling then
            outlook = "Lead is safe at the current scoring rate"
            compactOutlook = "Lead safe at current rate"
            r, g, b = 0.52, 0.89, 0.59
        end
        detail = spread
        if ceiling then
            detail = detail .. string.format("\n%d ticks left | %d maximum rival points at current rate", ticks, ceiling)
            if ticks > 0 then
                detail = detail .. string.format("\n%d pts/tick on the board | Rival needs %.2f/tick to tie",
                    boardPerTick, gap / ticks)
            end
        elseif ticks then
            detail = detail .. string.format("\n%d possible ticks | Maximum rival points unavailable", ticks)
        else
            detail = detail .. "\nCatch-up estimate unavailable for this campaign"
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
function Score.ApplySettings()
    if CallToArm.SV.ui.scorePinned and not hudFragment then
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
        if not CallToArm.SV.ui.scorePinned and previewScene then
            previewScene:RemoveTemporaryFragment(hudFragment)
            previewScene = nil
        end
        PositionHud()
        for _, hudScene in ipairs({ HUD_SCENE, HUD_UI_SCENE }) do
            if CallToArm.SV.ui.scorePinned then
                if not hudScene:HasFragment(hudFragment) then hudScene:AddFragment(hudFragment) end
            elseif hudScene:HasFragment(hudFragment) then
                hudScene:RemoveFragment(hudFragment)
            end
        end
    end
    Refresh()
end

function Score.PreviewHudPosition()
    if not CallToArm.SV.ui.scorePinned or not hudFragment then return end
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
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_SCREEN_RESIZED, PositionHud)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_CAMPAIGN_SCORE_DATA_CHANGED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_KEEP_ALLIANCE_OWNER_CHANGED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_OBJECTIVES_UPDATED, Refresh)
    EVENT_MANAGER:RegisterForEvent(SCENE_NAME, EVENT_CAMPAIGN_UNDERPOP_BONUS_CHANGE_NOTIFICATION, Refresh)
    Score.ApplySettings()
end

