TraderTravel = TraderTravel or {}
local TT = TraderTravel

TT.name = "TraderTravel"
TT.version = "1.0.0"

TT.rows = {}
TT.expandedZones = {}
TT.data = {}
TT.hookedButtons = {}

-- Получение короткого локализованного имени точки
local function GetSpotLabel(nodeIndex)
    local label = TT.spotNames[nodeIndex]
    if label then return label end

    local _, rawName = GetFastTravelNodeInfo(nodeIndex)
    local cleanName = zo_strformat("<<1>>", rawName)
    return cleanName:gsub("%s*%b()", ""):gsub(" Wayshrine$", "")
end

-- Открытие карты города с убежищем воров
function TT.FocusOnCity(mapId)
    if mapId then
        WORLD_MAP_MANAGER:SetMapById(mapId)
    end
end

-- Мгновенная сборка рабочего словаря из ID и локализованных названий зон
function TT.InitData()
    local refugeTag = TT.refugeLabel or "Refuge"

    for zoneId, nodes in pairs(TT.zoneIds) do
        local zName = zo_strformat("<<1>>", GetZoneNameById(zoneId))
        local spots = {}
        for _, nodeIndex in ipairs(nodes) do
            table.insert(spots, {
                name = GetSpotLabel(nodeIndex),
                nodeIndex = nodeIndex,
            })
        end

        local refugeMapId = TT.refuges and TT.refuges[zoneId]
        if refugeMapId then
            local rawCityName = GetMapNameById(refugeMapId) or ""
            local cityName = zo_strformat("<<1>>", rawCityName)
            table.insert(spots, {
                name = string.format("[%s] %s", refugeTag, cityName),
                mapId = refugeMapId,
                isRefuge = true,
                zoneId = zoneId,
            })
        end

        TT.data[zoneId] = {
            name = zName,
            spots = spots,
        }
    end
end

-- Получение или создание кликабельной строки списка
function TT.GetRow(index)
    if not TT.rows[index] then
        local row = WINDOW_MANAGER:CreateControl("TraderTravel_Row" .. index, TT.scrollChild, CT_LABEL)
        row:SetFont("ZoFontGameBold")
        row:SetDimensions(320, 24)
        row:SetMouseEnabled(true)
        row:SetColor(ZO_NORMAL_TEXT:UnpackRGB())

        row:SetHandler("OnMouseEnter", function(self)
            self:SetColor(ZO_HIGHLIGHT_TEXT:UnpackRGB())
        end)
        row:SetHandler("OnMouseExit", function(self)
            self:SetColor(ZO_NORMAL_TEXT:UnpackRGB())
        end)

        TT.rows[index] = row
    end
    return TT.rows[index]
end

-- Создание главного контейнера
function TT.CreatePanel()
    if TT.panel then return end

    local panel = WINDOW_MANAGER:CreateControl("TraderTravel_Panel", ZO_WorldMapInfo, CT_CONTROL)
    panel:SetAnchorFill(ZO_WorldMapLocations)
    panel:SetHidden(true)

    local title = WINDOW_MANAGER:CreateControl("$(parent)_Title", panel, CT_LABEL)
    title:SetFont("ZoFontHeader3")
    title:SetColor(ZO_NORMAL_TEXT:UnpackRGB())
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 15, 10)

    local scroll = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)_Scroll", panel, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 10)
    scroll:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -10, -10)

    TT.title = title
    TT.scroll = scroll
    TT.scrollChild = scroll:GetNamedChild("ScrollChild")
    TT.panel = panel
end

