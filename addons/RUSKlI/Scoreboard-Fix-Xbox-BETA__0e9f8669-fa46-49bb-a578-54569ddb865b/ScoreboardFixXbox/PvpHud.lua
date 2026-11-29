local A = ScoreboardFixXbox
local EM = EVENT_MANAGER
local namespace = A.name .. 'PvpHud'

local teamColors = {
    [BATTLEGROUND_TEAM_FIRE_DRAKES] = {1, 0.40, 0.08},
    [BATTLEGROUND_TEAM_PIT_DAEMONS] = {0.35, 0.92, 0.16},
    [BATTLEGROUND_TEAM_STORM_LORDS] = {0.72, 0.32, 1},
}
local teamFlash = {
    [BATTLEGROUND_TEAM_FIRE_DRAKES] = {0.5, 0, 0},
    [BATTLEGROUND_TEAM_PIT_DAEMONS] = {0.4, 0.5, 0},
    [BATTLEGROUND_TEAM_STORM_LORDS] = {1, 0.1, 0.7},
}
local avaFlash = {0.15, 0.93, 0.12}
local allianceColors = {
    [ALLIANCE_ALDMERI_DOMINION] = {1, 0.82, 0.12},
    [ALLIANCE_DAGGERFALL_COVENANT] = {0.18, 0.50, 1},
    [ALLIANCE_EBONHEART_PACT] = {1, 0.16, 0.12},
}

local function CurrentMode()
    if IsActiveWorldBattleground() then return 'bg' end
    if IsInImperialCity() then return 'ic' end
    if IsPlayerInAvAWorld() then return 'cyro' end
end

