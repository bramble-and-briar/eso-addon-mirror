-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Lui Extended steps aside: the parts this addon replaces are switched off in its own
-- settings, which are kept, so "/herald lui back" returns everything to how it was. Only
-- needed while Lui Extended is still ticked in the game's addon list.
local HUD = BlackmoonHerald
local MODULES = { "UnitFrames_Enabled", "SpellCastBuff_Enable", "ActionBar_Enabled", "CombatText_Enabled", "CombatInfo_Enabled", "InfoPanel_Enabled", "ChatAnnouncements_Enable" }

local function Settings()
    return LUIE and type(LUIE.SV) == "table" and LUIE.SV or nil
end

local function SwitchOff()
    local lui, sv = Settings(), HUD.sv
    if not lui then return end
    local first, running = sv.luiModules == nil, false
    sv.luiModules = sv.luiModules or {}
    for _, key in ipairs(MODULES) do
        if lui[key] then
            running = true
            if key == "ChatAnnouncements_Enable" then HUD.luiTalks = true end -- until the next reload
            if sv.luiModules[key] == nil then sv.luiModules[key] = true end
            lui[key] = false
        end
    end
    if not running then return end
    -- They have already started this time, so the interface is loaded once more.
    EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldRetire", EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent("BlackmoonHeraldRetire", EVENT_PLAYER_ACTIVATED)
        if first then
            zo_callLater(function() ReloadUI() end, 1000) -- called plainly: zo_callLater hands over a number, which ReloadUI does not accept
        else
            d("Blackmoon Herald: Lui Extended had switched some of its parts back on. Type /reloadui to show everything only once.")
        end
    end)
end

function HUD.InitRetire()
    if not HUD.sv.own then return end
    local ok, message = pcall(SwitchOff)
    if not ok then HUD.sv.retireError = tostring(message) end
end

function HUD.OnLuiBack()
    local lui, sv = Settings(), HUD.sv
    if not lui then
        d("Blackmoon Herald: tick Lui Extended in the game's addon list first, then type this again.")
        return
    end
    for key in pairs(sv.luiModules or {}) do lui[key] = true end
    sv.luiModules, sv.own = nil, false
    HUD.RestoreGameSettings()
    ReloadUI()
end

function HUD.OnLuiOff()
    HUD.sv.own = true
    ReloadUI()
end

