NecroCat = NecroCat or {}
local NC = NecroCat

local WM = WINDOW_MANAGER
local string_find = string.find
local string_format = string.format
local string_match = string.match
local string_gsub = string.gsub
local table_sort = table.sort
local table_insert = table.insert

local STAR_TEXTURE = "EsoUI/Art/Campaign/overview_indexIcon_bonus_up.dds"
local CENTER_TEXTURE = "/esoui/art/tooltips/ui-tooltipcenter.dds"

local ROW_HEIGHT = 54
local ROW_STEP = 58
local WIN_WIDTH = 760
local SCROLL_WIDTH = 700

local win
local tabAllBtn
local tabFavBtn
local scroll
local scrollChild
local searchBox
local searchPlaceholder
local mineOnlyCheck
local targetBox
local targetPlaceholder
local emptyLabel
local countLabel

local pinFavBtn
local renameOverlay
local renameEditBox
local renameTargetData

local linkOverlay
local linkInputBox
local linkInputPlaceholder
local linkOwnerBox
local linkOwnerPlaceholder
local linkFavCheck
local linkAddToFav = false

local rowPool = {}
local flatHouseList = {}
local activeTab = "all"
local mineOnly = false

local function TrimString(str)
    return string_match(str or "", "^%s*(.-)%s*$")
end

local function ApplyTexturedBackdrop(bg, centerColor, edgeColor)
    bg:SetCenterTexture(CENTER_TEXTURE)
    bg:SetEdgeTexture("", 2, 2, 2, 0)
    bg:SetPixelRoundingEnabled(true)
    bg:SetCenterColor(unpack(centerColor))
    bg:SetEdgeColor(unpack(edgeColor))
end

