local OSF = OutfitStylesFavoritesPlus

-- Highlight.lua
-- 1. Renders a gold-star badge on favorited style cells when "Show Favorites" is OFF.
-- 2. Renders a cyan border + checkmark overlay on selected cells in Batch Edit mode.
-- 3. Appends favorite / custom tag info (and batch-mode hint) to the style's ItemTooltip.

local FAVORITE_ICON = "EsoUI/Art/Collections/Favorite_StarOnly.dds"
local CHECK_ICON    = "EsoUI/Art/Buttons/checkbox_checked.dds"
local BADGE_SIZE    = 24
local BADGE_INSET_X = 3
local BADGE_INSET_Y = 3
local CHECK_SIZE    = 20

local function GetOrCreateFavoriteBadge(control)
    if control.osfpFavoriteBadge then
        return control.osfpFavoriteBadge
    end

    local badge = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
    badge:SetDimensions(BADGE_SIZE, BADGE_SIZE)
    badge:SetTexture(FAVORITE_ICON)
    badge:SetDrawLayer(DL_OVERLAY)
    badge:SetMouseEnabled(false)
    badge:SetAnchor(TOPRIGHT, control, TOPRIGHT, -BADGE_INSET_X, BADGE_INSET_Y)
    badge:SetHidden(true)

    control.osfpFavoriteBadge = badge
    return badge
end

local function GetOrCreateSelectionOverlay(control)
    if control.osfpSelectionOverlay then
        return control.osfpSelectionOverlay
    end

    local overlay = WINDOW_MANAGER:CreateControl(nil, control, CT_BACKDROP)
    overlay:SetAnchorFill(control)
    overlay:SetCenterColor(0.15, 0.75, 1.0, 0.22)
    overlay:SetEdgeColor(0.25, 0.90, 1.0, 0.95)
    overlay:SetEdgeTexture("", 2, 2, 2)
    overlay:SetDrawLayer(DL_OVERLAY)
    overlay:SetMouseEnabled(false)
    overlay:SetHidden(true)

    local check = WINDOW_MANAGER:CreateControl(nil, overlay, CT_TEXTURE)
    check:SetDimensions(CHECK_SIZE, CHECK_SIZE)
    check:SetTexture(CHECK_ICON)
    check:SetDrawLayer(DL_OVERLAY)
    check:SetMouseEnabled(false)
    check:SetAnchor(BOTTOMRIGHT, overlay, BOTTOMRIGHT, -2, -2)

    control.osfpSelectionOverlay = overlay
    return overlay
end

function OSF:RefreshFavoriteBadge(control, data)
    local badge = GetOrCreateFavoriteBadge(control)

    if OSF.showFavorites or not data or data.isEmptyCell or data.clearAction then
        badge:SetHidden(true)
        return
    end

    badge:SetHidden(not OSF:IsFavorite(data:GetId()))
end

local function GetOrCreateBatchClickCatcher(control)
    if control.osfpBatchClickCatcher then
        return control.osfpBatchClickCatcher
    end

    -- Transparent click-capturing overlay active ONLY during Batch Edit mode.
    -- Because it is completely hidden when batchMode is off, ESO's native
    -- OnMouseUp / OnMouseDoubleClick callstack stays 100% untainted and secure,
    -- and it cleanly overrides single-click addons (e.g. VotansImprovedOutfit)
    -- while batch editing.
    local catcher = WINDOW_MANAGER:CreateControl(nil, control, CT_CONTROL)
    catcher:SetAnchorFill(control)
    catcher:SetDrawLayer(DL_OVERLAY)
    catcher:SetDrawLevel(50)
    catcher:SetMouseEnabled(true)
    catcher:SetHidden(true)

    catcher:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside or not OSF.batchMode then return end
        local dataEntry = control.dataEntry
        local collectibleData = dataEntry and dataEntry.data
        if not collectibleData or collectibleData.isEmptyCell or collectibleData.clearAction then
            return
        end

        if button == MOUSE_BUTTON_INDEX_LEFT then
            OSF:ToggleBatchSelection(collectibleData:GetId(), control)
            PlaySound(SOUNDS.DEFAULT_CLICK)
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            ZO_OUTFIT_STYLES_PANEL_KEYBOARD:OnOutfitStyleEntryRightClick(dataEntry)
        end
    end)

    catcher:SetHandler("OnMouseEnter", function()
        ZO_OUTFIT_STYLES_PANEL_KEYBOARD:OnOutfitStyleEntryMouseEnter(control)
    end)

    catcher:SetHandler("OnMouseExit", function()
        ZO_OUTFIT_STYLES_PANEL_KEYBOARD:OnOutfitStyleEntryMouseExit(control)
    end)

    control.osfpBatchClickCatcher = catcher
    return catcher
end

function OSF:RefreshSelectionOverlay(control, data)
    local overlay = GetOrCreateSelectionOverlay(control)
    local catcher = GetOrCreateBatchClickCatcher(control)

    if not OSF.batchMode or not data or data.isEmptyCell or data.clearAction then
        overlay:SetHidden(true)
        catcher:SetHidden(true)
        return
    end

    catcher:SetHidden(false)
    overlay:SetHidden(not OSF:IsStyleSelected(data:GetId()))
end

function OSF:InitializeHighlight()
    SecurePostHook(ZO_OutfitStylesPanel_Keyboard, "RefreshGridEntryMultiIcon",
        function(panel, control, data)
            if panel ~= ZO_OUTFIT_STYLES_PANEL_KEYBOARD then return end
            OSF:RefreshFavoriteBadge(control, data)
            OSF:RefreshSelectionOverlay(control, data)
        end
    )

    -- Append favorite tags & batch-mode hint to the hover tooltip.
    SecurePostHook(ZO_OutfitStylesPanel_Keyboard, "OnOutfitStyleEntryMouseEnter",
        function(panel, control)
            if panel ~= ZO_OUTFIT_STYLES_PANEL_KEYBOARD then return end
            local collectibleData = control and control.dataEntry and control.dataEntry.data
            if not collectibleData or collectibleData.isEmptyCell or collectibleData.clearAction then
                return
            end

            local styleKey = collectibleData:GetId()
            local isFav = OSF:IsFavorite(styleKey)
            local tags = OSF:GetTagsForStyle(styleKey)

            if isFav or #tags > 0 or OSF.batchMode then
                ZO_Tooltip_AddDivider(ItemTooltip)
                if #tags > 0 then
                    local displayTags = {}
                    for i = 1, #tags do
                        displayTags[i] = OSF:GetTagDisplayName(tags[i])
                    end
                    local tagStr = table.concat(displayTags, ", ")
                    ItemTooltip:AddLine(zo_strformat(SI_OSFP_TOOLTIP_TAGS, tagStr), "ZoFontGameSmall", 1, 0.85, 0.35)
                elseif isFav then
                    ItemTooltip:AddLine(GetString(SI_OSFP_TOOLTIP_FAVORITE_UNTAGGED), "ZoFontGameSmall", 1, 0.85, 0.35)
                end

                if OSF.batchMode then
                    ItemTooltip:AddLine(GetString(SI_OSFP_TOOLTIP_BATCH_HINT), "ZoFontGameSmall", 0.35, 0.90, 1.0)
                end
            end
        end
    )
end
