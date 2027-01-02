-- Houser's Quartermaster: how he addresses you. Asked once per character, before anything else;
-- "Call me" in his window brings it back.

local HQ = HousersQuartermaster
local S = {}
HQ.Setup = S

function S.IsDone() return HQ.Archetype() ~= nil end

local win, after
local hidMain   -- his main window waits out of sight until you have answered

local function Choose(choice)
    HQ.SetArchetype(choice)
    win:SetHidden(true)
    local reply = HQ.Say("reply")
    HQ.line = reply
    if hidMain then HQ.win:SetHidden(false); hidMain = nil end
    d("|cC5A45A[Quartermaster]|r " .. reply)
    HQ.Refresh()
    local go = after
    after = nil
    if go then go() end
    HQ.Homes.Refresh()
end

local function Build()
    win = WINDOW_MANAGER:CreateTopLevelWindow("HousersQuartermasterSetup")
    S.win = win
    win:SetDimensions(500, 248 + math.ceil(#HQ.ARCHETYPES / 2) * 34)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -60)
    win:SetMovable(true)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetDrawLevel(10)
    win:SetHidden(true)
    -- a solid back, so whatever is behind the window doesn't show through the words
    local back = WINDOW_MANAGER:CreateControl("HousersQuartermasterSetupBack", win, CT_BACKDROP)
    back:SetAnchorFill(win)
    back:SetCenterColor(0.02, 0.02, 0.03, 1)
    back:SetEdgeColor(0, 0, 0, 0)
    CreateControlFromVirtual("HousersQuartermasterSetupBG", win, "ZO_DefaultBackdrop"):SetAnchorFill(win)
    local text = WINDOW_MANAGER:CreateControl("HousersQuartermasterSetupText", win, CT_LABEL)
    text:SetFont("ZoFontWinH4")
    text:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 16)
    text:SetDimensions(460, 56)
    S.text = text
    for i, choice in ipairs(HQ.ARCHETYPES) do
        local b = CreateControlFromVirtual("HousersQuartermasterSetupB" .. i, win, "ZO_DefaultButton")
        b:SetDimensions(225, 28)
        b:ClearAnchors()
        b:SetAnchor(TOPLEFT, win, TOPLEFT, 20 + ((i - 1) % 2) * 235, 82 + math.floor((i - 1) / 2) * 34)
        b:SetText(choice.button)
        b:SetHandler("OnClicked", function() Choose(choice) end)
    end
    S.hush = CreateControlFromVirtual("HousersQuartermasterSetupHush", win, "ZO_DefaultButton")
    S.hush:SetDimensions(460, 28)
    S.hush:ClearAnchors()
    S.hush:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -118)
    S.hush:SetHandler("OnClicked", function() HQ.Toons.Toggle(); S.ShowHush() end)
    S.finds = CreateControlFromVirtual("HousersQuartermasterSetupFinds", win, "ZO_DefaultButton")
    S.finds:SetDimensions(460, 28)
    S.finds:ClearAnchors()
    S.finds:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -50)
    S.finds:SetHandler("OnClicked", function() HQ.Shop.ToggleFinds(); S.ShowHush() end)
    S.due = CreateControlFromVirtual("HousersQuartermasterSetupDue", win, "ZO_DefaultButton")
    S.due:SetDimensions(460, 28)
    S.due:ClearAnchors()
    S.due:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    S.due:SetHandler("OnClicked", function() HQ.Shop.ToggleDue(); S.ShowHush() end)
    S.past = CreateControlFromVirtual("HousersQuartermasterSetupPast", win, "ZO_DefaultButton")
    S.past:SetDimensions(460, 28)
    S.past:ClearAnchors()
    S.past:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -84)
    S.past:SetHandler("OnClicked", function() HQ.Past.Toggle(); S.ShowHush() end)
end

-- may he remark on what this character carries? and guess when luxury pieces return? (the two about traders are for every character)
function S.ShowHush()
    S.hush:SetText("Mention it when " .. zo_strformat("<<1>>", GetUnitName("player")) .. " carries too much: " .. (HQ.Toons.IsQuiet() and "no" or "yes"))
    S.finds:SetText("At traders, point out finds in chat: " .. (HQ.Shop.TellsFinds() and "yes" or "no"))
    S.due:SetText("At traders, tell me when luxury pieces return: " .. (HQ.Shop.TellsDue() and "yes" or "no"))
    S.past:SetText("Say so when I find a new kind of furnishing: " .. (HQ.Past.Tells() and "yes" or "no"))
end

-- Ask, then carry on with "andThen" once there is an answer.
function S.Ask(andThen)
    if not win then Build() end
    after = andThen
    S.text:SetText("Your Quartermaster, reporting for duty. How shall I address " .. zo_strformat("<<1>>", GetUnitName("player")) .. "?")
    if not HQ.win:IsHidden() then HQ.win:SetHidden(true); hidMain = true end
    S.ShowHush()
    win:SetHidden(false)
    if not SCENE_MANAGER:IsInUIMode() then SCENE_MANAGER:SetInUIMode(true) end
end

function S.Hide() if win then win:SetHidden(true) end; after, hidMain = nil, nil end
