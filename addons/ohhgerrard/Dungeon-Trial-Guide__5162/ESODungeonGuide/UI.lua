local G = ESODungeonGuide
local wm = WINDOW_MANAGER
local accent = { 0.78, 0.66, 0.44, 1 }
local brass = { 0.56, 0.46, 0.30, 1 }
local tint = { 0.224, 0.199, 0.157, 1 }
local ink = {0.925,0.89,0.82,1}
local muted = {0.72,0.76,0.80,1}
local surface = {0.065,0.077,0.095,1}
local edge = {0.17,0.20,0.24,1}
local function blizz() return G.saved and G.saved.theme and G.saved.theme.ui == "Blizz" end
local plainFonts = {
    ZoFontGame="$(MEDIUM_FONT)|$(KB_18)", ZoFontGameBold="$(BOLD_FONT)|$(KB_18)",
    ZoFontGameSmall="$(BOLD_FONT)|$(KB_13)", ZoFontWinH2="$(BOLD_FONT)|$(KB_24)",
    ZoFontWinH4="$(BOLD_FONT)|$(KB_18)",
}
local function skinFont(c, font)
    c.originalFont=font or c.originalFont or "ZoFontGame"
    c:SetFont(blizz() and (plainFonts[c.originalFont] or c.originalFont) or c.originalFont)
end
local roles = { "Everyone", "Tank", "Healer", "DPS" }
-- ESO reports rendered control dimensions including inherited scale. All
-- layout calculations below use unscaled units before setting dimensions.
local function logicalWidth(c) return c:GetWidth() / c:GetScale() end
local function logicalHeight(c) return c:GetHeight() / c:GetScale() end
local function labelWidth(c, w)
    c:SetDimensionConstraints(w, 0, w, 0)
    c:SetWidth(w)
end
local function fit(c, text, w)
    -- Native labels need a width constraint to wrap their intrinsic text size.
    -- Keep height unconstrained so the complete paragraph determines card height.
    c:SetText(""); labelWidth(c, w); c:SetHeight(0); c:SetMaxLineCount(0)
    c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
    c:SetText(text)
    local _, height = ZO_LabelUtils_GetTextDimensions(text, c:GetFont(), w)
    height = math.max(c:GetFontHeight(), height) + 2
    c:SetHeight(height)
    -- Font pixel rounding at inherited scale can add a wrapped line compared
    -- with the root measurement label. Ask the actual label before finishing.
    while c:WasTruncated() and height < 20000 do
        height = height + c:GetFontHeight() + 2
        c:SetHeight(height)
    end
end