function A:InitializePvpHud()
    local root = WINDOW_MANAGER:CreateTopLevelWindow('ScoreboardFixXboxPvpHud')
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    local fragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    -- PvPMeter uses the keyboard Tel Var frame even in its gamepad style.
    local previewRoot = WINDOW_MANAGER:CreateTopLevelWindow('ScoreboardFixXboxCounterPreview')
    previewRoot:SetAnchorFill(GuiRoot)
    previewRoot:SetDrawTier(DT_HIGH)
    previewRoot:SetMouseEnabled(false)
    previewRoot:SetHidden(true)
    local meter = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
    meter:SetDimensions(256, 128)
    meter:SetHidden(true)
    local frame = WINDOW_MANAGER:CreateControl(nil, meter, CT_TEXTURE)
    frame:SetAnchorFill(meter)
    frame:SetTexture('EsoUI/Art/HUD/Telvar_Meter_Frame.dds')
    frame:SetDrawLayer(DL_BACKGROUND)
    local function Stat(font)
        local label = WINDOW_MANAGER:CreateControl(nil, meter, CT_LABEL)
        label:SetFont(font)
        label:SetDimensions(90, 23)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetDrawLayer(DL_OVERLAY)
        return label
    end
    local ring = WINDOW_MANAGER:CreateControl(nil, meter, CT_TEXTURE)
    ring:SetTexture('ScoreboardFixXbox/Textures/tracker_ring.dds')
    ring:SetDimensions(128, 128)
    ring:SetDrawLayer(DL_CONTROLS)
    local ap = Stat('ZoFontGamepad18')
    ap:SetDimensions(126, 24)
    ap:SetColor(57/255, 238/255, 49/255, 1)
    local sessionAP = 0
    local sessionStarted = false
    local function PaintAP()
        ap:SetText('|t18:18:esoui/art/currency/alliancepoints_32.dds|t '..ZO_CommaDelimitNumber(sessionAP))
    end
    local function StartSession(_, initial)
        if sessionStarted then return end
        sessionStarted = true
        local id = tostring(GetCurrentCharacterId())
        if initial == false and self.settings.apCharacter == id then
            sessionAP = sessionAP + (tonumber(self.settings.apSessionTotal) or 0)
        end
        self.settings.apCharacter = id
        self.settings.apSessionTotal = sessionAP
        PaintAP()
    end
    EM:RegisterForEvent(namespace..'AP', EVENT_PLAYER_ACTIVATED, StartSession)
    EM:RegisterForEvent(namespace..'AP', EVENT_ALLIANCE_POINT_UPDATE, function(_, _, _, delta, reason)
        if not delta or delta <= 0 or reason == CURRENCY_CHANGE_REASON_PLAYER_INIT
            or reason == CURRENCY_CHANGE_REASON_BANK_WITHDRAWAL
            or reason == CURRENCY_CHANGE_REASON_GUILD_BANK_WITHDRAWAL then return end
        sessionAP = sessionAP + delta
        if sessionStarted then self.settings.apSessionTotal = sessionAP end
        PaintAP()
    end)
    PaintAP()
    -- PvPMeter's WinH1/WinH5 sizes are 30/16. Use native gamepad
    -- 42/22, almost the same ratio, without the tiny keyboard fonts.
    local kill = Stat('ZoFontGamepad42')
    local death, assist = Stat('ZoFontGamepad22'), Stat('ZoFontGamepad22')
    kill:SetDimensions(120, 56)
    death:SetDimensions(100, 36)
    assist:SetDimensions(100, 36)
    local hasAssist, assistSide = false, 1
    local referenceScale = 42 / 30 -- match the original frame-to-kill-font ratio
    local frameScale = self:CounterFrameScale()
    local function LayoutKDA()
        -- Scale only with the user-selected frame size, never with score.
        -- Native sizes at the reference ratio; scale proportionally with the frame.
        local textScale = frameScale / referenceScale
        kill:SetScale(1)
        assist:SetScale(1)
        local kw = kill:GetTextWidth()
        local aw = hasAssist and assist:GetTextWidth() or 0
        kill:SetScale(textScale)
        death:SetScale(textScale)
        assist:SetScale(textScale)
        -- The hexagon's own centreline is invariant, regardless of score.
        kill:ClearAnchors()
        kill:SetAnchor(CENTER, ring, CENTER, 0, -3 * frameScale)
        death:ClearAnchors()
        death:SetAnchor(CENTER, ring, CENTER, 0, 15 * frameScale)
        -- Keep the superscript at a minimum horizontal offset even for
        -- single digits. Wider scores can expand outward without shifting
        -- the centred K/D stack or changing font sizes.
        local assistOffset = math.max(17 * frameScale,
            (kw / 2 + 1 + aw / 2) * textScale)
        assist:ClearAnchors()
        assist:SetAnchor(CENTER, ring, CENTER,
            assistSide * assistOffset, -10 * frameScale)
    end
    local symbol = WINDOW_MANAGER:CreateControl(nil, meter, CT_TEXTURE)
    symbol:SetDimensions(26, 26)
    local anchors = {
        ['Top-left']={TOPLEFT, 32, 24, -1, -1}, ['Top-right']={TOPRIGHT, -32, 24, 1, -1},
        ['Bottom-left']={BOTTOMLEFT, 32, -24, -1, 1}, ['Bottom-right']={BOTTOMRIGHT, -32, -24, 1, 1},
    }

    local flash = ScoreboardFixXboxKillBorder
    local tint = flash:GetNamedChild('Overlay')
    local recent = {}
    local function NewDeath(victim)
        if not victim or victim == '' then return false end
        local now = GetFrameTimeMilliseconds()
        for name, time in pairs(recent) do
            if now - time >= 1000 then recent[name] = nil end
        end
        if recent[victim] then return false end
        recent[victim] = now
        return true
    end

    local pulse = ANIMATION_MANAGER:CreateTimelineFromVirtual('ScoreboardFixXboxKillPulse', flash)
    local function StopFlash()
        pulse:Stop()
        flash:SetAlpha(0)
    end
    local function ConfirmKill(color)
        if not self.settings.confirm then return end
        if color then
            tint:SetEdgeColor(color[1], color[2], color[3])
            pulse:PlayFromStart()
        end
        PlaySound(SOUNDS.LOCKPICKING_SUCCESS_CELEBRATION)
        if self.settings.boostSound then PlaySound(SOUNDS.LOCKPICKING_SUCCESS_CELEBRATION) end
    end

    local mode
    local kills, deaths = 0, 0
    local function ShowCounter(k, d, a, color, icon)
        if self.counterPreview and not mode then
            k, d, a = 23, 19, 19
            color = teamColors[BATTLEGROUND_TEAM_STORM_LORDS]
            icon = ZO_GetLargeBattlegroundTeamSymbolIcon(BATTLEGROUND_TEAM_STORM_LORDS)
        elseif not self.counterPreview and self.settings.corner == 'Do not display' then meter:SetHidden(true); return end
        color = color or {1, 1, 1}
        kill:SetColor(color[1], color[2], color[3], 1)
        death:SetColor(color[1], color[2], color[3], 1)
        assist:SetColor(color[1], color[2], color[3], 1)
        ring:SetColor(color[1], color[2], color[3], 1)
        kill:SetText(tostring(k or 0))
        death:SetText(tostring(d or 0))
        hasAssist = a ~= nil
        assist:SetHidden(not hasAssist)
        if hasAssist then assist:SetText(tostring(a)) end
        LayoutKDA()
        symbol:SetHidden(not icon)
        if icon then symbol:SetTexture(icon) end
        meter:SetHidden(false)
    end

    local function UpdateBgStats()
        if mode ~= 'bg' or (not self.counterPreview and self.settings.corner == 'Do not display') then return end
        local round = GetCurrentBattlegroundRoundIndex()
        if round and round > 0 then
            for i = 1, GetNumScoreboardEntries(round) do
                local _, _, team, isLocal = GetScoreboardEntryInfo(i, round)
                if isLocal then
                    local function Score(stat)
                        -- Sum actual round rows; entry indices can change between rounds.
                        local total = GetScoreboardEntryScoreByType(i, stat, round) or 0
                        for r = 1, round - 1 do
                            for j = 1, GetNumScoreboardEntries(r) do
                                local _, _, _, localRow = GetScoreboardEntryInfo(j, r)
                                if localRow then
                                    total = total + (GetScoreboardEntryScoreByType(j, stat, r) or 0)
                                    break
                                end
                            end
                        end
                        return total
                    end
                    ShowCounter(Score(SCORE_TRACKER_TYPE_KILL),
                        Score(SCORE_TRACKER_TYPE_DEATH), Score(SCORE_TRACKER_TYPE_ASSISTS), teamColors[team],
                        ZO_GetLargeBattlegroundTeamSymbolIcon(team))
                    return
                end
            end
        end
        meter:SetHidden(true)
    end

    local function ShowKD()
        local alliance = GetUnitAlliance('player')
        local icon = ZO_GetAllianceSymbolIcon and ZO_GetAllianceSymbolIcon(alliance)
        ShowCounter(kills, deaths, nil, allianceColors[alliance], icon)
    end

    local function Activate()
        local newMode = CurrentMode()
        if newMode ~= mode then kills, deaths = 0, 0 end
        mode = newMode
        if self.counterPreview and not mode then
            ShowCounter()
        elseif not self.counterPreview and self.settings.corner == 'Do not display' then
            meter:SetHidden(true)
        elseif mode == 'bg' then
            UpdateBgStats()
        elseif mode then
            ShowKD()
        else
            meter:SetHidden(true)
        end
    end

    function self:PositionCounter()
        local parent = self.counterPreview and previewRoot or root
        if meter:GetParent() ~= parent then meter:SetParent(parent) end
        previewRoot:SetHidden(not self.counterPreview)
        local anchor = anchors[self.settings.corner] or anchors['Top-right']
        frameScale = self:CounterFrameScale()
        meter:SetDimensions(256 * frameScale, 128 * frameScale)
        ring:SetDimensions(128 * frameScale, 128 * frameScale)
        -- Scale the AP label and its inline currency icon with the frame.
        ap:SetScale(frameScale)
        symbol:SetDimensions(26 * frameScale, 26 * frameScale)
        local roomX = math.max(0, GuiRoot:GetWidth() - meter:GetWidth())
        local roomY = math.max(0, GuiRoot:GetHeight() - meter:GetHeight())
        local insetX, insetY = math.min(32, roomX / 2), math.min(24, roomY / 2)
        local left = insetX + (roomX - 2 * insetX) * self:CounterPercent('counterX') / 100
        local top = insetY + (roomY - 2 * insetY) * self:CounterPercent('counterY') / 100
        meter:ClearAnchors()
        meter:SetAnchor(TOPLEFT, parent, TOPLEFT, left, top)
        if anchor then
            local x, y = anchor[4], anchor[5]
            frame:SetTextureCoords(x == 1 and 0 or 1, x == 1 and 1 or 0,
                y == 1 and 0 or 1, y == 1 and 1 or 0)
            local function Place(control, dx, dy)
                control:ClearAnchors()
                control:SetAnchor(CENTER, meter, CENTER, dx*x*frameScale, dy*y*frameScale)
            end
            ring:SetTextureCoords(x == 1 and 0 or 1, x == 1 and 1 or 0,
                y == 1 and 0 or 1, y == 1 and 1 or 0)
            -- Native keyboard Tel Var bar centre: 256/2 - 128/2 + 14 = 78.
            -- Align the coloured ring to the underlying frame; KDA follows the ring.
            Place(ring, 78, 18)
            -- Mirror the assist side with the frame, never invert the K/D stack.
            assistSide = x
            LayoutKDA()
            Place(symbol, 30, 42)
            Place(ap, -40, 42)
        end
    end
    function self:RefreshHudSettings()
        self:PositionCounter()
        if not self.settings.confirm then StopFlash() end
        Activate()
    end
    EM:RegisterForEvent(namespace, EVENT_SCREEN_RESIZED, function() self:PositionCounter() end)
    self:RefreshHudSettings()
    EM:RegisterForEvent(namespace, EVENT_PLAYER_ACTIVATED, Activate)
    EM:RegisterForEvent(namespace, EVENT_PLAYER_DEACTIVATED, function()
        StopFlash()
        recent = {}
        meter:SetHidden(true)
    end)
    EM:RegisterForEvent(namespace, EVENT_BATTLEGROUND_SCOREBOARD_UPDATED, UpdateBgStats)
    EM:RegisterForEvent(namespace, EVENT_BATTLEGROUND_STATE_CHANGED, UpdateBgStats)
    EM:RegisterForEvent(namespace, EVENT_BATTLEGROUND_KILL, function(_, victimCharacter, victimAccount, _, _, _, team, kind)
        if kind ~= BATTLEGROUND_KILL_TYPE_KILLING_BLOW then return end
        local key = victimAccount
        if not key or key == '' then key = victimCharacter end
        if key and key ~= '' and not NewDeath(key) then return end
        if not teamColors[team] then team = GetUnitBattlegroundTeam('player') end
        ConfirmKill(teamFlash[team])
    end)

    -- The PvP feed identifies both player accounts and excludes NPC kills.
    -- A location update can repeat a death. Remember recent victims briefly.
    EM:RegisterForEvent(namespace, EVENT_PVP_KILL_FEED_DEATH, function(_, _, killer, _, alliance, _, victim)
        if (mode ~= 'cyro' and mode ~= 'ic') or killer ~= GetUnitDisplayName('player')
            or not victim or victim == '' or victim == killer then return end
        if not NewDeath(victim) then return end
        kills = kills + 1
        ShowKD()
        ConfirmKill(avaFlash)
    end)
    EM:RegisterForEvent(namespace, EVENT_PLAYER_DEAD, function()
        if mode == 'cyro' or mode == 'ic' then
            deaths = deaths + 1
            ShowKD()
        end
    end)
end