local function CreateSimpleButton(name, parent, width, height, text, onClick, customColors)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)

    local defCenter = (customColors and customColors.bg) or { 0.14, 0.16, 0.22, 0.98 }
    local defEdge   = (customColors and customColors.edge) or { 0.42, 0.48, 0.58, 1 }

    ApplyTexturedBackdrop(bg, defCenter, defEdge)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetText(text or "")

    btn.bg = bg
    btn.label = label
    btn.defaultCenter = defCenter
    btn.defaultEdge = defEdge

    btn:SetHandler("OnMouseEnter", function(self)
        if not self.isDisabled then
            self.bg:SetCenterColor(self.defaultCenter[1] + 0.08, self.defaultCenter[2] + 0.09, self.defaultCenter[3] + 0.1, 1)
            self.bg:SetEdgeColor(0.45, 0.95, 1, 1)
        end
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    btn:SetHandler("OnClicked", function(self)
        if not self.isDisabled and onClick then
            onClick(self)
        end
    end)

    return btn
end

local function SetButtonDisabled(btn, disabled)
    btn.isDisabled = disabled
    btn:SetMouseEnabled(not disabled)
    btn:SetAlpha(disabled and 0.35 or 1)
end

local function ResetDeleteButton(row)
    row.isConfirmingDelete = false
    row.delBtn.label:SetText("X")
    row.delBtn.defaultCenter = { 0.32, 0.11, 0.12, 0.98 }
    row.delBtn.defaultEdge = { 0.78, 0.25, 0.25, 1 }
    row.delBtn.bg:SetCenterColor(unpack(row.delBtn.defaultCenter))
    row.delBtn.bg:SetEdgeColor(unpack(row.delBtn.defaultEdge))
end

local function FindFavoriteEntryIndex(houseId, realOwner)
    local myAcc = GetDisplayName()
    local myList = NC.savedVars and NC.savedVars.playerHouses and NC.savedVars.playerHouses[myAcc]
    if not myList then return nil end

    for i, hData in ipairs(myList) do
        local entryOwner = hData.owner or myAcc
        if hData.houseId == houseId and entryOwner == realOwner then
            if realOwner == myAcc then
                if hData.isFavorite then
                    return i
                end
            else
                return i
            end
        end
    end
    return nil
end

local function SetHouseFavoriteFlag(accName, houseId, realOwner, isFav)
    local list = NC.savedVars and NC.savedVars.playerHouses and NC.savedVars.playerHouses[accName]
    if not list then return end
    for _, hData in ipairs(list) do
        local entryOwner = hData.owner or accName
        if hData.houseId == houseId and entryOwner == realOwner then
            hData.isFavorite = isFav and true or nil
        end
    end
end

local function ToggleFavoriteForRow(data)
    if not data then return end
    local myAcc = GetDisplayName()

    if data.listOwner == myAcc and data.targetOwner == myAcc then
        local myList = NC.savedVars and NC.savedVars.playerHouses and NC.savedVars.playerHouses[myAcc]
        if myList and myList[data.indexInList] then
            myList[data.indexInList].isFavorite = not myList[data.indexInList].isFavorite
        end
    elseif data.listOwner == myAcc and data.targetOwner ~= myAcc then
        NC.RemoveHouseFromPlayer(myAcc, data.indexInList)
    else
        local favIdx = FindFavoriteEntryIndex(data.houseId, data.targetOwner)
        if favIdx then
            NC.RemoveHouseFromPlayer(myAcc, favIdx)
        else
            NC.AddHouseToPlayer(myAcc, data.houseId, data.name, nil, data.targetOwner)
            SetHouseFavoriteFlag(myAcc, data.houseId, data.targetOwner, true)
        end
    end

    NC.RefreshHousesUI()
end

local function UpdateStarAppearance(row, isFav)
    if isFav then
        row.starTex:SetColor(1, 0.85, 0.15, 1)
        row.favBtn.defaultCenter = { 0.26, 0.21, 0.08, 0.98 }
        row.favBtn.defaultEdge = { 0.95, 0.78, 0.2, 1 }
    else
        row.starTex:SetColor(0.5, 0.52, 0.58, 0.6)
        row.favBtn.defaultCenter = { 0.14, 0.16, 0.22, 0.98 }
        row.favBtn.defaultEdge = { 0.4, 0.44, 0.52, 1 }
    end
    row.favBtn.bg:SetCenterColor(unpack(row.favBtn.defaultCenter))
    row.favBtn.bg:SetEdgeColor(unpack(row.favBtn.defaultEdge))
end

local function MoveHouseInList(listOwner, index, direction)
    if not NC.savedVars or not NC.savedVars.playerHouses then return end
    local list = NC.savedVars.playerHouses[listOwner]
    if not list then return end

    local newIndex = index + direction
    if newIndex < 1 or newIndex > #list then return end

    list[index], list[newIndex] = list[newIndex], list[index]
    NC.RefreshHousesUI()
end

local function CloseRenameDialog()
    if not renameOverlay then return end
    renameEditBox:LoseFocus()
    renameOverlay:SetHidden(true)
    renameTargetData = nil
end

local function CloseLinkDialog()
    if not linkOverlay then return end
    linkInputBox:LoseFocus()
    linkOwnerBox:LoseFocus()
    linkOverlay:SetHidden(true)
end

local function OpenRenameDialog(data)
    if not renameOverlay or not data then return end
    CloseLinkDialog()
    renameTargetData = data
    renameEditBox:SetText(data.name or "")
    renameOverlay:SetHidden(false)
    renameEditBox:TakeFocus()
    renameEditBox:SelectAll()
end

local function SaveRenameDialog()
    if not renameTargetData then
        CloseRenameDialog()
        return
    end
    local newName = TrimString(renameEditBox:GetText())
    if newName ~= "" and NC.savedVars and NC.savedVars.playerHouses then
        local list = NC.savedVars.playerHouses[renameTargetData.listOwner]
        if list and list[renameTargetData.indexInList] then
            list[renameTargetData.indexInList].name = newName
        end
    end
    CloseRenameDialog()
    NC.RefreshHousesUI()
end

local function UpdatePinFavButton()
    if not pinFavBtn or not targetBox then return end
    local hasTarget = (TrimString(targetBox:GetText()) ~= "")
    if hasTarget then
        pinFavBtn.label:SetText(GetString(SI_NC_HOUSES_BTN_PIN_TARGET))
        pinFavBtn.defaultCenter = { 0.13, 0.24, 0.34, 0.98 }
        pinFavBtn.defaultEdge = { 0.4, 0.8, 1, 1 }
    else
        pinFavBtn.label:SetText(GetString(SI_NC_HOUSES_BTN_PIN_FAV))
        pinFavBtn.defaultCenter = { 0.26, 0.21, 0.08, 0.98 }
        pinFavBtn.defaultEdge = { 0.95, 0.78, 0.2, 1 }
    end
    pinFavBtn.bg:SetCenterColor(unpack(pinFavBtn.defaultCenter))
    pinFavBtn.bg:SetEdgeColor(unpack(pinFavBtn.defaultEdge))
end

local function OpenLinkDialog()
    if not linkOverlay then return end
    CloseRenameDialog()
    linkInputBox:SetText("")
    linkOwnerBox:SetText("")
    linkAddToFav = false
    ZO_CheckButton_SetCheckState(linkFavCheck, false)
    linkOverlay:SetHidden(false)
    linkInputBox:TakeFocus()
end

local function SubmitLinkDialog()
    local rawInput = TrimString(linkInputBox:GetText())
    local rawTarget = TrimString(linkOwnerBox:GetText())
    if rawTarget ~= "" and not string_find(rawTarget, "^@") then
        rawTarget = "@" .. rawTarget
    end

    local houseId, realOwner, houseName
    local linkId, linkOwner = string_match(rawInput, "|H%d:housing:(%d+):(@?[^:|]+)")
    if linkId and linkOwner then
        houseId = tonumber(linkId)
        realOwner = linkOwner
        if not string_find(realOwner, "^@") then
            realOwner = "@" .. realOwner
        end
        local linkText = string_match(rawInput, "|h%[?(.-)%]?|h")
        if linkText and linkText ~= "" then
            houseName = linkText
        end
    else
        local idNum = tonumber(rawInput)
        if idNum and idNum > 0 then
            houseId = idNum
            if rawTarget ~= "" then
                realOwner = rawTarget
            end
        end
    end

    if not houseId or houseId <= 0 or not realOwner or realOwner == "" then
        d("|cFF4444[NecroCat]|r " .. GetString(SI_NC_HOUSES_LINK_INVALID))
        return
    end

    local myAcc = GetDisplayName()
    local catalogAcc = (rawTarget ~= "" and rawTarget) or realOwner

    NC.AddHouseToPlayer(catalogAcc, houseId, houseName, nil, realOwner)
    if linkAddToFav then
        if catalogAcc ~= myAcc then
            NC.AddHouseToPlayer(myAcc, houseId, houseName, nil, realOwner)
        end
        SetHouseFavoriteFlag(myAcc, houseId, realOwner, true)
    end

    CloseLinkDialog()
    NC.RefreshHousesUI()
end

local function UpdateTabAppearance()
    if not tabAllBtn or not tabFavBtn then return end
    local activeCenter = { 0.14, 0.25, 0.35, 1 }
    local activeEdge   = { 0.45, 0.95, 1, 1 }
    local idleCenter   = { 0.1, 0.11, 0.15, 0.96 }
    local idleEdge     = { 0.32, 0.34, 0.42, 1 }

    if activeTab == "all" then
        tabAllBtn.defaultCenter, tabAllBtn.defaultEdge = activeCenter, activeEdge
        tabFavBtn.defaultCenter, tabFavBtn.defaultEdge = idleCenter, idleEdge
        tabAllBtn.label:SetColor(0.45, 0.95, 1, 1)
        tabFavBtn.label:SetColor(0.78, 0.82, 0.88, 1)
    else
        tabAllBtn.defaultCenter, tabAllBtn.defaultEdge = idleCenter, idleEdge
        tabFavBtn.defaultCenter, tabFavBtn.defaultEdge = activeCenter, activeEdge
        tabAllBtn.label:SetColor(0.78, 0.82, 0.88, 1)
        tabFavBtn.label:SetColor(1, 0.85, 0.25, 1)
    end

    tabAllBtn.bg:SetCenterColor(unpack(tabAllBtn.defaultCenter))
    tabAllBtn.bg:SetEdgeColor(unpack(tabAllBtn.defaultEdge))
    tabFavBtn.bg:SetCenterColor(unpack(tabFavBtn.defaultCenter))
    tabFavBtn.bg:SetEdgeColor(unpack(tabFavBtn.defaultEdge))
end

local function GetOrCreateRow(index)
    local row = rowPool[index]
    if row then return row end

    row = WM:CreateControl("$(parent)Row" .. index, scrollChild, CT_CONTROL)
    row:SetDimensions(SCROLL_WIDTH, ROW_HEIGHT)
    row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, (index - 1) * ROW_STEP)

    local bg = WM:CreateControl("$(parent)Bg", row, CT_BACKDROP)
    bg:SetAnchorFill(row)
    ApplyTexturedBackdrop(bg, { 0.11, 0.12, 0.17, 0.97 }, { 0.28, 0.32, 0.42, 1 })

    local icon = WM:CreateControl("$(parent)Icon", row, CT_TEXTURE)
    icon:SetDimensions(32, 32)
    icon:SetAnchor(LEFT, row, LEFT, 10, 0)
    icon:SetTexture("EsoUI/Art/Icons/mapkey/mapkey_housing.dds")

    -- Правая группа кнопок: [ ^ ] [ v ] [ Изм ] [ ★ ] [ Прыжок ] [ X / Да? ]
    local delBtn = CreateSimpleButton("$(parent)DelBtn", row, 42, 30, "X", function(self)
        local parentRow = self:GetParent()
        local data = parentRow.data
        if not data then return end

        if not parentRow.isConfirmingDelete then
            parentRow.isConfirmingDelete = true
            parentRow.confirmToken = (parentRow.confirmToken or 0) + 1
            local token = parentRow.confirmToken

            self.label:SetText(GetString(SI_NC_HOUSES_BTN_CONFIRM_DEL))
            self.defaultCenter = { 0.58, 0.3, 0.05, 1 }
            self.defaultEdge = { 1, 0.68, 0.12, 1 }
            self.bg:SetCenterColor(unpack(self.defaultCenter))
            self.bg:SetEdgeColor(unpack(self.defaultEdge))

            zo_callLater(function()
                if parentRow.confirmToken == token and parentRow.isConfirmingDelete then
                    ResetDeleteButton(parentRow)
                end
            end, 3000)
        else
            parentRow.isConfirmingDelete = false
            NC.RemoveHouseFromPlayer(data.listOwner, data.indexInList)
            NC.RefreshHousesUI()
        end
    end, {
        bg = { 0.32, 0.11, 0.12, 0.98 },
        edge = { 0.78, 0.25, 0.25, 1 }
    })
    delBtn:SetAnchor(RIGHT, row, RIGHT, -8, 0)

    local tpBtn = CreateSimpleButton("$(parent)TpBtn", row, 84, 30, GetString(SI_NC_HOUSES_BTN_JUMP), function(self)
        local parentRow = self:GetParent()
        local data = parentRow.data
        if data then
            d("|c66f2ff[NecroCat]|r " .. zo_strformat(GetString(SI_NC_HOUSES_JUMPING), data.name, data.targetOwner))
            if data.targetOwner == GetDisplayName() then
                RequestJumpToHouse(data.houseId)
            else
                JumpToSpecificHouse(data.targetOwner, data.houseId, false)
            end
        end
    end, {
        bg = { 0.12, 0.28, 0.22, 0.98 },
        edge = { 0.35, 0.8, 0.55, 1 }
    })
    tpBtn:SetAnchor(RIGHT, delBtn, LEFT, -6, 0)

    local favBtn = CreateSimpleButton("$(parent)FavBtn", row, 32, 30, "", function(self)
        local parentRow = self:GetParent()
        if parentRow.data then
            ToggleFavoriteForRow(parentRow.data)
        end
    end)
    favBtn:SetAnchor(RIGHT, tpBtn, LEFT, -6, 0)

    local starTex = WM:CreateControl("$(parent)Star", favBtn, CT_TEXTURE)
    starTex:SetDimensions(22, 22)
    starTex:SetAnchor(CENTER, favBtn, CENTER, 0, 0)
    starTex:SetTexture(STAR_TEXTURE)

    local editBtn = CreateSimpleButton("$(parent)EditBtn", row, 52, 30, GetString(SI_NC_HOUSES_BTN_EDIT), function(self)
        local parentRow = self:GetParent()
        if parentRow.data then
            OpenRenameDialog(parentRow.data)
        end
    end)
    editBtn:SetAnchor(RIGHT, favBtn, LEFT, -6, 0)

    local downBtn = CreateSimpleButton("$(parent)DownBtn", row, 28, 30, "v", function(self)
        local parentRow = self:GetParent()
        if parentRow.data then
            MoveHouseInList(parentRow.data.listOwner, parentRow.data.indexInList, 1)
        end
    end)
    downBtn:SetAnchor(RIGHT, editBtn, LEFT, -6, 0)

    local upBtn = CreateSimpleButton("$(parent)UpBtn", row, 28, 30, "^", function(self)
        local parentRow = self:GetParent()
        if parentRow.data then
            MoveHouseInList(parentRow.data.listOwner, parentRow.data.indexInList, -1)
        end
    end)
    upBtn:SetAnchor(RIGHT, downBtn, LEFT, -4, 0)

    local nameLabel = WM:CreateControl("$(parent)Name", row, CT_LABEL)
    nameLabel:SetFont("ZoFontWinH3")
    nameLabel:SetColor(0.96, 0.98, 1, 1)
    nameLabel:SetHeight(24)
    nameLabel:SetMaxLineCount(1)
    nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    nameLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    nameLabel:SetAnchor(TOPLEFT, row, TOPLEFT, 52, 5)
    nameLabel:SetAnchor(TOPRIGHT, row, TOPRIGHT, -312, 5)

    local ownerBtn = WM:CreateControl("$(parent)OwnerBtn", row, CT_BUTTON)
    ownerBtn:SetHeight(20)
    ownerBtn:SetMouseEnabled(true)
    ownerBtn:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 52, -5)
    ownerBtn:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -312, -5)

    local ownerLabel = WM:CreateControl("$(parent)Label", ownerBtn, CT_LABEL)
    ownerLabel:SetAnchorFill(ownerBtn)
    ownerLabel:SetFont("ZoFontWinH4")
    ownerLabel:SetColor(0.7, 0.82, 0.92, 1)
    ownerLabel:SetMaxLineCount(1)
    ownerLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    ownerLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    ownerLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    ownerBtn:SetHandler("OnMouseEnter", function()
        ownerLabel:SetColor(0.45, 0.95, 1, 1)
    end)
    ownerBtn:SetHandler("OnMouseExit", function()
        ownerLabel:SetColor(0.7, 0.82, 0.92, 1)
    end)
    ownerBtn:SetHandler("OnClicked", function()
        if row.data then
            local filterNick = (activeTab == "favorites") and row.data.targetOwner or row.data.listOwner
            if filterNick then
                searchBox:SetText(filterNick)
            end
        end
    end)

    row.icon = icon
    row.nameLabel = nameLabel
    row.ownerLabel = ownerLabel
    row.upBtn = upBtn
    row.downBtn = downBtn
    row.editBtn = editBtn
    row.favBtn = favBtn
    row.starTex = starTex
    row.tpBtn = tpBtn
    row.delBtn = delBtn
    row.confirmToken = 0

    rowPool[index] = row
    return row
