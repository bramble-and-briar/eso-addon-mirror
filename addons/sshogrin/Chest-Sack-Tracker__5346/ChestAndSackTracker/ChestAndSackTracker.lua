local ADDON_NAME = "ChestAndSackTracker"

local CHEST_ICON_PATH = "esoui/art/icons/housing_uni_fur_hstreasurechest001.dds"
local SACK_ICON_PATH  = "esoui/art/icons/collectible_crafting_bag.dds"
local SACK_COLOR      = "|c39B027"
local CHEST_COLOR     = "|cFFD700"

local CHAT_CHEST_ICON = string.format("|t20:20:%s|t ", CHEST_ICON_PATH)
local HUD_CHEST_ICON  = string.format("|t22:22:%s|t", CHEST_ICON_PATH)

local function ReadManifest()
    local mgr = GetAddOnManager()
    for i = 1, mgr:GetNumAddOns() do
        local name, title, author = mgr:GetAddOnInfo(i)
        if name == ADDON_NAME then
            local raw = mgr:GetAddOnVersion(i) or 0
            local ver = string.format("%d.%d.%d",
                math.floor(raw / 10000),
                math.floor((raw % 10000) / 100),
                raw % 100
            )
            return name, title, author, ver
        end
    end
    return ADDON_NAME, "|c39B027Chest & Sack Tracker|r", "|c2046e5sshogrin|r", "1.0.0"
end

local aName, aTitle, aAuthor, aVersion = ReadManifest()

ChestAndSackTracker = {
    name = aName,
    title = aTitle,
    author = aAuthor,
    version = aVersion,
    prefix = "|c39B027[Chest & Sack Tracker]|r ",
    chestIconPath = CHEST_ICON_PATH,
    sackIconPath = SACK_ICON_PATH,
    sackColor = SACK_COLOR,
    chestsFound = 0,
    chestsLooted = 0,
    sacksFound = 0,
    sacksLooted = 0,
    nodes = {},
    zoneId = 0,
    lastTime = 0,
    lastNode = "",
    defaults = {
        chatAlerts = true,
        groupChatAlerts = true,
        zoneSummary = true,
        groupZoneSummary = true,
        soloDungeons = true,
        groupSync = true,
        showHud = true,
        lockHud = false,
        hudDisplayMode = "icons_and_text", -- "icons_and_text", "icons_only", "text_only"
        hudLeft = 400,
        hudTop = 300,
        chestIcon = CHEST_ICON_PATH,
        borderColor = { 0.22, 0.69, 0.15, 0.85 },
        sackColor = { 0.271, 0.839, 0.212 }, -- Default #45D636 green
        bgColor = { 0.05, 0.05, 0.05 },
        bgAlpha = 0.72,
    },
}

local Addon = ChestAndSackTracker
local hudWindow, hudBg
local hudChestTex, hudChestLabel
local hudSackTex, hudSackLabel

function Addon.UpdateHudBorder()
    if not hudBg then return end
    local c = Addon.sv.borderColor or Addon.defaults.borderColor
    hudBg:SetEdgeColor(c[1], c[2], c[3], c[4] or 0.85)
end

-- crop = amount trimmed from each edge (0.00 = no zoom, 0.12 = trims 12% padding on all sides)
Addon.ChestIcons = {
    { name = "Treasure Chest (Default)", path = "esoui/art/icons/housing_uni_fur_hstreasurechest001.dds",  scale = 1.05 },
    { name = "Altmer Treasure Chest",    path = "esoui/art/icons/housing_alt_fur_treasurechest001.dds",    scale = 1.30 },
    { name = "Breton Treasure Chest",    path = "esoui/art/icons/housing_bre_con_treasurechest001.dds",    scale = 1.15 },
    { name = "Redguard Strongbox",       path = "esoui/art/icons/housing_red_fur_vartgstrongbox001.dds",   scale = 1.30 },
    { name = "Hlaalu Strongbox",         path = "esoui/art/icons/housing_vrd_fur_hlastrongbox001.dds",     scale = 1.30 },
    { name = "Lockbox",                  path = "esoui/art/icons/housing_gen_inc_lockbox001.dds",          scale = 1.30 },
    { name = "Jester's Jewelry Box",     path = "esoui/art/icons/housing_uni_inc_jesterjewelrybox001.dds", scale = 1.15 },
    { name = "Hlaalu Jewelry Box",       path = "esoui/art/icons/housing_vrd_inc_hlajewlerybox002.dds",    scale = 1.20 },
    { name = "Small Jewelry Box",        path = "esoui/art/icons/smalljewelrybox.dds",                     scale = 1.10 },
}

