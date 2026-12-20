-- ============================================================================
-- True PvP Ratio
-- Suivi du ratio PvP par compte et par personnage (Console / Gamepad)
-- Scène Gamepad native sécurisée + scroll manette + pré-allocation UI.
-- ============================================================================

TruePvPRatio = {
    name = "TruePvPRatio",
    version = "2.0.1",
    savedVars = nil,
    uiCreated = false,
    uiOpen = false,
    wasInPremadeGroup = false,
    scrollOffset = 1,
    lastScrollMs = 0,
    sortedChars = {},
    sortedCount = 0,
}

-- Textes de l'interface (en anglais)
ZO_CreateStringId("SI_BINDING_NAME_TRUE_PVP_RATIO_TOGGLE", "Toggle True PvP Ratio")
local L_GLOBAL_RATIO = "GLOBAL ACCOUNT RATIO: "
local L_TITLE = "TRUE PVP RATIO"

-- Paramètres d'affichage et de scroll (pré-alloués)
local VISIBLE_ROWS = 14
local ROW_HEIGHT = 50
local SCROLL_REPEAT_MS = 130

-- Couleurs officielles des alliances (Hex)
local ALLIANCE_COLORS = {
    [ALLIANCE_ALDMERI_DOMINION]    = "d4aa15", -- Jaune
    [ALLIANCE_DAGGERFALL_COVENANT] = "135da8", -- Bleu
    [ALLIANCE_EBONHEART_PACT]      = "a62828", -- Rouge
}

-- Couleurs et suffixes des classes
local CLASS_STYLES = {
    [1]   = { text = "DK",    color = "9c0000" }, -- Rouge sang
    [2]   = { text = "SORC",  color = "5d38a6" }, -- Mauve foncé
    [3]   = { text = "NB",    color = "404040" }, -- Gris foncé
    [4]   = { text = "WARD",  color = "00c997" }, -- Turquoise
    [5]   = { text = "NECRO", color = "9cffe8" }, -- Turquoise pâle
    [6]   = { text = "TEMP",  color = "ffdc40" }, -- Jaune vif
    [117] = { text = "ARC",   color = "33FF00" }, -- Vert flash
}

local recentEvents = {}
local recentEventsCount = 0

local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local string_format = string.format

local function FormatGamepadIcon(keyCode, size, fallbackText)
    if keyCode and GetGamepadIconPathForKeyCode and zo_iconFormat then
        local path = GetGamepadIconPathForKeyCode(keyCode)
        if path and path ~= "" then
            return zo_iconFormat(path, size or 24, size or 24)
        end
    end
    return fallbackText or ""
end

local function GetRatio(k, d)
    local kills = tonumber(k) or 0
    local deaths = tonumber(d) or 0
    if deaths == 0 then return (kills > 0) and kills or 0 end
    return kills / deaths
end

local function FormatRatio(k, d)
    return string_format("%.2f", GetRatio(k, d))
end

local function FormatModeWithDash(k, deaths)
    local kCount = tonumber(k) or 0
    local dCount = tonumber(deaths) or 0
    if kCount == 0 and dCount == 0 then
        return "|c555555—|r"
    end
    return string_format("|cFFFFFFK %d / D %d|r\n|cAAAAAARatio %s|r", kCount, dCount, FormatRatio(kCount, dCount))
end

local function GetDefaults()
    return {
        global = {
            kills = 0, deaths = 0, maxKillStreak = 0,
            alliances = {
                [ALLIANCE_ALDMERI_DOMINION] = {kills = 0, deaths = 0},
                [ALLIANCE_EBONHEART_PACT] = {kills = 0, deaths = 0},
                [ALLIANCE_DAGGERFALL_COVENANT] = {kills = 0, deaths = 0},
            }
        },
        characters = {}
    }
end

local function CleanupDeletedCharacters()
    local validChars = {}
    for i = 1, GetNumCharacters() do
        local name = zo_strformat("<<1>>", GetCharacterInfo(i))
        validChars[name] = true
    end

    for cName, _ in pairs(TruePvPRatio.savedVars.characters) do
        if not validChars[cName] then
            TruePvPRatio.savedVars.characters[cName] = nil
        end
    end
