KoS_SupportTracker = KoS_SupportTracker or {}
local K = KoS_SupportTracker
local Num = K.Num
local state = K.state

ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_TOGGLE_CONSOLE", "Toggle Console Window")
ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_TOGGLE_HUD", "Cycle Live HUD Mode (Auto/On/Off)")
ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_TOGGLE_ROLE", "Switch Tank / Healer Role")
ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_BOSS_FILTER", "Cycle Boss Debuff Filter")
ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_BOSS_ONLY", "Toggle Boss-Only Fight Filter")
ZO_CreateStringId("SI_BINDING_NAME_KOS_SUPPORT_TRACKER_DISCORD", "Open Discord Summary Export")

local function HandleModeCommand(args)
    local raw = string.lower((args or ""):gsub("^%s*(.-)%s*$", "%1"))
    if raw == "" then
        d(string.format("|cE0B229[KoS Mode]|r Active: |cFFFFFF%s|r (override: %s). Usage: /kosmode auto/solo/dungeon/trial/pvp",
            K.DetectModeProfile(), tostring((K.savedVars and K.savedVars.modeOverride) or "auto")))
        return
    end
    K.SetModeOverride(raw, true)
end

local function HandleCommand(args)
    local rawArgs = (args or ""):gsub("^%s*(.-)%s*$", "%1")
    local cmd = string.lower(rawArgs)
    local sv = K.savedVars

    if cmd == "" or cmd == "w" or cmd == "win" or cmd == "window" or cmd == "report" or cmd == "cm" then
        K.ToggleDetailWindow()
    elseif cmd == "discord" or cmd == "dc" then
        K.ShowDiscordModal()
    elseif string.match(cmd, "^mode%s+(%S+)$") then
        K.SetModeOverride(string.match(cmd, "^mode%s+(%S+)$"), true)
    elseif cmd == "mode" then
        K.CycleModeOverride(true)
    elseif cmd == "role auto" then
        sv.roleMode = "auto"
        d("|cE0B229[KoS]|r Role selection set to |c7FD399Auto|r.")
    elseif cmd == "role manual" then
        sv.roleMode = "manual"
        d("|cE0B229[KoS]|r Role selection set to |cE0B229Manual|r. Use /kost tank or /kost healer to choose.")
    elseif cmd == "alerts" or cmd == "alert" then
        local cur = tostring(sv.alertsMode or "off")
        local nextMode = (cur == "off") and "minimal" or ((cur == "minimal") and "full" or "off")
        sv.alertsMode = nextMode
        sv.alertsEnabled = (nextMode ~= "off")
        state.alertCooldowns = {}
        local label = (nextMode == "off") and "|cC90D0EOFF (no mid-fight spam)|r"
            or ((nextMode == "minimal") and "|cE0B229MINIMAL (taunt drop only)|r" or "|c7FD399FULL (all live alerts)|r")
        d("|cE0B229[KoS]|r Live Alerts: " .. label .. "  Usage: /kost alerts [off|minimal|full]")
    elseif string.match(cmd, "^alerts?%s+(%a+)$") then
        local modeArg = string.match(cmd, "^alerts?%s+(%a+)$")
        if modeArg == "off" or modeArg == "minimal" or modeArg == "full" then
            sv.alertsMode = modeArg
            sv.alertsEnabled = (modeArg ~= "off")
            state.alertCooldowns = {}
            local label = (modeArg == "off") and "|cC90D0EOFF (no mid-fight spam)|r"
                or ((modeArg == "minimal") and "|cE0B229MINIMAL (taunt drop only)|r" or "|c7FD399FULL (all live alerts)|r")
            d("|cE0B229[KoS]|r Live Alerts set to " .. label .. ".")
        else
            d("|cE0B229[KoS]|r Usage: /kost alerts [off|minimal|full]")
        end
    elseif string.match(cmd, "^alerts?%s+([%d%.]+)$") then
        local thresh = tonumber(string.match(cmd, "^alerts?%s+([%d%.]+)$"))
        if thresh and thresh >= 0.5 and thresh <= 30 then
            sv.alertsMode = "full"
            sv.alertsEnabled = true
            sv.alertGapThresholdSec = thresh
            state.alertCooldowns = {}
            d(string.format("|cE0B229[KoS]|r Live Alerts |c7FD399FULL|r (gap threshold: %.1fs).", thresh))
        else
            d("|cE0B229[KoS]|r Usage: /kost alerts [off|minimal|full] or [0.5-30 sec]")
        end
    elseif cmd == "autophase" or cmd == "autop" then
        sv.autoPhaseSplit = not (sv.autoPhaseSplit == false)
        K.UpdateLiveHUD()
        d("|cE0B229[KoS]|r Auto Boss HP/Phase Split is now " .. (sv.autoPhaseSplit and "|c7FD399ON|r." or "|cC90D0EOFF|r."))
    elseif string.match(cmd, "^roster%s+(%S+)$") then
        local mode = string.match(cmd, "^roster%s+(%S+)$")
        if mode == "4" or mode == "4m" then
            sv.rosterCapOverride = 4
            state.current.groupRosterCap = 4
            d("|cE0B229[KoS]|r Roster cap locked to |cE0B2294-man dungeon|r.")
        elseif mode == "12" or mode == "12m" then
            sv.rosterCapOverride = 12
            state.current.groupRosterCap = 12
            d("|cE0B229[KoS]|r Roster cap locked to |cE0B22912-man trial|r.")
        elseif mode == "auto" or mode == "0" then
            sv.rosterCapOverride = 0
            state.current.groupRosterCap = K.ComputeExpectedRosterCap(state.current.mode or state.current.contextTag)
            K.SyncGroupRosterFromLiveGroup(state.current)
            d("|cE0B229[KoS]|r Roster cap set to |c7FD399Auto (4m / 12m / Group)|r.")
        else
            d("|cE0B229[KoS]|r Usage: /kost roster 4, /kost roster 12, /kost roster auto")
        end
        K.UpdateLiveHUD()
    elseif string.match(cmd, "^splitset%s+(.+)$") then
        local rawList = string.match(rawArgs, "^[Ss][Pp][Ll][Ii][Tt][Ss][Ee][Tt]%s+(.+)$")
        local parsed = K.ParseThresholdList(rawList)
        if #parsed > 0 then
            sv.phaseThresholds = parsed
            state.triggeredHpThresholds = {}
            K.UpdateLiveHUD()
            d("|cE0B229[KoS]|r Auto-split HP thresholds set to: " .. table.concat(parsed, "%, ") .. "%")
        else
            d("|cE0B229[KoS]|r Usage: /kost splitset 75,50,25")
        end
    elseif cmd == "phase" or cmd == "split" or string.match(cmd, "^phase%s+(.+)$") or string.match(cmd, "^split%s+(.+)$") then
        local customLabel = string.match(rawArgs, "^[Pp][Hh][Aa][Ss][Ee]%s+(.+)$") or string.match(rawArgs, "^[Ss][Pp][Ll][Ii][Tt]%s+(.+)$")
        local ok, msg = K.SplitCurrentEncounterPhase(customLabel, false)
        d("|cE0B229[KoS]|r " .. msg)
        K.UpdateLiveHUD()
    elseif cmd == "skills" or cmd == "sk" or cmd == "gaps" then
        K.SetConsoleTab("skills")
        K.ToggleDetailWindow(true)
    elseif cmd == "incoming" or cmd == "inc" or cmd == "dmg" then
        K.SetConsoleTab("incoming")
        K.ToggleDetailWindow(true)
    elseif cmd == "timeline" or cmd == "tl" or cmd == "graph" or cmd == "graphs" then
        K.SetConsoleTab("timeline")
        K.ToggleDetailWindow(true)
    elseif cmd == "fights" or cmd == "browser" then
        K.ToggleDetailWindow(true)
        if K.ToggleFightBrowser then K.ToggleFightBrowser(true) end
    elseif cmd == "boss" then
        if K.CycleBossDebuffFilter then K.CycleBossDebuffFilter() end
    elseif cmd == "bossonly" or cmd == "bo" then
        if K.ToggleBossOnlyMode then K.ToggleBossOnlyMode(true) end
    elseif cmd == "cleartrash" or cmd == "ct" then
        if K.ClearTrashEncounters then K.ClearTrashEncounters() end
    elseif cmd == "exportnight" or cmd == "night" then
        if K.ShowNightBossesDiscordModal then K.ShowNightBossesDiscordModal() end
    elseif cmd == "sync" then
        sv.syncEnabled = not (sv.syncEnabled == false)
        d("|cE0B229[KoS Sync]|r Peer Sync is now " .. (sv.syncEnabled and "|c5BB988ON|r" or "|cC90D0EOFF|r")
            .. " (backend: " .. tostring(state.syncBackend or "standalone") .. ").")
        K.UpdateLiveHUD()
    elseif cmd == "horn" then
        sv.hornCalloutEnabled = not (sv.hornCalloutEnabled == false)
        d("|cE0B229[KoS]|r Smart Horn / Major Force Hold Callout is now " .. (sv.hornCalloutEnabled and "|c5BB988ON|r." or "|cC90D0EOFF|r."))
    elseif cmd == "stats" then
        local enc = K.GetViewedEncounter()
        if enc and enc.playerStats then
            local ps = enc.playerStats
            d(string.format("|cE0B229[KoS Stats]|r Phys %s, Spell %s, CritRes %s, HP %s",
                K.GetResistCapTag(ps.peakPhysResist),
                K.GetResistCapTag(ps.peakSpellResist),
                K.FormatCompactNumber(ps.peakCritResist),
                K.FormatCompactNumber(ps.peakHealth)))
        end
    elseif cmd == "f" or cmd == "f live" or cmd == "live" then
        state.selectedEncounterIndex = nil
        state.selectedBossFilter = ""
        K.ToggleDetailWindow(true)
        d("|cE0B229[KoS]|r Showing live/latest encounter (" .. tostring(#state.encounters) .. " saved fights stored).")
    elseif string.match(cmd, "^f%s+(%d+)$") then
        local idx = tonumber(string.match(cmd, "^f%s+(%d+)$"))
        if idx and state.encounters[idx] then
            state.selectedEncounterIndex = idx
            K.ToggleDetailWindow(true)
            d("|cE0B229[KoS]|r Viewing fight #" .. tostring(idx) .. ": " .. state.encounters[idx].label)
        else
            d("|cE0B229[KoS]|r Fight #" .. tostring(idx) .. " not found. Saved fights: " .. tostring(#state.encounters))
        end
    elseif string.match(cmd, "^cmp%s+(%d+)$") then
        local idx = tonumber(string.match(cmd, "^cmp%s+(%d+)$"))
        if idx and state.encounters[idx] then
            state.compareBaseIndex = idx
            K.SetConsoleTab("compare")
            K.ToggleDetailWindow(true)
            d("|cE0B229[KoS]|r Compare baseline set to Fight #" .. tostring(idx) .. ": " .. state.encounters[idx].label)
        else
            d("|cE0B229[KoS]|r Fight #" .. tostring(idx) .. " not found.")
        end
    elseif cmd == "cmp" or cmd == "compare" then
        K.SetConsoleTab("compare")
        K.ToggleDetailWindow(true)
    elseif cmd == "clear" or cmd == "wipe" then
        K.ClearAllFights()
        K.UpdateLiveHUD()
    elseif cmd == "exportfull" or cmd == "export multi" or cmd == "exportall" or cmd == "multi" then
        K.ExportMultiEncounterReport()
    elseif cmd == "export" or cmd == "log" then
        K.ExportCurrentEncounterReport()
    elseif cmd == "h" or cmd == "healer" or cmd == "heal" then
        K.SetRole("healer", true)
    elseif cmd == "t" or cmd == "tank" then
        K.SetRole("tank", true)
    elseif cmd == "r" or cmd == "role" or cmd == "swap" then
        K.ToggleRole(true)
    elseif string.match(cmd, "^hud%s+(%S+)$") then
        K.SetHudMode(string.match(cmd, "^hud%s+(%S+)$"), true)
    elseif cmd == "hud" or cmd == "toggle" then
        K.CycleHudMode(true)
    elseif cmd == "l" or cmd == "lock" then
        K.SetLocked(not sv.locked, true)
    elseif cmd == "m" or cmd == "move" or cmd == "unlock" then
        K.SetLocked(false, true)
    elseif cmd == "s" or cmd == "sum" or cmd == "summary" then
        if state.lastSummary then
            K.ShowSummaryCard()
        else
            d("|cE0B229[KoS]|r No completed fight summary recorded yet.")
        end
    elseif string.match(cmd, "^sumhide%s+(%d+)$") then
        local sec = tonumber(string.match(cmd, "^sumhide%s+(%d+)$"))
        if sec and sec >= 0 and sec <= 120 then
            sv.autoHideSummarySec = math.floor(sec)
            if sv.autoHideSummarySec == 0 then
                d("|cE0B229[KoS]|r Summary card auto-hide |cE0B229DISABLED|r.")
            else
                d(string.format("|cE0B229[KoS]|r Summary card auto-hide set to |c7FD399%ds|r.", sv.autoHideSummarySec))
            end
        else
            d("|cE0B229[KoS]|r Usage: /kost sumhide [0-120 sec]")
        end
    elseif cmd == "sumhide" then
        local curSec = Num(sv.autoHideSummarySec, 0)
        sv.autoHideSummarySec = (curSec > 0) and 0 or 14
        d("|cE0B229[KoS]|r Summary card auto-hide is now " .. ((sv.autoHideSummarySec > 0) and ("|c7FD399ON (" .. tostring(sv.autoHideSummarySec) .. "s)|r.") or "|cE0B229OFF (stays until next fight)|r."))
    elseif cmd == "reset" then
        sv.hudMode = "auto"
        sv.hudHidden = false
        sv.locked = false
        sv.rosterCapOverride = 0
        sv.roleMode = "auto"
        sv.modeOverride = "auto"
        sv.offsetX = 390
        sv.offsetY = 20
        sv.hudScale = 1.0
        sv.detailScale = 1.0
        K.ApplyLockAndPosition()
        K.ApplyHudScale()
        K.ApplyDetailWindowScale()
        K.ApplyVisibility()
        K.UpdateLiveHUD()
        d("|cE0B229[KoS]|r Reset HUD position, unlocked movement, and set mode/roster to Auto.")
    else
        d("|cE0B229[KoS Support v" .. K.VERSION .. "]|r /kost, /kost inc, /kost tl, /kost fights, /kost bossonly, /kost cleartrash, /kost exportnight, /kost sync, /kost horn, /kost boss, /kosmode, /koshud, /koslock, /kosdiscord [night]")
    end
end

local function RegisterSlashCommands()
    -- Use /kost (not /kos) so KoS Support Console coexists cleanly with KoS Gaming Hub (/kos).
    SLASH_COMMANDS["/kost"] = HandleCommand
    SLASH_COMMANDS["/kosmode"] = HandleModeCommand
    SLASH_COMMANDS["/kosdiscord"] = function(arg)
        local sub = string.lower(string.gsub(arg or "", "^%s*(.-)%s*$", "%1"))
        if sub == "night" or sub == "bosses" then
            if K.ShowNightBossesDiscordModal then K.ShowNightBossesDiscordModal() end
        else
            K.ShowDiscordModal()
        end
    end
    SLASH_COMMANDS["/koslock"] = function()
        local sv = K.savedVars
        K.SetLocked(not sv.locked, true)
    end
    SLASH_COMMANDS["/kosscale"] = function(arg)
        local sv = K.savedVars
        local raw = string.gsub(arg or "", "^%s*(.-)%s*$", "%1")
        local val = tonumber(raw)
        if not val then
            d(string.format("|cE0B229[KoS Scale]|r Current HUD scale: |cFFFFFF%.2f|r. Usage: /kosscale 0.7 to 1.4", Num(sv.hudScale, 1.0)))
            return
        end
        val = math.max(0.7, math.min(1.4, val))
        sv.hudScale = val
        K.ApplyHudScale()
        d(string.format("|cE0B229[KoS Scale]|r HUD scale set to |c7FD399%.2f|r.", val))
    end
    SLASH_COMMANDS["/koshud"] = function(arg)
        local raw = string.lower((arg or ""):gsub("^%s*(.-)%s*$", "%1"))
        if raw == "auto" or raw == "on" or raw == "off" then
            K.SetHudMode(raw, true)
        else
            K.CycleHudMode(true)
        end
    end
end

local function BindUIHandlers()
    local closeBtn = KoS_SupportTracker_SummaryCard_CloseBtn
    if closeBtn then
        closeBtn:SetHandler("OnClicked", function() K.HideSummaryCard() end)
    end
    local sumPrevBtn = KoS_SupportTracker_SummaryCard_PrevBtn
    if sumPrevBtn then
        sumPrevBtn:SetHandler("OnClicked", function()
            if K.StepSelectedFight(-1) then
                K.ShowSummaryCard()
                K.UpdateLiveHUD()
            end
        end)
    end
    local sumNextBtn = KoS_SupportTracker_SummaryCard_NextBtn
    if sumNextBtn then
        sumNextBtn:SetHandler("OnClicked", function()
            if K.StepSelectedFight(1) then
                K.ShowSummaryCard()
                K.UpdateLiveHUD()
            end
        end)
    end
    local sumCard = KoS_SupportTracker_SummaryCard
    if sumCard then
        local sv = K.savedVars
        if sv and sv.summaryOffsetX ~= nil and sv.summaryOffsetY ~= nil then
            sumCard:ClearAnchors()
            sumCard:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Num(sv.summaryOffsetX, 390), Num(sv.summaryOffsetY, 152))
        end
        sumCard:SetHandler("OnMoveStop", function(control)
            if K.savedVars then
                K.savedVars.summaryOffsetX = math.floor(control:GetLeft() + 0.5)
                K.savedVars.summaryOffsetY = math.floor(control:GetTop() + 0.5)
            end
        end)
    end

    local winCloseBtn = KoS_SupportTracker_DetailWindow_CloseBtn
    if winCloseBtn then
        winCloseBtn:SetHandler("OnClicked", function()
            KoS_SupportTracker_DetailWindow:SetHidden(true)
        end)
    end
    local gradeBtn = KoS_SupportTracker_DetailWindow_GradeBtn
    if gradeBtn then
        if gradeBtn.SetDrawLevel then gradeBtn:SetDrawLevel(6) end
        gradeBtn:SetHandler("OnClicked", function()
            if K.ToggleGradePopup then K.ToggleGradePopup() end
        end)
        gradeBtn:SetHandler("OnMouseEnter", function()
            if K.ShowGradeTooltip then
                K.ShowGradeTooltip(gradeBtn)
            elseif InitializeTooltip then
                InitializeTooltip(InformationTooltip, gradeBtn, BOTTOM, 0, -4)
                InformationTooltip:AddLine("Click for detailed grade breakdown & top fixes", "ZoFontGameSmall")
            end
        end)
        gradeBtn:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end
    if KoS_SupportTracker_GradePopup_CloseBtn then
        KoS_SupportTracker_GradePopup_CloseBtn:SetHandler("OnClicked", function()
            KoS_SupportTracker_GradePopup:SetHidden(true)
        end)
    end
    local popupTitle = KoS_SupportTracker_GradePopup_Title
    if popupTitle then
        popupTitle:SetMouseEnabled(true)
        popupTitle:SetHandler("OnMouseEnter", function()
            if K.ShowGradeTooltip then K.ShowGradeTooltip(popupTitle) end
        end)
        popupTitle:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local scaleBtn = KoS_SupportTracker_DetailWindow_ScaleBtn
    if scaleBtn then
        scaleBtn:SetHandler("OnMouseUp", function(_, button, upInside)
            if upInside then
                if button == MOUSE_BUTTON_INDEX_RIGHT then
                    K.AdjustDetailWindowScale(-1)
                elseif button == MOUSE_BUTTON_INDEX_MIDDLE then
                    K.AdjustDetailWindowScale(0)
                else
                    K.AdjustDetailWindowScale(1)
                end
            end
        end)
        scaleBtn:SetHandler("OnMouseEnter", function()
            if InitializeTooltip then
                InitializeTooltip(InformationTooltip, scaleBtn, BOTTOM, 0, -4)
                InformationTooltip:AddLine("Left-click: cycle size (70%-140%)  |  Right-click: shrink  |  Middle-click: 100%", "ZoFontGameSmall")
            end
        end)
        scaleBtn:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local discordCloseBtn = KoS_SupportTracker_DiscordModal_CloseBtn
    if discordCloseBtn then
        discordCloseBtn:SetHandler("OnClicked", function() K.HideDiscordModal() end)
    end

    local discordSelectBtn = KoS_SupportTracker_DiscordModal_SelectAllBtn
    if discordSelectBtn then
        discordSelectBtn:SetHandler("OnClicked", function()
            local box = KoS_SupportTracker_DiscordModal_EditBox
            if box then
                if box.SetEditEnabled then box:SetEditEnabled(true) end
                box:TakeFocus()
                if box.SelectAll then box:SelectAll() end
            end
        end)
    end

    local tabMap = {
        { name = "KoS_SupportTracker_DetailWindow_TabOverviewBtn", tab = "overview" },
        { name = "KoS_SupportTracker_DetailWindow_TabHealerBtn", tab = "healer" },
        { name = "KoS_SupportTracker_DetailWindow_TabTankBtn", tab = "tank" },
        { name = "KoS_SupportTracker_DetailWindow_TabGroupBtn", tab = "group" },
        { name = "KoS_SupportTracker_DetailWindow_TabIncomingBtn", tab = "incoming" },
        { name = "KoS_SupportTracker_DetailWindow_TabTimelineBtn", tab = "timeline" },
        { name = "KoS_SupportTracker_DetailWindow_TabSkillsBtn", tab = "skills" },
        { name = "KoS_SupportTracker_DetailWindow_TabCompareBtn", tab = "compare" },
    }
    for _, item in ipairs(tabMap) do
        local btn = _G[item.name]
        if btn then
            btn:SetHandler("OnClicked", function() K.SetConsoleTab(item.tab) end)
        end
    end

    local clearBtn = KoS_SupportTracker_DetailWindow_ClearBtn
    if clearBtn then
        clearBtn:SetHandler("OnClicked", function()
            K.ClearAllFights()
            K.UpdateLiveHUD()
        end)
    end

    local hudModeBtn = KoS_SupportTracker_DetailWindow_HudModeBtn
    if hudModeBtn then
        hudModeBtn:SetHandler("OnClicked", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                K.CycleHudMode(true)
            elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                K.SetHudMode("auto", true)
            end
        end)
        hudModeBtn:SetHandler("OnMouseEnter", function(control)
            InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4, TOP)
            InformationTooltip:AddLine("Live HUD & Summary Card", "ZoFontWinH4", 0.88, 0.70, 0.16)
            InformationTooltip:AddLine("Auto: ON for Tank/Healer, OFF for DPS.", "ZoFontGameSmall", 0.92, 0.89, 0.85)
            InformationTooltip:AddLine("On/Off: Forces bar shown or hidden.", "ZoFontGameSmall", 0.92, 0.89, 0.85)
            InformationTooltip:AddLine("Left-click: cycle   Right-click: Auto   Cmd: /koshud", "ZoFontGameSmall", 0.66, 0.64, 0.61)
            InformationTooltip:AddLine("Group tracking always stays active.", "ZoFontGameSmall", 0.36, 0.73, 0.53)
        end)
        hudModeBtn:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)
    end

    local exportBtn = KoS_SupportTracker_DetailWindow_ExportBtn
    if exportBtn then
        exportBtn:SetHandler("OnClicked", function() K.ExportCurrentEncounterReport() end)
    end

    local discordBtn = KoS_SupportTracker_DetailWindow_DiscordBtn
    if discordBtn then
        discordBtn:SetHandler("OnClicked", function() K.ShowDiscordModal() end)
    end

    if K.AttachControlTooltip then
        -- Header Title & Subtitle (dynamic Active vs In-Combat time for CMX parity)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_Title, function()
            local curMode = K.DetectModeProfile and K.DetectModeProfile() or "Solo"
            local curOvr = (K.savedVars and K.savedVars.modeOverride) or "auto"
            local lockTxt = (curOvr ~= "auto") and (" |cE0B229(LOCKED: " .. curOvr .. ")|r") or " (auto)"
            return {
                "|cE0B229KoS Support Console v" .. tostring(K.VERSION) .. "|r",
                "Mode: " .. tostring(curMode) .. lockTxt .. "   Active Role: " .. tostring(state.role or "healer"),
                "Slash: /kost   HUD: /koshud [auto|on|off]",
                "|cA8A49BStandalone endgame Tank & Healer tracker.|r",
            }
        end, TOP, 0, 6)
        local subCtrl = KoS_SupportTracker_DetailWindow_Subtitle
        if subCtrl then
            K.AttachControlTooltip(subCtrl, function()
                local enc = (state.selectedEncounterIndex and state.encounters[state.selectedEncounterIndex]) or state.current
                local combatSec = math.max(0, Num(enc and enc.activeTimeMs, 0) / 1000)
                local actSec = (K.GetEncounterActionDurationSec and K.GetEncounterActionDurationSec(enc)) or combatSec
                local effH = Num(enc and enc.effectiveHealing, 0)
                local cHps = (combatSec > 0) and (effH / combatSec) or 0
                local aHps = (actSec > 0) and (effH / actSec) or 0
                return {
                    "|cE0B229Encounter Timer & CMX Parity|r",
                    string.format("In-Combat: |cEAE4D8%.1fs|r   Active: |c5BB988%.1fs|r", combatSec, actSec),
                    string.format("HPS (In-Combat): |cEAE4D8%s/s|r   HPS (Active): |c5BB988%s/s|r", K.FormatCompactNumber(cHps), K.FormatCompactNumber(aHps)),
                    "|cA8A49BCMX rates use Active time; KoS uses In-Combat.|r",
                    "|cE0B229Click anywhere here for full Grade Breakdown.|r",
                }
            end, TOP, 0, 6)
            subCtrl:SetHandler("OnMouseUp", function(_, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT and K.ToggleGradePopup then
                    K.ToggleGradePopup()
                end
            end)
        end

        -- Header / Action / History buttons
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_ScaleBtn, {
            "|cE0B229Console Scale|r",
            "Left-click: cycle 70%–140%",
            "Right-click: shrink   Middle-click: reset 100%",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_ClearBtn, {
            "|cC90D0EClear Fights|r",
            "Clears saved encounter history (up to 50 pulls).",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_ExportBtn, {
            "|cE0B229Export Log|r",
            "Writes the current encounter report to SavedVariables.",
            "Cmd: /kost export  or  /kost exportfull",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_DiscordBtn, {
            "|cE0B229Discord Copy|r",
            "Opens a 1-click formatted summary for Discord.",
            "Cmd: /kosdiscord",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_PrevFightBtn, {
            "|cE0B229Previous Fight|r",
            "View an older saved encounter.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_NextFightBtn, {
            "|cE0B229Next Fight|r",
            "Step forward toward the latest encounter.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_LiveFightBtn, {
            "|c5BB988Live View|r",
            "Return to the active / most recent encounter.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_FightBrowserBtn, {
            "|cE0B229Saved Fights Browser|r",
            "Browse, filter (Boss-Only), and jump across 50 fights.",
            "Cmd: /kost fights",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_BossFilterBtn, {
            "|cE0B229Boss Debuff Filter|r",
            "Cycles debuff uptime scope between All Bosses or a single boss.",
        }, LEFT, -6, 0)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_CmpTargetBtn, {
            "|cE0B229Compare Baseline|r",
            "Cycles: Prev Pull -> Best Pull -> Co-Healer -> Co-Tank.",
        }, LEFT, -6, 0)

        -- Live HUD mini-bar & controls
        K.AttachControlTooltip(KoS_SupportTracker_LiveHUD, {
            "|cE0B229Live Support HUD|r",
            "ALLY: Ally HPS   HPS: Total Eff HPS   OH: Overheal %",
            "BLK: Block Rate   TNTS: Taunts   ULT: Ultimate/sec",
            "Right-click HUD toggle: reset Auto   Cmd: /koshud",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_LiveHUD_ModeBtn, {
            "|cE0B229Content Mode|r",
            "Left-click: cycle Auto / Solo / 4-Man / 12-Man / PvP.",
            "Right-click: reset to Auto (* marks a locked mode).",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_LiveHUD_RoleBtn, {
            "|cE0B229Active Support Role|r",
            "Click to switch between Healer and Tank tracking.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_LiveHUD_LockBtn, {
            "|cE0B229Lock / Unlock HUD|r",
            "[LCK] locked in place   [MOV] drag to reposition.",
        }, TOP, 0, 6)

        -- Summary Card controls
        K.AttachControlTooltip(KoS_SupportTracker_SummaryCard_PrevBtn, {
            "|cE0B229Previous Summary|r",
            "View the previous fight summary card.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_SummaryCard_NextBtn, {
            "|cE0B229Next Summary|r",
            "View the next fight summary card.",
        }, TOP, 0, 6)

        -- Panel header legend tooltips (safe labels only — never blocks bars/buttons)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_Col1SubHdr, {
            "|cE0B229Panel Key|r",
            "OH: Overheal %   Shd: Absorbed Shields",
            "gXs: Longest buff gap   [NS]: Not Slotted (no grade penalty)",
            "(-Buff): Buff missing on that player for the whole fight",
        }, LEFT, -6, 0)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_Col2Hdr, {
            "|cE0B229Group / Checklist Key|r",
            "[NS]: Not Slotted on bars (excluded from grade)",
            "P/S/BF: Purges / Synergies / Break Frees",
            "Peer Sync requires LibGroupCombatStats.",
        }, TOP, 0, 6)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_Col3SubHdr, {
            "|cE0B229Meta Sets & Sync Key|r",
            "[Grp]/[G]: Group-sourced proc   [S+G]: Self + Group",
            "Sync shows live @AccountName HPS, OH% & Ult charge.",
        }, LEFT, -6, 0)
        K.AttachControlTooltip(KoS_SupportTracker_DetailWindow_IncomingHost_HitMixLbl, {
            "|cE0B229Incoming Hit Mix|r",
            "Nrm: Normal  Crt: Crit  Blk: Blocked  Ddg: Dodged  Shd: Shielded",
        }, LEFT, -6, 0)
    end


    local prevBtn = KoS_SupportTracker_DetailWindow_PrevFightBtn
    if prevBtn then
        prevBtn:SetHandler("OnClicked", function()
            state.selectedBossFilter = ""
            K.StepSelectedFight(-1)
            K.UpdateLiveHUD()
        end)
    end

    local nextBtn = KoS_SupportTracker_DetailWindow_NextFightBtn
    if nextBtn then
        nextBtn:SetHandler("OnClicked", function()
            state.selectedBossFilter = ""
            K.StepSelectedFight(1)
            K.UpdateLiveHUD()
        end)
    end

    local liveBtn = KoS_SupportTracker_DetailWindow_LiveFightBtn
    if liveBtn then
        liveBtn:SetHandler("OnClicked", function()
            state.selectedEncounterIndex = nil
            state.selectedBossFilter = ""
            K.UpdateLiveHUD()
        end)
    end

    local browserBtn = KoS_SupportTracker_DetailWindow_FightBrowserBtn
    if browserBtn then
        browserBtn:SetHandler("OnClicked", function()
            if K.ToggleFightBrowser then K.ToggleFightBrowser() end
        end)
    end

    local bossFilterBtn = KoS_SupportTracker_DetailWindow_BossFilterBtn
    if bossFilterBtn then
        bossFilterBtn:SetHandler("OnClicked", function()
            if K.CycleBossDebuffFilter then K.CycleBossDebuffFilter() end
        end)
        bossFilterBtn:SetHandler("OnMouseEnter", function()
            if InitializeTooltip then
                InitializeTooltip(InformationTooltip, bossFilterBtn, BOTTOM, 0, -4)
                InformationTooltip:AddLine("Click to cycle per-boss debuff filter (All / Boss 1 / Boss 2...)", "ZoFontGameSmall")
            end
        end)
        bossFilterBtn:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local cmpTargetBtn = KoS_SupportTracker_DetailWindow_CmpTargetBtn
    if cmpTargetBtn then
        cmpTargetBtn:SetHandler("OnClicked", function()
            if K.CycleCompareTarget then K.CycleCompareTarget() end
            if K.UpdateDetailWindow then K.UpdateDetailWindow() end
        end)
        cmpTargetBtn:SetHandler("OnMouseEnter", function()
            if InitializeTooltip then
                InitializeTooltip(InformationTooltip, cmpTargetBtn, BOTTOM, 0, -4)
                InformationTooltip:AddLine("Click to cycle Compare target: Prev Pull / Best Pull / Co-Healer / Co-Tank", "ZoFontGameSmall")
            end
        end)
        cmpTargetBtn:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local row1Ctrl = KoS_SupportTracker_DetailWindow_Row1
    if row1Ctrl then
        row1Ctrl:SetMouseEnabled(true)
        row1Ctrl:SetHandler("OnMouseEnter", function()
            if InitializeTooltip and InformationTooltip then
                InitializeTooltip(InformationTooltip, row1Ctrl, RIGHT, -6, 0)
                InformationTooltip:AddLine("OH = Overheal % (raw healing wasted on full-HP targets)", "ZoFontGameSmall")
                InformationTooltip:AddLine("Shd = Total damage shields absorbed", "ZoFontGameSmall")
            end
        end)
        row1Ctrl:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local row4Ctrl = KoS_SupportTracker_DetailWindow_Row4
    if row4Ctrl then
        row4Ctrl:SetMouseEnabled(true)
        row4Ctrl:SetHandler("OnMouseEnter", function()
            if InitializeTooltip and InformationTooltip then
                InitializeTooltip(InformationTooltip, row4Ctrl, LEFT, 6, 0)
                InformationTooltip:AddLine("P/S/BF = Purges / Synergies / Break Free count", "ZoFontGameSmall")
                InformationTooltip:AddLine("Horn Ovlp = Double-Horn / early Major Force overlap (@Xs)", "ZoFontGameSmall")
                InformationTooltip:AddLine("Lowest = Group member with lowest tracked buff uptime", "ZoFontGameSmall")
            end
        end)
        row4Ctrl:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local fbClose = KoS_SupportTracker_FightBrowser_CloseBtn
    if fbClose then
        fbClose:SetHandler("OnClicked", function()
            if K.HideFightBrowser then K.HideFightBrowser() end
        end)
    end

    local fbPrev = KoS_SupportTracker_FightBrowser_PrevPageBtn
    if fbPrev then
        fbPrev:SetHandler("OnClicked", function()
            if K.StepFightBrowserPage then K.StepFightBrowserPage(-1) end
        end)
    end

    local fbNext = KoS_SupportTracker_FightBrowser_NextPageBtn
    if fbNext then
        fbNext:SetHandler("OnClicked", function()
            if K.StepFightBrowserPage then K.StepFightBrowserPage(1) end
        end)
    end

    local fbBossOnly = KoS_SupportTracker_FightBrowser_BossOnlyBtn
    if fbBossOnly then
        fbBossOnly:SetHandler("OnClicked", function()
            if K.ToggleBossOnlyMode then K.ToggleBossOnlyMode(true) end
        end)
    end

    local fbClearTrash = KoS_SupportTracker_FightBrowser_ClearTrashBtn
    if fbClearTrash then
        fbClearTrash:SetHandler("OnClicked", function()
            if K.ClearTrashEncounters then K.ClearTrashEncounters() end
        end)
        if K.AttachControlTooltip then
            K.AttachControlTooltip(fbClearTrash, {
                "|cC90D0EClear Trash Pulls|r",
                "Deletes non-boss, unpinned trash pulls.",
                "All Boss fights and Pinned [P] pulls stay safe.",
                "Cmd: /kost cleartrash",
            }, TOP, 0, 6)
        end
    end

    local nightBtn = KoS_SupportTracker_DiscordModal_NightBossesBtn
    if nightBtn then
        nightBtn:SetHandler("OnClicked", function()
            if K.ShowNightBossesDiscordModal then K.ShowNightBossesDiscordModal() end
        end)
        if K.AttachControlTooltip then
            K.AttachControlTooltip(nightBtn, {
                "|c5BB988Night Boss Summary|r",
                "Formats all saved Boss pulls into one Discord block.",
                "Cmd: /kosdiscord night",
            }, TOP, 0, 6)
        end
    end

    local fbWin = KoS_SupportTracker_FightBrowser
    if fbWin then
        fbWin:SetHandler("OnMouseWheel", function(_, delta)
            if K.StepFightBrowserPage then
                K.StepFightBrowserPage(delta > 0 and -1 or 1)
            end
        end)
    end

    local detailWin = KoS_SupportTracker_DetailWindow
    ZO_PreHook("ZO_SceneManager_ToggleGameMenuBinding", function()
        if KoS_SupportTracker_DiscordModal and not KoS_SupportTracker_DiscordModal:IsHidden() then
            K.HideDiscordModal()
            return true
        end
        if KoS_SupportTracker_FightBrowser and not KoS_SupportTracker_FightBrowser:IsHidden() then
            if K.HideFightBrowser then K.HideFightBrowser() else KoS_SupportTracker_FightBrowser:SetHidden(true) end
            return true
        end
        if KoS_SupportTracker_DetailWindow and not KoS_SupportTracker_DetailWindow:IsHidden() then
            KoS_SupportTracker_DetailWindow:SetHidden(true)
            return true
        end
        if KoS_SupportTracker_SummaryCard and not KoS_SupportTracker_SummaryCard:IsHidden() then
            K.HideSummaryCard()
            return true
        end
        return false
    end)

    if detailWin then
        detailWin:SetHandler("OnHide", function()
            if KoS_SupportTracker_GradePopup then
                KoS_SupportTracker_GradePopup:SetHidden(true)
            end
        end)
        detailWin:SetHandler("OnMouseWheel", function(_, delta)
            if delta > 0 then
                K.StepSelectedFight(-1)
            elseif delta < 0 then
                K.StepSelectedFight(1)
            end
            K.UpdateLiveHUD()
        end)
    end

    local AUTO_CLOSE_SCENES = {
        gameMenuInGame = true,
        worldMap = true,
        inventory = true,
        skills = true,
        championPerks = true,
        mailInbox = true,
        store = true,
        guild = true,
        collectionsBook = true,
        groupMenuKeyboard = true,
        journal = true,
        questJournal = true,
        loreLibrary = true,
        achievements = true,
        cadwellsAlmanac = true,
        campaignOverview = true,
        tradinghouse = true,
        bank = true,
    }
    if SCENE_MANAGER then
        SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState)
            if newState ~= SCENE_SHOWING and newState ~= SCENE_SHOWN then return end
            local sceneName = (scene and scene.GetName and scene:GetName()) or ""
            -- Never close on Enter/chat or hud/hudui transitions
            if sceneName == "" or sceneName == "hud" or sceneName == "hudui" or sceneName == "chat" then return end
            if CHAT_SYSTEM and CHAT_SYSTEM.IsTextEntryOpen and CHAT_SYSTEM:IsTextEntryOpen() then return end
            if SCENE_MANAGER.IsShowing and SCENE_MANAGER:IsShowing("chat") then return end
            if AUTO_CLOSE_SCENES[sceneName] then
                if KoS_SupportTracker_DetailWindow and not KoS_SupportTracker_DetailWindow:IsHidden() then
                    KoS_SupportTracker_DetailWindow:SetHidden(true)
                end
                if KoS_SupportTracker_FightBrowser and not KoS_SupportTracker_FightBrowser:IsHidden() then
                    KoS_SupportTracker_FightBrowser:SetHidden(true)
                end
                if KoS_SupportTracker_DiscordModal and not KoS_SupportTracker_DiscordModal:IsHidden() then
                    KoS_SupportTracker_DiscordModal:SetHidden(true)
                end
            end
        end)
    end

    local modeBtn = KoS_SupportTracker_LiveHUD_ModeBtn
    if modeBtn then
        modeBtn:SetHandler("OnClicked", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                K.CycleModeOverride(true)
            elseif button == MOUSE_BUTTON_INDEX_RIGHT then
                K.SetModeOverride("auto", true)
            end
        end)
    end

    local roleBtn = KoS_SupportTracker_LiveHUD_RoleBtn
    if roleBtn then
        roleBtn:SetHandler("OnClicked", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
                K.ToggleRole(true)
            end
        end)
        roleBtn:SetHandler("OnMouseEnter", function()
            if InitializeTooltip then
                InitializeTooltip(InformationTooltip, roleBtn, TOP, 0, 4)
                InformationTooltip:AddLine("Auto-syncs when you change Tank/Healer in ESO's Group menu. Click to toggle manually.", "ZoFontGameSmall")
            end
        end)
        roleBtn:SetHandler("OnMouseExit", function()
            if ClearTooltip and InformationTooltip then ClearTooltip(InformationTooltip) elseif InformationTooltip then InformationTooltip:ClearLines() end
        end)
    end

    local lockBtn = KoS_SupportTracker_LiveHUD_LockBtn
    if lockBtn then
        lockBtn:SetHandler("OnClicked", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
                K.SetLocked(not K.savedVars.locked, true)
            end
        end)
    end

    local hud = KoS_SupportTracker_LiveHUD
    if hud then
        hud:SetHandler("OnMouseUp", function(control, button, upInside)
            if button == MOUSE_BUTTON_INDEX_RIGHT and upInside then
                K.ToggleRole(true)
                return
            end
            if button == MOUSE_BUTTON_INDEX_LEFT then
                local left, top = control:GetLeft(), control:GetTop()
                if left and top then
                    K.savedVars.offsetX = left
                    K.savedVars.offsetY = top
                end
            end
        end)
        hud:SetHandler("OnMoveStop", function(control)
            local left, top = control:GetLeft(), control:GetTop()
            if left and top then
                K.savedVars.offsetX = left
                K.savedVars.offsetY = top
            end
        end)
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= K.ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(K.ADDON_NAME, EVENT_ADD_ON_LOADED)

    K.savedVars = ZO_SavedVars:NewAccountWide("KoS_SupportTracker_SavedVars", 1, nil, K.DEFAULTS)
    local sv = K.savedVars
    if not sv.v372DefaultsMigrated then
        sv.alertsMode = "off"
        sv.alertsEnabled = false
        sv.autoHideSummarySec = 0
        sv.v372DefaultsMigrated = true
    end
    if sv.alertsMode ~= "off" and sv.alertsMode ~= "minimal" and sv.alertsMode ~= "full" then
        sv.alertsMode = "off"
    end
    sv.alertsEnabled = (sv.alertsMode ~= "off")
    if sv.autoHideSummarySec == nil then sv.autoHideSummarySec = 0 end
    if sv.alertGapThresholdSec == nil then sv.alertGapThresholdSec = 2.0 end
    if sv.autoPhaseSplit == nil then sv.autoPhaseSplit = false end
    if type(sv.phaseThresholds) ~= "table" then sv.phaseThresholds = { 75, 50, 25 } end
    if sv.rosterCapOverride == nil then sv.rosterCapOverride = 0 end
    if not sv.migratedModeAutoV377 then
        sv.modeOverride = "auto"
        sv.migratedModeAutoV377 = true
    end
    if not sv.migratedRoleAutoV383 then
        sv.roleMode = "auto"
        sv.migratedRoleAutoV383 = true
    end
    if not sv.migratedModeAutoV384 then
        sv.modeOverride = "auto"
        sv.migratedModeAutoV384 = true
    end
    if not sv.migratedAutoSplitOffV387 then
        sv.autoPhaseSplit = false
        sv.migratedAutoSplitOffV387 = true
    end
    if not sv.migratedHudModeV414 then
        sv.hudMode = (sv.hudHidden == true) and "off" or "auto"
        sv.migratedHudModeV414 = true
    end
    if not sv.migratedModeAutoV419 then
        sv.modeOverride = "auto"
        sv.migratedModeAutoV419 = true
    end
    if sv.hudMode ~= "auto" and sv.hudMode ~= "on" and sv.hudMode ~= "off" then
        sv.hudMode = "auto"
    end
    if sv.modeOverride == nil then sv.modeOverride = "auto" end
    if type(sv.bestBossFights) ~= "table" then sv.bestBossFights = {} end
    state.bestBossFights = sv.bestBossFights
    state.role = (sv.role == "tank") and "tank" or "healer"
    state.consoleTab = sv.consoleTab or "overview"
    state.current = K.SanitizeEncounterSnapshot(state.current)
    state.current.mode = K.DetectModeProfile()
    K.RestoreSavedFights(sv)
    if #state.encounters > 0 then
        state.lastSummary = K.ComputeMetricsForEncounter(state.encounters[#state.encounters])
    end

    if sv.syncEnabled == nil then sv.syncEnabled = true end
    if sv.hornCalloutEnabled == nil then sv.hornCalloutEnabled = true end
    if sv.tauntCountdownEnabled == nil then sv.tauntCountdownEnabled = true end
    if sv.bossOnlyFilter == nil then sv.bossOnlyFilter = false end
    if sv.modeOverride ~= "auto" then
        d(string.format("|cE0B229[KoS Mode]|r Mode is locked to |cE0B229%s|r. Right-click the HUD mode badge or type |cFFFFFF/kosmode auto|r for automatic Solo/4-Man/12-Man switching.", tostring(sv.modeOverride)))
    end
    BindUIHandlers()
    K.ApplyThemeColors()
    K.ApplyLockAndPosition()
    K.ApplyHudScale()
    K.ApplyDetailWindowScale()
    K.ApplyVisibility()
    RegisterSlashCommands()
    if K.InitGroupCombatStatsSync then
        K.InitGroupCombatStatsSync()
    end

    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, K.OnCombatStateChanged)
    -- Optional KoS-to-KoS v4.0.4 comms bridge hook (zero errors when absent)
    if K.commsBridge and type(K.commsBridge.RegisterReceiver) == "function" then
        K.commsBridge.RegisterReceiver("KoS_ST4", function(sender, payload)
            local targetEnc = state.lastCompletedEncounter or state.current
            if targetEnc and K.IngestPeerPostFightPacket then
                K.IngestPeerPostFightPacket(targetEnc, payload, sender)
            end
        end)
    end
    -- v3.9.3 12-Man FPS Optimization: scope EVENT_COMBAT_EVENT strictly to player-source, pet-source, and player-target
    local srcNs = K.ADDON_NAME .. "_CbtSrc"
    EVENT_MANAGER:RegisterForEvent(srcNs, EVENT_COMBAT_EVENT, K.OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(srcNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EVENT_MANAGER:AddFilterForEvent(srcNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
    local petNs = K.ADDON_NAME .. "_CbtPet"
    EVENT_MANAGER:RegisterForEvent(petNs, EVENT_COMBAT_EVENT, K.OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(petNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
    EVENT_MANAGER:AddFilterForEvent(petNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
    local tgtNs = K.ADDON_NAME .. "_CbtTgt"
    -- Player/pet-source events already arrive through _CbtSrc / _CbtPet, so skip them here
    EVENT_MANAGER:RegisterForEvent(tgtNs, EVENT_COMBAT_EVENT, function(eventCode, result, isError, abilityName, abilityGraphic, slotType, sourceName, sourceType, ...)
        if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
        K.OnCombatEvent(eventCode, result, isError, abilityName, abilityGraphic, slotType, sourceName, sourceType, ...)
    end)
    EVENT_MANAGER:AddFilterForEvent(tgtNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EVENT_MANAGER:AddFilterForEvent(tgtNs, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)

    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_POWER_UPDATE, K.OnPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME, EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")

    -- v3.9.3 12-Man FPS Optimization: register EVENT_EFFECT_CHANGED strictly for player, group, reticleover, and boss tags
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_EffP", EVENT_EFFECT_CHANGED, K.OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_EffP", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_EffR", EVENT_EFFECT_CHANGED, K.OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_EffR", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "reticleover")
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_EffG", EVENT_EFFECT_CHANGED, K.OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_EffG", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_EffB", EVENT_EFFECT_CHANGED, K.OnEffectChanged)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_EffB", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    local function HandleUnitDeath(eventCode, unitTag, isDead)
        if isDead == true then
            K.OnUnitDeathStateChanged(eventCode, unitTag, isDead)
        end
    end
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_DeathP", EVENT_UNIT_DEATH_STATE_CHANGED, HandleUnitDeath)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_DeathP", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME .. "_DeathG", EVENT_UNIT_DEATH_STATE_CHANGED, HandleUnitDeath)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME .. "_DeathG", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "group")

    -- Instant sync when changing Tank/Healer in ESO's Group & Activity Finder UI (even solo/unqueued)
    PREFERRED_ROLES:RegisterCallback("LFGRoleChanged", function()
        if K.SyncRoleFromESO then
            K.SyncRoleFromESO(nil, true, true)
        end
    end)
    if ZO_PostHook and PREFERRED_ROLES and PREFERRED_ROLES.SetRoleToggled then
        ZO_PostHook(PREFERRED_ROLES, "SetRoleToggled", function(_, role, isSelected)
            if isSelected ~= false and (role == LFG_ROLE_TANK or role == LFG_ROLE_HEAL) and K.SyncRoleFromESO then
                K.SyncRoleFromESO(role, true, true)
            elseif K.SyncRoleFromESO then
                K.SyncRoleFromESO(nil, true, true)
            end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, function(_, _, newRole)
        if K.SyncRoleFromESO then
            K.SyncRoleFromESO(newRole, true, true)
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(K.ADDON_NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_GROUP_UPDATE, function()
        if K.RefreshLiveContext then
            K.RefreshLiveContext(true)
        end
        if K.SyncRoleFromESO then
            K.SyncRoleFromESO(nil, false, false)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_GROUP_MEMBER_JOINED, function()
        if K.RefreshLiveContext then
            K.RefreshLiveContext(true)
        end
        if K.SyncRoleFromESO then
            K.SyncRoleFromESO(nil, false, false)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_GROUP_MEMBER_LEFT, function()
        if K.RefreshLiveContext then
            K.RefreshLiveContext(true)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        if K.RefreshLiveContext then
            K.RefreshLiveContext(true)
        end
    end)
    if ZO_PostHook and UpdateSelectedLFGRole then
        ZO_PostHook("UpdateSelectedLFGRole", function(newRole)
            if K.SyncRoleFromESO then
                K.SyncRoleFromESO(newRole, true, true)
            end
        end)
    end
    if K.SyncRoleFromESO then
        K.SyncRoleFromESO(nil, false, sv.roleMode ~= "manual")
    end

    EVENT_MANAGER:RegisterForUpdate(K.ADDON_NAME .. "_LiveTick", 350, K.OnPeriodicUpdate)

    K.ApplyVisibility()
    K.UpdateLiveHUD()
end

EVENT_MANAGER:RegisterForEvent(K.ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
