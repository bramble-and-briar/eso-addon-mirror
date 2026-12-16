local ME = AllinOne
local Loop = ME.Loop

--------------------------------------------------
-- Config
--------------------------------------------------
local TL = Loop.New({
    key          = "TitleLoop",
    kind         = "Title",
    prefix       = "titleLoop",
    saveKey      = "titleLoop",
    dataField    = "titleInfo",
    statsEntry   = "titleEntry",
    modes        = { "random", "cycle" },
    specialNames = {
        random = "Random Favorite Title",
        cycle  = "Cycle Favorite Title",
    },
    loopDefaults = {
        favorites  = {},
        enabled    = false,
        timerIndex = 4,
        timerUnit  = "minutes",
        mode       = "cycle",
    },
    refreshAfterSelect = false,
    ownsPage = true,
    menu = {
        name    = "Title Loop",
        about   = "Cycles through your favorite titles on a timer.",
        list    = "title list",
        bullets = {
            "Favorite titles",
            "Set the Timer",
            "Pick Cycle Favorite Title or Random Favorite Title to start the loop",
        },
    },
})
ME.TitleLoop = TL

local function SafeTitleName(titleInfo)
    if not titleInfo then
        return ""
    end

    return tostring(titleInfo.name or "")
end

--------------------------------------------------
-- Titles
--------------------------------------------------
function TL:GetItems()
    if not TITLE_MANAGER
        or type(TITLE_MANAGER.GetSortedTitles) ~= "function"
    then
        return {}
    end

    local sortType = ZO_SORT_BY_NAME
    local sortOrder = ZO_SORT_ORDER_UP
    local dropdown = self.currentDropdown

    if dropdown then
        sortType = dropdown.m_sortType or sortType
        sortOrder = dropdown.m_sortOrder or sortOrder
    end

    local titles = TITLE_MANAGER:GetSortedTitles(
        sortType,
        sortOrder
    )

    return Loop.IsTable(titles) and titles or {}
end

function TL:DataKey(titleInfo)
    if not titleInfo then return nil end
    return SafeTitleName(titleInfo)
end

function TL:ListKey(titleInfo)
    return SafeTitleName(titleInfo)
end

function TL:CompareKey(titleInfo)
    return SafeTitleName(titleInfo)
end

function TL:GetCurrentKey(favoriteTitles)
    if type(GetCurrentTitleIndex) ~= "function" then
        return nil
    end

    local currentTitleIndex = GetCurrentTitleIndex()
    if currentTitleIndex == nil then
        return nil
    end

    local titles = favoriteTitles or self:GetItems()

    for index = 1, #titles do
        local titleInfo = titles[index]

        if titleInfo.index == currentTitleIndex then
            return SafeTitleName(titleInfo)
        end
    end

    if favoriteTitles then
        titles = self:GetItems()

        for index = 1, #titles do
            local titleInfo = titles[index]

            if titleInfo.index == currentTitleIndex then
                return SafeTitleName(titleInfo)
            end
        end
    end

    return nil
end

function TL:SelectItem(titleInfo)
    if titleInfo.index == nil or type(SelectTitle) ~= "function" then
        return false
    end

    SelectTitle(titleInfo.index)
    return true
end

--------------------------------------------------
-- Display
--------------------------------------------------
function TL:DataDisplayName(titleInfo, includeNewIcon)
    local titleName = SafeTitleName(titleInfo)

    if titleName == "" then
        return ""
    end

    if includeNewIcon ~= false
        and titleInfo.isNew
        and type(zo_iconTextFormat) == "function"
    then
        titleName = zo_iconTextFormat(
            "EsoUI/Art/Inventory/newItem_icon.dds",
            "100%",
            "100%",
            titleName
        )
    end

    if type(zo_strformat) == "function" then
        titleName = zo_strformat(
            titleName,
            GetRawUnitName and GetRawUnitName("player") or ""
        )
    end

    if self:IsFavorite(titleInfo) then
        titleName = self.favoritePrefix .. titleName
    end

    return titleName
end

function TL:GetNativeSelectedText()
    if type(GetCurrentTitleIndex) == "function" then
        local currentTitleIndex = GetCurrentTitleIndex()

        if currentTitleIndex ~= nil then
            local titles = self:GetItems()

            for index = 1, #titles do
                local titleInfo = titles[index]

                if titleInfo.index == currentTitleIndex then
                    return self:DataDisplayName(titleInfo, false)
                end
            end
        end
    end

    if type(GetString) == "function" and SI_STATS_NO_TITLE then
        return GetString(SI_STATS_NO_TITLE)
    end

    return "No Title"
end

function TL:OnItemDeselected(control, data)
    if not data or not data.titleInfo then
        return
    end

    zo_callLater(function()
        if not data or not data.titleInfo then
            return
        end

        data.name = TL:DataDisplayName(data.titleInfo, false)

        if control and control.nameControl then
            control.nameControl:SetText(data.name)
        end
    end, 0)
end

--------------------------------------------------
-- Title Updates
--------------------------------------------------
function TL:OnTitleUpdated()
    self:RestartRotationTimer()
    self:ScheduleSelectedDisplayRefresh(self.currentDropdown)
end

function TL:InitExtra()
    EVENT_MANAGER:RegisterForEvent(self.name .. "_TitleUpdate", EVENT_TITLE_UPDATE, function()
        TL:OnTitleUpdated()
    end)
    if REGISTER_FILTER_UNIT_TAG then
        EVENT_MANAGER:AddFilterForEvent(self.name .. "_TitleUpdate", EVENT_TITLE_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
    end
end

ME:RegisterFeature(TL)