end

local function CollectHouses()
    flatHouseList = {}
    if not NC.savedVars or not NC.savedVars.playerHouses then return end

    for listOwner, houses in pairs(NC.savedVars.playerHouses) do
        local listLen = #houses
        for index, hData in ipairs(houses) do
            table_insert(flatHouseList, {
                listOwner = listOwner,
                indexInList = index,
                listLength = listLen,
                houseId = hData.houseId,
                name = hData.name or ("Дом #" .. tostring(hData.houseId)),
                targetOwner = hData.owner or listOwner,
                isFavorite = hData.isFavorite == true,
            })
        end
    end

    table_sort(flatHouseList, function(a, b)
        if a.listOwner == b.listOwner then
            return a.indexInList < b.indexInList
        end
        return zo_strlower(a.listOwner) < zo_strlower(b.listOwner)
    end)
end

local function RebuildList(resetScroll)
    if not win or win:IsHidden() then return end

    local query = zo_strlower(TrimString(searchBox:GetText()))
    local myAcc = GetDisplayName()
    local tabTotalCount = 0
    local shownCount = 0

    for i = 1, #flatHouseList do
        local data = flatHouseList[i]
        local isForeignSavedToMe = (data.listOwner == myAcc and data.targetOwner ~= myAcc)
        local isRowFav = isForeignSavedToMe or (data.listOwner == myAcc and data.isFavorite) or (FindFavoriteEntryIndex(data.houseId, data.targetOwner) ~= nil)

        local matchesTab
        if activeTab == "all" then
            matchesTab = not isForeignSavedToMe
        else
            matchesTab = isForeignSavedToMe or (data.listOwner == myAcc and data.isFavorite)
        end

        if matchesTab then
            tabTotalCount = tabTotalCount + 1

            local matchesOwner = (string_find(zo_strlower(data.listOwner), query, 1, true) ~= nil)
            local matchesName  = (string_find(zo_strlower(data.name), query, 1, true) ~= nil)
            local matchesReal  = (string_find(zo_strlower(data.targetOwner), query, 1, true) ~= nil)
            local matchesQuery = (query == "") or matchesOwner or matchesName or matchesReal

            local matchesMine
            if activeTab == "favorites" then
                matchesMine = (not mineOnly) or (data.targetOwner == myAcc)
            else
                matchesMine = (not mineOnly) or (data.listOwner == myAcc) or (data.targetOwner == myAcc)
            end

            if matchesQuery and matchesMine then
                shownCount = shownCount + 1
                local row = GetOrCreateRow(shownCount)
                row.data = data
                row.confirmToken = (row.confirmToken or 0) + 1
                ResetDeleteButton(row)

                row.nameLabel:SetText(string_format("%d. %s", data.indexInList, data.name))

                local cleanListOwner = string_gsub(data.listOwner, "^@", "")
                local cleanTargetOwner = string_gsub(data.targetOwner, "^@", "")
                if data.listOwner == data.targetOwner then
                    row.ownerLabel:SetText(string_format("@%s", cleanListOwner))
                elseif activeTab == "favorites" then
                    row.ownerLabel:SetText(string_format("Owner: |cffd700@%s|r", cleanTargetOwner))
                else
                    row.ownerLabel:SetText(string_format("@%s (Owner: |cffd700@%s|r)", cleanListOwner, cleanTargetOwner))
                end

                UpdateStarAppearance(row, isRowFav)
                SetButtonDisabled(row.upBtn, data.indexInList <= 1)
                SetButtonDisabled(row.downBtn, data.indexInList >= data.listLength)

                row:SetHidden(false)
            end
        end
    end

    for i = shownCount + 1, #rowPool do
        rowPool[i].confirmToken = (rowPool[i].confirmToken or 0) + 1
        rowPool[i]:SetHidden(true)
    end

    scrollChild:SetHeight(shownCount > 0 and (shownCount * ROW_STEP) or 1)
    emptyLabel:SetHidden(shownCount > 0)
    countLabel:SetText(string_format(GetString(SI_NC_HOUSES_COUNT_FMT), shownCount, tabTotalCount))

    if resetScroll then
        ZO_Scroll_ResetToTop(scroll)
    end