function Addon.GetChestIconPath()
    return (Addon.sv and Addon.sv.chestIcon) or CHEST_ICON_PATH
end

function Addon.GetChestIconScale(path)
    path = path or Addon.GetChestIconPath()
    for _, item in ipairs(Addon.ChestIcons or {}) do
        if item.path == path then
            return item.scale or 1.0
        end
    end
    return 1.0
end

function Addon.FormatChestIcon(px, path)
    path = path or Addon.GetChestIconPath()
    return string.format("|t%d:%d:%s|t", px, px, path)
end

function Addon.GetChestIcons()
    local path = Addon.GetChestIconPath()
    local chatIcon = Addon.FormatChestIcon(20, path) .. " "
    local hudIcon  = Addon.FormatChestIcon(22, path)
    return chatIcon, hudIcon
end

function Addon.GetSackColorHex()
    local c = (Addon.sv and Addon.sv.sackColor) or Addon.defaults.sackColor
    local hex = ZO_ColorDef:New(c[1], c[2], c[3]):ToHex()
    return "|c" .. string.sub(hex, 1, 6)
end

-- In Addon.GetSackIcons():
function Addon.GetSackIcons()
    local chatIcon = string.format("|t20:20:%s|t ", SACK_ICON_PATH)
    local hudIcon  = string.format("|t22:22:%s|t", SACK_ICON_PATH)
    return chatIcon, hudIcon
end

function Addon.UpdateHudAppearance()
    if not hudBg then return end
    local bc = Addon.sv.borderColor or Addon.defaults.borderColor
    local bg = Addon.sv.bgColor or Addon.defaults.bgColor
    local alpha = Addon.sv.bgAlpha ~= nil and Addon.sv.bgAlpha or Addon.defaults.bgAlpha
    hudBg:SetEdgeColor(bc[1], bc[2], bc[3], bc[4] or 0.85)
    hudBg:SetCenterColor(bg[1], bg[2], bg[3], alpha)
end

local function ChatMsg(text)
    CHAT_ROUTER:AddSystemMessage(Addon.prefix .. text)
end

local function InTrackedZone()
    if not IsUnitInDungeon("player") then return false end
    if not Addon.sv.soloDungeons and GetGroupSize() <= 1 then return false end
    return true
end

local HUD_PAD_X = 10
local HUD_HEIGHT = 32
local NODE_MATCH_RADIUS_CM = 800 -- 8 meters in 3D world units (separates stacked floors cleanly)

local function FormatRatio(looted, found, baseColorHex)
    if looted < found then
        return string.format("|cFF0000%d|r%s/%d|r", looted, baseColorHex, found)
    end
    return string.format("%s%d/%d|r", baseColorHex, looted, found)
end

local HUD_PAD_X = 10
local HUD_GAP   = 6
local HUD_BLOCK_GAP = 14
local HUD_HEIGHT = 34
local BASE_HUD_ICON_PX = 22

