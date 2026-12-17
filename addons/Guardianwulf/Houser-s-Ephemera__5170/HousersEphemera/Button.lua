-- Houser's Ephemera: the on-screen button, so nobody needs slash commands.
-- A small parchment icon appears in homes that have papers (and in homes you can decorate), with a count
-- of papers found here. Click it for a menu: your collection, this home's papers, write, share, import,
-- glows on/off. Drag it anywhere; it remembers where you put it.
local HE = HousersEphemera
local B = {}
HE.Button = B

local function say(msg) d("|c9fd6ff[Ephemera]|r " .. msg) end
local btn

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

local function canEdit()
    return IsOwnerOfCurrentHouse() or (HasAnyEditingPermissionsForCurrentHouse and HasAnyEditingPermissionsForCurrentHouse())
end

-- how many papers this home has, and how many of them you've found
local function tally()
    local key = HE.HouseKey()
    local total = 0
    for _, e in ipairs(HE.papers) do if HE.GetPaperSpec(e.n) then total = total + 1 end end
    local found = 0
    local f = HE.sv.found[key] or {}
    for _, e in ipairs(HE.papers) do if HE.GetPaperSpec(e.n) and f[e.n] then found = found + 1 end end
    return found, total
end

local function showMenu()
    ClearMenu()
    local key = HE.HouseKey()
    AddMenuItem("Your collection", function() HE.Collection.Open() end)
    if HE.sv.found[key] and next(HE.sv.found[key]) then
        AddMenuItem("Papers in this home", function() HE.Collection.OpenHome(key) end)
    end
    if canEdit() then
        AddMenuItem("Write a paper", function() HE.Editor.Open() end)
        AddMenuItem("Share this home's papers", function() HE.Share.OpenExport() end)
    end
    AddMenuItem("Import a code", function() HE.Share.OpenImport() end)
    AddMenuItem(HE.sv.sparkles ~= false and "Turn glows off" or "Turn glows on", function()
        HE.sv.sparkles = not (HE.sv.sparkles ~= false)
        say("Glows on papers " .. (HE.sv.sparkles and "on." or "off."))
    end)
    AddMenuItem("Hide this button", function()
        HE.sv.buttonHidden = true
        B.Refresh()
        say("Button hidden. Bring it back with /ephemera button (or from the Keybindings: Open your collection).")
    end)
    ShowMenu(btn)
end

local function tooltip(control)
    local found, total = tally()
    local text
    if total > 0 then
        text = string.format("Houser's Ephemera\n%d of %d paper%s found in this home.\nClick for the menu. Drag to move.", found, total, total == 1 and "" or "s")
    else
        text = "Houser's Ephemera\nNo papers in this home yet.\nClick to write one. Drag to move."
    end
    InitializeTooltip(InformationTooltip, control, TOP, 0, 8)
    SetTooltipText(InformationTooltip, text)
end

local function build()
    btn = WINDOW_MANAGER:CreateTopLevelWindow("HousersEphemeraButton")
    btn:SetDimensions(52, 52)
    btn:SetMouseEnabled(true)
    btn:SetMovable(true)
    btn:SetClampedToScreen(true)
    btn:SetHidden(true)
    local pos = HE.sv.buttonPos
    if pos then btn:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos.x, pos.y)
    else btn:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -250, -150) end   -- near EHT's button by default
    btn.icon = WINDOW_MANAGER:CreateControl(nil, btn, CT_TEXTURE)
    btn.icon:SetTexture(HE.TEX .. "icon_paper.dds")
    btn.icon:SetAnchorFill(btn)
    btn.count = WINDOW_MANAGER:CreateControl(nil, btn, CT_LABEL)
    btn.count:SetFont("ZoFontGameShadow")
    btn.count:SetAnchor(TOP, btn, BOTTOM, 0, -2)
    local downX, downY
    btn:SetHandler("OnMouseEnter", function(self) self.icon:SetColor(1, 0.92, 0.75, 1); tooltip(self) end)
    btn:SetHandler("OnMouseExit", function(self) self.icon:SetColor(1, 1, 1, 1); ClearTooltip(InformationTooltip) end)
    btn:SetHandler("OnMouseDown", function(self) downX, downY = self:GetLeft(), self:GetTop() end)
    btn:SetHandler("OnMouseUp", function(self, button, upInside)
        local moved = downX and (math.abs(self:GetLeft() - downX) + math.abs(self:GetTop() - downY) > 4)
        if moved then
            HE.sv.buttonPos = { x = self:GetLeft(), y = self:GetTop() }
        elseif upInside then
            ClearTooltip(InformationTooltip)
            showMenu()
        end
    end)
    -- 1.3.0 (DreamerEternal888, Dec 14 2026: with the UI hidden for a screenshot, the icon stayed on screen,
    -- "blinking like crazy"). The button showed and hid itself, so it never knew the game had hidden the UI, and
    -- every refresh switched it back on. Now it's a HUD fragment, like the game's own HUD pieces: the game shows
    -- it only in the normal game view and hides it with everything else; we only say whether it's wanted here.
    if ZO_HUDFadeSceneFragment and HUD_SCENE and HUD_UI_SCENE then
        B.frag = ZO_HUDFadeSceneFragment:New(btn)
        B.frag:SetHiddenForReason("HousersEphemera", true)
        HUD_SCENE:AddFragment(B.frag)
        HUD_UI_SCENE:AddFragment(B.frag)
    end
end

-- shown in a home that has papers you can read, or in a home you can decorate; only in the normal game view
function B.Refresh()
    if not btn then
        if GetCurrentZoneHouseId() == 0 then return end
        build()
    end
    local inHome = GetCurrentZoneHouseId() ~= 0
    local found, total = 0, 0
    if inHome then found, total = tally() end
    local wanted = inHome and not HE.sv.buttonHidden and (total > 0 or canEdit())
    local show
    if B.frag then
        B.frag:SetHiddenForReason("HousersEphemera", not wanted)
        show = wanted
    else
        local view = SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
        show = wanted and view
        btn:SetHidden(not show)
    end
    if show then
        if total > 0 then
            btn.count:SetText(string.format("%s%d/%d|r", found >= total and "|cffd27f" or "|cffffff", found, total))
        else
            btn.count:SetText("")
        end
    end
end