end

local function CreateRenameOverlay()
    renameOverlay = WM:CreateControl("$(parent)RenameOverlay", win, CT_BACKDROP)
    renameOverlay:SetAnchorFill(win)
    renameOverlay:SetCenterColor(0, 0, 0, 0.78)
    renameOverlay:SetEdgeColor(0, 0, 0, 0)
    renameOverlay:SetMouseEnabled(true)
    renameOverlay:SetDrawTier(DT_HIGH)
    renameOverlay:SetHidden(true)

    local panel = WM:CreateControlFromVirtual("$(parent)Panel", renameOverlay, "ZO_DefaultBackdrop")
    panel:ClearAnchors()
    panel:SetDimensions(440, 146)
    panel:SetAnchor(CENTER, renameOverlay, CENTER, 0, 0)
    panel:SetCenterColor(0.05, 0.06, 0.09, 0.99)
    panel:SetEdgeColor(0.4, 0.9, 1, 1)
    panel:SetMouseEnabled(true)

    local title = WM:CreateControl("$(parent)Title", panel, CT_LABEL)
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH3")
    title:SetColor(0.45, 0.95, 1, 1)
    title:SetText(GetString(SI_NC_HOUSES_RENAME_TITLE))

    local editBg = WM:CreateControl("$(parent)EditBg", panel, CT_BACKDROP)
    editBg:SetDimensions(408, 34)
    editBg:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 48)
    ApplyTexturedBackdrop(editBg, { 0.03, 0.04, 0.06, 0.99 }, { 0.4, 0.45, 0.55, 1 })

    renameEditBox = WM:CreateControl("$(parent)EditBox", editBg, CT_EDITBOX)
    renameEditBox:SetAnchor(TOPLEFT, editBg, TOPLEFT, 8, 4)
    renameEditBox:SetAnchor(BOTTOMRIGHT, editBg, BOTTOMRIGHT, -8, -4)
    renameEditBox:SetFont("ZoFontWinH4")
    renameEditBox:SetColor(1, 1, 1, 1)
    renameEditBox:SetMaxInputChars(80)
    renameEditBox:SetMouseEnabled(true)
    renameEditBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)
    renameEditBox:SetHandler("OnEnter", SaveRenameDialog)
    renameEditBox:SetHandler("OnEscape", CloseRenameDialog)

    local saveBtn = CreateSimpleButton("$(parent)Save", panel, 130, 32, GetString(SI_NC_HOUSES_BTN_SAVE), SaveRenameDialog, {
        bg = { 0.12, 0.28, 0.22, 0.98 },
        edge = { 0.35, 0.8, 0.55, 1 }
    })
    saveBtn:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 16, -14)

    local cancelBtn = CreateSimpleButton("$(parent)Cancel", panel, 130, 32, GetString(SI_NC_HOUSES_BTN_CANCEL), CloseRenameDialog)
    cancelBtn:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -16, -14)
