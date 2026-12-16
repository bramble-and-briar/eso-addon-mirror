local ZS = ZoneSets

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local zo_strformat = zo_strformat
local string_format = string.format
local table_insert = table.insert
local GetTimeStamp = GetTimeStamp
local GetBagSize = GetBagSize
local GetItemLink = GetItemLink
local IsItemBound = IsItemBound
local IsItemBoPAndTradeable = IsItemBoPAndTradeable
local GetItemLinkSetInfo = GetItemLinkSetInfo
local GetItemLinkItemId = GetItemLinkItemId
local IsItemSetCollectionPieceUnlocked = IsItemSetCollectionPieceUnlocked

ZS.CurrentTradePartner = ""

local tradeHelper
local btnPutRequested
local btnDumpExtra
local currentRequestedSlots = {}
local currentExtraSlots = {}

local function CreateTradeButton(name, parent, width, height, onClick)
    local btn = WM:CreateControl(name, parent, CT_BUTTON)
    btn:SetDimensions(width, height)
    btn:SetMouseEnabled(true)

    local bg = WM:CreateControl("$(parent)Bg", btn, CT_BACKDROP)
    bg:SetAnchorFill(btn)
    bg:SetCenterColor(0.08, 0.08, 0.11, 0.95)
    bg:SetEdgeColor(0.28, 0.28, 0.34, 0.9)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local label = WM:CreateControl("$(parent)Label", btn, CT_LABEL)
    label:SetAnchorFill(btn)
    label:SetFont("ZoFontWinH4")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    btn.bg = bg
    btn.label = label
    btn.defaultCenter = { 0.08, 0.08, 0.11, 0.95 }
    btn.defaultEdge = { 0.28, 0.28, 0.34, 0.9 }

    btn:SetHandler("OnMouseEnter", function(self)
        if not self.isActive then return end
        self.bg:SetCenterColor(0.16, 0.14, 0.10, 1)
        self.bg:SetEdgeColor(0.95, 0.78, 0.28, 1)
    end)

    btn:SetHandler("OnMouseExit", function(self)
        self.bg:SetCenterColor(unpack(self.defaultCenter))
        self.bg:SetEdgeColor(unpack(self.defaultEdge))
    end)

    btn:SetHandler("OnClicked", onClick)

    return btn
end

local function SetTradeButtonState(btn, enabled, text, centerColor, edgeColor, textColor)
    btn.isActive = enabled
    btn:SetEnabled(enabled)
    btn.label:SetText(text)
    btn.label:SetColor(unpack(textColor))
    btn.defaultCenter = centerColor
    btn.defaultEdge = edgeColor
    btn.bg:SetCenterColor(unpack(centerColor))
    btn.bg:SetEdgeColor(unpack(edgeColor))
end

local function GetTradePartnerName()
    if ZS.CurrentTradePartner and ZS.CurrentTradePartner ~= "" then
        return ZS.CurrentTradePartner
    end
    if TRADE_WINDOW.targetName and TRADE_WINDOW.targetName.GetText then
        return zo_strformat("<<1>>", TRADE_WINDOW.targetName:GetText())
    end
    return ""
end

local function FindRequestedItemsInBag(partnerName)
    local results = {}
    if not ZS.PlayerRequests then return results end

    local now = GetTimeStamp()
    local maxAge = 7200
    local cleanPartner = zo_strformat("<<1>>", partnerName or "")
    local targetPieces = (cleanPartner ~= "" and ZS.PlayerRequests[cleanPartner]) and ZS.PlayerRequests[cleanPartner].pieces or nil
    local bagSize = GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if itemLink and itemLink ~= "" then
            local isTradable = (not IsItemBound(BAG_BACKPACK, slotIndex)) or IsItemBoPAndTradeable(BAG_BACKPACK, slotIndex)
            if isTradable then
                local hasSet = GetItemLinkSetInfo(itemLink)
                local pieceId = GetItemLinkItemId(itemLink)

                if hasSet and pieceId and pieceId > 0 then
                    local isRequested = false

                    if targetPieces and targetPieces[pieceId] and (now - targetPieces[pieceId]) <= maxAge then
                        isRequested = true
                    else
                        for _, reqData in pairs(ZS.PlayerRequests) do
                            if reqData.pieces and reqData.pieces[pieceId] and (now - reqData.pieces[pieceId]) <= maxAge then
                                isRequested = true
                                break
                            end
                        end
                    end

                    if isRequested then
                        table_insert(results, slotIndex)
                        if #results == 5 then break end
                    end
                end
            end
        end
    end

    return results