-- Обновление содержимого панели в зависимости от открытой карты
function TT.UpdatePanel()
    if not TT.panel or TT.panel:IsHidden() then return end

    for _, row in ipairs(TT.rows) do
        row:SetHidden(true)
        row:ClearAnchors()
    end

    local zoneId = GetZoneId(GetCurrentMapZoneIndex())
    local zoneData = TT.data[zoneId]
    if not zoneData then
        local parentId = GetParentZoneId(zoneId)
        if parentId and parentId ~= zoneId then
            zoneData = TT.data[parentId]
        end
    end

    local prefixTitle = ZO_WorldMapInfoMenuBarLabel:IsHidden() and (GetString(5269) .. ": ") or ""
    local yOffset = 0

    if zoneData then
        -- Режим локации: сразу список её торговых точек
        TT.title:SetText(prefixTitle .. zoneData.name)

        for i, spot in ipairs(zoneData.spots) do
            local row = TT.GetRow(i)
            row:SetText("• " .. spot.name)
            row:SetAnchor(TOPLEFT, TT.scrollChild, TOPLEFT, 0, yOffset)

            row:SetHandler("OnMouseUp", function(self, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                    if spot.isRefuge then
                        TT.FocusOnCity(spot.mapId)
                    else
                        FastTravelToNode(spot.nodeIndex)
                    end
                end
            end)

            row:SetHidden(false)
            yOffset = yOffset + 26
        end
    else
        -- Глобальный режим: раскрывающийся список всех зон
        local worldName = zo_strformat("<<1>>", GetMapName()):gsub("%s*%b()", "")
        TT.title:SetText(prefixTitle .. worldName)
        local rowIndex = 1

        local sortedZones = {}
        for zId, zData in pairs(TT.data) do
            table.insert(sortedZones, { id = zId, data = zData })
        end
        table.sort(sortedZones, function(a, b) return a.data.name < b.data.name end)

        for _, entry in ipairs(sortedZones) do
            local zId = entry.id
            local zData = entry.data
            local isExpanded = TT.expandedZones[zId]

            local zoneRow = TT.GetRow(rowIndex)
            local prefix = isExpanded and "- " or "+ "
            zoneRow:SetText(prefix .. zData.name .. " [" .. #zData.spots .. "]")
            zoneRow:SetAnchor(TOPLEFT, TT.scrollChild, TOPLEFT, 0, yOffset)

            zoneRow:SetHandler("OnMouseUp", function(self, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                    TT.expandedZones[zId] = not TT.expandedZones[zId]
                    TT.UpdatePanel()
                end
            end)

            zoneRow:SetHidden(false)
            rowIndex = rowIndex + 1
            yOffset = yOffset + 26

            if isExpanded then
                for _, spot in ipairs(zData.spots) do
                    local spotRow = TT.GetRow(rowIndex)
                    spotRow:SetText("• " .. spot.name)
                    spotRow:SetAnchor(TOPLEFT, TT.scrollChild, TOPLEFT, 20, yOffset)

                    spotRow:SetHandler("OnMouseUp", function(self, button, upInside)
                        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                            if spot.isRefuge then
                                TT.FocusOnCity(spot.mapId)
                            else
                                FastTravelToNode(spot.nodeIndex)
                            end
                        end
                    end)

                    spotRow:SetHidden(false)
                    rowIndex = rowIndex + 1
                    yOffset = yOffset + 26
                end
            end
        end
    end

    TT.scrollChild:SetHeight(math.max(yOffset, 10))
    ZO_Scroll_UpdateScrollBar(TT.scroll)

    if TT.lastZoneId ~= zoneId then
        ZO_Scroll_ResetToTop(TT.scroll)
        TT.lastZoneId = zoneId
    end
end

-- Показ нашей панели
function TT.ShowPanel()
    if not TT.panel then
        TT.CreatePanel()
    end

    local panels = {
        ZO_WorldMapQuests,
        ZO_WorldMapLocations,
        ZO_WorldMapHouses,
        ZO_WorldMapFilters,
        ZO_WorldMapKey,
        ZO_WorldMapAntiquities_Keyboard,
    }
    for _, p in ipairs(panels) do
        p:SetHidden(true)
    end

    -- На случай сторонних вкладок других аддонов внутри ZO_WorldMapInfo
    for i = 1, ZO_WorldMapInfo:GetNumChildren() do
        local child = ZO_WorldMapInfo:GetChild(i)
        if child ~= ZO_WorldMapInfoMenuBar and child ~= TT.panel then
            child:SetHidden(true)
        end
    end

    ZO_WorldMapInfoMenuBarLabel:SetText(GetString(5269))

    TT.panel:SetHidden(false)
    TT.UpdatePanel()
end

-- Скрытие нашей панели
function TT.HidePanel()
    if TT.panel then
        TT.panel:SetHidden(true)
    end
end

-- Привязка скрытия нашей панели ко всем чужим кнопкам менюбара
function TT.HookMenuBarButtons()
    local i = 1
    while true do
        local btn = GetControl("ZO_WorldMapInfoMenuBarButton" .. i)
        if not btn then break end

        if not TT.hookedButtons[btn] and btn ~= TT.myButton then
            TT.hookedButtons[btn] = true
            ZO_PreHookHandler(btn, "OnMouseUp", function()
                TT.HidePanel()
            end)
        end
        i = i + 1
    end
end

-- Инициализация вкладки на карте
function TT.InitMapTab()
    TT.HookMenuBarButtons()

    local tabData = {
        descriptor = "TRADER_TRAVEL_TAB",
        normal = "/esoui/art/icons/mapkey/mapkey_guildkiosk.dds",
        pressed = "/esoui/art/icons/mapkey/mapkey_guildkiosk.dds",
        highlight = "/esoui/art/icons/mapkey/mapkey_guildkiosk.dds",
        callback = function()
            TT.ShowPanel()
        end,
    }

    ZO_MenuBar_AddButton(ZO_WorldMapInfoMenuBar, tabData)

    -- Запоминаем нашу кнопку, чтобы не повесить скрытие на самих себя
    local i = 1
    while true do
        local btn = GetControl("ZO_WorldMapInfoMenuBarButton" .. i)
        if not btn then break end
        if not TT.hookedButtons[btn] then
            TT.myButton = btn
            break
        end
        i = i + 1
    end

    WORLD_MAP_SCENE:RegisterCallback("StateChange", function(oldState, newState)
        if newState == SCENE_HIDING then
            TT.HidePanel()
        end
    end)

    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        TT.UpdatePanel()
    end)
end

-- Допривязываем кнопки аддонов, которые загрузились после нас
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED)
    TT.HookMenuBarButtons()
end

-- Точка входа
local function OnAddOnLoaded(eventCode, addOnName)
    if addOnName ~= TT.name then return end

    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    TT.InitData()
    TT.InitMapTab()
    EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