function Addon.UpdateHud()
    if not hudWindow or not hudChestLabel or not hudSackLabel then return end

    local chestPath  = Addon.GetChestIconPath()
    local chestScale = Addon.GetChestIconScale(chestPath)
    local chestRatio = FormatRatio(Addon.chestsLooted, Addon.chestsFound, CHEST_COLOR)
    local inset      = math.max(0, math.min(0.25, (chestScale - 1.0) * 0.45))

    local sackHex    = Addon.GetSackColorHex()
    local sackRatio  = FormatRatio(Addon.sacksLooted, Addon.sacksFound, sackHex)
    local sackScale = 1.20 -- Bump up (e.g., 1.30) or down (e.g., 1.15) to match your chest icon
    local sackInset = math.max(0, math.min(0.25, (sackScale - 1.0) * 0.45))

    local mode = Addon.sv.hudDisplayMode or "icons_and_text"
    local showIcons = (mode ~= "text_only")

    -- Update textures (zoom artwork via SetTextureCoords inside a consistent 22x22 frame)
    hudChestTex:SetTexture(chestPath)
    hudChestTex:SetTextureCoords(inset, 1 - inset, inset, 1 - inset)
    hudChestTex:SetDimensions(BASE_HUD_ICON_PX, BASE_HUD_ICON_PX)
    hudChestTex:SetHidden(not showIcons)

    hudSackTex:SetTexture(SACK_ICON_PATH)
    hudSackTex:SetTextureCoords(sackInset, 1 - sackInset, sackInset, 1 - sackInset)
    hudSackTex:SetDimensions(BASE_HUD_ICON_PX, BASE_HUD_ICON_PX)
    hudSackTex:SetHidden(not showIcons)

    -- Update labels
    if mode == "icons_only" then
        hudChestLabel:SetText(chestRatio)
        hudSackLabel:SetText(sackRatio)
    else
        hudChestLabel:SetText(string.format("|cFFD700Chests:|r %s", chestRatio))
        hudSackLabel:SetText(string.format("%sHeavy Sacks:|r %s", sackHex, sackRatio))
    end

    -- Anchor labels & calculate exact bar width dynamically
    hudChestLabel:ClearAnchors()
    if showIcons then
        hudChestLabel:SetAnchor(LEFT, hudChestTex, RIGHT, HUD_GAP, 0)
    else
        hudChestLabel:SetAnchor(LEFT, hudWindow, LEFT, HUD_PAD_X, 0)
    end

    hudSackTex:ClearAnchors()
    hudSackTex:SetAnchor(LEFT, hudChestLabel, RIGHT, HUD_BLOCK_GAP, 0)

    hudSackLabel:ClearAnchors()
    if showIcons then
        hudSackLabel:SetAnchor(LEFT, hudSackTex, RIGHT, HUD_GAP, 0)
    else
        hudSackLabel:SetAnchor(LEFT, hudChestLabel, RIGHT, HUD_BLOCK_GAP, 0)
    end

    local totalWidth = (HUD_PAD_X * 2)
        + (showIcons and (BASE_HUD_ICON_PX + HUD_GAP) or 0)
        + hudChestLabel:GetTextWidth()
        + HUD_BLOCK_GAP
        + (showIcons and (BASE_HUD_ICON_PX + HUD_GAP) or 0)
        + hudSackLabel:GetTextWidth()

    hudWindow:SetDimensions(math.ceil(totalWidth), HUD_HEIGHT)

    if Addon.sv.showHud and (InTrackedZone() or not Addon.sv.lockHud) then
        hudWindow:SetHidden(false)
    else
        hudWindow:SetHidden(true)
    end
end