end

local function FindExtraDungeonLootInBag()
    local results = {}
    local bagSize = GetBagSize(BAG_BACKPACK)

    for slotIndex = 0, bagSize - 1 do
        local itemLink = GetItemLink(BAG_BACKPACK, slotIndex)
        if itemLink and itemLink ~= "" then
            local isTradable = (not IsItemBound(BAG_BACKPACK, slotIndex)) or IsItemBoPAndTradeable(BAG_BACKPACK, slotIndex)
            if isTradable then
                local hasSet = GetItemLinkSetInfo(itemLink)
                local pieceId = GetItemLinkItemId(itemLink)

                if hasSet and pieceId and pieceId > 0 and IsItemSetCollectionPieceUnlocked(pieceId) then
                    table_insert(results, slotIndex)
                    if #results == 5 then break end
                end
            end
        end
    end

    return results
end

local function ExecuteTradeFill(slotsList)
    if not slotsList or #slotsList == 0 then return end
    local added = 0
    for _, slotIndex in ipairs(slotsList) do
        TRADE_WINDOW:AddItemToTrade(BAG_BACKPACK, slotIndex)
        added = added + 1
    end
    d(string_format(GetString(ZONESETS_TRADE_FILLED_MSG), added))
end

function ZS.ApplyTradeHelperPosition()
    if not tradeHelper then return end
    tradeHelper:ClearAnchors()
    if ZS.SavedVars.tradeHelperLeft and ZS.SavedVars.tradeHelperTop then
        tradeHelper:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ZS.SavedVars.tradeHelperLeft, ZS.SavedVars.tradeHelperTop)
    else
        tradeHelper:SetAnchor(CENTER, GuiRoot, CENTER, -250, 180)
    end
end

local function CreateTradeHelper()
    if tradeHelper then return end

    tradeHelper = WM:CreateTopLevelWindow("ZoneSets_TradeHelper")
    tradeHelper:SetDimensions(420, 72)
    tradeHelper:SetClampedToScreen(true)
    tradeHelper:SetMovable(true)
    tradeHelper:SetMouseEnabled(true)
    tradeHelper:SetHidden(true)

    ZS.ApplyTradeHelperPosition()

    tradeHelper:SetHandler("OnMoveStop", function(self)
        ZS.SavedVars.tradeHelperLeft = self:GetLeft()
        ZS.SavedVars.tradeHelperTop = self:GetTop()
    end)

    local bg = WM:CreateControl("$(parent)Bg", tradeHelper, CT_BACKDROP)
    bg:SetAnchorFill(tradeHelper)
    bg:SetCenterColor(0.02, 0.02, 0.03, 0.95)
    bg:SetEdgeColor(0.85, 0.68, 0.22, 0.85)
    bg:SetEdgeTexture("", 1, 1, 1, 0)

    local title = WM:CreateControl("$(parent)Title", tradeHelper, CT_LABEL)
    title:SetFont("ZoFontWinH4")
    title:SetAnchor(TOPLEFT, tradeHelper, TOPLEFT, 12, 7)
    title:SetColor(0.92, 0.75, 0.28, 1)
    title:SetText(GetString(ZONESETS_TRADE_HELPER_TITLE))

    btnPutRequested = CreateTradeButton("$(parent)PutReq", tradeHelper, 194, 28, function()
        ExecuteTradeFill(currentRequestedSlots)
        SetTradeButtonState(
            btnPutRequested,
            false,
            string_format(GetString(ZONESETS_TRADE_PUT_REQUESTED), 0),
            { 0.05, 0.05, 0.07, 0.9 },
            { 0.20, 0.20, 0.24, 0.7 },
            { 0.45, 0.45, 0.50, 1 }
        )
    end)
    btnPutRequested:SetAnchor(BOTTOMLEFT, tradeHelper, BOTTOMLEFT, 10, -10)

    btnDumpExtra = CreateTradeButton("$(parent)DumpExtra", tradeHelper, 194, 28, function()
        ExecuteTradeFill(currentExtraSlots)
        SetTradeButtonState(
            btnDumpExtra,
            false,
            string_format(GetString(ZONESETS_TRADE_DUMP_EXTRA), 0),
            { 0.05, 0.05, 0.07, 0.9 },
            { 0.20, 0.20, 0.24, 0.7 },
            { 0.45, 0.45, 0.50, 1 }
        )
    end)
    btnDumpExtra:SetAnchor(BOTTOMRIGHT, tradeHelper, BOTTOMRIGHT, -10, -10)
