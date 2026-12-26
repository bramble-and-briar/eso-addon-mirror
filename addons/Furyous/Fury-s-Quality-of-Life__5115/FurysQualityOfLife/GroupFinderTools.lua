-- Fury's Quality of Life - Group finder, the listing tools: a strip that floats beside the game's own
-- Create / Edit panel of the Group Finder (left of it, nothing put inside the game's window). It keeps
-- your last listing and the ones you save, fills the form, posts again, and colors the texts.

local QOL = FurysQualityOfLife
local GF = QOL.GF
local S = QOL.SV
local Text, Plain = GF.Text, GF.Plain

local NAME, ROLES = GF.NAME, GF.ROLES

-- Listing tools: a strip that floats beside the game's own Create / Edit panel of the Group Finder
-- (left of it, nothing put inside the game's window).
local DRAFT = GROUP_FINDER_GROUP_LISTING_USER_TYPE_GROUP_LISTING_DRAFT
local CREATED = GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
local LAST = "\1last"     -- the drop-down id of "Last listing"
local STRIP_WIDTH, INSIDE_WIDTH = 224, 200
local tools               -- the strip, made the first time the game's Create panel opens
local toolsPick = LAST

local function Panel()
    return GROUP_FINDER_KEYBOARD.createGroupListingContent
end

local function Chosen(count, get)
    for i = 1, count do
        local _, isSet = get(i)
        if isSet then return i end
    end
    return nil
end

-- Keeping a listing and putting it back
-- Everything a listing holds, read from one of the game's listing slots.
local function Snap(userType)
    local snap = {
        category = GetGroupFinderUserTypeGroupListingCategory(userType),
        size = GetGroupFinderUserTypeGroupListingGroupSize(userType),
        title = GetGroupFinderUserTypeGroupListingTitle(userType),
        desc = GetGroupFinderUserTypeGroupListingDescription(userType),
        playstyle = GetGroupFinderUserTypeGroupListingPlaystyle(userType),
        champion = DoesGroupFinderUserTypeGroupListingRequireChampion(userType),
        cp = GetGroupFinderCreateGroupListingChampionPoints(userType),
        voip = DoesGroupFinderUserTypeGroupListingRequireVOIP(userType),
        needsCode = DoesGroupFinderUserTypeGroupListingRequireInviteCode(userType),
        code = GetGroupFinderUserTypeGroupListingInviteCode(userType),
        auto = DoesGroupFinderUserTypeGroupListingAutoAcceptRequests(userType),
        enforce = DoesGroupFinderUserTypeGroupListingEnforceRoles(userType),
        roles = {},
    }
    snap.primary = Chosen(GetGroupFinderUserTypeGroupListingNumPrimaryOptions(userType), function(i)
        return GetGroupFinderUserTypeGroupListingPrimaryOptionByIndex(userType, i)
    end)
    snap.secondary = Chosen(GetGroupFinderUserTypeGroupListingNumSecondaryOptions(userType), function(i)
        return GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(userType, i)
    end)
    -- The picked place (a trial, a dungeon) by its name too: indexes can move.
    local _, secondaryName = GetGroupFinderUserTypeGroupListingOptionsSelectionText(userType)
    snap.secondaryName = secondaryName
    for _, role in ipairs(ROLES) do
        snap.roles[role] = GetGroupFinderUserTypeGroupListingDesiredRoleCount(userType, role)
    end
    return snap
end

-- The kept place in the game's list: matched by name first, then by the kept index.
local function PlaceIndex(snap, userType)
    if not snap.secondaryName or snap.secondaryName == "" then return snap.secondary end
    for i = 1, GetGroupFinderUserTypeGroupListingNumSecondaryOptions(userType) do
        if GetGroupFinderUserTypeGroupListingSecondaryOptionByIndex(userType, i) == snap.secondaryName then
            return i
        end
    end
    return snap.secondary
end

local function PutRoles(snap, userType)
    local total = GetGroupFinderUserTypeGroupListingNumRoles(userType)
    local used = 0
    for _, role in ipairs(ROLES) do
        local count = zo_min(snap.roles[role] or 0, total - used)
        SetGroupFinderUserTypeGroupListingRoleCount(userType, role, count)
        used = used + count
    end
    SetGroupFinderUserTypeGroupListingRoleCount(userType, LFG_ROLE_INVALID, total - used)
end

-- Puts a kept listing into one of the game's listing slots (the draft, or the edit copy).
local function Put(snap, userType)
    if GetGroupFinderUserTypeGroupListingCategory(userType) ~= snap.category then
        SetGroupFinderUserTypeGroupListingCategory(userType, snap.category)
    end
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    if snap.primary then SetGroupFinderUserTypeGroupListingPrimaryOption(userType, snap.primary) end
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    SetGroupFinderUserTypeGroupListingGroupSize(userType, snap.size)
    UpdateGroupFinderUserTypeGroupListingOptions(userType)
    -- The place goes in last; setting the size and updating the options put it back to "Any Trial".
    local place = PlaceIndex(snap, userType)
    if place then SetGroupFinderUserTypeGroupListingSecondaryOption(userType, place) end
    SetGroupFinderUserTypeGroupListingTitle(userType, snap.title)
    SetGroupFinderUserTypeGroupListingDescription(userType, snap.desc)
    SetGroupFinderUserTypeGroupListingPlaystyle(userType, snap.playstyle)
    SetGroupFinderUserTypeGroupListingRequiresChampion(userType, snap.champion)
    SetGroupFinderUserTypeGroupListingChampionPoints(userType, snap.cp)
    SetGroupFinderUserTypeGroupListingRequiresVOIP(userType, snap.voip)
    SetGroupFinderUserTypeGroupListingRequiresInviteCode(userType, snap.needsCode)
    if snap.needsCode then SetGroupFinderUserTypeGroupListingInviteCode(userType, snap.code) end
    SetGroupFinderUserTypeGroupListingAutoAcceptRequests(userType, snap.auto)
    SetGroupFinderUserTypeGroupListingEnforceRoles(userType, snap.enforce)
    PutRoles(snap, userType)
end

local function Picked()
    if toolsPick == LAST then return S().gfLastListing end
    return S().gfSaved[toolsPick]
end

local function Hosting()
    return HasGroupListingForUserType(CREATED)
end

-- The slot the game's Create / Edit panel shows (the edit copy while you host).
local function FormSlot()
    return Panel().userTypeData:GetInternalUserType()
end

local function RefreshForm()
    local panel = Panel()
    if panel:GetFragment():IsShowing() then
        panel:UpdateUserType()
        panel:Refresh()
    end
end

local PaintTools  -- below

-- The buttons
local function FillIn()
    local snap = Picked()
    if not snap then return end
    Put(snap, FormSlot())
    RefreshForm()
end

-- Posts a kept listing at once (the strip's Repost, and the Repost key).
function GF.Repost(snap)
    if not snap then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NO_LAST), "bad")
        return
    end
    if Hosting() then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_HOSTING), "bad")
        return
    end
    Put(snap, DRAFT)
    RefreshForm()
    RequestCreateGroupListing()