end

local function UpdatePremadeGroupStatus()
    if not IsActiveWorldBattleground() then
        TruePvPRatio.wasInPremadeGroup = (GetGroupSize() > 1)
    end
end

-- Détection de la zone PvP actuelle
local function GetCurrentPvPZone()
    if IsActiveWorldBattleground() then
        return "BG"
    end

    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    if zoneId == 181 then
        return "CYR"
    elseif zoneId == 584 or zoneId == 643 then
        return "IC"
    end

    return "OTHER"
end

local function AddKill(zone, enemyAlliance)
    local charName = zo_strformat("<<1>>", GetUnitName("player"))
    local sv = TruePvPRatio.savedVars
    local charData = sv and sv.characters and sv.characters[charName]
    if not charData then return end

    sv.global.kills = sv.global.kills + 1

    if zone == "CYR" or zone == "IC" then
        if sv.global.alliances[enemyAlliance] then
            sv.global.alliances[enemyAlliance].kills = sv.global.alliances[enemyAlliance].kills + 1
        end
    end

    charData.kills = charData.kills + 1
    charData.currentKillStreak = (charData.currentKillStreak or 0) + 1
    if charData.currentKillStreak > (charData.maxKillStreak or 0) then charData.maxKillStreak = charData.currentKillStreak end
    if charData.currentKillStreak > (sv.global.maxKillStreak or 0) then sv.global.maxKillStreak = charData.currentKillStreak end

    if zone == "CYR" then
        charData.cyrodiil.kills = charData.cyrodiil.kills + 1
    elseif zone == "IC" then
        charData.ic.kills = charData.ic.kills + 1
    elseif zone == "BG" then
        if TruePvPRatio.wasInPremadeGroup then
            charData.bgGroup.kills = charData.bgGroup.kills + 1
        else
            charData.bgSolo.kills = charData.bgSolo.kills + 1
        end
    end
end

local function AddDeath(zone, enemyAlliance)
    local charName = zo_strformat("<<1>>", GetUnitName("player"))
    local sv = TruePvPRatio.savedVars
    local charData = sv and sv.characters and sv.characters[charName]
    if not charData then return end

    sv.global.deaths = sv.global.deaths + 1

    if zone == "CYR" or zone == "IC" then
        if sv.global.alliances[enemyAlliance] then
            sv.global.alliances[enemyAlliance].deaths = sv.global.alliances[enemyAlliance].deaths + 1
        end
    end

    charData.deaths = charData.deaths + 1
    charData.currentKillStreak = 0

    if zone == "CYR" then
        charData.cyrodiil.deaths = charData.cyrodiil.deaths + 1
    elseif zone == "IC" then
        charData.ic.deaths = charData.ic.deaths + 1
    elseif zone == "BG" then
        if TruePvPRatio.wasInPremadeGroup then
            charData.bgGroup.deaths = charData.bgGroup.deaths + 1
        else
            charData.bgSolo.deaths = charData.bgSolo.deaths + 1
        end
    end
end

local function OnPvPKillFeedDeath(eventCode, killLocation, killerDisplayName, killerCharName, killerAlliance, killerRank, victimDisplayName, victimCharName, victimAlliance, victimRank)
    local zone = GetCurrentPvPZone()
    if zone == "OTHER" then return end

    local myAccount = GetUnitDisplayName("player")
    local myCharName = zo_strformat("<<1>>", GetUnitName("player"))

    local killerFormatted = zo_strformat("<<1>>", killerCharName)
    local victimFormatted = zo_strformat("<<1>>", victimCharName)

    local isKiller = (killerDisplayName == myAccount and killerFormatted == myCharName)
    local isVictim = (victimDisplayName == myAccount and victimFormatted == myCharName)

    if not isKiller and not isVictim then return end

    local eventType = isKiller and "KILL" or "DEATH"
    local eventSignature = eventType .. "_" .. killerFormatted .. "_VS_" .. victimFormatted
    local currentTime = GetGameTimeMilliseconds()

    if recentEvents[eventSignature] and (currentTime - recentEvents[eventSignature]) < 2000 then
        return
    end

    -- Nettoyage borné pour éviter tout grossissement mémoire sur les très longues sessions
    if recentEventsCount >= 64 then
        for sig, ts in pairs(recentEvents) do
            if (currentTime - ts) > 3000 then
                recentEvents[sig] = nil
                recentEventsCount = recentEventsCount - 1
            end
        end
    end

    if not recentEvents[eventSignature] then
        recentEventsCount = recentEventsCount + 1
    end
    recentEvents[eventSignature] = currentTime

    if isKiller then
        AddKill(zone, victimAlliance)
    elseif isVictim then
        AddDeath(zone, killerAlliance)
    end