end

local function CreateLinkOverlay()
    linkOverlay = WM:CreateControl("$(parent)LinkOverlay", win, CT_BACKDROP)
    linkOverlay:SetAnchorFill(win)
    linkOverlay:SetCenterColor(0, 0, 0, 0.78)
    linkOverlay:SetEdgeColor(0, 0, 0, 0)
    linkOverlay:SetMouseEnabled(true)
    linkOverlay:SetDrawTier(DT_HIGH)
    linkOverlay:SetHidden(true)

    local panel = WM:CreateControlFromVirtual("$(parent)Panel", linkOverlay, "ZO_DefaultBackdrop")
    panel:ClearAnchors()
    panel:SetDimensions(480, 232)
    panel:SetAnchor(CENTER, linkOverlay, CENTER, 0, 0)
    panel:SetCenterColor(0.05, 0.06, 0.09, 0.99)
    panel:SetEdgeColor(0.4, 0.9, 1, 1)
    panel:SetMouseEnabled(true)

    local title = WM:CreateControl("$(parent)Title", panel, CT_LABEL)
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 12)
    title:SetFont("ZoFontWinH3")
    title:SetColor(0.45, 0.95, 1, 1)
    title:SetText(GetString(SI_NC_HOUSES_LINK_TITLE))

    local linkBg = WM:CreateControl("$(parent)LinkBg", panel, CT_BACKDROP)
    linkBg:SetDimensions(448, 34)
    linkBg:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 48)
    ApplyTexturedBackdrop(linkBg, { 0.03, 0.04, 0.06, 0.99 }, { 0.4, 0.45, 0.55, 1 })

    linkInputBox = WM:CreateControl("$(parent)LinkEditBox", linkBg, CT_EDITBOX)
    linkInputBox:SetAnchor(TOPLEFT, linkBg, TOPLEFT, 8, 4)
    linkInputBox:SetAnchor(BOTTOMRIGHT, linkBg, BOTTOMRIGHT, -8, -4)
    linkInputBox:SetFont("ZoFontWinH4")
    linkInputBox:SetColor(1, 1, 1, 1)
    linkInputBox:SetMaxInputChars(256)
    linkInputBox:SetMouseEnabled(true)
    linkInputBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)
    linkInputBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        linkInputPlaceholder:SetHidden(text ~= "")
    end)
    linkInputBox:SetHandler("OnEnter", SubmitLinkDialog)
    linkInputBox:SetHandler("OnEscape", CloseLinkDialog)

    linkInputPlaceholder = WM:CreateControl("$(parent)LinkPlaceholder", linkBg, CT_LABEL)
    linkInputPlaceholder:SetAnchor(LEFT, linkBg, LEFT, 8, 0)
    linkInputPlaceholder:SetFont("ZoFontWinH4")
    linkInputPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    linkInputPlaceholder:SetText(GetString(SI_NC_HOUSES_LINK_PLACEHOLDER))

    local ownerBg = WM:CreateControl("$(parent)OwnerBg", panel, CT_BACKDROP)
    ownerBg:SetDimensions(448, 34)
    ownerBg:SetAnchor(TOPLEFT, panel, TOPLEFT, 16, 90)
    ApplyTexturedBackdrop(ownerBg, { 0.03, 0.04, 0.06, 0.99 }, { 0.4, 0.45, 0.55, 1 })

    linkOwnerBox = WM:CreateControl("$(parent)OwnerEditBox", ownerBg, CT_EDITBOX)
    linkOwnerBox:SetAnchor(TOPLEFT, ownerBg, TOPLEFT, 8, 4)
    linkOwnerBox:SetAnchor(BOTTOMRIGHT, ownerBg, BOTTOMRIGHT, -8, -4)
    linkOwnerBox:SetFont("ZoFontWinH4")
    linkOwnerBox:SetColor(1, 1, 1, 1)
    linkOwnerBox:SetMaxInputChars(48)
    linkOwnerBox:SetMouseEnabled(true)
    linkOwnerBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)
    linkOwnerBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        linkOwnerPlaceholder:SetHidden(text ~= "")
    end)
    linkOwnerBox:SetHandler("OnEnter", SubmitLinkDialog)
    linkOwnerBox:SetHandler("OnEscape", CloseLinkDialog)

    linkOwnerPlaceholder = WM:CreateControl("$(parent)OwnerPlaceholder", ownerBg, CT_LABEL)
    linkOwnerPlaceholder:SetAnchor(LEFT, ownerBg, LEFT, 8, 0)
    linkOwnerPlaceholder:SetFont("ZoFontWinH4")
    linkOwnerPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    linkOwnerPlaceholder:SetText(GetString(SI_NC_HOUSES_LINK_OWNER_PH))

    linkFavCheck = WM:CreateControlFromVirtual("$(parent)FavCheck", panel, "ZO_CheckButton")
    linkFavCheck:SetAnchor(TOPLEFT, panel, TOPLEFT, 18, 136)
    ZO_CheckButton_SetLabelText(linkFavCheck, GetString(SI_NC_HOUSES_LINK_TO_FAV))
    ZO_CheckButton_SetCheckState(linkFavCheck, false)
    ZO_CheckButton_SetToggleFunction(linkFavCheck, function(_, isChecked)
        linkAddToFav = isChecked
    end)

    local addBtn = CreateSimpleButton("$(parent)Add", panel, 140, 32, GetString(SI_NC_HOUSES_BTN_ADD), SubmitLinkDialog, {
        bg = { 0.12, 0.28, 0.22, 0.98 },
        edge = { 0.35, 0.8, 0.55, 1 }
    })
    addBtn:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 16, -14)

    local cancelBtn = CreateSimpleButton("$(parent)Cancel", panel, 140, 32, GetString(SI_NC_HOUSES_BTN_CANCEL), CloseLinkDialog)
    cancelBtn:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -16, -14)
