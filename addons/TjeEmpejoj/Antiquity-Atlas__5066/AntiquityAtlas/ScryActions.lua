local A = AntiquityAtlas

function A.CanScryPart(part)
    if not part then return false, A.L("Выберите зацепку") end
    local result = CanScryForAntiquity(part.id)
    if result == ANTIQUITY_SCRYING_RESULT_SUCCESS then return true end
    return false, GetString("SI_ANTIQUITYSCRYINGRESULT", result)
end

function A.ScryPart(part)
    -- Requirements may have changed since the menu opened.
    local allowed, reason = A.CanScryPart(part)
    if not allowed then d(reason); return end
    A.HideRewardTooltip()
    SCENE_MANAGER:HideTopLevel(A.window)
    ScryForAntiquity(part.id)
end

function A.OpenPartActions(part, owner)
    if not part then return end
    A.HideRewardTooltip()
    ClearMenu()
    local allowed = A.CanScryPart(part)
    local caption = GetString(SI_ANTIQUITY_SCRY)
    if not allowed then caption = "|c888888" .. caption .. "|r" end
    AddMenuItem(caption, function() A.ScryPart(part) end)
    AddMenuItem(A.L("Карта раскопок"), function()
        A.OpenPartMap(part, false, owner)
    end)
    ShowMenu(owner)
end