end

local function SortCharsFunc(a, b)
    local aKills = tonumber(a.data.kills) or 0
    local bKills = tonumber(b.data.kills) or 0
    local isAVeteran = (aKills >= 500)
    local isBVeteran = (bKills >= 500)

    if isAVeteran ~= isBVeteran then
        return isAVeteran
    end

    if a.ratio ~= b.ratio then
        return a.ratio > b.ratio
    end

    if aKills ~= bKills then
        return aKills > bKills
    end

    return a.name < b.name
end

function TruePvPRatio:BuildUI()
    if self.uiCreated then return end

    local wm = WINDOW_MANAGER
    local tlw = wm:CreateTopLevelWindow("TruePvPRatio_UI")
    tlw:SetDimensions(GuiRoot:GetWidth(), GuiRoot:GetHeight())
    tlw:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetDrawLayer(DL_OVERLAY)
    tlw:SetMouseEnabled(false)
    tlw:SetMovable(false)
    tlw:SetHidden(true)
    self.uiWindow = tlw

    local bg = wm:CreateControl("TruePvPRatio_UI_BG", tlw, CT_BACKDROP)
    bg:SetAnchorFill()
    bg:SetCenterColor(0, 0, 0, 0.95)
    bg:SetEdgeColor(0, 0, 0, 0)

    -- Titre principal
    local title = wm:CreateControl("TruePvPRatio_UI_Title", tlw, CT_LABEL)
    title:SetFont("ZoFontGamepad42")
    title:SetAnchor(TOP, tlw, TOP, 0, 40)
    title:SetText(L_TITLE)
    title:SetColor(1, 1, 1, 1)

    -- Statistiques globales (Haut gauche)
    self.globalLabel = wm:CreateControl("TruePvPRatio_UI_Global", tlw, CT_LABEL)
    self.globalLabel:SetFont("ZoFontGamepad34")
    self.globalLabel:SetAnchor(TOPLEFT, tlw, TOPLEFT, 40, 90)
    self.globalLabel:SetColor(1, 0.8, 0, 1)

    -- Tableau des alliances (Haut droite)
    local rightPanelX = -60
    local startY = 40

    local allianceTitle = wm:CreateControl("TruePvPRatio_UI_Alliances_Title", tlw, CT_LABEL)
    allianceTitle:SetFont("ZoFontGamepad34")
    allianceTitle:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, rightPanelX, startY)
    allianceTitle:SetText("Cyrodiil & IC\nKills/Deaths")
    allianceTitle:SetColor(0.7, 0.7, 0.7, 1)

    self.adLabel = wm:CreateControl("TruePvPRatio_UI_AD", tlw, CT_LABEL)
    self.adLabel:SetFont("ZoFontGamepad27")
    self.adLabel:SetAnchor(TOPRIGHT, allianceTitle, BOTTOMRIGHT, 0, 10)
    self.adLabel:SetColor(0.83, 0.67, 0.08, 1)

    self.dcLabel = wm:CreateControl("TruePvPRatio_UI_DC", tlw, CT_LABEL)
    self.dcLabel:SetFont("ZoFontGamepad27")
    self.dcLabel:SetAnchor(TOPRIGHT, self.adLabel, BOTTOMRIGHT, 0, 8)
    self.dcLabel:SetColor(0.07, 0.36, 0.66, 1)

    self.epLabel = wm:CreateControl("TruePvPRatio_UI_EP", tlw, CT_LABEL)
    self.epLabel:SetFont("ZoFontGamepad27")
    self.epLabel:SetAnchor(TOPRIGHT, self.dcLabel, BOTTOMRIGHT, 0, 8)
    self.epLabel:SetColor(0.65, 0.16, 0.16, 1)

    -- En-têtes du tableau (Y = 235)
    local function CreateHeader(name, text, offsetX, width, align)
        local lbl = wm:CreateControl(name, tlw, CT_LABEL)
        lbl:SetFont("ZoFontGamepad22")
        lbl:SetColor(0.5, 0.5, 0.5, 1)
        lbl:SetAnchor(BOTTOMLEFT, tlw, TOPLEFT, offsetX, 235)
        lbl:SetDimensions(width, 35)
        lbl:SetHorizontalAlignment(align)
        lbl:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
        lbl:SetText(text)
        return lbl
    end

    CreateHeader("TruePvPRatio_H1", "Characters", 40, 240, TEXT_ALIGN_LEFT)
    CreateHeader("TruePvPRatio_H2", "Global", 280, 220, TEXT_ALIGN_CENTER)
    CreateHeader("TruePvPRatio_H3", "Cyrodiil", 500, 220, TEXT_ALIGN_CENTER)
    CreateHeader("TruePvPRatio_H4", "Imperial City", 720, 220, TEXT_ALIGN_CENTER)
    CreateHeader("TruePvPRatio_H5", "BG (Solo)", 940, 220, TEXT_ALIGN_CENTER)
    CreateHeader("TruePvPRatio_H6", "BG (Grp)", 1160, 220, TEXT_ALIGN_CENTER)

    -- Conteneur de la liste des personnages (Y = 245, marge basse pour le KEYBIND_STRIP)
    self.tableContainer = wm:CreateControl("TruePvPRatio_UI_TableContainer", tlw, CT_CONTROL)
    self.tableContainer:SetAnchor(TOPLEFT, tlw, TOPLEFT, 0, 245)
    self.tableContainer:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, 0, -100)

    -- Pré-allocation totale des 14 lignes réutilisables (zéro création à l'ouverture ou au scroll)
    self.charRows = {}
    local fontName = "ZoFontGamepad20"

    for i = 1, VISIBLE_ROWS do
        local yOffset = (i - 1) * ROW_HEIGHT
        local row = {}

        row.name = wm:CreateControl("TruePvPRatio_Row_" .. i .. "_Name", self.tableContainer, CT_LABEL)
        row.name:SetAnchor(TOPLEFT, self.tableContainer, TOPLEFT, 40, yOffset)
        row.name:SetDimensions(240, ROW_HEIGHT)
        row.name:SetFont(fontName)
        row.name:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        row.name:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        row.name:SetHidden(true)

        local function CreateStatCell(idx, x)
            local lbl = wm:CreateControl("TruePvPRatio_Row_" .. i .. "_C" .. idx, self.tableContainer, CT_LABEL)
            lbl:SetAnchor(TOPLEFT, self.tableContainer, TOPLEFT, x, yOffset)
            lbl:SetDimensions(220, ROW_HEIGHT)
            lbl:SetFont(fontName)
            lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            lbl:SetHidden(true)
            return lbl
        end

        row.global = CreateStatCell(2, 280)
        row.cyr    = CreateStatCell(3, 500)
        row.ic     = CreateStatCell(4, 720)
        row.bgSolo = CreateStatCell(5, 940)
        row.bgGrp  = CreateStatCell(6, 1160)

        self.charRows[i] = row
    end

    -- Pied de page (scroll + icônes officielles PS5/Xbox) au-dessus du KEYBIND_STRIP
    local icoLStk  = FormatGamepadIcon(KEY_GAMEPAD_LEFT_STICK, 22, "L")
    local icoRStk  = FormatGamepadIcon(KEY_GAMEPAD_RIGHT_STICK, 22, "R")
    local icoBack  = FormatGamepadIcon(KEY_GAMEPAD_BUTTON_2, 22, "[O/B]")

    self.footerHintFormat = string_format(
        "Showing %%d-%%d of %%d    |    %s%s Scroll    |    %s Close",
        icoLStk, icoRStk, icoBack
    )

    self.footerLabel = wm:CreateControl("TruePvPRatio_UI_Footer", tlw, CT_LABEL)
    self.footerLabel:SetAnchor(BOTTOM, tlw, BOTTOM, 0, -76)
    self.footerLabel:SetFont("ZoFontGamepad20")
    self.footerLabel:SetColor(0.75, 0.75, 0.80, 1)

    -- Vraie scène Gamepad UI native (verrouille déplacements & sorts, active KEYBIND_STRIP)
    local scene = ZO_Scene:New("truePvPRatioGamepad", SCENE_MANAGER)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if MINIMIZE_CHAT_FRAGMENT then
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
    end
    if GAMEPAD_MENU_SOUND_FRAGMENT then
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
    end
    scene:AddFragment(ZO_FadeSceneFragment:New(tlw))
    self.scene = scene

    -- Barre de touches Gamepad native (Rond / B pour fermer)
    local keybindStripDescriptor = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
    }
    if ZO_Gamepad_AddBackNavigationKeybindDescriptors then
        ZO_Gamepad_AddBackNavigationKeybindDescriptors(keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON, function()
            PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
            TruePvPRatio:CloseUI()
        end)
    else
        keybindStripDescriptor[#keybindStripDescriptor + 1] = KEYBIND_STRIP:GenerateGamepadBackButtonDescriptor(function()
            TruePvPRatio:CloseUI()
        end)
    end
    self.keybindStripDescriptor = keybindStripDescriptor

    -- Contrôle du scroll au Stick gauche, Stick droit et Croix directionnelle
    self.inputHandler = {
        UpdateDirectionalInput = function()
            if not self.uiOpen or self.sortedCount <= VISIBLE_ROWS then return end
            local _, yLeft = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
            local _, yRight = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
            local y = (math_abs(yRight) > math_abs(yLeft)) and yRight or yLeft

            if y > 0.35 or y < -0.35 then
                local nowMs = GetFrameTimeMilliseconds()
                if (nowMs - self.lastScrollMs) >= SCROLL_REPEAT_MS then
                    self.lastScrollMs = nowMs
                    local maxOffset = math_max(1, self.sortedCount - VISIBLE_ROWS + 1)
                    if y > 0.35 and self.scrollOffset > 1 then
                        self.scrollOffset = self.scrollOffset - 1
                        PlaySound(SOUNDS.GAMEPAD_MENU_UP)
                        self:RenderRows()
                    elseif y < -0.35 and self.scrollOffset < maxOffset then
                        self.scrollOffset = self.scrollOffset + 1
                        PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
                        self:RenderRows()
                    end
                end
            end
        end,
    }

    scene:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_SHOWN then
            self.uiOpen = true
            self.scrollOffset = 1
            self:UpdateUI()
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybindStripDescriptor)
            DIRECTIONAL_INPUT:Activate(self.inputHandler, tlw)
        elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
            if self.uiOpen then
                self.uiOpen = false
                DIRECTIONAL_INPUT:Deactivate(self.inputHandler)
                KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybindStripDescriptor)
            end
        end
    end)

    self.uiCreated = true
