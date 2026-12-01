local ME = AllinOne
local TL = ME.TitleLoop
local Shared = TL.share

--------------------------------------------------
-- Favorites
--------------------------------------------------
function TL:IsFavorite(titleInfo)
    if not self.savedVars or not titleInfo then
        return false
    end

    local titleName = Shared.SafeTitleName(titleInfo)
    return titleName ~= ""
        and self.savedVars.favorites[titleName] == true
end

function TL:SetFavorite(titleInfo, isFavorite)
    if not self.savedVars or not titleInfo then
        return false
    end

    local titleName = Shared.SafeTitleName(titleInfo)
    if titleName == "" then
        return false
    end

    if isFavorite then
        self.savedVars.favorites[titleName] = true
    else
        self.savedVars.favorites[titleName] = nil
    end

    if self:GetFavoriteCount() == 0 then
        self.savedVars.enabled = false
    end

    self:RestartRotationTimer()
    return true
end

function TL:ToggleFavorite(titleInfo)
    return self:SetFavorite(
        titleInfo,
        not self:IsFavorite(titleInfo)
    )
end

function TL:GetSortedTitles()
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

    return Shared.IsTable(titles) and titles or {}
end

function TL:GetFavoriteTitles()
    local result = {}

    if not self.savedVars then
        return result
    end

    local titles = self:GetSortedTitles()

    for index = 1, #titles do
        local titleInfo = titles[index]

        if self:IsFavorite(titleInfo) then
            result[#result + 1] = titleInfo
        end
    end

    return result
end

function TL:GetFavoriteCount()
    return #self:GetFavoriteTitles()
end

function TL:GetCurrentTitleName(favoriteTitles)
    if type(GetCurrentTitleIndex) ~= "function" then
        return nil
    end

    local currentTitleIndex = GetCurrentTitleIndex()
    if currentTitleIndex == nil then
        return nil
    end

    local titles = favoriteTitles or self:GetSortedTitles()

    for index = 1, #titles do
        local titleInfo = titles[index]

        if titleInfo.index == currentTitleIndex then
            return Shared.SafeTitleName(titleInfo)
        end
    end

    if favoriteTitles then
        titles = self:GetSortedTitles()

        for index = 1, #titles do
            local titleInfo = titles[index]

            if titleInfo.index == currentTitleIndex then
                return Shared.SafeTitleName(titleInfo)
            end
        end
    end

    return nil
end

function TL:ChooseCycleTitle(favoriteTitles)
    local currentName = self:GetCurrentTitleName(favoriteTitles)

    if not currentName then
        return favoriteTitles[1]
    end

    for index = 1, #favoriteTitles do
        if Shared.SafeTitleName(favoriteTitles[index]) == currentName then
            local nextIndex = index + 1

            if nextIndex > #favoriteTitles then
                nextIndex = 1
            end

            return favoriteTitles[nextIndex]
        end
    end

    return favoriteTitles[1]
end

function TL:ChooseRandomTitle(favoriteTitles)
    local currentName = self:GetCurrentTitleName(favoriteTitles)
    local candidates = {}

    for index = 1, #favoriteTitles do
        local titleInfo = favoriteTitles[index]

        if Shared.SafeTitleName(titleInfo) ~= currentName then
            candidates[#candidates + 1] = titleInfo
        end
    end

    if #candidates == 0 then
        return nil
    end

    return candidates[math.random(1, #candidates)]
end