end

local function SaveForm()
    local snap = Snap(FormSlot())
    if snap.title == "" then return end
    S().gfSaved[snap.title] = snap
    toolsPick = snap.title
    PaintTools()
    QOL.Msg(Text(SI_FURYSQUALITYOFLIFE_GF_LT_SAVED, snap.title))
end

local function DeletePicked()
    if toolsPick == LAST or not S().gfSaved[toolsPick] then return end
    local name = toolsPick
    QOL.Theme.Confirm(GetString(SI_LIBFURY_W_DELETE), Text(SI_FURYSQUALITYOFLIFE_GF_LT_DELETE_ASK, name), GetString(SI_LIBFURY_W_DELETE),
        function()
        S().gfSaved[name] = nil
        toolsPick = LAST
        PaintTools()
    end)
end

-- Title / description color: the whole text in one color (any old color code is taken off first).
-- Colors go through the game's own edit boxes (SetText fires their OnTextChanged, so the game stores
-- the text itself), and an empty box says so instead of doing nothing.
local function FormEdit(which)
    local panel = Panel()
    if which == "title" then return panel.groupTitleEditControl end
    return panel.descriptionEditControl
end

local function ColorText(which)
    local edit = FormEdit(which)
    if Plain(edit:GetText()) == "" then
        PlaySound(SOUNDS.GENERAL_ALERT_ERROR); QOL.Theme.Note(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NO_TEXT), "bad")
        return
    end
    local start = ZO_ColorDef:New(S().gfColors[which] or "ECEAF8")
    SYSTEMS:GetObject("colorPicker"):Show(function(r, g, b)
        local hex = ZO_ColorDef:New(r, g, b):ToHex()
        S().gfColors[which] = hex
        edit:SetText(string.format("|c%s%s|r", hex, Plain(edit:GetText())))
    end, start:UnpackRGB())