local function CreateHud()
    hudWindow = WINDOW_MANAGER:CreateTopLevelWindow("CST_HudWindow")
    hudWindow:SetDimensions(220, HUD_HEIGHT)
    hudWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Addon.sv.hudLeft, Addon.sv.hudTop)
    hudWindow:SetMovable(not Addon.sv.lockHud)
    hudWindow:SetMouseEnabled(true)
    hudWindow:SetClampedToScreen(true)

    hudBg = WINDOW_MANAGER:CreateControl("$(parent)BG", hudWindow, CT_BACKDROP)
    hudBg:SetAnchorFill()
    hudBg:SetCenterTexture("")
    hudBg:SetEdgeTexture("", 1, 1, 1)
    Addon.UpdateHudAppearance()

    hudChestTex = WINDOW_MANAGER:CreateControl("$(parent)ChestTex", hudWindow, CT_TEXTURE)
    hudChestTex:SetAnchor(LEFT, hudWindow, LEFT, HUD_PAD_X, 0)
    hudChestTex:SetDimensions(BASE_HUD_ICON_PX, BASE_HUD_ICON_PX)

    hudChestLabel = WINDOW_MANAGER:CreateControl("$(parent)ChestLabel", hudWindow, CT_LABEL)
    hudChestLabel:SetAnchor(LEFT, hudChestTex, RIGHT, HUD_GAP, 0)
    hudChestLabel:SetFont("ZoFontGameBold")
    hudChestLabel:SetColor(1, 1, 1, 1)

    hudSackTex = WINDOW_MANAGER:CreateControl("$(parent)SackTex", hudWindow, CT_TEXTURE)
    hudSackTex:SetAnchor(LEFT, hudChestLabel, RIGHT, HUD_BLOCK_GAP, 0)
    hudSackTex:SetDimensions(BASE_HUD_ICON_PX, BASE_HUD_ICON_PX)

    hudSackLabel = WINDOW_MANAGER:CreateControl("$(parent)SackLabel", hudWindow, CT_LABEL)
    hudSackLabel:SetAnchor(LEFT, hudSackTex, RIGHT, HUD_GAP, 0)
    hudSackLabel:SetFont("ZoFontGameBold")
    hudSackLabel:SetColor(1, 1, 1, 1)

    hudWindow:SetHandler("OnMoveStop", function(ctrl)
        Addon.sv.hudLeft = ctrl:GetLeft()
        Addon.sv.hudTop = ctrl:GetTop()
    end)

    Addon.UpdateHud()
end

function Addon.SetHudLocked(locked)
    Addon.sv.lockHud = locked
    if hudWindow then
        hudWindow:SetMovable(not locked)
    end
    Addon.UpdateHud()
end

function Addon.ResetCounts(silent)
    Addon.chestsFound = 0
    Addon.chestsLooted = 0
    Addon.sacksFound = 0
    Addon.sacksLooted = 0
    Addon.nodes = {}
    Addon.lastNode = ""
    Addon.lastTime = 0
    Addon.UpdateHud()
    if not silent then
        ChatMsg("Counters reset to 0/0.")
    end
end

function Addon.SetCounts(kind, looted, found)
    looted = math.max(0, math.floor(tonumber(looted) or 0))
    found  = math.max(looted, math.floor(tonumber(found) or looted))

    if kind == "chest" or kind == "chests" then
        Addon.chestsLooted = looted
        Addon.chestsFound  = found
        local chatChestIcon = Addon.GetChestIcons()
        local ratio = FormatRatio(Addon.chestsLooted, Addon.chestsFound, CHEST_COLOR)
        ChatMsg(string.format("%s|cFFD700Chests|r set to %s.", chatChestIcon, ratio))
    elseif kind == "sack" or kind == "sacks" then
        Addon.sacksLooted = looted
        Addon.sacksFound  = found
        local sackHex = Addon.GetSackColorHex()
        local chatSackIcon = Addon.GetSackIcons()
        local ratio = FormatRatio(Addon.sacksLooted, Addon.sacksFound, sackHex)
        ChatMsg(string.format("%s%sHeavy Sacks|r set to %s.", chatSackIcon, sackHex, ratio))
    else
        ChatMsg("Usage: /dtcn set chest <looted> [found]  OR  /dtcn set sack <looted> [found]")
        return
    end

    Addon.UpdateHud()
end

local lgbFindProtocol    -- Protocol 502: 4-field 3D coordinate protocol
local lgbSyncReqProtocol -- Protocol 503: Sync request protocol