local function backdrop(parent, color)
    local c = wm:CreateControl(nil, parent, CT_BACKDROP)
    c:SetAnchorFill()
    c.originalColor = color or { 0.035, 0.043, 0.055, 0.99 }
    c:SetCenterColor(unpack(c.originalColor))
    c:SetEdgeColor(unpack(brass))
    c:SetEdgeTexture("", 1, 1, 1)
    G.themeBorders = G.themeBorders or {}
    G.themeBorders[#G.themeBorders + 1] = c
    return c
end
local function label(parent, text, x, y, width, font)
    local c = wm:CreateControl(nil, parent, CT_LABEL)
    skinFont(c,font or "ZoFontGame")
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetColor(unpack(ink))
    G.skinLabels = G.skinLabels or {}; G.skinLabels[#G.skinLabels+1] = c
    fit(c, text, width)
    return c
end
local function button(parent, text, x, y, width, action, height)
    local c = wm:CreateControl(nil, parent, CT_BUTTON)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetDimensions(width, height or 34)
    c:SetMouseEnabled(true)
    c.bg = backdrop(c, surface); c.bg.skinKind="button"; c.bg.owner=c
    c.art=wm:CreateControl(nil,c,CT_TEXTURE); c.art:SetAnchorFill(); c.art:SetMouseEnabled(false); c.art:SetHidden(true)
    c.caption = label(c, text, 10, 5, width - 20, "ZoFontGame")
    c.action = action
    c:SetHandler("OnClicked", function() G.navigationFocus = false; if c.action then c.action() end; if G.focus then G:Highlight() end end)
    c:SetHandler("OnMouseWheel", function(_, delta) if c.panel then G:Scroll(c.panel, -delta * 65) end end)
    -- Mouse movement must never make another option look selected.
    c:SetHandler("OnMouseEnter", function()
        if G.navigationFocus then G.navigationFocus = false; G:Highlight() end
    end)
    return c
end
local function scroll(parent, x, y, width, height)
    local c = wm:CreateControl(nil, parent, CT_SCROLL)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    c:SetDimensions(width, height)
    c:SetMouseEnabled(true)
    c:SetScrollBounding(SCROLL_BOUNDING_CONTAINED)
    c.child = wm:CreateControl(nil, c, CT_CONTROL)
    c.child:SetAnchor(TOPLEFT, c, TOPLEFT, 0, 0)
    c.child:SetDimensions(width, 1)
    c.offset, c.contentHeight, c.viewport = 0, 1, height
    c.track = wm:CreateControl(nil, parent, CT_BACKDROP)
    c.track:SetAnchor(TOPLEFT, c, TOPRIGHT, -3, 0)
    c.track:SetWidth(3); c.track:SetCenterColor(0.15,0.18,0.22,1)
    c.track:SetEdgeColor(0,0,0,0); c.track:SetMouseEnabled(false)
    c.thumb = wm:CreateControl(nil, c.track, CT_BACKDROP)
    c.thumb:SetWidth(3); c.thumb:SetCenterColor(unpack(accent)); c.thumb:SetEdgeColor(0,0,0,0)
    c.thumb:SetMouseEnabled(false)
    c:SetHandler("OnMouseWheel", function(_, delta) G:Scroll(c, -delta * 65) end)
    return c
end

function G:Scroll(panel, amount)
    if not panel then return end
    panel.offset = math.max(0, math.min(math.max(0, panel.contentHeight - panel.viewport), panel.offset + amount))
    panel:SetVerticalScroll(panel.offset)
    if panel.track then
        local overflow = panel.contentHeight > panel.viewport
        panel.track:SetHidden(not overflow or panel:IsHidden())
        panel.track:SetHeight(panel.viewport)
        local thumbHeight = math.min(panel.viewport, math.max(24, panel.viewport * panel.viewport / math.max(1,panel.contentHeight)))
        local top = overflow and panel.offset / (panel.contentHeight-panel.viewport) * (panel.viewport-thumbHeight) or 0
        panel.thumb:ClearAnchors(); panel.thumb:SetAnchor(TOPLEFT,panel.track,TOPLEFT,0,top)
        panel.thumb:SetHeight(thumbHeight); panel.thumb:SetCenterColor(unpack(accent))
    end
end

function G:ClearDynamic()
    for _, c in ipairs(self.dynamic or {}) do
        c:SetHidden(true)
        if c.thumbnail then c.thumbnail:SetTexture(""); c.thumbnail:SetHidden(true) end
    end
    -- Reuse controls across render passes; controls do not accumulate with browsing.
    self.dynamic, self.poolUsed = {}, { label = 0, button = 0 }
    self.focus = { {}, {}, {} }
    -- Toolbar and instance rows share the navigation region; details are the second region.
end

function G:Item(kind, panel, text, y, action, minHeight)
    local poolKey = panel == self.list and "list" or "detail"
    local key = poolKey .. kind
    self.pools[key] = self.pools[key] or {}
    self.poolUsed[key] = (self.poolUsed[key] or 0) + 1
    local index = self.poolUsed[key]
    local c = self.pools[key][index]
    local width = logicalWidth(panel) - 12
    if not c then
        c = kind == "button" and button(panel.child, "", 0, 0, width, action) or label(panel.child, "", 0, 0, width)
        self.pools[key][index] = c
    end
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT, panel.child, TOPLEFT, 4, y)
    c:SetWidth(width)
    c:SetHidden(false)
    c.y, c.panel = y, panel
    if kind == "button" then
        fit(c.caption, text, width - 20)
        c:SetHeight(math.max(minHeight or 38, logicalHeight(c.caption) + 12))
        c.action = action
        local pane = panel == self.list and 2 or 3
        self.focus[pane][#self.focus[pane] + 1] = c
    else
        fit(c, text, width)
        c:SetHeight(logicalHeight(c) + 6)
    end
    self.dynamic[#self.dynamic + 1] = c
    return y + logicalHeight(c) + 8
end

-- Pooled cards: title, action text and a small index, with no one-line clipping.
function G:Tile(panel, title, body, y, action, selected, number, encounter)
    local key = panel == self.list and "listTile" or "detailTile"
    self.pools[key] = self.pools[key] or {}
    self.poolUsed[key] = (self.poolUsed[key] or 0) + 1
    local c = self.pools[key][self.poolUsed[key]]
    if not c then
        c = button(panel.child, "", 0, 0, 100, nil)
        skinFont(c.caption,"ZoFontGameBold")
        c.body = label(c, "", 16, 0, 100)
        c.number = label(c, "", 12, 13, 30, "ZoFontWinH4")
        self.pools[key][self.poolUsed[key]] = c
    end
    local w, inset = logicalWidth(panel) - 12, number and 48 or 16
    local thumbnail = encounter ~= nil
    if thumbnail then inset=78 end
    if thumbnail and not c.thumbnail then
        c.thumbnail=wm:CreateControl(nil,c,CT_TEXTURE)
        c.thumbnail:SetAnchor(TOPLEFT,c,TOPLEFT,8,8); c.thumbnail:SetDimensions(58,58)
        c.thumbnail:SetMouseEnabled(false)
    end
    if c.thumbnail then
        local photo = encounter and self.portraits[encounter.id]
        photo = photo and photo.members and photo.members[1]
        c.thumbnail:SetTexture(thumbnail and (photo and photo.texture or "EsoUI/Art/Journal/Gamepad/gp_questTypeIcon_dungeon.dds") or "")
        c.thumbnail:SetHidden(not thumbnail)
    end
    c:ClearAnchors(); c:SetAnchor(TOPLEFT, panel.child, TOPLEFT, 4, y)
    c:SetWidth(w); c:SetHidden(false); c.action = action; c.selected = selected
    c:SetMouseEnabled(action ~= nil)
    c.caption:ClearAnchors(); c.caption:SetAnchor(TOPLEFT, c, TOPLEFT, inset, 12)
    fit(c.caption, title, w - inset - 16)
    c.caption:SetColor(unpack(selected and accent or ink))
    c.number:SetHidden(not number or thumbnail); c.number:SetText(number or ""); c.number:SetColor(unpack(accent))
    local by = 14 + logicalHeight(c.caption)
    c.body:ClearAnchors(); c.body:SetAnchor(TOPLEFT, c, TOPLEFT, inset, by)
    c.body:SetHidden(not body or body == ""); fit(c.body, body or "", w - inset - 16)
    c.body:SetColor(unpack(muted))
    c:SetHeight(math.max(thumbnail and 74 or 0,by + ((body and body ~= "") and logicalHeight(c.body) + 4 or 0) + 12))
    c.bg:SetCenterColor(unpack(selected and tint or surface))
    c.bg:SetEdgeColor(unpack(selected and accent or edge))
    c.y, c.panel = y, panel
    self.dynamic[#self.dynamic + 1] = c
    if action then local pane = panel == self.list and 2 or 3; self.focus[pane][#self.focus[pane]+1] = c end
    return y + logicalHeight(c) + 10
end

function G:Section(title, text, y, key)
    if type(text) == "table" then text = table.concat(text, "\n\n") end
    local opened = self.saved.expanded[key] == true
    y = self:Item("button", self.detail, (opened and "-  " or "+  ") .. title, y, function()
        self.saved.expanded[key] = not self.saved.expanded[key]
        self:Render(true)
    end)
    if opened then y = self:Item("label", self.detail, text, y) end
    return y
end

function G:Render(keepScroll)
    if not self.window then return end
    self:ClearDynamic(); self.header:SetHidden(true); self.roleBar:SetHidden(true)
    local v = self.saved.journal
    local e, instance = self:GetEncounter(v.instance, v.encounter)
    self.difficulty.caption:SetText(v.difficulty .. "  >")
    self.auto.caption:SetText("Auto cards: " .. (self.saved.autoCards and "On" or "Off"))
    self.breadcrumb:SetText(instance and v.screen == "encounter" and instance.name or (v.category == "trial" and "Trials" or v.category == "dungeon" and "Dungeons" or "Your next pull, made simple."))
    self.backButton.caption:SetText(v.screen == "encounter" and "<  All " .. (v.category == "trial" and "trials" or "dungeons") or "Choose an instance")
    self.backButton:SetHidden(v.screen ~= "encounter")
    self.searchBg:SetHidden(v.screen == "home")
    self.searchButton:SetHidden(v.screen == "home")
    self.listHeading:SetText(v.screen == "encounter" and "ENCOUNTERS" or v.category == "trial" and "TRIALS" or "DUNGEONS")
    self.dungeonTab.selected = v.category == "dungeon"
    self.trialTab.selected = v.category == "trial"
    self.shareButton:SetHidden(not e or v.screen ~= "encounter" or self.settingsOpen == true)
    for _, b in ipairs(self.toolbar) do if not b:IsHidden() then self.focus[2][#self.focus[2]+1] = b end end
    if not self.shareButton:IsHidden() then self.focus[3][#self.focus[3]+1] = self.shareButton end
    local ly, dy = 0, 0
    if v.screen == "home" or not v.category then
        ly=self:Tile(self.list,"Dungeons","4-player adventures",ly,function() self:Category("dungeon") end)
        ly=self:Tile(self.list,"Trials","12-player raids",ly,function() self:Category("trial") end)
        if not self.settingsOpen then
            dy=self:Tile(self.detail,"Know the fight. Make the pull.","Choose a dungeon or trial, select your boss, then read the actions for your role.",dy)
            dy=self:Tile(self.detail,"Quick to read","Boss actions stay visible. Open a mechanic only when you need its cues and consequences.",dy)
            dy=self:Item("button",self.detail,"Position my encounter card",dy,function() self:PreviewCard() end)
        end
    elseif v.screen == "list" or not instance then
        local destinations=self:Search(v.category,self.query or "")
        for _, inst in ipairs(destinations) do
            local target=inst
            ly=self:Tile(self.list,inst.name,tostring(#inst.encounters).." encounters",ly,function() self:SelectInstance(target) end)
        end
        if ly==0 then ly=self:Item("label",self.list,"No matches. Try another name.",ly) end
        if not self.settingsOpen then
            if blizz() then dy=self:DestinationGrid(destinations)
            else dy=self:Tile(self.detail,"Pick your destination","Search by dungeon, trial, or boss name. Your live encounter card stays independent of what you browse here.",dy) end
        end
    else
        ly=self:Item("button",self.list,"Overview",ly,function() v.encounter=nil; self:Render() end)
        for n,encounter in ipairs(instance.encounters) do
            local target=encounter
            ly=self:Tile(self.list,encounter.name,encounter.optional and "Optional encounter" or "",ly,function()
                v.encounter=target.id; v.difficulty=self.Difficulty(target,v.difficulty)
                self.settingsOpen=false; self.detail.offset=0; self:Render(true)
            end,e==encounter,string.format("%02d",n),encounter)
        end
        if not self.settingsOpen then
            if not e then
                dy=self:Tile(self.detail,instance.name,"Choose a boss from the encounter order on the left.",dy)
                if instance.prerequisites then dy=self:Tile(self.detail,"Before you begin",instance.prerequisites,dy) end
                dy=self:Tile(self.detail,"Sets in this "..(instance.category=="trial" and "trial" or "dungeon"),self:LootOverview(instance),dy)
            elseif not e.mechanics or not (e.summary and e.summary[v.difficulty]) then
                dy=self:EncounterHeader(e)
                dy=self:Tile(self.detail,"Guidance not ready for this difficulty","Choose another difficulty. Group sharing is unavailable for this selection.",dy)
            else
                dy=self:EncounterHeader(e)
                if not self.BuildSummary(e,v.difficulty,350) then
                    dy=self:Item("label",self.detail,"Some details are still unconfirmed. Group sharing is unavailable.",dy)
                end
                dy=self:Tile(self.detail,"THE FIGHT",e.overview,dy)
                dy=self:RoleControls(dy)
                local roleText=e.roles.Everyone
                if v.role~="Everyone" then roleText=e.roles[v.role] .. "\n\nFor everyone: " .. roleText end
                dy=self:Tile(self.detail,v.role=="Everyone" and "GROUP PRIORITY" or "YOUR JOB  /  "..string.upper(v.role),roleText,dy)
                if v.difficulty=="Hard Mode" then dy=self:Tile(self.detail,"HARD MODE",e.variants[v.difficulty] or "",dy)
                elseif self:UsefulVariant(e.variants[v.difficulty]) then dy=self:Tile(self.detail,string.upper(v.difficulty),e.variants[v.difficulty],dy) end
                for n,m in ipairs(e.mechanics) do
                    if self.MechanicApplies(m,v.difficulty) then
                        local key=e.id..":m"..n
                        local opened=self.saved.expanded[key]==true
                        dy=self:Tile(self.detail,(opened and "-  " or "+  ")..m.name,m.response,dy,function() self.saved.expanded[key]=not self.saved.expanded[key]; self:Render(true) end)
                        if opened then
                            local text="Watch for: "..m.tell.."\nWho: "..m.affects.."\nIf missed: "..m.failure
                            if m.aoe then text=text.."\nPosition: "..m.aoe end
                            dy=self:Item("label",self.detail,text,dy)
                        end
                    end
                end
                dy=self:Section("Phases & group assignments",e.phases,dy,e.id..":phases")
                if e.diagram then dy=self:Section("Positioning",e.diagram,dy,e.id..":diagram") end
            end
            if e then dy=self:Section("Loot",self:BossLoot(instance,e,v.difficulty),dy,e.id..":loot") end
        end
    end
    self.list.contentHeight,self.detail.contentHeight=ly,dy
    self.list.child:SetHeight(math.max(1,ly)); self.detail.child:SetHeight(math.max(1,dy))
    if not keepScroll then self.list.offset,self.detail.offset=0,0 end
    self:Scroll(self.list,0); self:Scroll(self.detail,0); self:SkinUI(); self:Highlight()
end

function G:UsefulVariant(text)
    if not text or text=="" then return false end
    -- Hide editorial boilerplate only. Actual encounter differences remain visible.
    local boilerplate={
        "The reviewed walkthrough explicitly covers Normal and Veteran. Follow the common mechanics below; Hard Mode additions are excluded.",
        "Use the same responses on Veteran; failures are less forgiving.",
        "Use the mechanics below on Normal.",
        "Veteran mechanics cross-checked against the full Alcast walkthrough.",
    }
    for _,v in ipairs(boilerplate) do if text==v then return false end end
    return true
end

function G:Highlight()
    for _, b in ipairs(self.cardButtons or {}) do
        b.focused = false
        b.bg:SetEdgeColor(unpack(edge))
        b.bg:SetCenterColor(unpack(surface))
    end
    for _, pane in ipairs(self.focus or {}) do
        for _, b in ipairs(pane) do
            b.focused = false
            b.bg:SetEdgeColor(unpack(edge))
            b.bg:SetCenterColor(unpack(surface))
            if b.selected then b.bg:SetEdgeColor(unpack(accent)); b.bg:SetCenterColor(unpack(tint)) end
        end
    end
    local pane = self.cardInteraction and self.cardButtons or (self.focus[self.focusPane or 1] or {})
    self.focusIndex = math.max(1, math.min(#pane, self.focusIndex or 1))
    local b = pane[self.focusIndex]
    if b and self.navigationFocus then
        b.focused = true
        -- A neutral outline identifies controller focus without selection tint.
        if not b.selected then b.bg:SetEdgeColor(0.72, 0.76, 0.80, 1) end
    end
end

function G:Navigate(action)
    if not self.scene:IsShowing() then return end
    self.navigationFocus = true
    if self.search:HasFocus() then
        if action == "back" or action == "activate" then self.search:LoseFocus() end
        return
    end
    if action == "dungeons" then self:Category("dungeon"); return end
    if action == "trials" then self:Category("trial"); return end
    if action == "back" then self:Back(); return end
    if action == "role" then self:CycleRole(); return end
    if action == "difficulty" then
        self:CycleDifficulty(self.cardInteraction and self:CardView() or self.saved.journal)
        self:Render(true); self:RenderCard(); return
    end
    if action == "up" then self.focusIndex = (self.focusIndex or 1) - 1
    elseif action == "down" then self.focusIndex = (self.focusIndex or 1) + 1
    elseif action == "left" then self.focusPane = math.max(2, (self.focusPane or 2) - 1); self.focusIndex = 1
    elseif action == "right" then self.focusPane = math.min(3, (self.focusPane or 1) + 1); self.focusIndex = 1
    elseif action == "scrollup" or action == "scrolldown" then
        self:Scroll(self.cardInteraction and self.card.scroll or (self.focusPane == 2 and self.list or self.detail), action == "scrollup" and -160 or 160); return
    elseif action == "activate" then
        local pane = self.cardInteraction and self.cardButtons or self.focus[self.focusPane or 1]
        local b = pane and pane[self.focusIndex or 1]
        if b and b.action then b.action() end
        return
    end
    self:Highlight()
    local pane = self.cardInteraction and self.cardButtons or self.focus[self.focusPane or 1]
    local b = pane and pane[self.focusIndex]
    if b and b.panel then
        if b.y < b.panel.offset then self:Scroll(b.panel, b.y - b.panel.offset)
        elseif b.y + logicalHeight(b) > b.panel.offset + b.panel.viewport then
            self:Scroll(b.panel, b.y + logicalHeight(b) - b.panel.offset - b.panel.viewport)
        end
    end
end

function G:Category(category)
    self.settingsOpen = false
    local v = self.saved.journal
    self.saved.categories = self.saved.categories or {}
    if v.category and v.screen ~= "home" then
        self.saved.categories[v.category] = { instance = v.instance, encounter = v.encounter, screen = v.screen, difficulty = v.difficulty, role = v.role }
    end
    local remembered = self.saved.categories[category]
    v.category, v.screen, v.instance, v.encounter = category, "list", nil, nil
    if remembered then
        for key, value in pairs(remembered) do v[key] = value end
    end
    if v.screen == "home" then v.screen = "list"; v.instance = nil; v.encounter = nil end
    self.query = ""; self.search:SetText("")
    self.focusPane, self.focusIndex = 2, 1
    self:Render()
end
function G:SelectInstance(instance)
    local v = self.saved.journal
    self.settingsOpen = false
    v.instance, v.encounter, v.screen, v.category = instance.id, instance.encounters[1] and instance.encounters[1].id, "encounter", instance.category
    v.difficulty = self.Difficulty(instance.encounters[1], v.difficulty)
    self:Render()
end
function G:Back()
    local v = self.saved.journal
    if self.settingsOpen then self.settingsOpen=false; self:Render()
    elseif self.cardInteraction then self:Close()
    elseif v.screen == "encounter" then v.screen = "list"; self:Render()
    elseif v.screen == "list" then v.screen = "home"; self:Render()
    else self:Close() end
end
function G:CycleRole(forCard)
    local cardRole = forCard or self.cardInteraction
    local view = cardRole and self.saved.card or self.saved.journal
    local choices = cardRole and { "Auto", "Everyone", "Tank", "Healer", "DPS" } or roles
    for i, role in ipairs(choices) do if role == view.role then view.role = choices[i % #choices + 1]; break end end
    self:Render(true); self:RenderCard()
end
function G:OpenLive()
    local cardView = self:CardView()
    if not cardView.encounter then return end
    local v = self.saved.journal
    v.instance, v.encounter, v.difficulty = cardView.instance, cardView.encounter, cardView.difficulty
    v.category, v.screen = self.byId[v.instance].category, "encounter"
    self.cardInteraction = false
    self.cardPreview = nil
    self.settingsOpen = false
    self.window:SetHidden(false)
    self:Render()
    self:RenderCard()
    SCENE_MANAGER:Show("ESODungeonGuideScene")
end
function G:CardView()
    return self.cardPreview or self.live
end
function G:PreviewCard()
    local e, instance = self:GetEncounter(self.saved.journal.instance, self.saved.journal.encounter)
    if not e or not e.mechanics then instance = self.byId["fungal-grotto-i"]; e = instance.encounters[1] end
    local difficulty = self.Difficulty(e, self.saved.journal.difficulty)
    if not e.summary[difficulty] then difficulty = e.summary.Veteran and "Veteran" or "Normal" end
    self:Close()
    self.cardPreview = { instance = instance.id, encounter = e.id, difficulty = difficulty }
    self.cardInteraction, self.focusIndex = true, 1
    SCENE_MANAGER:Show("ESODungeonGuideScene")
    self.window:SetHidden(true)
    self:RenderCard(); self:Highlight()
end
function G:Toggle()
    if self.scene:IsShowing() then self:Close(); return end
    self.cardInteraction = false
    self.window:SetHidden(false)
    self:Render()
    SCENE_MANAGER:Show("ESODungeonGuideScene")
end
function G:InteractCard()
    if self.scene:IsShowing() then self:Close(); return end
    if not self.live.encounter or self.live.completed then self:Notify("No current supported encounter card."); return end
    self.live.minimized, self.live.dismissed = false, false
    self.cardInteraction, self.focusIndex = true, 1
    SCENE_MANAGER:Show("ESODungeonGuideScene")
    self.window:SetHidden(true)
    self:RenderCard(); self:Highlight()
end
function G:Close()
    if self.scene and self.scene:IsShowing() then SCENE_MANAGER:Hide("ESODungeonGuideScene") end
end

function G:DismissCard()
    self:CardView().dismissed = true
    if self.cardInteraction then self:Close() end
    self:RenderCard()
end

function G:MinimizeCard()
    local view = self:CardView()
    view.minimized = not view.minimized
    if self.cardInteraction and not self.cardPreview then self:Close() end
    self:RenderCard()
end

function G:RenderCard()
    if not self.card or not self.live then return end
    local view = self:CardView()
    local e = self:GetEncounter(view.instance, view.encounter)
    local show = (self.saved.autoCards or self.cardInteraction) and e and e.mechanics and not view.dismissed and not view.completed and not view.ended
    self.card:SetHidden(not show)
    if not show then
        self.card.portrait:SetTexture("")
        self.card.portraitFrame:SetHidden(true)
        self.card:SetClampedToScreenInsets(0,0,0,0)
        if self.cardInteraction then self:Close() end
        return
    end
    if self.cardAdjusting then return end
    local key = tostring(view.instance)..":"..tostring(view.encounter)..":"..tostring(view.attempt)
    if self.card.encounterKey ~= key then self.card.scroll.offset = 0; self.card.encounterKey = key end
    self.card.title:SetText((self.cardPreview and "PREVIEW / " or "") .. e.name)
    local width = logicalWidth(self.card)
    local photo = self:GetPortrait(e, true)
    local showPhoto = photo and not view.minimized
    local isBlizz=blizz()
    local titleY = isBlizz and 20 or (showPhoto and 92 or 10)
    local titleX = isBlizz and showPhoto and 112 or 16
    local photoSize = isBlizz and 88 or 160
    self.card.portraitFrame:SetDimensions(photoSize,photoSize)
    self.card.portrait:SetDimensions(photoSize-4,photoSize-4)
    self.card.portraitFrame:SetHidden(not showPhoto)
    self.card.portraitFrame:ClearAnchors()
    self.card.portraitFrame:SetAnchor(TOPLEFT,self.card,TOPLEFT,isBlizz and 12 or (width-160)/2,isBlizz and 12 or -80)
    self.card:SetClampedToScreenInsets(0,showPhoto and not isBlizz and -84 or 0,0,0)
    self.card.portrait:SetHidden(not showPhoto)
    self.card.portrait:SetTexture(showPhoto and photo.texture or "")
    self.card.title:ClearAnchors()
    self.card.title:SetAnchor(TOPLEFT,self.card,TOPLEFT,titleX,titleY)
    fit(self.card.title, self.card.title:GetText(), width - titleX - 16)
    self.card.drag:ClearAnchors()
    self.card.drag:SetAnchor(TOPLEFT,self.card,TOPLEFT,4,titleY-6)
    self.card.drag:SetAnchor(TOPRIGHT,self.card,TOPRIGHT,-4,titleY-6)
    self.card.subtitle:ClearAnchors()
    self.card.subtitle:SetAnchor(TOPLEFT,self.card,TOPLEFT,titleX,titleY+logicalHeight(self.card.title)+4)
    fit(self.card.subtitle,view.difficulty .. "  /  " .. self:CardRole(),width-titleX-16)
    self.card.subtitle:SetHidden(view.minimized==true)
    self.card.body:ClearAnchors()
    self.card.body:SetAnchor(TOPLEFT, self.card.scroll.child, TOPLEFT, 0, 26)
    local role = self:CardRole()
    local summary = e.summary and e.summary[view.difficulty]
    local reminders = {}
    for n = 1, math.min(3, #(summary or {})) do reminders[#reminders + 1] = "- " .. summary[n] end
    fit(self.card.body,summary and table.concat(reminders,"\n") or "This difficulty has no verified summary.",width-40)
    local roleY=26+logicalHeight(self.card.body)+18
    self.card.roleHeading:ClearAnchors();self.card.roleHeading:SetAnchor(TOPLEFT,self.card.scroll.child,TOPLEFT,0,roleY)
    fit(self.card.roleHeading,role .. (self.saved.card.role=="Auto" and " (queued role)" or " (manual)"),width-40)
    self.card.roleBody:ClearAnchors();self.card.roleBody:SetAnchor(TOPLEFT,self.card.scroll.child,TOPLEFT,0,roleY+logicalHeight(self.card.roleHeading)+6)
    fit(self.card.roleBody,summary and e.roles[role] or "Role advice is unavailable for this difficulty.",width-40)
    local contentHeight=roleY+logicalHeight(self.card.roleHeading)+6+logicalHeight(self.card.roleBody)+4
    local height = self.saved.card.height
    local top = titleY+logicalHeight(self.card.title)+logicalHeight(self.card.subtitle)+22
    if isBlizz and showPhoto then top=math.max(116,top) end
    self.card.banner:SetHeight(top-8); self.card.banner:SetHidden(not isBlizz)
    local footer=84
    height=math.min(height,math.max(260,top+contentHeight+footer+12))
    height=math.max(height,top+footer+60)
    local bottom = height - footer
    self.card.scroll:ClearAnchors(); self.card.scroll:SetAnchor(TOPLEFT, self.card, TOPLEFT, 16, top)
    self.card.scroll:SetDimensions(width - 32, math.max(30, bottom - top - 12))
    self.card.scroll.child:SetDimensions(width - 32, contentHeight)
    self.card.scroll.contentHeight, self.card.scroll.viewport = contentHeight, math.max(30, bottom - top - 12)
    self:Scroll(self.card.scroll, 0)
    local buttonWidth = (width - 36) / 2
    for i, b in ipairs(self.cardButtons) do
        b:ClearAnchors()
        b:SetAnchor(TOPLEFT, self.card, TOPLEFT, 12 + ((i - 1) % 2) * (buttonWidth + 12), bottom + math.floor((i - 1) / 2) * 38)
        b:SetWidth(buttonWidth); labelWidth(b.caption, buttonWidth - 20)
        b:SetHidden(view.minimized == true)
    end
    self.card:SetHeight(view.minimized and (logicalHeight(self.card.title) + 20) or height)
    self.card.scroll:SetHidden(view.minimized == true)
    self.card.scroll.track:SetHidden(view.minimized == true or self.card.scroll.contentHeight <= self.card.scroll.viewport)
    self.card:SetMouseEnabled(true)
    self.card.scroll:SetMouseEnabled(true)
    self.card.drag:SetMouseEnabled(true)
    self.card:SetResizeHandleSize(view.minimized and 0 or 16)
    for _, b in ipairs(self.cardButtons) do b:SetMouseEnabled(true) end
    self:SkinUI()
    fit(self.cardHint,"Drag photo or title to move / Corner to resize",width-40)
    self.cardHint:SetHidden(view.minimized == true)
    self.cardHint:ClearAnchors(); self.cardHint:SetAnchor(BOTTOMLEFT, self.card, BOTTOMLEFT, 12, -8)
end

function G:Layout(skipRender)
    local w,h=logicalWidth(self.window),logicalHeight(self.window)
    local left=math.max(280,math.min(340,math.floor(w*0.28)))
    self.sidebar:ClearAnchors(); self.sidebar:SetAnchor(TOPLEFT,self.window,TOPLEFT,16,116); self.sidebar:SetDimensions(left,h-184)
    self.searchBg:SetDimensions(left-94,32)
    self.searchButton:ClearAnchors(); self.searchButton:SetAnchor(TOPLEFT,self.window,TOPLEFT,left-48,128)
    self.backButton:SetWidth(left-24); fit(self.backButton.caption,self.backButton.caption:GetText(),left-44)
    self.list:ClearAnchors(); self.list:SetAnchor(TOPLEFT,self.window,TOPLEFT,24,220)
    self.list:SetDimensions(left-16,h-300); self.list.child:SetWidth(left-16); self.list.viewport=h-300
    self.detail:ClearAnchors(); self.detail:SetAnchor(TOPLEFT,self.window,TOPLEFT,left+36,128)
    self.detail:SetDimensions(w-left-60,h-206); self.detail.child:SetWidth(w-left-60); self.detail.viewport=h-206
    self.header:SetWidth(w-left-72)
    self.bookPage:ClearAnchors();self.bookPage:SetAnchor(TOPLEFT,self.window,TOPLEFT,left+28,116)
    self.bookPage:SetDimensions(w-left-44,h-184)
    self.bookSpine:ClearAnchors();self.bookSpine:SetAnchor(TOPLEFT,self.window,TOPLEFT,left+17,116)
    self.bookSpine:SetDimensions(10,h-184)
    self.themeButton:ClearAnchors(); self.themeButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-200,18)
    self.settingsButton:ClearAnchors(); self.settingsButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-100,18)
    self.closeButton:ClearAnchors(); self.closeButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-24,18)
    self.reportBugButton:ClearAnchors(); self.reportBugButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-24,70)
    labelWidth(self.guideTitle,w-360); labelWidth(self.breadcrumb,w-534)
    labelWidth(self.status,w-270); labelWidth(self.prompts,w-270)
    fit(self.status,self.status:GetText(),w-270)
    fit(self.prompts,self.prompts:GetText(),w-270)
    if not skipRender then self:Render(true) end
end

function G:CreateUI()
    self:ApplyTheme()
    self.pools, self.toolbar, self.focusPane, self.focusIndex = {}, {}, 2, 1
    local win = wm:CreateTopLevelWindow("ESODungeonGuideWindow")
    self.window = win
    win:SetDimensions(self.saved.width, self.saved.height)
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.saved.x, self.saved.y)
    win:SetScale(self.saved.scale)
    win:SetMovable(true); win:SetMouseEnabled(true); win:SetClampedToScreen(true)
    win:SetDimensionConstraints(940, 600, 2000, 1400); win:SetResizeHandleSize(16)
    self.windowBackdrop=backdrop(win); self.windowBackdrop.skinKind="window"
    self.journalArt=wm:CreateControl(nil,win,CT_TEXTURE);self.journalArt:SetAnchorFill();self.journalArt:SetMouseEnabled(false);self.journalArt:SetHidden(true)
    self.bookPage=wm:CreateControl(nil,win,CT_CONTROL)
    self.bookPage:SetMouseEnabled(false)
    self.pageBackdrop=backdrop(self.bookPage);self.pageBackdrop.skinKind="page"
    self.bookSpine=wm:CreateControl(nil,win,CT_BACKDROP)
    self.bookSpine:SetCenterColor(0.19,0.09,0.025,1); self.bookSpine:SetEdgeColor(0.45,0.25,0.08,1)
    self.bookSpine:SetMouseEnabled(false)
    self:AddMoveHandles(win)
    self.guideTitle = label(win, "DUNGEON & TRIAL GUIDE", 24, 15, 600, "ZoFontWinH2")
    self.guideTitle:SetColor(unpack(accent))
    self.guideAuthor = label(win, "Built by OhhGerrard", 24, 47, 166, "ZoFontGameSmall")
    self.guideAuthor:SetMouseEnabled(false)
    self.versionLabel = label(win, "v" .. self.version, 0, 0, 100, "ZoFontGameSmall")
    self.versionLabel:ClearAnchors(); self.versionLabel:SetAnchor(BOTTOMRIGHT,win,BOTTOMRIGHT,-24,-5)
    self.breadcrumb = label(win, "", 198, 47, 426, "ZoFontGameSmall")
    self.breadcrumb:SetColor(0.62,0.67,0.72,1)
    local function tool(text,x,y,w,action,h)
        local b=button(win,text,x,y,w,action,h); self.toolbar[#self.toolbar+1]=b; return b
    end
    tool("Home",24,70,76,function() self.settingsOpen=false; self.saved.journal.screen="home"; self:Render() end)
    self.dungeonTab=tool("Dungeons",108,70,132,function() self:Category("dungeon") end)
    self.trialTab=tool("Trials",248,70,112,function() self:Category("trial") end)
    self.themeButton=tool("Theme",0,18,92,function() self:ChooseTheme() end)
    self.settingsButton=tool("Settings",0,18,92,function() self:ToggleSettings() end)
    self.closeButton=tool("X",0,18,44,function() self:Close() end)
    self.reportBugButton=tool("Report a bug",0,70,148,function() self:Close(); RequestOpenUnsafeURL("https://discord.gg/kegw3MteKz") end)
    self.auto=button(win,"",0,0,100,nil); self.auto:SetHidden(true)
    self.sidebar=wm:CreateControl(nil,win,CT_CONTROL); self.sidebar:SetDimensions(280,500)
    local sideBg=backdrop(self.sidebar,{0.045,0.054,0.067,1}); sideBg:SetEdgeColor(0.14,0.16,0.20,1); sideBg.skinKind="page";self.sideBackdrop=sideBg
    local searchBg=wm:CreateControlFromVirtual("ESODungeonGuideSearchBackdrop",win,"ZO_EditBackdrop")
    self.searchBg=searchBg; searchBg:SetAnchor(TOPLEFT,win,TOPLEFT,28,128); searchBg:SetDimensions(186,32)
    local edit=wm:CreateControlFromVirtual("ESODungeonGuideSearch",searchBg,"ZO_DefaultEditForBackdrop")
    self.search=edit; edit:SetMaxInputChars(100)
    edit:SetHandler("OnTextChanged",function() self.query=edit:GetText(); if self.saved.journal.screen=="list" then self:Render() end end)
    edit:SetHandler("OnEscape",function() edit:LoseFocus() end); edit:SetHandler("OnEnter",function() edit:LoseFocus() end)
    edit:SetHandler("OnFocusGained",function() if IsInGamepadPreferredMode() then ZO_GamepadEditBox_FocusGained(edit) end end)
    edit:SetHandler("OnFocusLost",function() ZO_GamepadEditBox_FocusLost(edit); edit.descriptor=nil end)
    self.searchButton=tool("Find",230,128,56,function()
        if self.saved.journal.screen=="encounter" then self.saved.journal.screen="list"; self:Render() end
        edit:TakeFocus()
    end)
    self.backButton=tool("",28,170,256,function() self:Back() end,30)
    self.listHeading=label(win,"ENCOUNTERS",28,201,240,"ZoFontGameSmall")
    self.listHeading:SetColor(unpack(accent))
    self.list=scroll(win,24,220,264,420)
    self.detail=scroll(win,316,128,700,420)
    self.shareButton=button(win,"Explain to Group",0,0,208,function() self:Share(self.saved.journal) end,38)
    self.shareButton:ClearAnchors(); self.shareButton:SetAnchor(BOTTOMRIGHT,win,BOTTOMRIGHT,-24,-22)
    self.header = wm:CreateControl(nil, self.detail.child, CT_CONTROL)
    self.header:SetAnchor(TOPLEFT, self.detail.child, TOPLEFT, 4, 0)
    self.header:SetDimensions(700, 142)
    self.portraitBox = wm:CreateControl(nil, self.header, CT_CONTROL)
    self.portraitBox:SetAnchor(TOPLEFT, self.header, TOPLEFT, 0, 0)
    self.portraitBox:SetDimensions(64, 64)
    backdrop(self.portraitBox)
    self.portraitIdentity = label(self.header, "", 0, 162, 160, "ZoFontGameSmall")
    self.portrait = wm:CreateControl(nil, self.portraitBox, CT_TEXTURE)
    self.portrait:SetAnchorFill()
    self.portraitText = label(self.portraitBox, "", 10, 10, 140, "ZoFontGameSmall")
    self.portraitPlaceholder = wm:CreateControl(nil, self.portraitBox, CT_TEXTURE)
    self.portraitPlaceholder:SetAnchor(TOPLEFT, self.portraitBox, TOPLEFT, 12, 12)
    self.portraitPlaceholder:SetDimensions(40, 40)
    self.portraitPlaceholder:SetTexture("EsoUI/Art/Journal/Gamepad/gp_questTypeIcon_dungeon.dds")
    self.portraitPlaceholder:SetColor(unpack(accent))
    self.portraitText:ClearAnchors(); self.portraitText:SetAnchor(TOPLEFT, self.portraitBox, TOPLEFT, 10, 92)
    self.nextPortrait = button(self.header, "Next portrait", 180, 118, 160, function()
        self.portraitIndex = (self.portraitIndex or 1) + 1; self:Render(true)
    end)
    self.encounterTitle = label(self.header, "", 180, 0, 450, "ZoFontWinH2")
    self.difficulty = button(self.header, "", 180, 75, 190, function() self:CycleDifficulty(self.saved.journal); self:Render(true) end)
    self.roleBar = wm:CreateControl(nil, self.detail.child, CT_CONTROL)
    self.roleButtons = {}
    for n, role in ipairs(roles) do
        local selected = role
        self.roleButtons[n] = button(self.roleBar, role, (n - 1) * 112, 0, 106, function() self.saved.journal.role = selected; self:Render(true) end)
    end
    self.status = label(win, "Drag the title to move  /  Corner grip to resize", 20, 0, 900, "ZoFontGameSmall")
    self.status:ClearAnchors(); self.status:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -30)
    self.prompts = label(win, "", 20, 0, 900, "ZoFontGameSmall")
    self.prompts:ClearAnchors(); self.prompts:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -9)
    win:SetHandler("OnMoveStop", function() self.saved.x, self.saved.y = win:GetLeft(), win:GetTop() end)
    win:SetHandler("OnResizeStart", function()
        EVENT_MANAGER:RegisterForUpdate(self.name.."Resize",50,function() self:Layout() end)
    end)
    win:SetHandler("OnResizeStop", function()
        EVENT_MANAGER:UnregisterForUpdate(self.name.."Resize")
        self.saved.width, self.saved.height = logicalWidth(win), logicalHeight(win); self:Layout()
    end)
    win:SetHidden(true)
    local card = wm:CreateTopLevelWindow("ESODungeonGuideCard")
    self.card = card
    card:SetDimensions(self.saved.card.width, self.saved.card.height)
    if self.saved.card.x and self.saved.card.y then card:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, self.saved.card.x, self.saved.card.y)
    else card:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -35, 160) end
    card:SetMovable(true); card:SetDimensionConstraints(380, 40, 760, 1000)
    card:SetClampedToScreen(true); card:SetMouseEnabled(false)
    self.cardBackdrop=backdrop(card, { 0.125, 0.137, 0.157, 0.96 });self.cardBackdrop.skinKind="page"
    card.art=wm:CreateControl(nil,card,CT_TEXTURE);card.art:SetAnchorFill();card.art:SetMouseEnabled(false);card.art:SetHidden(true)
    card.banner=wm:CreateControl(nil,card,CT_BACKDROP)
    card.banner:SetAnchor(TOPLEFT,card,TOPLEFT,4,4);card.banner:SetAnchor(TOPRIGHT,card,TOPRIGHT,-4,4)
    card.banner:SetCenterColor(0.22,0.075,0.025,1);card.banner:SetEdgeColor(0.6,0.35,0.10,1)
    card.banner:SetMouseEnabled(false);card.banner:SetHidden(true)
    self:AddMoveHandles(card)
    card:SetHandler("OnMoveStop", function() self.saved.card.x, self.saved.card.y = card:GetLeft(), card:GetTop() end)
    card:SetHandler("OnResizeStop", function()
        self.cardAdjusting = false
        self.saved.card.width, self.saved.card.height = logicalWidth(card), math.max(340, logicalHeight(card))
        self:RenderCard()
    end)
    card:SetHandler("OnResizeStart", function() self.cardAdjusting = true end)
    card.drag:ClearAnchors()
    card.drag:SetAnchor(TOPLEFT,card,TOPLEFT,4,4)
    card.drag:SetAnchor(TOPRIGHT,card,TOPRIGHT,-160,4)
    card.title = label(card, "", 16, 10, 258, "ZoFontWinH4")
    card.subtitle = label(card,"",16,40,398,"ZoFontGameSmall")
    card.subtitle:SetColor(0.67,0.73,0.79,1)
    card.portraitFrame = wm:CreateControl(nil, card, CT_CONTROL)
    card.portraitFrame:SetDimensions(160,160)
    backdrop(card.portraitFrame,{0.06,0.07,0.08,1})
    card.portraitFrame:SetMouseEnabled(true)
    card.portraitFrame:SetHandler("OnMouseDown",function(_,buttonId) if buttonId==MOUSE_BUTTON_INDEX_LEFT then card:StartMoving() end end)
    card.portraitFrame:SetHandler("OnMouseUp",function() card:StopMovingOrResizing() end)
    card.portraitFrame:SetHidden(true)
    card.portrait = wm:CreateControl(nil, card.portraitFrame, CT_TEXTURE)
    card.portrait:SetAnchor(TOPLEFT,card.portraitFrame,TOPLEFT,2,2)
    card.portrait:SetDimensions(156,156)
    card.portrait:SetMouseEnabled(false)
    card.portrait:SetHidden(true)
    card.title:SetColor(unpack(accent))
    card.scroll = scroll(card, 12, 52, 406, 200)
    card.priorityHeading = label(card.scroll.child,"GROUP PRIORITIES",0,0,330,"ZoFontGameSmall")
    card.priorityHeading:SetColor(0.67,0.73,0.79,1)
    card.body = label(card.scroll.child, "", 0, 26, 390, "ZoFontGame")
    card.roleHeading = label(card.scroll.child,"",0,0,390,"ZoFontWinH4")
    card.roleBody = label(card.scroll.child,"",0,0,390,"ZoFontGame")
    self.cardButtons = {
        button(card, "View full guide", 12, 180, 195, function() self:OpenLive() end),
        button(card, "Share to group", 214, 180, 195, function() self:Share(self:CardView()) end),
    }
    self.cardHint = label(card, "", 12, 0, 406, "ZoFontGameSmall")
    card:SetHidden(true)
    self.scene = ZO_Scene:New("ESODungeonGuideScene", SCENE_MANAGER)
    self.scene:AddFragment(ZO_SimpleSceneFragment:New(win))
    self.scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            self.previousUIMode = IsGameCameraUIModeActive()
            SetGameCameraUIMode(true)
            PushActionLayerByName("ESODungeonGuideNavigation")
            if self.cardInteraction then win:SetHidden(true)
            elseif self.settingsOpen then self:RenderSettings() end
            self:UpdatePrompts()
        elseif state == SCENE_HIDING then
            if self.settingsWindow then self.settingsWindow:SetHidden(true) end
            self.hudPreview=nil;self.hudPositioning=false
            if self.RenderHUDAlert then self:RenderHUDAlert() end
            edit:LoseFocus()
            RemoveActionLayerByName("ESODungeonGuideNavigation")
            SetGameCameraUIMode(self.previousUIMode == true)
            self.cardInteraction = false
            self.cardPreview = nil
            self:RenderCard()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(self.name, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, function()
        edit:LoseFocus(); self:UpdatePrompts()
    end)
    self:Layout()
end

function G:SetScale(delta)
    self.saved.scale = math.max(0.7, math.min(1.5, self.saved.scale + delta))
    self.window:SetScale(self.saved.scale)
    self:Layout()
end

function G:ApplyTheme(r, g, b)
    self.saved.theme = self.saved.theme or { accent = { 0.78, 0.66, 0.44 } }
    local color = r and { r, g, b } or self.saved.theme.accent
    local defaults = { 0.78, 0.66, 0.44 }
    local saved = {}
    for n = 1, 3 do
        local value = type(color) == "table" and tonumber(color[n]) or defaults[n]
        if not value or value ~= value then value = defaults[n] end
        saved[n] = math.max(0, math.min(1, value))
        accent[n], brass[n], tint[n] = saved[n], saved[n] * 0.72, 0.09 + saved[n] * 0.20
    end
    self.saved.theme.accent = saved
    if blizz() then
        accent={0.88,0.67,0.28,1};brass={0.51,0.32,0.12,1};tint={0.84,0.66,0.36,1}
        ink={0.18,0.11,0.055,1};muted={0.31,0.21,0.12,1};surface={0.67,0.47,0.23,1};edge={0.43,0.27,0.11,1}
    else
        ink={0.925,0.89,0.82,1};muted={0.72,0.76,0.80,1};surface={0.065,0.077,0.095,1};edge={0.17,0.20,0.24,1}
    end
    for _, control in ipairs(self.themeBorders or {}) do control:SetEdgeColor(unpack(brass)) end
    if self.guideTitle then self.guideTitle:SetColor(unpack(accent)) end
    if self.listHeading then self.listHeading:SetColor(unpack(accent)) end
    if self.card then self.card.title:SetColor(unpack(accent)) end
    if self.portraitPlaceholder then self.portraitPlaceholder:SetColor(unpack(accent)) end
    self:SkinUI()
    if self.focus then self:Highlight() end
end

function G:SetUITheme(name)
    if name ~= "Original" and name ~= "Blizz" then return end
    self.saved.theme.ui = name
    self:ApplyTheme()
    self:Layout()
    self:RenderCard()
end

function G:SkinUI()
    local styled=blizz()
    for _, c in ipairs(self.skinLabels or {}) do skinFont(c);c:SetColor(unpack(ink)) end
    for _, c in ipairs(self.themeBorders or {}) do
        local kind=c.skinKind
        c:SetCenterColor(unpack(c.originalColor))
        c:SetEdgeColor(unpack(brass))
        if kind=="button" then
            c:SetCenterColor(unpack(c.owner.selected and tint or surface))
            c:SetEdgeColor(unpack(c.owner.selected and accent or edge))
            if c.owner.caption then c.owner.caption:SetColor(unpack(styled and ink or (c.owner.selected and accent or ink))) end
            if c.owner.body then c.owner.body:SetColor(unpack(muted)) end
            if c.owner.number then c.owner.number:SetColor(unpack(styled and ink or accent)) end
        elseif styled and kind=="page" then
            c:SetCenterColor(0.77,0.65,0.44,1)
        elseif styled and kind=="window" then
            c:SetCenterColor(0.11,0.075,0.045,1)
        end
        if kind=="page" then
            if not c.paper then
                -- Native ESO parchment artwork, cropped inside one blank page.
                c.paper=wm:CreateControl(nil,c,CT_TEXTURE);c.paper:SetAnchorFill()
                c.paper:SetTexture("EsoUI/Art/TamrielTomes/two_page_open_tome.dds")
                c.paper:SetTextureCoords(0.12,0.42,0.18,0.82)
                c.paper:SetColor(1,1,1,0.45);c.paper:SetMouseEnabled(false)
            end
            c.paper:SetHidden(not styled)
        end
    end
    if self.bookPage then self.bookPage:SetHidden(not styled); self.bookSpine:SetHidden(not styled) end
    for _, c in ipairs({self.guideTitle,self.guideAuthor,self.versionLabel,self.status,self.prompts,self.breadcrumb}) do
        c:SetColor(unpack(styled and {0.91,0.77,0.48,1} or ink))
    end
    if self.guideTitle then self.guideTitle:SetColor(unpack(accent)) end
    if self.listHeading then self.listHeading:SetColor(unpack(styled and ink or accent)) end
    if self.card then
        self.card.title:SetColor(unpack(accent))
        self.card.subtitle:SetColor(unpack(styled and {0.94,0.83,0.59,1} or muted))
        self.card.priorityHeading:SetColor(unpack(muted))
        self.card.banner:SetHidden(not styled)
    end
end

-- Fixed-column tiles retain square portraits and wrap long instance names.
-- Controls are pooled and release textures when leaving the browser.
function G:DestinationGrid(instances)
    local panel=self.detail
    local width=logicalWidth(panel)-12
    local columns=width>=540 and 2 or 1
    local tileWidth=(width-(columns-1)*12)/columns
    local rowY,rowHeight=0,0
    for n, instance in ipairs(instances) do
        local target=instance
        self:Tile(panel,instance.name,tostring(#instance.encounters).." encounters",rowY,function() self:SelectInstance(target) end)
        local c=self.pools.detailTile[self.poolUsed.detailTile]
        local col=(n-1)%columns
        c:ClearAnchors();c:SetAnchor(TOPLEFT,panel.child,TOPLEFT,4+col*(tileWidth+12),rowY)
        c:SetWidth(tileWidth)
        if not c.thumbnail then
            c.thumbnail=wm:CreateControl(nil,c,CT_TEXTURE);c.thumbnail:SetMouseEnabled(false)
        end
        local photo
        for _, e in ipairs(instance.encounters) do
            local entry=self.portraits[e.id]
            if entry and entry.members and entry.members[1] then photo=entry.members[1];break end
        end
        c.thumbnail:ClearAnchors();c.thumbnail:SetAnchor(TOPLEFT,c,TOPLEFT,12,12)
        c.thumbnail:SetDimensions(80,80);c.thumbnail:SetHidden(false)
        c.thumbnail:SetTexture(photo and photo.texture or "EsoUI/Art/Journal/Gamepad/gp_questTypeIcon_dungeon.dds")
        c.caption:ClearAnchors();c.caption:SetAnchor(TOPLEFT,c,TOPLEFT,104,12)
        fit(c.caption,instance.name,tileWidth-116)
        local bodyY=math.max(104,logicalHeight(c.caption)+22)
        c.body:ClearAnchors();c.body:SetAnchor(TOPLEFT,c,TOPLEFT,12,bodyY)
        fit(c.body,tostring(#instance.encounters).." encounters",tileWidth-24)
        local height=math.max(144,bodyY+logicalHeight(c.body)+12)
        rowHeight=math.max(rowHeight,height);c:SetHeight(height)
        if col==columns-1 or n==#instances then
            -- Both tiles in a row get the same height, including wrapped titles.
            for k=n-col,n do self.pools.detailTile[k]:SetHeight(rowHeight) end
            rowY=rowY+rowHeight+12;rowHeight=0
        end
    end
    return rowY
end

function G:ChooseTheme()
    local picker = IsInGamepadPreferredMode() and COLOR_PICKER_GAMEPAD or COLOR_PICKER
    local color = self.saved.theme.accent
    self:Close() -- Give the native picker its own keyboard/controller focus.
    picker:Show(function(r, g, b)
        self:ApplyTheme(r, g, b)
        -- The native picker returns the original color on Cancel.
        zo_callLater(function() if not self.scene:IsShowing() then self:Toggle() end end, 50)
    end, color[1], color[2], color[3])
end

function G:AddMoveHandles(control, hint)
    local drag = wm:CreateControl(nil, control, CT_CONTROL)
    drag:SetAnchor(TOPLEFT, control, TOPLEFT, 4, 4)
    drag:SetAnchor(TOPRIGHT, control, TOPRIGHT, -52, 4)
    drag:SetHeight(38); drag:SetMouseEnabled(true)
    drag:SetHandler("OnMouseDown", function(_, buttonId) if buttonId == MOUSE_BUTTON_INDEX_LEFT then control:StartMoving() end end)
    drag:SetHandler("OnMouseUp", function() control:StopMovingOrResizing() end)
    control.drag = drag
    local grip = label(control, "/", 0, 0, 18, "ZoFontWinH2")
    control.resizeGrip=grip
    grip:ClearAnchors(); grip:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -2, -2)
    grip:SetMouseEnabled(false)
    if hint then
        local note = label(control, hint, 0, 0, 420, "ZoFontGameSmall")
        note:ClearAnchors(); note:SetAnchor(TOPRIGHT, control, TOPRIGHT, -65, 48)
    end
end
function G:UpdatePrompts()
    if IsInGamepadPreferredMode() then
        self.prompts:SetText("D-pad Navigate   A Select   B Back   X Role   Y Difficulty   LT/RT Scroll")
    else
        self.prompts:SetText("Arrows Navigate   Enter Select   Esc Back   R Role   D Difficulty   PgUp/PgDn Scroll")
    end
end


function G:GetPortrait(e, live)
    local photo = self.portraits and self.portraits[e.id]
    if photo and photo.members and #photo.members > 0 then
        if live then
            for _, member in ipairs(photo.members) do
                for n = 1, MAX_BOSSES do
                    local tag="boss"..n
                    if DoesUnitExist(tag) and not IsUnitDead(tag) and self.Normalize(GetUnitName(tag)) == self.Normalize(member.member) then return member, #photo.members end
                end
            end
            return photo.members[1], #photo.members
        end
        if self.portraitEncounter ~= e.id then self.portraitEncounter, self.portraitIndex = e.id, 1 end
        self.portraitIndex = ((self.portraitIndex or 1) - 1) % #photo.members + 1
        return photo.members[self.portraitIndex], #photo.members
    end
    if photo then return photo, 1 end
    -- These four enums belong to the built-in Night Market boss tree. Accept an
    -- icon only when the client's own boss name exactly matches this encounter.
    local builtins = {
        ["gossamer-crypt"] = ADVENTURE_ZONE_BOSS_SKITTERING_INSTANCE_BOSS,
        ["mournful-catacomb"] = ADVENTURE_ZONE_BOSS_SORROWS_FRIEND_INSTANCE_BOSS,
        ["timeless-wallow"] = ADVENTURE_ZONE_BOSS_PARCH_INSTANCE_BOSS,
        ["opulent-ordeal"] = ADVENTURE_ZONE_BOSS_TRIAL_BOSS,
    }
    local boss = builtins[e.instanceId]
    if boss and GetAdventureZoneBossName and GetAdventureZoneBossIconFileIndex then
        local name = GetAdventureZoneBossName(boss)
        if self.Normalize(name) == self.Normalize(e.name) then
            local texture = GetAdventureZoneBossIconFileIndex(boss)
            if texture and texture ~= "" and texture ~= 0 then return {texture=texture,member=name .. " (ESO artwork)"}, 1 end
        end
    end
    return nil, 0
end

function G:EncounterHeader(e)
    self.header:SetHidden(false)
    local w=logicalWidth(self.detail)-12
    local photo,count=self:GetPortrait(e)
    local portraitSize=photo and 144 or 64
    local textX=portraitSize+16
    self.portraitBox:SetDimensions(portraitSize,portraitSize)
    self.encounterTitle:ClearAnchors(); self.encounterTitle:SetAnchor(TOPLEFT,self.header,TOPLEFT,textX,0)
    fit(self.encounterTitle,e.name,w-textX-8)
    local titleHeight=logicalHeight(self.encounterTitle)
    local buttonY=titleHeight+10
    self.difficulty:ClearAnchors(); self.difficulty:SetAnchor(TOPLEFT,self.header,TOPLEFT,textX,buttonY)
    self.difficulty.y,self.difficulty.panel=buttonY,self.detail
    self.focus[3][#self.focus[3]+1]=self.difficulty
    local nextY=(w-textX>=358) and buttonY or buttonY+42
    local nextX=(w-textX>=358) and textX+198 or textX
    self.nextPortrait:ClearAnchors(); self.nextPortrait:SetAnchor(TOPLEFT,self.header,TOPLEFT,nextX,nextY)
    self.nextPortrait.y,self.nextPortrait.panel=nextY,self.detail
    self.nextPortrait:SetHidden(count<2)
    if count>1 then self.focus[3][#self.focus[3]+1]=self.nextPortrait end
    self.portrait:SetHidden(not photo); self.portrait:SetTexture(photo and photo.texture or "")
    self.portraitPlaceholder:SetHidden(photo~=nil); self.portraitText:SetHidden(true)
    self.portraitIdentity:SetHidden(count<2)
    local contentBottom=buttonY+46
    if count>1 then
        local identityY=nextY+42
        self.portraitIdentity:ClearAnchors();self.portraitIdentity:SetAnchor(TOPLEFT,self.header,TOPLEFT,textX,identityY)
        fit(self.portraitIdentity,photo.member,w-textX-8)
        contentBottom=identityY+logicalHeight(self.portraitIdentity)+8
    end
    local headerHeight=math.max(portraitSize+8,contentBottom)
    self.header:SetHeight(headerHeight)
    return headerHeight+12
end

function G:RoleControls(y)
    self.roleBar:SetHidden(false)
    self.roleBar:ClearAnchors()
    self.roleBar:SetAnchor(TOPLEFT, self.detail.child, TOPLEFT, 4, y)
    self.roleBar:SetDimensions(logicalWidth(self.detail) - 12, 36)
    for n, b in ipairs(self.roleButtons) do
        b.selected = roles[n] == self.saved.journal.role
        b.y, b.panel = y, self.detail
        self.focus[3][#self.focus[3] + 1] = b
    end
    return y + 48
end

G.ui={label=label,button=button,fit=fit,width=logicalWidth,height=logicalHeight}