end

local function CreateHousesWindow()
    NC.savedVars = NC.savedVars or {}
    NC.savedVars.ui = NC.savedVars.ui or {}
    local height = NC.savedVars.ui.winHeight or 620
    if height < 440 then height = 620 end

    win = WM:CreateTopLevelWindow("NecroCatHousesWindow")
    win:SetDimensions(WIN_WIDTH, height)

    if NC.savedVars.ui.winLeft and NC.savedVars.ui.winTop then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, NC.savedVars.ui.winLeft, NC.savedVars.ui.winTop)
    else
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end

    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetResizeHandleSize(8)
    win:SetDimensionConstraints(WIN_WIDTH, 440, WIN_WIDTH, 950)
    win:SetHidden(true)

    win:SetHandler("OnMoveStop", function(self)
        NC.savedVars.ui.winLeft = self:GetLeft()
        NC.savedVars.ui.winTop = self:GetTop()
    end)

    win:SetHandler("OnResizeStop", function(self)
        NC.savedVars.ui.winHeight = self:GetHeight()
    end)

    local bg = WM:CreateControlFromVirtual("$(parent)Bg", win, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(win)
    bg:SetCenterColor(0.05, 0.06, 0.09, 0.99)
    bg:SetEdgeColor(0.35, 0.85, 1, 0.95)

    local title = WM:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 14)
    title:SetFont("ZoFontWinH2")
    title:SetColor(0.45, 0.95, 1, 1)
    title:SetText(GetString(SI_NC_HOUSES_TITLE))

    local closeBtn = CreateSimpleButton("$(parent)Close", win, 30, 30, "X", function()
        CloseRenameDialog()
        CloseLinkDialog()
        win:SetHidden(true)
    end)
    closeBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -14, 14)

    -- Вкладки: [ Все дома ] [ Избранное ] + кнопка [ + По ссылке ]
    tabAllBtn = CreateSimpleButton("$(parent)TabAll", win, 156, 30, GetString(SI_NC_HOUSES_TAB_ALL), function()
        activeTab = "all"
        UpdateTabAppearance()
        RebuildList(true)
    end)
    tabAllBtn:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 50)

    tabFavBtn = CreateSimpleButton("$(parent)TabFav", win, 156, 30, GetString(SI_NC_HOUSES_TAB_FAVORITES), function()
        activeTab = "favorites"
        UpdateTabAppearance()
        RebuildList(true)
    end)
    tabFavBtn:SetAnchor(LEFT, tabAllBtn, RIGHT, 8, 0)

    local addLinkBtn = CreateSimpleButton("$(parent)AddLink", win, 140, 30, GetString(SI_NC_HOUSES_BTN_ADD_LINK), OpenLinkDialog, {
        bg = { 0.13, 0.24, 0.34, 0.98 },
        edge = { 0.4, 0.8, 1, 1 }
    })
    addLinkBtn:SetAnchor(TOPRIGHT, win, TOPRIGHT, -18, 50)

    UpdateTabAppearance()

    -- Поиск + Сброс [X] + Чекбокс "Только мои"
    local searchBg = WM:CreateControl("$(parent)SearchBg", win, CT_BACKDROP)
    searchBg:SetDimensions(400, 32)
    searchBg:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 88)
    ApplyTexturedBackdrop(searchBg, { 0.03, 0.04, 0.06, 0.99 }, { 0.38, 0.42, 0.52, 1 })

    searchBox = WM:CreateControl("$(parent)SearchBox", searchBg, CT_EDITBOX)
    searchBox:SetAnchor(TOPLEFT, searchBg, TOPLEFT, 8, 4)
    searchBox:SetAnchor(BOTTOMRIGHT, searchBg, BOTTOMRIGHT, -8, -4)
    searchBox:SetFont("ZoFontWinH4")
    searchBox:SetColor(1, 1, 1, 1)
    searchBox:SetMaxInputChars(64)
    searchBox:SetMouseEnabled(true)
    searchBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)

    searchPlaceholder = WM:CreateControl("$(parent)Placeholder", searchBg, CT_LABEL)
    searchPlaceholder:SetAnchor(LEFT, searchBg, LEFT, 8, 0)
    searchPlaceholder:SetFont("ZoFontWinH4")
    searchPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    searchPlaceholder:SetText(GetString(SI_NC_HOUSES_SEARCH_PLACEHOLDER))

    searchBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        searchPlaceholder:SetHidden(text ~= "")
        RebuildList(true)
    end)
    searchBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    searchBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)

    local clearSearchBtn = CreateSimpleButton("$(parent)ClearSearch", win, 32, 32, "X", function()
        searchBox:SetText("")
        searchBox:LoseFocus()
    end)
    clearSearchBtn:SetAnchor(LEFT, searchBg, RIGHT, 6, 0)

    mineOnlyCheck = WM:CreateControlFromVirtual("$(parent)MineOnly", win, "ZO_CheckButton")
    mineOnlyCheck:SetAnchor(LEFT, clearSearchBtn, RIGHT, 18, 0)
    ZO_CheckButton_SetLabelText(mineOnlyCheck, GetString(SI_NC_HOUSES_FILTER_MY))
    ZO_CheckButton_SetCheckState(mineOnlyCheck, false)
    ZO_CheckButton_SetToggleFunction(mineOnlyCheck, function(_, isChecked)
        mineOnly = isChecked
        RebuildList(true)
    end)

    countLabel = WM:CreateControl("$(parent)Count", win, CT_LABEL)
    countLabel:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 126)
    countLabel:SetFont("ZoFontWinH4")
    countLabel:SetColor(0.8, 0.85, 0.9, 1)

    scroll = WM:CreateControlFromVirtual("$(parent)Scroll", win, "ZO_ScrollContainer")
    scroll:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 152)
    scroll:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -18, -58)
    scrollChild = scroll:GetNamedChild("ScrollChild")
    scrollChild:SetWidth(SCROLL_WIDTH)

    emptyLabel = WM:CreateControl("$(parent)Empty", win, CT_LABEL)
    emptyLabel:SetAnchor(CENTER, scroll, CENTER, 0, 0)
    emptyLabel:SetFont("ZoFontWinH3")
    emptyLabel:SetColor(0.7, 0.72, 0.78, 1)
    emptyLabel:SetText(GetString(SI_NC_HOUSES_EMPTY))
    emptyLabel:SetHidden(true)

    -- Нижняя панель: [@Ник] [+ Хозяину] [+ В избранное / + Указанному] [В основной] [Обновить]
    local targetBg = WM:CreateControl("$(parent)TargetBg", win, CT_BACKDROP)
    targetBg:SetDimensions(188, 32)
    targetBg:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 18, -16)
    ApplyTexturedBackdrop(targetBg, { 0.03, 0.04, 0.06, 0.99 }, { 0.38, 0.42, 0.52, 1 })

    targetBox = WM:CreateControl("$(parent)TargetBox", targetBg, CT_EDITBOX)
    targetBox:SetAnchor(TOPLEFT, targetBg, TOPLEFT, 8, 4)
    targetBox:SetAnchor(BOTTOMRIGHT, targetBg, BOTTOMRIGHT, -8, -4)
    targetBox:SetFont("ZoFontWinH4")
    targetBox:SetColor(1, 1, 1, 1)
    targetBox:SetMaxInputChars(48)
    targetBox:SetMouseEnabled(true)
    targetBox:SetHandler("OnMouseUp", function(self, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then self:TakeFocus() end
    end)

    targetPlaceholder = WM:CreateControl("$(parent)Placeholder", targetBg, CT_LABEL)
    targetPlaceholder:SetAnchor(LEFT, targetBg, LEFT, 8, 0)
    targetPlaceholder:SetFont("ZoFontWinH4")
    targetPlaceholder:SetColor(0.6, 0.62, 0.7, 1)
    targetPlaceholder:SetText(GetString(SI_NC_HOUSES_TARGET_PLACEHOLDER))

    targetBox:SetHandler("OnTextChanged", function(self)
        local text = self:GetText() or ""
        targetPlaceholder:SetHidden(text ~= "")
        UpdatePinFavButton()
    end)
    targetBox:SetHandler("OnEscape", function(self) self:LoseFocus() end)
    targetBox:SetHandler("OnEnter", function(self) self:LoseFocus() end)

    local pinOwnerBtn = CreateSimpleButton("$(parent)PinOwner", win, 120, 32, GetString(SI_NC_HOUSES_BTN_PIN_OWNER), function()
        local curHouseId = GetCurrentZoneHouseId()
        if curHouseId and curHouseId > 0 then
            local realOwner = GetCurrentHouseOwner()
            if not realOwner or realOwner == "" then
                realOwner = GetDisplayName()
            end
            local houseName = NC.GetHouseNameById(curHouseId)
            NC.AddHouseToPlayer(realOwner, curHouseId, houseName, nil, realOwner)
            NC.RefreshHousesUI()
        else
            d("|cFF4444[NecroCat]|r " .. GetString(SI_NC_HOUSES_NOT_IN_HOUSE))
        end
    end, {
        bg = { 0.12, 0.28, 0.22, 0.98 },
        edge = { 0.35, 0.8, 0.55, 1 }
    })
    pinOwnerBtn:SetAnchor(LEFT, targetBg, RIGHT, 8, 0)

    pinFavBtn = CreateSimpleButton("$(parent)PinFav", win, 152, 32, GetString(SI_NC_HOUSES_BTN_PIN_FAV), function()
        local curHouseId = GetCurrentZoneHouseId()
        if curHouseId and curHouseId > 0 then
            local myAcc = GetDisplayName()
            local targetAcc = TrimString(targetBox:GetText())
            if targetAcc == "" then
                targetAcc = myAcc
            elseif not string_find(targetAcc, "^@") then
                targetAcc = "@" .. targetAcc
            end

            local realOwner = GetCurrentHouseOwner()
            if not realOwner or realOwner == "" then
                realOwner = targetAcc
            end

            local houseName = NC.GetHouseNameById(curHouseId)
            NC.AddHouseToPlayer(targetAcc, curHouseId, houseName, nil, realOwner)
            if targetAcc == myAcc then
                SetHouseFavoriteFlag(myAcc, curHouseId, realOwner, true)
            end
            NC.RefreshHousesUI()
        else
            d("|cFF4444[NecroCat]|r " .. GetString(SI_NC_HOUSES_NOT_IN_HOUSE))
        end
    end, {
        bg = { 0.26, 0.21, 0.08, 0.98 },
        edge = { 0.95, 0.78, 0.2, 1 }
    })
    pinFavBtn:SetAnchor(LEFT, pinOwnerBtn, RIGHT, 8, 0)

    local primaryBtn = CreateSimpleButton("$(parent)JumpPrimary", win, 122, 32, GetString(SI_NC_HOUSES_BTN_PRIMARY), function()
        local targetAcc = TrimString(targetBox:GetText())
        if targetAcc == "" then
            local searchTxt = TrimString(searchBox:GetText())
            if string_find(searchTxt, "^@") then
                targetAcc = searchTxt
            end
        end

        if targetAcc == "" then
            d("|cFF4444[NecroCat]|r " .. GetString(SI_NC_HOUSES_NEED_TARGET))
            return
        end

        if not string_find(targetAcc, "^@") then
            targetAcc = "@" .. targetAcc
        end

        d("|c66f2ff[NecroCat]|r " .. zo_strformat(GetString(SI_NC_HOUSES_JUMPING_PRIMARY), targetAcc))
        JumpToHouse(targetAcc)
    end)
    primaryBtn:SetAnchor(LEFT, pinFavBtn, RIGHT, 8, 0)

    local refreshBtn = CreateSimpleButton("$(parent)Refresh", win, 110, 32, GetString(SI_NC_HOUSES_BTN_REFRESH), function()
        NC.RefreshHousesUI()
    end)
    refreshBtn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -18, -16)

    CreateRenameOverlay()
    CreateLinkOverlay()
end

function NC.RefreshHousesUI()
    CollectHouses()
    RebuildList(false)
end

function NC.OpenHousesUI()
    if not win then
        CreateHousesWindow()
    end
    win:SetHidden(false)
    CollectHouses()
    RebuildList(true)
end

function NC.ToggleHousesUI()
    if not win or win:IsHidden() then
        NC.OpenHousesUI()
    else
        CloseRenameDialog()
        CloseLinkDialog()
        win:SetHidden(true)
    end
end

function NC.InitHousesUI()
    SLASH_COMMANDS["/nchouses"] = function()
        NC.ToggleHousesUI()
    end
end