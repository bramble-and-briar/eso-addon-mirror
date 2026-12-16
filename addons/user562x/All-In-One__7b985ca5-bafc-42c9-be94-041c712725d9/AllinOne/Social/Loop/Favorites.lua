local ME = AllinOne
local Loop = ME.Loop

--------------------------------------------------
-- Favorites
--------------------------------------------------
function Loop:IsFavoriteKey(key)
    if not self.savedVars or key == nil or key == "" then
        return false
    end

    return self.savedVars.favorites[key] == true
end

function Loop:IsFavorite(item)
    return self:IsFavoriteKey(self:DataKey(item))
end

function Loop:SetFavorite(item, isFavorite)
    local key = self:DataKey(item)
    if not self.savedVars or key == nil or key == "" then
        return false
    end

    if isFavorite then
        self.savedVars.favorites[key] = true
    else
        self.savedVars.favorites[key] = nil
    end

    if self:GetFavoriteCount() == 0 then
        self.savedVars.enabled = false
    end

    self:RestartRotationTimer()
    return true
end

function Loop:ToggleFavorite(item)
    return self:SetFavorite(
        item,
        not self:IsFavorite(item)
    )
end

function Loop:GetFavoriteItems()
    local result = {}

    if not self.savedVars then
        return result
    end

    local entries = self:GetItems()

    for index = 1, #entries do
        local entry = entries[index]

        if self:IsFavoriteKey(self:ListKey(entry)) then
            result[#result + 1] = entry
        end
    end

    return result
end

function Loop:GetFavoriteCount()
    return #self:GetFavoriteItems()
end
