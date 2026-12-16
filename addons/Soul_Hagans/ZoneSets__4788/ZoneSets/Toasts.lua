local ZS = ZoneSets

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local zo_strformat = zo_strformat
local string_format = string.format
local table_insert = table.insert
local table_remove = table.remove
local math_min = math.min

local TOAST_HIDE_TIMER = "ZS_Toast_Hide_Timer"
local GROUP_TOAST_HIDE_TIMER = "ZS_GroupToast_Hide_Timer"
local GROUP_LOOT_BUFFER_TIMER = "ZS_Group_Loot_Buffer"

ZS.ToastQueue = {}
ZS.IsToastActive = false
ZS.GroupToastQueue = {}
ZS.IsGroupToastActive = false
ZS.PendingGroupToasts = {}

local toastWin, toastIcon, toastTitle, toastProgress
local groupToastWin, gToastIcon, gToastTitle, gToastProgress

local function CreateToastFrame(name, defaultY, edgeR, edgeG, edgeB, subR, subG, subB, onMoveStop)
    local win = WM:CreateTopLevelWindow(name)
    win:SetDimensions(430, 60)
    win:SetAnchor(TOP, GuiRoot, TOP, 0, defaultY)
    win:SetHidden(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.02, 0.02, 0.03, 0.95)
    bg:SetEdgeColor(edgeR, edgeG, edgeB, 0.95)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local iconFrame = WM:CreateControl("$(parent)IconBg", win, CT_BACKDROP)
    iconFrame:SetDimensions(46, 46)
    iconFrame:SetAnchor(LEFT, win, LEFT, 8, 0)
    iconFrame:SetCenterColor(0.05, 0.05, 0.07, 1)
    iconFrame:SetEdgeColor(edgeR, edgeG, edgeB, 0.65)
    iconFrame:SetEdgeTexture("", 1, 1, 1, 0)

    local icon = WM:CreateControl("$(parent)Icon", iconFrame, CT_TEXTURE)
    icon:SetDimensions(42, 42)
    icon:SetAnchor(CENTER, iconFrame, CENTER, 0, 0)
    icon:SetTexture("/esoui/art/icons/icon_missing.dds")

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetFont("ZoFontWinH4")
    title:SetAnchor(TOPLEFT, iconFrame, TOPRIGHT, 10, 2)
    title:SetAnchor(TOPRIGHT, win, TOPRIGHT, -10, 2)
    title:SetColor(0.95, 0.95, 0.97, 1)
    title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local progress = WM:CreateControl("$(parent)Progress", win, CT_LABEL)
    progress:SetFont("ZoFontGameSmall")
    progress:SetAnchor(BOTTOMLEFT, iconFrame, BOTTOMRIGHT, 10, -2)
    progress:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -10, -2)
    progress:SetColor(subR, subG, subB, 1)
    progress:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    win:SetHandler("OnMoveStop", onMoveStop)

    return win, icon, title, progress
end

function ZS.ApplyToastPositions()
    if toastWin then
        toastWin:ClearAnchors()
        if ZS.SavedVars.toastLeft and ZS.SavedVars.toastTop then
            toastWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZS.SavedVars.toastLeft, ZS.SavedVars.toastTop)
        else
            toastWin:SetAnchor(TOP, GuiRoot, TOP, 0, 150)
        end
    end

    if groupToastWin then
        groupToastWin:ClearAnchors()
        if ZS.SavedVars.groupToastLeft and ZS.SavedVars.groupToastTop then
            groupToastWin:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZS.SavedVars.groupToastLeft, ZS.SavedVars.groupToastTop)
        else
            groupToastWin:SetAnchor(TOP, GuiRoot, TOP, 0, 220)
        end
    end
end