end

local function ClearColor(which)
    local edit = FormEdit(which)
    edit:SetText(Plain(edit:GetText()))
end

-- The strip
local function Choices()
    local choices = {}
    if S().gfLastListing then
        choices[#choices + 1] = { id = LAST, label = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_LAST) }
    end
    local names = {}
    for name in pairs(S().gfSaved) do names[#names + 1] = name end
    table.sort(names, function(a, b) return zo_strlower(Plain(a)) < zo_strlower(Plain(b)) end)
    for _, name in ipairs(names) do choices[#choices + 1] = { id = name, label = Plain(name) } end
    if #choices == 0 then
        choices[1] = { id = LAST, label = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_NONE) }
    end
    return choices
end

PaintTools = function()
    if not tools then return end
    if toolsPick ~= LAST and not S().gfSaved[toolsPick] then toolsPick = LAST end
    QOL.Theme.SetDrop(tools.drop, { choices = Choices(), value = toolsPick, allId = false, min = INSIDE_WIDTH,
        tip = GetString(SI_FURYSQUALITYOFLIFE_GF_LT_PICK_TIP),
        onPick = function(id)
            toolsPick = id
            PaintTools()
        end })
    tools.drop:SetWidth(INSIDE_WIDTH)
    local has = Picked() ~= nil
    tools.fill:SetEnabled(has)
    tools.repost:SetEnabled(has and not Hosting())
    tools.delete:SetEnabled(toolsPick ~= LAST and S().gfSaved[toolsPick] ~= nil)
end

local function MakeStrip(name)
    local T = QOL.Theme
    local top = WINDOW_MANAGER:CreateTopLevelWindow(name)
    top:SetDrawTier(DT_LOW)
    top:SetDrawLayer(DL_OVERLAY)
    top:SetMouseEnabled(true)
    top:SetHidden(true)
    top:SetDimensions(STRIP_WIDTH, 300)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", top, CT_BACKDROP)
    bg:SetAnchorFill(top)
    bg:SetEdgeTexture("EsoUI/Art/ChatWindow/chat_BG_edge.dds", 256, 256, 32)
    bg:SetCenterTexture("EsoUI/Art/ChatWindow/chat_BG_center.dds")
    bg:SetInsets(32, 32, -32, -32)
    local r, g, b = T.PANEL:UnpackRGB()
    bg:SetCenterColor(r, g, b, 0.85)
    bg:SetEdgeColor(r, g, b, 0.85)
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", top, CT_LABEL)
    title:SetFont(T.Font(LibFury.FONT_16))
    title:SetColor(T.VIOLET:UnpackRGBA())
    title:SetText(GetString(SI_FURYSQUALITYOFLIFE_GF_LT_TITLE))
    title:SetAnchor(TOPLEFT, top, TOPLEFT, 12, 10)
    return top
end

local function MakeTools()
    if tools then return end
    local T = QOL.Theme
    local name = NAME .. "Tools"
    local top = MakeStrip(name)
    tools = { top = top }
    local y = 36
    local function Below(control, height)
        control:SetAnchor(TOPLEFT, top, TOPLEFT, 12, y)
        control:SetWidth(INSIDE_WIDTH)
        y = y + (height or 30)
        return control
    end
    local function Button(id, text, action, tip, height)
        return Below(T.Button(name .. id, top, GetString(text), action, GetString(tip)), height)
    end
    tools.drop = Below(T.DropDown(name .. "Pick", top), 34)
    tools.fill = Button("Fill", SI_FURYSQUALITYOFLIFE_GF_LT_FILL, FillIn, SI_FURYSQUALITYOFLIFE_GF_LT_FILL_TIP)
    tools.repost = Button("Repost", SI_FURYSQUALITYOFLIFE_GF_LT_REPOST, function() GF.Repost(Picked()) end,
        SI_FURYSQUALITYOFLIFE_GF_LT_REPOST_TIP)
    tools.save = Button("Save", SI_FURYSQUALITYOFLIFE_GF_LT_SAVE, SaveForm, SI_FURYSQUALITYOFLIFE_GF_LT_SAVE_TIP)
    tools.delete = Button("Delete", SI_LIBFURY_W_DELETE, DeletePicked, SI_FURYSQUALITYOFLIFE_GF_LT_DELETE_TIP, 40)
    tools.titleColor = Button("TitleColor", SI_FURYSQUALITYOFLIFE_GF_LT_TITLE_COLOR, function() ColorText("title") end,
        SI_FURYSQUALITYOFLIFE_GF_LT_COLOR_TIP)
    tools.descColor = Button("DescColor", SI_FURYSQUALITYOFLIFE_GF_LT_DESC_COLOR, function() ColorText("desc") end,
        SI_FURYSQUALITYOFLIFE_GF_LT_COLOR_TIP)
    tools.clear = Button("Clear", SI_FURYSQUALITYOFLIFE_GF_LT_CLEAR_COLOR, function()
        ClearColor("title")
        ClearColor("desc")
    end, SI_FURYSQUALITYOFLIFE_GF_LT_CLEAR_COLOR_TIP)
    top:SetHeight(y + 8)
end

-- Following the game's panel
local function OnCreatePanel(_, newState)
    if newState == SCENE_FRAGMENT_SHOWING then
        if not S().gfTools then return end
        MakeTools()
        tools.top:ClearAnchors()
        tools.top:SetAnchor(TOPRIGHT, Panel().control, TOPLEFT, -24, 0)
        PaintTools()
        tools.top:SetHidden(false)
    elseif newState == SCENE_FRAGMENT_HIDING and tools then
        tools.top:SetHidden(true)
    end
end

-- Every listing you post (or change) is kept as the last listing.
local function OnListingMade(_, result)
    if result == GROUP_FINDER_ACTION_RESULT_SUCCESS then
        S().gfLastListing = Snap(CREATED)
    end
    PaintTools()
end

local toolsOn = false
function GF.ToolsWatch(on)
    if on == toolsOn then return end
    toolsOn = on
    local fragment = Panel():GetFragment()
    if on then
        fragment:RegisterCallback("StateChange", OnCreatePanel)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Made", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT, OnListingMade)
        EVENT_MANAGER:RegisterForEvent(NAME .. "Edited", EVENT_GROUP_FINDER_UPDATE_GROUP_LISTING_RESULT, OnListingMade)
    else
        fragment:UnregisterCallback("StateChange", OnCreatePanel)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Made", EVENT_GROUP_FINDER_CREATE_GROUP_LISTING_RESULT)
        EVENT_MANAGER:UnregisterForEvent(NAME .. "Edited", EVENT_GROUP_FINDER_UPDATE_GROUP_LISTING_RESULT)
        if tools then tools.top:SetHidden(true) end
    end
end

-- Key: post the last listing again.
function QOL.GroupFinderRepost()
    if not S().gf then return end
    GF.Repost(S().gfLastListing)
end