end

local function OnTradeWindowOpen()
    CreateTradeHelper()

    local partner = GetTradePartnerName()
    currentRequestedSlots = FindRequestedItemsInBag(partner)
    currentExtraSlots = FindExtraDungeonLootInBag()

    if #currentRequestedSlots > 0 then
        SetTradeButtonState(
            btnPutRequested,
            true,
            string_format(GetString(ZONESETS_TRADE_PUT_REQUESTED), #currentRequestedSlots),
            { 0.07, 0.18, 0.11, 0.95 },
            { 0.25, 0.75, 0.42, 0.9 },
            { 0.45, 0.98, 0.58, 1 }
        )
    else
        SetTradeButtonState(
            btnPutRequested,
            false,
            string_format(GetString(ZONESETS_TRADE_PUT_REQUESTED), 0),
            { 0.05, 0.05, 0.07, 0.9 },
            { 0.20, 0.20, 0.24, 0.7 },
            { 0.45, 0.45, 0.50, 1 }
        )
    end

    if #currentExtraSlots > 0 then
        SetTradeButtonState(
            btnDumpExtra,
            true,
            string_format(GetString(ZONESETS_TRADE_DUMP_EXTRA), #currentExtraSlots),
            { 0.16, 0.13, 0.05, 0.95 },
            { 0.85, 0.68, 0.22, 0.9 },
            { 0.98, 0.84, 0.35, 1 }
        )
    else
        SetTradeButtonState(
            btnDumpExtra,
            false,
            string_format(GetString(ZONESETS_TRADE_DUMP_EXTRA), 0),
            { 0.05, 0.05, 0.07, 0.9 },
            { 0.20, 0.20, 0.24, 0.7 },
            { 0.45, 0.45, 0.50, 1 }
        )
    end

    tradeHelper:SetHidden(false)
end

local function OnTradeWindowClose()
    if tradeHelper then
        tradeHelper:SetHidden(true)
    end
end

local function OnTradeSucceeded()
    local partner = GetTradePartnerName()
    if partner ~= "" and ZS.PlayerRequests and ZS.PlayerRequests[partner] then
        ZS.PlayerRequests[partner] = nil
    end
    ZS.CurrentTradePartner = ""
    OnTradeWindowClose()
end

function ZS.ToggleTestTrade()
    if not tradeHelper or tradeHelper:IsHidden() then
        OnTradeWindowOpen()
    else
        OnTradeWindowClose()
    end
end

function ZS.InitTrade()
    local tradeScene = SCENE_MANAGER:GetScene("trade")
    tradeScene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN then
            OnTradeWindowOpen()
        elseif newState == SCENE_HIDDEN then
            OnTradeWindowClose()
        end
    end)

    EM:RegisterForEvent(ZS.name, EVENT_TRADE_SUCCEEDED, OnTradeSucceeded)
    EM:RegisterForEvent(ZS.name, EVENT_TRADE_INVITE_WAITING, function(_, invitee)
        ZS.CurrentTradePartner = zo_strformat("<<1>>", invitee)
    end)
    EM:RegisterForEvent(ZS.name, EVENT_TRADE_INVITE_CONSIDERING, function(_, inviter)
        ZS.CurrentTradePartner = zo_strformat("<<1>>", inviter)
    end)
end