function ZS.InitToasts()
    toastWin, toastIcon, toastTitle, toastProgress = CreateToastFrame(
        "ZoneSets_Toast",
        150,
        0.85, 0.68, 0.22,
        0.92, 0.76, 0.30,
        function(self)
            ZS.SavedVars.toastLeft = self:GetLeft()
            ZS.SavedVars.toastTop = self:GetTop()
        end
    )

    groupToastWin, gToastIcon, gToastTitle, gToastProgress = CreateToastFrame(
        "ZoneSets_GroupToast",
        220,
        0.25, 0.78, 0.95,
        0.40, 0.88, 1.00,
        function(self)
            ZS.SavedVars.groupToastLeft = self:GetLeft()
            ZS.SavedVars.groupToastTop = self:GetTop()
        end
    )

    ZS.ApplyToastPositions()
end

-- --- 1. ЗОЛОТОЙ ТОСТ (СВОЙ ЛУТ) ---
function ZS:IsTestToastVisible()
    return toastWin ~= nil and not toastWin:IsHidden() and not self.IsToastActive
end

function ZS:ShowTestToast()
    EM:UnregisterForUpdate(TOAST_HIDE_TIMER)
    self.IsToastActive = false
    toastIcon:SetTexture("/esoui/art/icons/icon_missing.dds")
    toastTitle:SetText(GetString(ZONESETS_TEST_TITLE))
    toastProgress:SetText(GetString(ZONESETS_DRAG_ME))
    toastWin:SetHidden(false)
end

function ZS:HideTestToast()
    EM:UnregisterForUpdate(TOAST_HIDE_TIMER)
    self.IsToastActive = false
    toastWin:SetHidden(true)
end

