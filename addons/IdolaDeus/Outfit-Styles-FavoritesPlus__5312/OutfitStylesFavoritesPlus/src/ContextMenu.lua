local OSF = OutfitStylesFavoritesPlus

-- ContextMenu.lua
-- Injects favorite toggle, quick-add/toggle existing custom tags, and "+ New Tag..."
-- into the right-click menu for outfit style cells.

local MAX_INLINE_TAGS = 8

local function ShowAllTagsMenuForStyle(anchorControl, styleKey)
    ClearMenu()

    AddMenuItem(GetString(SI_OSFP_NEW_TAG_MENU), function()
        OSF:ShowCreateTagDialog({ styleKey = styleKey })
    end)

    for _, tagKey in ipairs(OSF:GetAllTags()) do
        local key = tagKey
        local display = OSF:GetTagDisplayName(key)
        local hasTag = OSF:HasTag(styleKey, key)
        local label = hasTag
            and zo_strformat(SI_OSFP_CONTEXT_TAG_ASSIGNED, display)
            or  zo_strformat(SI_OSFP_CONTEXT_TAG_UNASSIGNED, display)
        AddMenuItem(label, function()
            OSF:ToggleTagForStyle(styleKey, key)
        end)
    end

    ShowMenu(anchorControl)
end

function OSF:InitializeContextMenu()
    SecurePostHook(ZO_OutfitStylesPanel_Keyboard, "OnOutfitStyleEntryRightClick",
        function(panel, entryData)
            if panel ~= ZO_OUTFIT_STYLES_PANEL_KEYBOARD then return end
            local collectibleData = entryData and entryData.data
            if not collectibleData or collectibleData.isEmptyCell or collectibleData.clearAction then
                return
            end

            local styleKey = collectibleData:GetId()

            -- 1. Favorite / Unfavorite
            if OSF:IsFavorite(styleKey) then
                AddMenuItem(GetString(SI_OSFP_REMOVE_FAVORITE), function()
                    OSF:RemoveFavorite(styleKey)
                end)
            else
                AddMenuItem(GetString(SI_OSFP_ADD_FAVORITE), function()
                    OSF:AddFavorite(styleKey)
                end)
            end

            -- 2. Quick-add / toggle existing custom tags
            local allTags = OSF:GetAllTags()
            local inlineCount = math.min(#allTags, MAX_INLINE_TAGS)
            for i = 1, inlineCount do
                local key = allTags[i]
                local display = OSF:GetTagDisplayName(key)
                local hasTag = OSF:HasTag(styleKey, key)
                local label = hasTag
                    and zo_strformat(SI_OSFP_CONTEXT_TAG_ASSIGNED, display)
                    or  zo_strformat(SI_OSFP_CONTEXT_TAG_UNASSIGNED, display)
                AddMenuItem(label, function()
                    OSF:ToggleTagForStyle(styleKey, key)
                end)
            end

            if #allTags > MAX_INLINE_TAGS then
                AddMenuItem(GetString(SI_OSFP_MORE_TAGS_MENU), function()
                    zo_callLater(function()
                        ShowAllTagsMenuForStyle(panel.control, styleKey)
                    end, 10)
                end)
            end

            -- 3. Create new custom tag and immediately assign to this style
            AddMenuItem(GetString(SI_OSFP_NEW_TAG_MENU), function()
                OSF:ShowCreateTagDialog({ styleKey = styleKey })
            end)

            ShowMenu(panel.control)
        end
    )
end