local function BroadcastFind(nodeType, wx, wy, wz)
    if not Addon.sv.groupSync or not IsUnitGrouped("player") then return end

    if lgbFindProtocol then
        lgbFindProtocol:Send({
            nodeType = nodeType,
            worldX = math.floor(wx or 0),
            worldY = math.floor(wy or 0),
            worldZ = math.floor(wz or 0),
        })
    end
end

function Addon.RequestGroupSync()
    if lgbSyncReqProtocol and Addon.sv.groupSync and IsUnitGrouped("player") and InTrackedZone() then
        lgbSyncReqProtocol:Send({ req = 1 })
    end
end

local function SendAllNodesToGroup()
    if not lgbFindProtocol or not Addon.sv.groupSync or not IsUnitGrouped("player") or not InTrackedZone() then
        return
    end
    local currentZone = GetZoneId(GetUnitZoneIndex("player"))
    local delay = math.random(100, 500)
    for _, node in ipairs(Addon.nodes) do
        if node.zoneId == currentZone then
            local nType = (node.kind == "chest") and 1 or 2
            local wx, wy, wz = node.wx, node.wy, node.wz
            zo_callLater(function()
                if lgbFindProtocol and Addon.sv.groupSync and IsUnitGrouped("player") then
                    lgbFindProtocol:Send({
                        nodeType = nType,
                        worldX = math.floor(wx or 0),
                        worldY = math.floor(wy or 0),
                        worldZ = math.floor(wz or 0),
                    })
                end
            end, delay)
            delay = delay + 120
        end
    end
end

local function FindMatchingNode(kind, zoneId, wx, wy, wz)
    local maxDistSq = NODE_MATCH_RADIUS_CM * NODE_MATCH_RADIUS_CM
    for _, node in ipairs(Addon.nodes) do
        if node.kind == kind and node.zoneId == zoneId then
            local dx = node.wx - wx
            local dy = node.wy - wy
            local dz = node.wz - wz
            if (dx * dx + dy * dy + dz * dz) <= maxDistSq then
                return node
            end
        end
    end
    return nil
end

local function SendToGroupChat(msg)
    if not IsUnitGrouped("player") then return false end
    StartChatInput(msg, CHAT_CHANNEL_PARTY)
    return true
end

local function SendGroupChatAlert(kind, totalFound)
    if not Addon.sv.groupChatAlerts or not IsUnitGrouped("player") then return end

    local label = (kind == "chest") and "Treasure Chest" or "Heavy Sack"
    local msg = string.format("[Chest & Sack Tracker] %s found! (Total: %d)", label, totalFound)

    SendToGroupChat(msg)
end