end

function TruePvPRatio:RenderRows()
    local total = self.sortedCount
    local maxOffset = math_max(1, total - VISIBLE_ROWS + 1)
    if self.scrollOffset > maxOffset then self.scrollOffset = maxOffset end
    if self.scrollOffset < 1 then self.scrollOffset = 1 end

    for i = 1, VISIBLE_ROWS do
        local row = self.charRows[i]
        local dataIdx = self.scrollOffset + i - 1

        if dataIdx <= total then
            local charInfo = self.sortedChars[dataIdx]
            local d = charInfo.data

            local nameColor = "FFFFFF"
            if d.alliance and ALLIANCE_COLORS[d.alliance] then
                nameColor = ALLIANCE_COLORS[d.alliance]
            end

            local classPrefix = ""
            if d.classId and CLASS_STYLES[d.classId] then
                local cStyle = CLASS_STYLES[d.classId]
                classPrefix = string_format("|c%s[%s]|r\n", cStyle.color, cStyle.text)
            end

            row.name:SetText(classPrefix .. "|c" .. nameColor .. charInfo.name .. "|r")
            row.global:SetText(string_format("|cFFCC00K %d / D %d|r\n|cFFCC00Ratio %s | Streak %d|r",
                d.kills or 0, d.deaths or 0, FormatRatio(d.kills, d.deaths), d.maxKillStreak or 0))
            row.cyr:SetText(FormatModeWithDash(d.cyrodiil and d.cyrodiil.kills, d.cyrodiil and d.cyrodiil.deaths))
            row.ic:SetText(FormatModeWithDash(d.ic and d.ic.kills, d.ic and d.ic.deaths))
            row.bgSolo:SetText(FormatModeWithDash(d.bgSolo and d.bgSolo.kills, d.bgSolo and d.bgSolo.deaths))
            row.bgGrp:SetText(FormatModeWithDash(d.bgGroup and d.bgGroup.kills, d.bgGroup and d.bgGroup.deaths))

            row.name:SetHidden(false)
            row.global:SetHidden(false)
            row.cyr:SetHidden(false)
            row.ic:SetHidden(false)
            row.bgSolo:SetHidden(false)
            row.bgGrp:SetHidden(false)
        else
            row.name:SetHidden(true)
            row.global:SetHidden(true)
            row.cyr:SetHidden(true)
            row.ic:SetHidden(true)
            row.bgSolo:SetHidden(true)
            row.bgGrp:SetHidden(true)
        end
    end

    if total > 0 then
        local lastShown = math_min(total, self.scrollOffset + VISIBLE_ROWS - 1)
        self.footerLabel:SetText(string_format(self.footerHintFormat, self.scrollOffset, lastShown, total))
    else
        self.footerLabel:SetText("")
    end