-- Champion points. "/herald champion" opens a window that explains how the unspent points would be
-- used; its button spends them. The game itself says which stars exist, how they connect, how big
-- their stages are and what they do; only names and order are ours.
-- Points already spent are never taken back, because that costs gold.
do
    local HUD = BlackmoonHerald
    -- Alcast's solo stamina, solo magicka and tank nightblade (alcasthq.com, Update 51). Each line is
    -- one version of his table, from about 180 to about 1600 champion points. "Star points to reach":
    -- whatever is needed to reach a star is added. Where the game now has smaller stages than his
    -- table (Wanderer, Liquid Efficiency), it stops at the game's maximum.
    local CRAFT = { type = "CHAMPION_DISCIPLINE_TYPE_WORLD", slots = "Steed's Blessing, Master Gatherer, Gifted Rider, War Mount", steps = [[
        Steed's Blessing 35, Breakfall 10, Wanderer 15,
        Steadfast Enchantment 10, Rationer 30,
        Steed's Blessing 50, Breakfall 50, Steadfast Enchantment 50,
        Wanderer 45, Liquid Efficiency 75,
        Wanderer 75, Fortune's Favor 40, Gilded Fingers 40,
        Fortune's Favor 50, Gilded Fingers 50, Treasure Hunter 50, Inspiration Boost 45,
        Master Gatherer 30, Gifted Rider 50, War Mount 75,
        Master Gatherer 75, Plentiful Harvest 50, Discipline Artisan 50, Meticulous Disassembly 50]] }
    -- The last two Craft lines are not his: Hack the Minotaur's gathering and riding stars, then our own extras.
    local BUILDS = {
        stamina = { title = "Stamina", about = "Stamina build", {
            type = "CHAMPION_DISCIPLINE_TYPE_COMBAT", slots = "Deadly Aim, Master-at-Arms, Wrathful Strikes, @", steps = [[
            Tireless Discipline 20, Precision 20, Quick Recovery 10, Preparation 10,
            Piercing 20, Preparation 20,
            Deadly Aim 50, Master-at-Arms 50,
            Wrathful Strikes 50, @ 50, Quick Recovery 20,
            Battle Mastery 40, Mighty 30, Elemental Aegis 20, Hardy 20,
            Blessed 20, Eldritch Insight 20, Flawless Ritual 40, War Mage 30]] }, {
            type = "CHAMPION_DISCIPLINE_TYPE_CONDITIONING", slots = "Boundless Vitality, Fortified, Bloody Renewal, Bastion", steps = [[
            Boundless Vitality 45, Tumbling 15,
            Boundless Vitality 50, Mystic Tenacity 10, Hero's Vigor 20,
            Fortified 35, Bloody Renewal 20, Shield Master 10, Bastion 50,
            Bloody Renewal 50, Fortified 50, Tumbling 30, Defiance 20, Hasty 16,
            Tireless Guardian 20, Fortification 30, Sprinter 20, Nimble Protector 6, Savage Defense 30,
            Bashing Brutality 20, Piercing Gaze 30, Tempered Soul 50]] }, CRAFT },
        magicka = { title = "Magicka", about = "Magicka build", {
            type = "CHAMPION_DISCIPLINE_TYPE_COMBAT", slots = "Deadly Aim, Master-at-Arms, Fighting Finesse, Wrathful Strikes", steps = [[
            Eldritch Insight 20, Precision 20, Quick Recovery 10, Preparation 10,
            Piercing 20, Preparation 20, Deadly Aim 10,
            Deadly Aim 50, Master-at-Arms 50,
            Fighting Finesse 50, Wrathful Strikes 50,
            Flawless Ritual 40, War Mage 30, Quick Recovery 20, Elemental Aegis 20, Hardy 20,
            Blessed 20, Tireless Discipline 20, Battle Mastery 40, Mighty 30]] }, {
            type = "CHAMPION_DISCIPLINE_TYPE_CONDITIONING", slots = "Boundless Vitality, Fortified, Siphoning Spells, Bastion", steps = [[
            Boundless Vitality 50, Tumbling 15,
            Mystic Tenacity 10, Hero's Vigor 20,
            Fortified 35, Siphoning Spells 20, Shield Master 10, Bastion 50,
            Siphoning Spells 50, Fortified 50, Tumbling 30, Defiance 20, Hasty 16,
            Tireless Guardian 20, Fortification 30, Sprinter 20, Nimble Protector 6, Savage Defense 30,
            Mystic Tenacity 50, Bashing Brutality 20, Piercing Gaze 30, Tempered Soul 50]] }, CRAFT },
        health = { title = "Health", about = "Health build, for a tank", {
            type = "CHAMPION_DISCIPLINE_TYPE_COMBAT", slots = "Duelist's Rebuff, Enduring Resolve, Unassailable, Bulwark", steps = [[
            Eldritch Insight 10, Tireless Discipline 10, Quick Recovery 10, Preparation 20,
            Duelist's Rebuff 50,
            Enduring Resolve 50, Unassailable 50,
            Eldritch Insight 20, Tireless Discipline 20, Quick Recovery 20, Elemental Aegis 10, Hardy 10, Bulwark 50,
            Elemental Aegis 20, Hardy 20, Blessed 20, Piercing 10, Battle Mastery 40, Flawless Ritual 20,
            Piercing 20, Flawless Ritual 40, Mighty 30, War Mage 30, Precision 20]] }, {
            type = "CHAMPION_DISCIPLINE_TYPE_CONDITIONING", slots = "Boundless Vitality, Rejuvenation, Fortified, Expert Evasion", steps = [[
            Tumbling 15, Expert Evasion 50,
            Boundless Vitality 35,
            Boundless Vitality 50, Rejuvenation 45, Defiance 10, Mystic Tenacity 10, Hero's Vigor 20,
            Rejuvenation 50, Fortified 23, Tireless Guardian 20, Fortification 30, Hasty 16, Nimble Protector 6,
            Fortified 50, Tumbling 30, Defiance 20, Savage Defense 30, Bashing Brutality 20,
            Sprinter 20, Piercing Gaze 30, Tempered Soul 50]] }, CRAFT },
    }
    -- "@" in the stamina build. Backstabber (more, but only from the side or behind) is in Alcast's
    -- dual wield build, Fighting Finesse in his solo one. With a companion who tanks: Backstabber.
    local BEHIND, ALWAYS = "Backstabber", "Fighting Finesse"
    local function CriticalStar() return HUD.sv.championFinesse and HUD.sv.championFinesse[GetCurrentCharacterId()] and ALWAYS or BEHIND end
    local ORDER = { "stamina", "magicka", "health" }
    local COLOURS = { CHAMPION_DISCIPLINE_TYPE_COMBAT = { 0.47, 0.72, 0.95 }, CHAMPION_DISCIPLINE_TYPE_CONDITIONING = { 0.93, 0.45, 0.36 }, CHAMPION_DISCIPLINE_TYPE_WORLD = { 0.6, 0.82, 0.42 } }
    local CONFIRM_MS = 180000
    local shown, shownAt -- the plan on screen

    local function Say(text) d("Blackmoon Herald: " .. text) end
    -- Only letters count, so apostrophes and dashes can be written either way.
    local function Key(name) return (zo_strlower(name):gsub("%^.*$", ""):gsub("[^a-z]", "")) end
    local function Clean(name) return (name:gsub("%^.*$", "")) end

    -- The stages of a star in points, from low to high.
    local function Stages(id)
        local max, list = GetChampionSkillMaxPoints(id), {}
        if DoesChampionSkillHaveJumpPoints(id) then
            for _, points in ipairs({ GetChampionSkillJumpPoints(id) }) do
                if points > 0 and points <= max then list[#list + 1] = points end
            end
            table.sort(list)
        else
            for points = 1, max do list[points] = points end
        end
        return list
    end

    local function ReadStars(index)
        local stars, byName = {}, {}
        for i = 1, GetNumChampionDisciplineSkills(index) do
            local id = GetChampionSkillId(index, i)
            local spent = GetNumPointsSpentOnChampionSkill(id)
            local star = { id = id, name = Clean(GetChampionSkillName(id)), spent = spent, points = spent, stages = Stages(id),
                root = IsChampionSkillRootNode(id), links = { GetChampionSkillLinkIds(id) }, slottable = CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) }
            stars[id], byName[Key(star.name)] = star, star
        end
        return stars, byName
    end

    local function Unlocked(star) return WouldChampionSkillNodeBeUnlocked(star.id, star.points) end

    -- Points of the next stage; with "open", of the first stage that opens the star.
    local function NextStage(star, open)
        for _, points in ipairs(star.stages) do
            if points > star.points and (not open or WouldChampionSkillNodeBeUnlocked(star.id, points)) then return points end
        end
    end

    -- Cheapest way to a star: the stars that still have to be opened before it, in order.
    local function Route(stars, target)
        local cost, from, done = {}, {}, {}
        for id, star in pairs(stars) do
            if star.root then cost[id] = 0 end
        end
        while true do
            local best
            for id, value in pairs(cost) do
                if not done[id] and (not best or value < cost[best] or value == cost[best] and id < best) then best = id end
            end
            if not best then return nil end
            if best == target.id then break end
            done[best] = true
            local star, extra = stars[best], 0
            if not Unlocked(star) then
                local stage = NextStage(star, true)
                extra = stage and stage - star.points
            end
            if extra then
                for _, id in ipairs(star.links) do
                    if stars[id] and not done[id] and (not cost[id] or cost[best] + extra < cost[id]) then
                        cost[id], from[id] = cost[best] + extra, best
                    end
                end
            end
        end
        local route, id = {}, from[target.id]
        while id do
            if not Unlocked(stars[id]) then table.insert(route, 1, stars[id]) end
            id = from[id]
        end
        return route
    end

    local function PlanConstellation(plan, index, id)
        local stars, byName = ReadStars(index)
        local spent = GetNumSpentChampionPoints(id)
        local result = { name = Clean(GetChampionDisciplineName(id)), id = id, stars = stars, type = plan.type, order = {}, seen = {}, unknown = {}, slots = {} }
        result.free = GetNumUnspentChampionPoints(id)
        local left = zo_min(result.free, zo_max(0, GetMaxSpendableChampionPointsInAttribute() - spent))
        local function Raise(star, points, opens)
            if points - star.points > left then
                result.waitFor, result.waitCost = star, points - star.points
                return false
            end
            left, star.points = left - (points - star.points), points
            if not result.seen[star.id] then
                result.seen[star.id] = true
                result.order[#result.order + 1] = star
                star.opens = opens
            end
            return true
        end
        local function Reach(star, goal)
            if not star.root and not Unlocked(star) then
                local route = Route(stars, star)
                if not route then
                    result.unknown[#result.unknown + 1] = star.name
                    return true
                end
                for _, step in ipairs(route) do
                    if not Raise(step, NextStage(step, true), star) then return false end
                end
            end
            while star.points < goal do
                local points = NextStage(star)
                if not points or points > goal then return true end
                if not Raise(star, points) then return false end
            end
            return true
        end
        for name, points in plan.steps:gsub("@", CriticalStar()):gmatch("%s*([^,]-) (%d+)") do
            local star = byName[Key(name)]
            if not star then
                result.unknown[#result.unknown + 1] = name
            elseif not Reach(star, tonumber(points)) then
                break
            end
        end
        result.left = result.free
        for _, star in ipairs(result.order) do result.left = result.left - (star.points - star.spent) end

        -- Slots: ours that are open. Those already in place stay there; empty slots are used first.
        local wanted, isWanted = {}, {}
        for name in plan.slots:gsub("@", CriticalStar()):gmatch("%s*([^,]+)") do
            local star = byName[Key(name)]
            if star and star.slottable and Unlocked(star) then
                wanted[#wanted + 1], isWanted[star.id] = star, true
            end
        end
        local places, inPlace = {}, {}
        local first, last = GetAssignableChampionBarStartAndEndSlots()
        for slot = first, last do
            if GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION) == id then
                local current = GetSlotType(slot, HOTBAR_CATEGORY_CHAMPION) == ACTION_TYPE_CHAMPION_SKILL and GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) or nil
                if current and isWanted[current] then
                    inPlace[current] = true
                else
                    places[#places + 1] = { slot = slot, current = current }
                end
            end
        end
        table.sort(places, function(a, b)
            if (a.current == nil) ~= (b.current == nil) then return a.current == nil end
            return a.slot < b.slot
        end)
        for _, star in ipairs(wanted) do
            if not inPlace[star.id] and places[1] then
                local place = table.remove(places, 1)
                star.slotted = true
                result.slots[#result.slots + 1] = { slot = place.slot, star = star, replaces = place.current and stars[place.current] }
            end
        end
        return result
    end

    local function MakePlan(build)
        local all, text = { changes = 0, build = build }, { build }
        for _, plan in ipairs(BUILDS[build]) do
            for index = 1, GetNumChampionDisciplines() do
                local id = GetChampionDisciplineId(index)
                if GetChampionDisciplineType(id) == _G[plan.type] then
                    local result = PlanConstellation(plan, index, id)
                    all[#all + 1] = result
                    all.changes = all.changes + #result.order + #result.slots
                    for _, star in ipairs(result.order) do text[#text + 1] = star.id .. "=" .. star.points end
                    for _, entry in ipairs(result.slots) do text[#text + 1] = entry.slot .. ":" .. entry.star.id end
                end
            end
        end
        all.text = table.concat(text, " ")
        return all
    end

    -- What stands in the way of spending, or nil.
    local function Obstacle()
        if not IsChampionSystemUnlocked() then
            return "This account has no champion points yet. They start when your first character reaches level 50."
        end
        local result = GetChampionPurchaseAvailability()
        if result ~= CHAMPION_PURCHASE_SUCCESS then
            return "The game does not allow it right now: " .. GetString("SI_CHAMPIONPURCHASERESULT", result)
        end
    end

    -- The build of this character: chosen before, or clear from its attribute points, or from the
    -- larger of magicka and stamina. Health is always high, so it only counts by attribute points.
    local function GuessBuild()
        local chosen = HUD.sv.championBuild and HUD.sv.championBuild[GetCurrentCharacterId()]
        if BUILDS[chosen] then return chosen, "your choice for this character" end
        local points = {
            { "stamina", GetAttributeSpentPoints(ATTRIBUTE_STAMINA) }, { "magicka", GetAttributeSpentPoints(ATTRIBUTE_MAGICKA) },
            { "health", GetAttributeSpentPoints(ATTRIBUTE_HEALTH) },
        }
        table.sort(points, function(a, b) return a[2] > b[2] end)
        if points[1][2] >= 5 and points[1][2] >= 1.5 * points[2][2] then return points[1][1], "from your attribute points" end
        local _, stamina = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_STAMINA)
        local _, magicka = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MAGICKA)
        if stamina > magicka * 1.15 then return "stamina", "because your stamina is higher than your magicka" end
        if magicka > stamina * 1.15 then return "magicka", "because your magicka is higher than your stamina" end
    end

    -- The window ------------------------------------------------------------------------------
    local MEDIA = "BlackmoonHerald/media/"
    local WIDTH, HEIGHT, COLUMN, GAP, TOP_EDGE, LIST_HEIGHT = 1300, 880, 390, 26, 214, 550
    local page, columns, buttons = nil, {}, {}
    local Refresh, Spend

    local function Text(parent, suffix, font, x, y, w, h, align, r, g, b)
        local l = WINDOW_MANAGER:CreateControl(page:GetName() .. suffix, parent, CT_LABEL)
        l:SetFont(font)
        l:SetDimensions(w, h)
        l:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
        l:SetHorizontalAlignment(align)
        l:SetColor(r, g, b, 1)
        l:SetMouseEnabled(false)
        l:SetDrawLayer(DL_TEXT)
        if h > 0 then
            l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        return l
    end

    local function Art(parent, suffix, file, width, height, coords, level)
        local t = WINDOW_MANAGER:CreateControl(page:GetName() .. suffix, parent, CT_TEXTURE)
        t:SetTexture(MEDIA .. file .. ".dds")
        HUD.Tone(t, file)
        t:SetDimensions(width, height)
        t:SetTextureCoords(coords[1], coords[2], coords[3], coords[4])
        t:SetMouseEnabled(false)
        t:SetDrawLayer(DL_BACKGROUND)
        t:SetDrawLevel(level)
        return t
    end

    local function Flat(parent, suffix, width, height, level, r, g, b, a)
        local t = Art(parent, suffix, "fr_flat", width, height, { 0, 1, 0, 1 }, level)
        t:SetColor(r, g, b, a)
        return t
    end

    -- The same frame as the help page.
    local function Frame()
        local rail, over, cx, cy, part = 9, 2.5, 63 / 64, 66 / 128, 13 / 16
        Flat(page, "Ground", WIDTH - 8, HEIGHT - 8, 0, 0.035, 0.032, 0.028, 0.97):SetAnchor(TOPLEFT, page, TOPLEFT, 4, 4)
        Art(page, "Stone", "chat_panel", WIDTH - 8, HEIGHT - 8, { 0, 1, 0, 1 }, 1):SetAnchor(TOPLEFT, page, TOPLEFT, 4, 4)
        Art(page, "Top", "chat_edge_h", WIDTH - 80, rail, { 0, 1, 0, part }, 2):SetAnchor(TOP, page, TOP, 0, 0)
        Art(page, "Bottom", "chat_edge_h", WIDTH - 80, rail, { 0, 1, part, 0 }, 2):SetAnchor(BOTTOM, page, BOTTOM, 0, 0)
        Art(page, "Left", "chat_edge_v", rail, HEIGHT - 80, { 0, part, 0, 1 }, 2):SetAnchor(LEFT, page, LEFT, 0, 0)
        Art(page, "Right", "chat_edge_v", rail, HEIGHT - 80, { part, 0, 0, 1 }, 2):SetAnchor(RIGHT, page, RIGHT, 0, 0)
        for i, c in ipairs({ { TOPLEFT, -over, -over, 0, cx, 0, cy }, { TOPRIGHT, over, -over, cx, 0, 0, cy }, { BOTTOMLEFT, -over, over, 0, cx, cy, 0 }, { BOTTOMRIGHT, over, over, cx, 0, cy, 0 } }) do
            Art(page, "Corner" .. i, "chat_corner", 45, 47.5, { c[4], c[5], c[6], c[7] }, 4):SetAnchor(c[1], page, c[1], c[2], c[3])
        end
        Art(page, "Crest", "chat_top", 184, 23, { 0, 192 / 256, 0, 24 / 32 }, 5):SetAnchor(BOTTOM, page, TOP, 0, rail)
        Art(page, "Foot", "chat_top", 184, 23, { 0, 192 / 256, 24 / 32, 0 }, 5):SetAnchor(TOP, page, BOTTOM, 0, -rail)
        Art(page, "Rule", "chat_rule", WIDTH - 16, 6.5, { 0, 1, 0, 9 / 16 }, 2):SetAnchor(TOP, page, TOP, 0, 146)
        Art(page, "RuleMiddle", "chat_mid", 66, 16, { 0, 69 / 128, 0, 17 / 32 }, 3):SetAnchor(TOP, page, TOP, 0, 146)
    end

    local function Button(suffix, width, x, y, point, text, run)
        local b = WINDOW_MANAGER:CreateControl(page:GetName() .. suffix, page, CT_CONTROL)
        b:SetDimensions(width, 34)
        b:SetAnchor(point, page, point, x, y)
        b:SetMouseEnabled(true)
        Art(b, suffix .. "Art", "chat_tab_on", width, 34, { 0, 104 / 128, 0, 52 / 64 }, 3):SetAnchor(CENTER, b, CENTER, 0, 0)
        b.glow = Flat(b, suffix .. "Glow", width - 6, 28, 4, 0.95, 0.72, 0.36, 0.3)
        b.glow:SetAnchor(CENTER, b, CENTER, 0, 0)
        b.glow:SetHidden(true)
        b.label = Text(b, suffix .. "Text", "$(BOLD_FONT)|18|soft-shadow-thin", 0, 4, width, 26, TEXT_ALIGN_CENTER, 0.96, 0.88, 0.7)
        b.label:SetText(text)
        b:SetHandler("OnMouseEnter", function() b.glow:SetHidden(false) end)
        b:SetHandler("OnMouseExit", function() b.glow:SetHidden(not b.on) end)
        b:SetHandler("OnMouseUp", function(_, button, upInside)
            if upInside and button == MOUSE_BUTTON_INDEX_LEFT then run() end
        end)
        return b
    end

    local function Scroll(column, delta)
        local room = zo_max(0, column.used - LIST_HEIGHT)
        column.at = zo_clamp(column.at - delta * 60, 0, room)
        column.content:ClearAnchors()
        column.content:SetAnchor(TOPLEFT, column.view, TOPLEFT, 0, -column.at)
        column.thumb:SetHidden(room == 0)
        if room > 0 then
            local size = zo_max(30, LIST_HEIGHT * LIST_HEIGHT / column.used)
            column.thumb:SetDimensions(4, size)
            column.thumb:ClearAnchors()
            column.thumb:SetAnchor(TOPLEFT, column.view, TOPRIGHT, 6, (LIST_HEIGHT - size) * column.at / room)
        end
    end

    local function MakeColumn(i)
        local column, x = { rows = {}, at = 0, used = 0 }, 38 + (i - 1) * (COLUMN + GAP)
        column.title = Text(page, "Title" .. i, "$(ANTIQUE_FONT)|24|soft-shadow-thick", x, 158, 190, 30, TEXT_ALIGN_LEFT, 1, 1, 1)
        column.points = Text(page, "Points" .. i, "$(BOLD_FONT)|16|soft-shadow-thin", x + 150, 160, COLUMN - 150, 28, TEXT_ALIGN_RIGHT, 0.9, 0.86, 0.76)
        column.line = Flat(page, "Line" .. i, COLUMN, 2, 3, 1, 1, 1, 0.7)
        column.line:SetAnchor(TOPLEFT, page, TOPLEFT, x, 194)
        column.view = WINDOW_MANAGER:CreateControl(page:GetName() .. "View" .. i, page, CT_SCROLL)
        column.view:SetDimensions(COLUMN, LIST_HEIGHT)
        column.view:SetAnchor(TOPLEFT, page, TOPLEFT, x, TOP_EDGE - 10)
        column.view:SetMouseEnabled(true)
        column.view:SetHandler("OnMouseWheel", function(_, delta) Scroll(column, delta) end)
        column.content = WINDOW_MANAGER:CreateControl(page:GetName() .. "Content" .. i, column.view, CT_CONTROL)
        column.content:SetDimensions(COLUMN, LIST_HEIGHT)
        column.thumb = Flat(page, "Thumb" .. i, 4, 30, 3, 0.75, 0.58, 0.33, 0.8)
        column.kept = Text(page, "Kept" .. i, "$(MEDIUM_FONT)|15|soft-shadow-thin", x, TOP_EDGE + LIST_HEIGHT - 4, COLUMN, 24, TEXT_ALIGN_LEFT, 0.78, 0.74, 0.66)
        column.number = i
        return column
    end

    local function Row(column, n)
        local row = column.rows[n]
        if row then return row end
        local id = column.number .. "Row" .. n
        row = {}
        row.box = WINDOW_MANAGER:CreateControl(page:GetName() .. "Box" .. id, column.content, CT_CONTROL)
        row.name = Text(row.box, "Name" .. id, "$(BOLD_FONT)|18|soft-shadow-thin", 0, 0, 250, 24, TEXT_ALIGN_LEFT, 1, 1, 1)
        row.points = Text(row.box, "Cost" .. id, "$(BOLD_FONT)|16|soft-shadow-thin", 250, 0, COLUMN - 254, 24, TEXT_ALIGN_RIGHT, 0.93, 0.8, 0.52)
        row.about = Text(row.box, "About" .. id, "$(MEDIUM_FONT)|16|soft-shadow-thin", 0, 24, COLUMN - 6, 0, TEXT_ALIGN_LEFT, 0.85, 0.82, 0.75)
        row.tag = Text(row.box, "Tag" .. id, "$(BOLD_FONT)|15|soft-shadow-thin", 0, 0, COLUMN - 6, 20, TEXT_ALIGN_LEFT, 0.95, 0.76, 0.4)
        column.rows[n] = row
        return row
    end

    local function FillColumn(column, result, bought)
        local colour, y = COLOURS[result.type], 0
        column.title:SetText(result.name)
        column.title:SetColor(colour[1], colour[2], colour[3], 1)
        column.line:SetColor(colour[1], colour[2], colour[3], 0.7)
        column.points:SetText(string.format(bought and "%d points spent" or "%d points to spend", bought and result.free - result.left or result.free))
        -- Stars that only go on the champion bar have their points already.
        local list, listed = {}, {}
        for _, star in ipairs(result.order) do list[#list + 1], listed[star.id] = star, true end
        for _, entry in ipairs(result.slots) do
            entry.star.replaces = entry.replaces
            if not listed[entry.star.id] then list[#list + 1] = entry.star end
        end
        for n, star in ipairs(list) do
            local row = Row(column, n)
            row.box:SetHidden(false)
            row.box:ClearAnchors()
            row.box:SetAnchor(TOPLEFT, column.content, TOPLEFT, 0, y)
            row.name:SetText(star.name)
            row.name:SetColor(colour[1], colour[2], colour[3], 1)
            if star.points == star.spent then
                row.points:SetText("already bought")
            elseif star.spent > 0 then
                row.points:SetText(string.format("%d to %d points", star.spent, star.points))
            else
                row.points:SetText(string.format("%d points", star.points))
            end
            row.about:SetText((GetChampionSkillDescription(star.id, star.points)))
            local height = 24 + row.about:GetTextHeight() + 2
            local tag
            if star.slotted then
                tag = (bought and "On the champion bar" or "Goes on the champion bar") .. (star.replaces and ", instead of " .. star.replaces.name or "")
            elseif star.opens then
                tag = "Needed to reach " .. star.opens.name
            end
            row.tag:SetHidden(not tag)
            if tag then
                row.tag:SetText(tag)
                if star.slotted then row.tag:SetColor(0.95, 0.76, 0.4, 1) else row.tag:SetColor(0.66, 0.63, 0.57, 1) end
                row.tag:ClearAnchors()
                row.tag:SetAnchor(TOPLEFT, row.box, TOPLEFT, 0, height)
                height = height + 20
            end
            row.box:SetDimensions(COLUMN, height)
            y = y + height + 14
        end
        if #list == 0 then
            local row = Row(column, 1)
            row.box:SetHidden(false)
            row.box:ClearAnchors()
            row.box:SetAnchor(TOPLEFT, column.content, TOPLEFT, 0, 0)
            row.name:SetText("Nothing to buy now")
            row.points:SetText("")
            row.about:SetText("")
            row.tag:SetHidden(true)
            y = 24
        end
        for n = zo_max(#list, 1) + 1, #column.rows do column.rows[n].box:SetHidden(true) end
        local kept = ""
        if #result.unknown > 0 then
            kept = "Not found in the game: " .. table.concat(result.unknown, ", ")
        elseif result.left > 0 and result.waitFor then
            kept = string.format("%d kept for %s, which needs %d.", result.left, result.waitFor.name, result.waitCost)
        elseif result.left > 0 then
            kept = string.format("%d left over: this plan is complete.", result.left)
        end
        column.kept:SetText(kept)
        column.used, column.at = y, 0
        Scroll(column, 0)
    end

    local function CreatePage()
        page = WINDOW_MANAGER:CreateTopLevelWindow("BlackmoonHeraldChampion")
        page:SetHidden(true)
        page:SetMouseEnabled(true)
        page:SetMovable(true)
        page:SetClampedToScreen(true)
        page:SetDrawTier(DT_HIGH)
        page:SetDimensions(WIDTH, HEIGHT)
        page:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        page:SetScale(zo_min(1, GuiRoot:GetHeight() * 0.95 / HEIGHT))
        Frame()
        Text(page, "Title", "$(ANTIQUE_FONT)|30|soft-shadow-thick", 0, 16, WIDTH, 36, TEXT_ALIGN_CENTER, 0.96, 0.84, 0.56):SetText("Champion points")
        page.status = Text(page, "Status", "$(MEDIUM_FONT)|17|soft-shadow-thin", 30, 110, WIDTH - 60, 26, TEXT_ALIGN_CENTER, 0.85, 0.82, 0.75)
        for i, build in ipairs(ORDER) do
            buttons[build] = Button("Build" .. i, 170, (i - 2) * 186, 64, TOP, BUILDS[build].title, function()
                HUD.sv.championBuild = HUD.sv.championBuild or {}
                HUD.sv.championBuild[GetCurrentCharacterId()] = build
                Refresh(build)
            end)
        end
        -- Only for the stamina build: which of the two critical damage stars.
        page.critical = Button("Critical", 310, -36, 64, TOPRIGHT, "", function()
            local id = GetCurrentCharacterId()
            HUD.sv.championFinesse = HUD.sv.championFinesse or {}
            HUD.sv.championFinesse[id] = not HUD.sv.championFinesse[id] or nil
            Refresh("stamina")
        end)
        for i = 1, 3 do columns[i] = MakeColumn(i) end
        page.spend = Button("Spend", 260, -145, -24, BOTTOM, "Spend these points", function() Spend() end)
        page.close = Button("Close", 170, 125, -24, BOTTOM, "Close", function() SCENE_MANAGER:HideTopLevel(page) end)
        page.note = Text(page, "Note", "$(MEDIUM_FONT)|15|soft-shadow-thin", 30, HEIGHT - 82, WIDTH - 60, 22, TEXT_ALIGN_CENTER, 0.75, 0.72, 0.65)
        SCENE_MANAGER:RegisterTopLevel(page, false) -- closed by Escape, shows the mouse
    end

    local function ShowColumns(visible)
        for _, column in ipairs(columns) do
            for _, part in ipairs({ "title", "points", "line", "view", "kept" }) do column[part]:SetHidden(not visible) end
            if not visible then column.thumb:SetHidden(true) end
        end
    end

    local function Status(text, good)
        page.status:SetText(text)
        if good then page.status:SetColor(0.6, 0.88, 0.55, 1) else page.status:SetColor(0.85, 0.82, 0.75, 1) end
    end

    function Refresh(build, why)
        shown = nil
        for name, button in pairs(buttons) do
            button.on = name == build
            button.glow:SetHidden(not button.on)
        end
        page.spend:SetHidden(true)
        page.note:SetText("")
        local unlocked = IsChampionSystemUnlocked()
        page.critical:SetHidden(not unlocked or build ~= "stamina")
        page.critical.label:SetText(CriticalStar() == BEHIND and "Use Fighting Finesse instead" or "Use Backstabber instead")
        if not unlocked or not build then
            ShowColumns(false)
            Status(unlocked and "What kind of build is this character? Choose stamina, magicka or health." or Obstacle())
            return
        end
        local all, obstacle = MakePlan(build), Obstacle()
        ShowColumns(true)
        for i, column in ipairs(columns) do FillColumn(column, all[i]) end
        if obstacle then
            Status(obstacle)
        elseif all.changes == 0 then
            Status(BUILDS[build].about .. ": nothing to change. Come back when you have more points.")
        else
            local about = BUILDS[build].about
            if build == "stamina" then
                about = about .. (CriticalStar() == BEHIND and " with Backstabber, for when a companion or group tanks" or " with Fighting Finesse, for when enemies face you")
            end
            Status(about .. (why and " (" .. why .. ")" or "") .. ". Nothing is spent yet.")
            page.note:SetText("Spending costs no gold. Taking points back later does.")
            page.spend:SetHidden(false)
            shown, shownAt = all, GetFrameTimeMilliseconds()
        end
    end

    -- Shows what the game really holds now, star by star.
    local function ShowBought(all)
        local missing = 0
        for i, result in ipairs(all) do
            local spent = 0
            for _, star in ipairs(result.order) do
                local now = GetNumPointsSpentOnChampionSkill(star.id)
                if now ~= star.points then missing = missing + 1 end
                star.points = now
                spent = spent + now - star.spent
            end
            result.left = result.free - spent
            FillColumn(columns[i], result, true)
        end
        page.spend:SetHidden(true)
        page.critical:SetHidden(true)
        page.note:SetText("")
        if missing == 0 then
            Status("Done. These points are spent, and the stars are on your champion bar.", true)
        else
            Status(string.format("The game accepted the purchase, but %d stars have other points than planned. The list shows what they have now.", missing))
        end
    end

    -- The game's champion screen keeps its own copy of the points. It only listens to purchases once
    -- it has been opened, so without this it goes on showing the points as unspent until a reload,
    -- and confirming something there would even ask gold to take our stars back.
    local function RefreshGameScreen()
        CHAMPION_PERKS:ClearUnsavedChanges()
    end

    function Spend()
        if not shown then return end
        local obstacle = Obstacle()
        if obstacle then
            Status(obstacle)
            Say(obstacle)
            return
        end
        -- Never spend something that is not on screen.
        local all = MakePlan(shown.build)
        if all.text ~= shown.text then
            Refresh(shown.build)
            Status("Your points changed since this was shown. Look at the new plan, then press the button again.")
            return
        end
        shown = nil
        PrepareChampionPurchaseRequest(false) -- false: no paid redistribution
        for _, result in ipairs(all) do
            for _, star in ipairs(result.order) do
                if star.points > star.spent then AddSkillToChampionPurchaseRequest(star.id, star.points) end
            end
            for _, entry in ipairs(result.slots) do AddHotbarSlotToChampionPurchaseRequest(entry.slot, entry.star.id) end
        end
        page.spend:SetHidden(true)
        local expected = GetExpectedResultForChampionPurchaseRequest()
        if expected ~= CHAMPION_PURCHASE_SUCCESS then
            local text = "The game refused this plan, nothing was spent: " .. GetString("SI_CHAMPIONPURCHASERESULT", expected)
            Status(text)
            Say(text)
            HUD.sv.championError = "expected result " .. tostring(expected) .. ": " .. all.text
            return
        end
        HUD.sv.championLast = all.text
        EVENT_MANAGER:RegisterForEvent("BlackmoonHeraldChampion", EVENT_CHAMPION_PURCHASE_RESULT, function(_, result)
            EVENT_MANAGER:UnregisterForEvent("BlackmoonHeraldChampion", EVENT_CHAMPION_PURCHASE_RESULT)
            if result == CHAMPION_PURCHASE_SUCCESS then
                Say("your champion points are spent.")
                HUD.sv.championDone, HUD.sv.championError = all.text, nil
                for _, run in ipairs({ RefreshGameScreen, ShowBought }) do
                    local ok, message = pcall(run, all)
                    if not ok then HUD.sv.championError = tostring(message) end
                end
            else
                local text = "The game refused: " .. GetString("SI_CHAMPIONPURCHASERESULT", result)
                Status(text)
                Say(text)
                HUD.sv.championError = "result " .. tostring(result) .. ": " .. all.text
            end
        end)
        Status("Waiting for the game...")
        SendChampionPurchaseRequest()
    end

    local function Open(value)
        if value == "ok" and shown and GetFrameTimeMilliseconds() - shownAt < CONFIRM_MS then
            Spend()
            return
        end
        if not page then CreatePage() end
        if not value and not page:IsHidden() then
            SCENE_MANAGER:HideTopLevel(page)
            return
        end
        if BUILDS[value] then
            HUD.sv.championBuild = HUD.sv.championBuild or {}
            HUD.sv.championBuild[GetCurrentCharacterId()] = value
        end
        Refresh(GuessBuild())
        -- After sending the command the game leaves mouse mode and hides all windows. Open after that.
        zo_callLater(function() SCENE_MANAGER:ShowTopLevel(page) end, 300)
    end

    function HUD.OnChampionCommand(value)
        local ok, message = pcall(Open, value)
        if not ok then
            shown = nil
            HUD.sv.championError = tostring(message)
            Say("the champion window did not work, nothing was spent. Please send it with /herald report: " .. tostring(message))
        end
    end
end
