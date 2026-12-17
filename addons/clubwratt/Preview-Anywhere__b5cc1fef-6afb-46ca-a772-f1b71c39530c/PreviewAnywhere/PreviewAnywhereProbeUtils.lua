-- PreviewAnywhereProbeUtils.lua: pure helpers the preview actions share: which links preview, the current scene.
local PA = PreviewAnywhere

local ProbeUtils = {}

---GetLinkType returns the LinkType enum (LINK_TYPE_ITEM == 1 on console), NOT the "item" string
---that ZO_LinkHandler_ParseLink / ZO_ExtractLinksFromText use (ITEM_LINK_TYPE). Comparing the two
---silently rejected every chat link through 0.2.8; match the link text itself instead.
---@param link string|nil
---@return boolean
function ProbeUtils.IsItemLink(link)
    if type(link) ~= "string" or link == "" then
        return false
    end
    if string.find(link, "^|H%d+:item:") then
        return true
    end
    local linkTypeItem = rawget(_G, "LINK_TYPE_ITEM")
    if linkTypeItem ~= nil then
        local ok, linkType = pcall(GetLinkType, link)
        return ok and linkType == linkTypeItem
    end
    return false
end

local function EngineCanPreview(link)
    local ok, can = pcall(CanItemLinkBePreviewed, link)
    return ok and can == true
end

---The link the engine should render for an item link: the link itself when previewable, else for
---recipes / furnishing plans the crafted result (what the plan makes), else nil.
---@param link string|nil
---@return string|nil previewLink
---@return boolean viaRecipe
function ProbeUtils.ResolvePreviewLink(link)
    if not ProbeUtils.IsItemLink(link) then
        return nil, false
    end
    if EngineCanPreview(link) then
        return link, false
    end
    local okType, itemType = pcall(GetItemLinkItemType, link)
    if okType and itemType == ITEMTYPE_RECIPE then
        local okResult, result = pcall(GetItemLinkRecipeResultItemLink, link, LINK_STYLE_DEFAULT)
        if okResult and ProbeUtils.IsItemLink(result) and EngineCanPreview(result) then
            return result, true
        end
    end
    return nil, false
end

---Whether the preview system can render this link, directly or through its recipe result.
---@param link string|nil
---@return boolean
function ProbeUtils.CanPreviewLink(link)
    return ProbeUtils.ResolvePreviewLink(link) ~= nil
end

---@return string
function ProbeUtils.CurrentSceneName()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    return scene and scene:GetName() or "nil"
end

PA.ProbeUtils = ProbeUtils