function ZS:ProcessToastQueue()
    if self.IsToastActive then return end
    if not self.ToastQueue or #self.ToastQueue == 0 then
        toastWin:SetHidden(true)
        return
    end

    self.IsToastActive = true
    local item = table_remove(self.ToastQueue, 1)

    toastIcon:SetTexture(item.icon or "/esoui/art/icons/icon_missing.dds")
    toastTitle:SetText(item.name or "")

    if item.total and item.total > 0 then
        toastProgress:SetText(string_format(GetString(ZONESETS_TOAST_PROGRESS_FORMAT), item.setName, item.done, item.total))
    else
        toastProgress:SetText(GetString(ZONESETS_ADDED_TO_COLL))
    end

    toastWin:SetHidden(false)

    local duration = (#self.ToastQueue > 0) and 2200 or (self.SavedVars.toastDuration or 4000)

    EM:UnregisterForUpdate(TOAST_HIDE_TIMER)
    EM:RegisterForUpdate(TOAST_HIDE_TIMER, duration, function()
        EM:UnregisterForUpdate(TOAST_HIDE_TIMER)
        ZS.IsToastActive = false
        ZS:ProcessToastQueue()
    end)
end

function ZS:ShowToastNotificationForItem(itemLink, setId)
    if self.SavedVars.showToast == false or not itemLink then return end

    local _, setName = GetItemLinkSetInfo(itemLink)
    local icon = GetItemLinkIcon(itemLink) or "/esoui/art/icons/icon_missing.dds"
    local pieceName = zo_strformat("<<1>>", GetItemLinkName(itemLink))

    local done, total = 0, 0
    if setId and setId > 0 then
        local itemSetData = ITEM_SET_COLLECTIONS_DATA_MANAGER:GetItemSetCollectionData(setId)
        if itemSetData then
            done = itemSetData:GetNumUnlockedPieces()
            total = itemSetData:GetNumPieces()
            done = math_min(done + 1, total)
        end
    end

    table_insert(self.ToastQueue, {
        icon = icon,
        name = pieceName,
        setName = zo_strformat("<<1>>", setName or ""),
        done = done,
        total = total,
    })

    self:ProcessToastQueue()
end

-- --- 2. СИНИЙ ТОСТ (ЛУТ ГРУППЫ) ---
function ZS:IsTestGroupToastVisible()
    return groupToastWin ~= nil and not groupToastWin:IsHidden() and not self.IsGroupToastActive
end

function ZS:ShowTestGroupToast()
    EM:UnregisterForUpdate(GROUP_TOAST_HIDE_TIMER)
    self.IsGroupToastActive = false
    gToastIcon:SetTexture("/esoui/art/icons/icon_missing.dds")
    gToastTitle:SetText(GetString(ZONESETS_TEST_TITLE))
    gToastProgress:SetText(GetString(ZONESETS_DRAG_ME))
    groupToastWin:SetHidden(false)
end

function ZS:HideTestGroupToast()
    EM:UnregisterForUpdate(GROUP_TOAST_HIDE_TIMER)
    self.IsGroupToastActive = false
    groupToastWin:SetHidden(true)
end

function ZS:ProcessGroupToastQueue()
    if self.IsGroupToastActive then return end
    if not self.GroupToastQueue or #self.GroupToastQueue == 0 then
        groupToastWin:SetHidden(true)
        return
    end

    self.IsGroupToastActive = true
    local item = table_remove(self.GroupToastQueue, 1)

    gToastIcon:SetTexture(item.icon or "/esoui/art/icons/icon_missing.dds")
    gToastTitle:SetText(item.name or "")
    gToastProgress:SetText(item.subtitle or GetString(ZONESETS_NEEDED_IN_COLL))

    groupToastWin:SetHidden(false)

    local queueLen = #self.GroupToastQueue
    local duration
    if queueLen > 3 then
        duration = 1000
    elseif queueLen > 0 then
        duration = 1500
    else
        duration = self.SavedVars.toastDuration or 4000
    end

    EM:UnregisterForUpdate(GROUP_TOAST_HIDE_TIMER)
    EM:RegisterForUpdate(GROUP_TOAST_HIDE_TIMER, duration, function()
        EM:UnregisterForUpdate(GROUP_TOAST_HIDE_TIMER)
        ZS.IsGroupToastActive = false
        ZS:ProcessGroupToastQueue()
    end)
end

function ZS:FlushGroupToastBuffer()
    if not self.PendingGroupToasts or #self.PendingGroupToasts == 0 then return end

    local totalPending = #self.PendingGroupToasts
    local neededText = GetString(ZONESETS_NEEDED_IN_COLL)

    if totalPending <= 4 then
        for _, item in ipairs(self.PendingGroupToasts) do
            table_insert(self.GroupToastQueue, {
                icon = item.icon,
                name = string_format("|c00FFFF%s|r: %s", item.player, item.name),
                subtitle = string_format("|cFFD700%s|r  |c00FFFF• %s|r", item.setName, neededText),
            })
        end
    else
        local playersMap = {}
        local playersOrder = {}

        for _, item in ipairs(self.PendingGroupToasts) do
            if not playersMap[item.player] then
                playersMap[item.player] = { count = 0, lastIcon = item.icon }
                table_insert(playersOrder, item.player)
            end
            playersMap[item.player].count = playersMap[item.player].count + 1
        end

        local countFmt = GetString(ZONESETS_GROUP_LOOTED_COUNT)
        for _, pName in ipairs(playersOrder) do
            local pData = playersMap[pName]
            table_insert(self.GroupToastQueue, {
                icon = pData.lastIcon,
                name = string_format("|c00FFFF%s|r", pName),
                subtitle = string_format("|c00FFFF%s|r", string_format(countFmt, pData.count)),
            })
        end
    end

    self.PendingGroupToasts = {}
    self:ProcessGroupToastQueue()
end

function ZS:QueueGroupLootToast(player, itemName, setName, icon)
    if not self.SavedVars.groupToast then return end

    table_insert(self.PendingGroupToasts, {
        player = player,
        name = itemName,
        setName = setName,
        icon = icon,
    })

    EM:UnregisterForUpdate(GROUP_LOOT_BUFFER_TIMER)
    EM:RegisterForUpdate(GROUP_LOOT_BUFFER_TIMER, 350, function()
        EM:UnregisterForUpdate(GROUP_LOOT_BUFFER_TIMER)
        ZS:FlushGroupToastBuffer()
    end)
end