local function RecordFind(kind, finderName, remoteX, remoteY, remoteZ, silentSync, didLoot)
    local isSelf = (finderName == nil)
    -- Backward compatibility: if called from remote sync without didLoot, only mark looted if isSelf
    if didLoot == nil then
        didLoot = isSelf
    end

    local zoneId, pwx, pwy, pwz = GetUnitRawWorldPosition("player")
    local wx = isSelf and pwx or (remoteX or pwx)
    local wy = isSelf and pwy or (remoteY or pwy)
    local wz = isSelf and pwz or (remoteZ or pwz)

    local node = FindMatchingNode(kind, zoneId, wx, wy, wz)
    local isNewFind = false
    local isNewLoot = false

    if not node then
        node = {
            kind = kind,
            zoneId = zoneId,
            wx = wx,
            wy = wy,
            wz = wz,
            found = true,
            looted = (isSelf and didLoot),
            finder = finderName or GetUnitDisplayName("player"),
        }
        table.insert(Addon.nodes, node)
        isNewFind = true
        isNewLoot = (isSelf and didLoot)
    else
        if isSelf and didLoot and not node.looted then
            node.looted = true
            isNewLoot = true
        end
    end

    if not isNewFind and not isNewLoot then return end

    if kind == "chest" then
        if isNewFind then Addon.chestsFound = Addon.chestsFound + 1 end
        if isNewLoot then Addon.chestsLooted = Addon.chestsLooted + 1 end

        if Addon.sv.chatAlerts and not silentSync then
            local chatChestIcon = Addon.GetChestIcons()
            local ratio = FormatRatio(Addon.chestsLooted, Addon.chestsFound, CHEST_COLOR)
            if isNewLoot then
                ChatMsg(string.format("%s|cFFD700Chest|r looted! (Looted: %s)", chatChestIcon, ratio))
            elseif isSelf then
                ChatMsg(string.format("%s|cFFD700Chest|r found! (Looted: %s)", chatChestIcon, ratio))
            else
                ChatMsg(string.format("%s|cFFD700Chest|r found by %s! (Looted: %s)", chatChestIcon, finderName, ratio))
            end
        end
    elseif kind == "sack" then
        if isNewFind then Addon.sacksFound = Addon.sacksFound + 1 end
        if isNewLoot then Addon.sacksLooted = Addon.sacksLooted + 1 end

        if Addon.sv.chatAlerts and not silentSync then
            local sackHex = Addon.GetSackColorHex()
            local chatSackIcon = Addon.GetSackIcons()
            local ratio = FormatRatio(Addon.sacksLooted, Addon.sacksFound, sackHex)
            if isNewLoot then
                ChatMsg(string.format("%s%sHeavy Sack|r looted! (Looted: %s)", chatSackIcon, sackHex, ratio))
            elseif isSelf then
                ChatMsg(string.format("%s%sHeavy Sack|r found! (Looted: %s)", chatSackIcon, sackHex, ratio))
            else
                ChatMsg(string.format("%s%sHeavy Sack|r found by %s! (Looted: %s)", chatSackIcon, sackHex, finderName, ratio))
            end
        end
    end

    if isSelf and isNewFind then
        if (Addon.chestsFound + Addon.sacksFound) == 1 then
            Addon.RequestGroupSync()
        end
        local totalFound = (kind == "chest") and Addon.chestsFound or Addon.sacksFound
        SendGroupChatAlert(kind, totalFound)
        BroadcastFind((kind == "chest") and 1 or 2, wx, wy, wz)
    end

    Addon.UpdateHud()
end

local function SetupGroupSync()
    if not LibGroupBroadcast then return end

    local handler = LibGroupBroadcast:RegisterHandler("CST_SyncHandler")
    if not handler or not handler.DeclareProtocol then return end

    handler:SetDisplayName("Chest & Sack Tracker")
    handler:SetDescription("Shares chest and heavy sack finds with the group.")

    -- Protocol 502: 3D coordinates for multi-floor & sync
    local protoFind = handler:DeclareProtocol(502, "CST_Find")
    if protoFind then
        protoFind:AddField(LibGroupBroadcast.CreateNumericField("nodeType", { minValue = 1, maxValue = 2 }))
        protoFind:AddField(LibGroupBroadcast.CreateNumericField("worldX", { minValue = -20000000, maxValue = 20000000 }))
        protoFind:AddField(LibGroupBroadcast.CreateNumericField("worldY", { minValue = -20000000, maxValue = 20000000 }))
        protoFind:AddField(LibGroupBroadcast.CreateNumericField("worldZ", { minValue = -20000000, maxValue = 20000000 }))
        protoFind:OnData(function(unitTag, data)
            if not Addon.sv.groupSync or not InTrackedZone() then return end
            if AreUnitsEqual(unitTag, "player") then return end
            local sender = GetUnitDisplayName(unitTag)
            RecordFind(
                data.nodeType == 1 and "chest" or "sack",
                sender,
                data.worldX,
                data.worldY,
                data.worldZ,
                true
            )
        end)
        protoFind:Finalize({
            isRelevantInCombat = false,
            replaceQueuedMessages = false, -- Prevents bulk sync finds from overwriting each other
        })
        lgbFindProtocol = protoFind
    end

    -- Protocol 503: Sync request
    local protoReq = handler:DeclareProtocol(503, "CST_SyncReq")
    if protoReq then
        protoReq:AddField(LibGroupBroadcast.CreateNumericField("req", { minValue = 0, maxValue = 1 }))
        protoReq:OnData(function(unitTag, data)
            if not Addon.sv.groupSync or not InTrackedZone() then return end
            if AreUnitsEqual(unitTag, "player") then return end
            SendAllNodesToGroup()
        end)
        protoReq:Finalize({
            isRelevantInCombat = false,
            replaceQueuedMessages = true, -- Deduplicates repeated sync requests
        })
        lgbSyncReqProtocol = protoReq
    end