end

function TruePvPRatio:UpdateUI()
    local sv = self.savedVars

    self.globalLabel:SetText(
        L_GLOBAL_RATIO .. FormatRatio(sv.global.kills, sv.global.deaths)
        .. "  (K " .. sv.global.kills .. " / D " .. sv.global.deaths .. ") | Streak  " .. (sv.global.maxKillStreak or 0)
    )

    local ad = sv.global.alliances[ALLIANCE_ALDMERI_DOMINION]
    local dc = sv.global.alliances[ALLIANCE_DAGGERFALL_COVENANT]
    local ep = sv.global.alliances[ALLIANCE_EBONHEART_PACT]

    self.adLabel:SetText("Aldmeri Dominion : " .. ad.kills .. " Kills / " .. ad.deaths .. " Deaths")
    self.dcLabel:SetText("Daggerfall Covenant : " .. dc.kills .. " Kills / " .. dc.deaths .. " Deaths")
    self.epLabel:SetText("Ebonheart Pact : " .. ep.kills .. " Kills / " .. ep.deaths .. " Deaths")

    -- Réutilisation de la table de tri (évite les allocations inutiles)
    local count = 0
    for name, data in pairs(sv.characters) do
        local totalKills = tonumber(data.kills) or 0
        local totalDeaths = tonumber(data.deaths) or 0

        -- Masque les personnages sans aucun kill et sans aucune mort
        if totalKills > 0 or totalDeaths > 0 then
            count = count + 1
            local entry = self.sortedChars[count]
            if not entry then
                entry = {}
                self.sortedChars[count] = entry
            end
            entry.name = name
            entry.data = data
            entry.ratio = GetRatio(totalKills, totalDeaths)
        end
    end
    for i = count + 1, #self.sortedChars do
        self.sortedChars[i] = nil
    end
    self.sortedCount = count

    -- Tri strict : Vétérans (>= 500 kills) d'abord, puis ratio décroissant, puis kills, puis nom
    table.sort(self.sortedChars, SortCharsFunc)

    self:RenderRows()
