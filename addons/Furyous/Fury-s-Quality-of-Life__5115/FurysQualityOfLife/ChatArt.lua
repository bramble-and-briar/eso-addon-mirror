-- Fury's Quality of Life - Chat windows, the background: the game's own art, and the look of the main chat
-- for the windows that match it (the chat windows and Loot History).

local QOL = FurysQualityOfLife

-- The main chat's background, for the windows that match it (these and the loot history). Whatever drew
-- it is copied: the game or an addon. The game lets nobody hook a control's setters safely, so while a
-- window matches, the main chat is compared once a second.
local EDGE_FILE, EDGE_SIZE = 256, 32       -- the game's edge art; chat addons keep its measures
local function MainBg() return ZO_ChatWindow:GetNamedChild("Bg") end
local followers = {}                       -- [name] = what to run when the main chat's look changed
local LOOK_EVERY = 1000                    -- ms
local lastLook                             -- what the main chat looked like at the last compare

local function SetArt(bg, center, edge)
    bg:SetCenterTexture(center)
    bg:SetEdgeTexture(edge, EDGE_FILE, EDGE_FILE, EDGE_SIZE)
    bg:SetInsets(EDGE_SIZE, EDGE_SIZE, -EDGE_SIZE, -EDGE_SIZE)
end

-- An even background over the whole window. The game's art keeps its middle clear of the edge, so without the edge the
-- middle alone would be too small.
function QOL.EvenChatArt(bg, center)
    bg:SetCenterTexture(center)
    bg:SetEdgeTexture("", 1, 1, 1)
    bg:SetInsets(0, 0, 0, 0)
    bg:SetEdgeColor(0, 0, 0, 0)
end

function QOL.GameChatArt(bg)
    SetArt(bg, "EsoUI/Art/ChatWindow/chat_BG_center.dds", "EsoUI/Art/ChatWindow/chat_BG_edge.dds")
    bg:SetEdgeColor(1, 1, 1, 1)
    bg:SetInheritAlpha(true)
end

-- The game hands out the colors of the main chat with its fade already in them, and our windows fade by
-- themselves: without this the fade counted twice while the main chat rested.
local function Unfaded(r, g, b, a)
    if QOL.MainChatDark() then return r, g, b, a end    -- that background doesn't fade
    local fade = ZO_ChatWindow:GetAlpha()
    if fade < 0.01 then return r, g, b, 1 end
    return r, g, b, zo_min(zo_roundToNearest(a / fade, 0.01), 1)
end

function QOL.MainChatColor() return Unfaded(MainBg():GetCenterColor()) end

-- Art of another shape is copied as an even background without its edge: a backdrop tells its files and
-- colors, but not how big its edge is.
function QOL.MainChatArt(bg)
    local main = MainBg()
    local center = main:GetCenterTextureFileName()
    bg:SetInheritAlpha(not QOL.MainChatDark())
    if string.find(zo_strlower(center), "chat_bg_center", 1, true) then
        SetArt(bg, center, main:GetEdgeTextureFileName())
        bg:SetEdgeColor(Unfaded(main:GetEdgeColor()))
    else
        QOL.EvenChatArt(bg, center)
    end
    bg:SetCenterColor(Unfaded(main:GetCenterColor()))
end

local function CompareMainChat()
    local main = MainBg()
    local r, g, b, a = Unfaded(main:GetCenterColor())
    local _, _, _, minAlpha, maxAlpha = GetChatContainerColors(1)   -- 1 = the main chat
    local look = table.concat({ main:GetCenterTextureFileName(), main:GetEdgeTextureFileName(),
        r, g, b, a, minAlpha, maxAlpha }, " ")
    if look == lastLook then return end
    lastLook = look
    for _, follow in pairs(followers) do follow() end
end

function QOL.FollowMainChat(name, follow)
    if not follow and not followers[name] then return end
    followers[name] = follow
    EVENT_MANAGER:UnregisterForUpdate(QOL.name .. "MainChatLook")
    if next(followers) then
        EVENT_MANAGER:RegisterForUpdate(QOL.name .. "MainChatLook", LOOK_EVERY, CompareMainChat)
    end
end