end

local function OnZoneChanged()
    local currentZone = GetZoneId(GetUnitZoneIndex("player"))
    if Addon.zoneId ~= 0 and currentZone ~= Addon.zoneId then
        if Addon.sv.zoneSummary and (Addon.chestsFound > 0 or Addon.sacksFound > 0) then
            local chatChestIcon = Addon.GetChestIcons()
            local sackHex = Addon.GetSackColorHex()
            local chatSackIcon = Addon.GetSackIcons()
            local chestRatio = FormatRatio(Addon.chestsLooted, Addon.chestsFound, CHEST_COLOR)
            local sackRatio  = FormatRatio(Addon.sacksLooted, Addon.sacksFound, sackHex)
            ChatMsg(string.format(
                "Run complete! Looted/Found: %s%s |cFFD700Chest(s)|r, %s%s %sHeavy Sack(s)|r.",
                chatChestIcon, chestRatio,
                chatSackIcon, sackRatio, sackHex
            ))
        end
        Addon.ResetCounts(true)
    end

    Addon.zoneId = InTrackedZone() and currentZone or 0
    Addon.UpdateHud()

    if Addon.zoneId ~= 0 and IsUnitGrouped("player") then
        zo_callLater(function()
            if Addon.zoneId == GetZoneId(GetUnitZoneIndex("player")) then
                Addon.RequestGroupSync()
            end
        end, 2000)
    end
end

local pendingChestUntil = 0
local pendingSackUntil  = 0

local function OnInteract(_, result, targetName)
    if not InTrackedZone() or result ~= CLIENT_INTERACT_RESULT_SUCCESS then return end
    if not targetName or targetName == "" then return end

    local cleanName = zo_strformat("<<1>>", targetName)
    local lower = string.lower(cleanName)

    if lower == "chest" or lower == "treasure chest" then
        pendingChestUntil = GetGameTimeMilliseconds() + 30000
        -- Report discovery immediately if no one has interacted with this chest yet
        RecordFind("chest", nil, nil, nil, nil, false, false)
    elseif lower == "heavy sack" then
        pendingSackUntil = GetGameTimeMilliseconds() + 10000
        -- Report discovery immediately if no one has interacted with this sack yet
        RecordFind("sack", nil, nil, nil, nil, false, false)
    end
end

-- 1: eventCode, 2: receivedBy, 3: itemName, 4: quantity, 5: itemSound, 6: lootType, 7: isMe
local function OnLootReceived(_, receivedBy, itemName, quantity, itemSound, lootType, isMe)
    if not isMe or not InTrackedZone() then return end

    local now = GetGameTimeMilliseconds()

    if now <= pendingChestUntil then
        pendingChestUntil = 0
        RecordFind("chest", nil, nil, nil, nil, false, true)
    elseif now <= pendingSackUntil then
        pendingSackUntil = 0
        RecordFind("sack", nil, nil, nil, nil, false, true)
    end
end