end

function TruePvPRatio:OpenUI()
    if not SCENE_MANAGER:IsShowing("truePvPRatioGamepad") then
        SCENE_MANAGER:Push("truePvPRatioGamepad")
    end
end

function TruePvPRatio:CloseUI()
    if SCENE_MANAGER:IsShowing("truePvPRatioGamepad") then
        SCENE_MANAGER:HideCurrentScene()
    end
end

function TruePvPRatio:ToggleUI()
    if SCENE_MANAGER:IsShowing("truePvPRatioGamepad") then
        self:CloseUI()
    else
        self:OpenUI()
    end
end

-- Bouton d'accès rapide dans le menu Campagne Gamepad (Triangle / Y)
local isCampaignSceneActive = false
local isRefreshingKeybind = false
local campaignKeybindBtn = {
    alignment = KEYBIND_STRIP_ALIGN_CENTER,
    name = L_TITLE,
    keybind = "UI_SHORTCUT_TERTIARY",
    callback = function() TruePvPRatio:OpenUI() end,
}

local function RefreshCampaignKeybind()
    if isCampaignSceneActive and not isRefreshingKeybind and not TruePvPRatio.uiOpen then
        isRefreshingKeybind = true
        KEYBIND_STRIP:RemoveKeybindButton(campaignKeybindBtn)
        KEYBIND_STRIP:AddKeybindButton(campaignKeybindBtn)
        isRefreshingKeybind = false
    end
