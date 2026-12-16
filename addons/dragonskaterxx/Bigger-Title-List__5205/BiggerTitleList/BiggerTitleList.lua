local ADDON_NAME = "BiggerTitleList"

-- Change these if you want it bigger or smaller, then type /reloadui in game.
local LIST_HEIGHT = 350       -- game default is 250, so this is 40% taller
local BAR_WIDTH = 23          -- game default is 16
local ARROW_HEIGHT = 19       -- game default is 16
local MIN_THUMB_HEIGHT = 48   -- keeps the draggable block from getting tiny with many titles

local DEFAULT_ARROW_HEIGHT = 16
local DEFAULT_THUMB_HEIGHT = 32
local TRACK_TEXTURE = "EsoUI/Art/Miscellaneous/scrollbox_track.dds"
local THUMB_TEXTURE = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
local THUMB_DISABLED_TEXTURE = "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds"

-- Stands in for the game's fade animation so the bar stays solid white.
local NO_FADE = { Stop = function() end, PlayFromStart = function() end }

-- Resizes the scroll bar of the game's dropdown list.
local function SetBarSize(scrollList, width, arrowHeight, thumbHeight, trackTexture)
    local contents = scrollList:GetNamedChild("Contents")
    local bar = scrollList:GetNamedChild("ScrollBar")

    contents:ClearAnchors()
    contents:SetAnchor(TOPLEFT, scrollList, TOPLEFT, 0, 0)
    contents:SetAnchor(BOTTOMRIGHT, scrollList, BOTTOMRIGHT, -width, 0)

    bar:ClearAnchors()
    bar:SetAnchor(TOPLEFT, contents, TOPRIGHT, 0, arrowHeight)
    bar:SetAnchor(BOTTOMLEFT, contents, BOTTOMRIGHT, 0, -arrowHeight)
    bar:SetWidth(width)
    -- An empty texture leaves the strip behind the bar see-through.
    bar:SetBackgroundTopTexture(trackTexture, 0, 0, 1, 1)
    bar:SetBackgroundMiddleTexture(trackTexture, 0, 0, 1, 1)
    bar:SetBackgroundBottomTexture(trackTexture, 0, 0, 1, 1)
    bar:SetThumbTexture(THUMB_TEXTURE, THUMB_DISABLED_TEXTURE, THUMB_TEXTURE, width, thumbHeight, 0, 0, 1, 1)
    bar:GetNamedChild("Up"):SetDimensions(width, arrowHeight)
    bar:GetNamedChild("Down"):SetDimensions(width, arrowHeight)
end

-- Runs after the game sizes the draggable block, so we can enforce a minimum.
local function OnBarVisibility(scrollList, hidden)
    local bar = scrollList:GetNamedChild("ScrollBar")
    bar:SetHidden(hidden)
    if not hidden and bar:GetThumbTextureControl():GetHeight() < MIN_THUMB_HEIGHT then
        bar:SetThumbTextureHeight(MIN_THUMB_HEIGHT)
    end
end

local function SetUp()
    local titleDropdown = STATS.titleDropdownRow.dropdown
    local list = ZO_COMBO_BOX_DROPDOWN_KEYBOARD
    local scrollList = list.scrollControl
    local bar = scrollList:GetNamedChild("ScrollBar")
    local gameFade = bar.timeline
    local isEnlarged = false
    local isDraggingBar = false

    titleDropdown:SetHeight(LIST_HEIGHT)

    -- Every dropdown in the game shares this list, so resize it for titles
    -- and put it back to normal for everything else.
    ZO_PreHook(list, "Show", function(_, comboBox)
        isDraggingBar = false
        if comboBox == titleDropdown then
            isEnlarged = true
            SetBarSize(scrollList, BAR_WIDTH, ARROW_HEIGHT, MIN_THUMB_HEIGHT, "")
            ZO_ScrollList_SetScrollBarVisibilityCallback(scrollList, OnBarVisibility)
            gameFade:Stop()
            bar.timeline = NO_FADE
        elseif isEnlarged then
            isEnlarged = false
            SetBarSize(scrollList, ZO_SCROLL_BAR_WIDTH, DEFAULT_ARROW_HEIGHT, DEFAULT_THUMB_HEIGHT, TRACK_TEXTURE)
            ZO_ScrollList_SetScrollBarVisibilityCallback(scrollList, nil)
            bar.timeline = gameFade
            ZO_VerticalScrollbarBase_OnMouseExit(bar) -- lets the game fade it again
        end
    end)

    -- After the list is built: show the bar at full brightness, and widen the
    -- list so the wider bar doesn't cut off long titles.
    ZO_PostHook(list, "Show", function(_, comboBox)
        if comboBox == titleDropdown then
            bar:SetAlpha(1)
            list.control:SetWidth(list.control:GetWidth() + BAR_WIDTH - ZO_SCROLL_BAR_WIDTH)
        end
    end)

    -- Letting go of the mouse outside the list normally closes it. Ignore that
    -- release if the click started on the scroll bar.
    ZO_PreHookHandler(bar, "OnMouseDown", function()
        isDraggingBar = isEnlarged
    end)

    ZO_PreHook(titleDropdown, "OnGlobalMouseUp", function(_, _, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and isDraggingBar then
            isDraggingBar = false
            return true
        end
    end)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- The title dropdown is only created the first time the character screen
    -- opens, so set up then and stop listening.
    local function OnStatsStateChange(_, newState)
        if newState == SCENE_SHOWING and STATS.titleDropdownRow then
            STATS_SCENE:UnregisterCallback("StateChange", OnStatsStateChange)
            SetUp()
        end
    end
    STATS_SCENE:RegisterCallback("StateChange", OnStatsStateChange)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