local function SlashHandler(arg)
    local raw = string.lower(arg or "")
    local cmd, p1, p2, p3 = string.match(raw, "^(%S+)%s*(%S*)%s*(%S*)%s*(%S*)$")
    cmd = cmd or ""

    if cmd == "reset" then
        Addon.ResetCounts(false)
    elseif cmd == "lock" then
        Addon.SetHudLocked(not Addon.sv.lockHud)
        ChatMsg("HUD window " .. (Addon.sv.lockHud and "locked." or "unlocked."))
    elseif cmd == "sync" then
        if not IsUnitGrouped("player") or not InTrackedZone() then
            ChatMsg("You must be in a group inside a dungeon or trial to sync.")
        else
            Addon.RequestGroupSync()
            ChatMsg("Requested chest & heavy sack sync from group.")
        end
    elseif cmd == "chest" then
        if not IsUnitGrouped("player") then
            ChatMsg("You must be in a group to announce to group chat.")
        else
            SendToGroupChat(string.format("[Chest & Sack Tracker] Treasure Chest found! (Total: %d)", Addon.chestsFound))
        end
    elseif cmd == "sack" then
        if not IsUnitGrouped("player") then
            ChatMsg("You must be in a group to announce to group chat.")
        else
            SendToGroupChat(string.format("[Chest & Sack Tracker] Heavy Sack found! (Total: %d)", Addon.sacksFound))
        end
    elseif cmd == "summary" then
        if not IsUnitGrouped("player") then
            ChatMsg("You must be in a group to post the summary to group chat.")
        else
            local groupMsg = string.format(
                "[Chest & Sack Tracker] Run summary: %d Chest(s) found, %d Heavy Sack(s) found.",
                Addon.chestsFound, Addon.sacksFound
            )
            SendToGroupChat(groupMsg)
        end
    elseif cmd == "set" then
        Addon.SetCounts(p1, p2, p3 ~= "" and p3 or p2)
    elseif cmd == "info" then
        ChatMsg(string.format("%s v%s by %s", Addon.title, Addon.version, Addon.author))
    else
        local chatChestIcon = Addon.GetChestIcons()
        local sackHex = Addon.GetSackColorHex()
        local chatSackIcon = Addon.GetSackIcons()
        local chestRatio = FormatRatio(Addon.chestsLooted, Addon.chestsFound, CHEST_COLOR)
        local sackRatio  = FormatRatio(Addon.sacksLooted, Addon.sacksFound, sackHex)
        ChatMsg(string.format(
            "Current run (Looted/Found): %s%s |cFFD700Chest(s)|r | %s%s %sHeavy Sack(s)|r. Commands: /dtcn chest, /dtcn sack, /dtcn summary, /dtcn set, /dtcn reset, /dtcn lock, /dtcn sync, /dtcn info",
            chatChestIcon, chestRatio,
            chatSackIcon, sackRatio, sackHex
        ))
    end
end

local function OnLoaded(_, loadedName)
    if loadedName ~= Addon.name then return end
    EVENT_MANAGER:UnregisterForEvent(Addon.name, EVENT_ADD_ON_LOADED)

    Addon.sv = ZO_SavedVars:NewAccountWide("ChestAndSackTrackerVars", 1, nil, Addon.defaults)
    CreateHud()
    SetupGroupSync()

    if Addon.BuildSettingsMenu then
        Addon.BuildSettingsMenu()
    end

    EVENT_MANAGER:RegisterForEvent(Addon.name, EVENT_PLAYER_ACTIVATED, OnZoneChanged)
    EVENT_MANAGER:RegisterForEvent(Addon.name, EVENT_CLIENT_INTERACT_RESULT, OnInteract)
    EVENT_MANAGER:RegisterForEvent(Addon.name, EVENT_LOOT_RECEIVED, OnLootReceived)

    SLASH_COMMANDS["/cst"]  = SlashHandler
    SLASH_COMMANDS["/dtcn"] = SlashHandler
end

EVENT_MANAGER:RegisterForEvent(Addon.name, EVENT_ADD_ON_LOADED, OnLoaded)