end

local function RegisterCampaignMenuKeybind()
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, oldState, newState)
        local name = scene:GetName()
        if name and string.find(string.lower(name), "campaign") and string.find(string.lower(name), "gamepad") then
            if newState == SCENE_SHOWN then
                isCampaignSceneActive = true
                RefreshCampaignKeybind()
            elseif newState == SCENE_HIDING or newState == SCENE_HIDDEN then
                isCampaignSceneActive = false
                KEYBIND_STRIP:RemoveKeybindButton(campaignKeybindBtn)
            end
        end
    end)
    SecurePostHook(KEYBIND_STRIP, "AddKeybindButtonGroup", RefreshCampaignKeybind)
end

function TruePvPRatio:Initialize()
    self.savedVars = ZO_SavedVars:NewAccountWide("TruePvPRatio_Data", 1, nil, GetDefaults())

    CleanupDeletedCharacters()

    if not self.savedVars.global.maxKillStreak then
        self.savedVars.global.maxKillStreak = 0
    end

    for cName, cData in pairs(self.savedVars.characters) do
        cData.maxKillStreak = cData.maxKillStreak or 0
        cData.currentKillStreak = cData.currentKillStreak or 0

        if not cData.cyrodiil then cData.cyrodiil = {kills = 0, deaths = 0} end
        if not cData.ic then cData.ic = {kills = 0, deaths = 0} end
        if not cData.bgSolo then cData.bgSolo = {kills = 0, deaths = 0} end
        if not cData.bgGroup then cData.bgGroup = {kills = 0, deaths = 0} end
    end

    local charName = zo_strformat("<<1>>", GetUnitName("player"))
    local currentClassId = GetUnitClassId("player")
    local currentAlliance = GetUnitAlliance("player")

    if not self.savedVars.characters[charName] then
        self.savedVars.characters[charName] = {
            kills = 0, deaths = 0, maxKillStreak = 0, currentKillStreak = 0,
            cyrodiil = {kills = 0, deaths = 0},
            ic = {kills = 0, deaths = 0},
            bgSolo = {kills = 0, deaths = 0},
            bgGroup = {kills = 0, deaths = 0},
            classId = currentClassId,
            alliance = currentAlliance,
        }
    else
        self.savedVars.characters[charName].classId = currentClassId
        self.savedVars.characters[charName].alliance = currentAlliance
    end

    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_PVP_KILL_FEED_DEATH, OnPvPKillFeedDeath)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_GROUP_UPDATE, UpdatePremadeGroupStatus)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_GROUP_MEMBER_JOINED, UpdatePremadeGroupStatus)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_GROUP_MEMBER_LEFT, UpdatePremadeGroupStatus)

    self:BuildUI()
    RegisterCampaignMenuKeybind()

    -- Commande slash bonus pour ouvrir/fermer facilement
    SLASH_COMMANDS["/tpr"] = function()
        TruePvPRatio:ToggleUI()
    end
end

local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= TruePvPRatio.name then return end
    EVENT_MANAGER:UnregisterForEvent(TruePvPRatio.name, EVENT_ADD_ON_LOADED)
    TruePvPRatio:Initialize()
end

EVENT_MANAGER:RegisterForEvent(TruePvPRatio.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)