-- AlchemySurveyRerollerSurveyActions.lua: a survey site - the nodes a survey report spawns - as they are re-rolled
--
-- A survey report spawns six nodes for its owner while he is near the site and takes them away once he has gone far
-- enough; coming back spawns the next set (an alchemy survey: other plants each time). This module shows that cycle.
-- It reads the compass pins only, so it works at a survey of any craft.
--   site    found two ways, and remembered per zone in SavedVars:
--             survey nodes - pins read with a survey prefix ("Lush Columbine"), however far apart the nodes
--               stand: RICH_MIN of them within GROUP_M of one another (one alone is no site: a single Lush node
--               stands in Cyrodiil). The centre and the radius then follow the survey nodes read there.
--             a cluster - CLUSTER_MIN located nodes within CLUSTER_M of one of them, names read or not.
--           SITE HERE (settings, /asr here) puts one where the player stands.
--           Only while a survey report is in the bag (setting): without one no site has nodes.
--           None in the Alliance War (Cyrodiil, the Imperial City): no survey report leads there, so nothing is
--           looked for, shown or remembered, and what an earlier version remembered there is forgotten on arrival.
--   nodes   the located pins within the site's radius, less the ordinary nodes that grow there (node.outsider):
--             a pin named without a survey prefix, once one was read at the site;
--             every other pin there once FULL_SET survey nodes are read together - a set is six, so a seventh
--               node is not the survey's, read or not;
--             a pin that still stands when the set went - the set's nodes go together.
--   dots    one per node: the wanted colour for a plant the settings want, yellow while its name is not read,
--           green for anything else. No node there: one white dot on the site. Each colour is a setting.
--   text    the wanted colour says "enough wanted plants stand here" and nothing else: the "2 COLUMBINE" line and
--           the tally once that many are read. "ONLY 1: RE-ROLL" in the re-roll colour (red) as soon as the
--           set cannot reach ALERT AT any more: the wanted ones read plus the survey nodes of the six not read
--           yet are fewer. SPAWNED is green, which the wanted colour once was too: a set
--           just handed over read as a set already good, while half its names were still to be swept over.
--   anchors where the dots stand. A survey's nodes stand on the same six places every time, but the compass places
--           a node only to within a few metres, and anew for each set and each time the engine recycles a pin: a
--           dot drawn where its node was last placed jumps about. So the place a survey node is first read on is
--           kept with the site as an anchor (six at most), every later node is put on the free anchor nearest to
--           it (within SNAP_M), and its dot is drawn on the anchor. A node no anchor is near is drawn where the
--           compass put it.
--           An anchor stands where the best reading of a survey node on it put it (Detection, THE BEST READING):
--           it takes a node's place when that was read from markedly nearer than the anchor's own was (anchor.m,
--           the distance it was read from), so it moves a few times at most - when the name is read, and on the
--           first walk up to the plants - and then stays, saved with the site. (0.7.0 kept adding every reading
--           to it: the dots drifted and, the user, stood "in completely the wrong places".)
--           Height: DOT_HEIGHT_M above the player's height where he stood at that anchor, else
--           above his height where he was when the site's height was last taken (at first sight, and again each
--           time he is at 60 % of that distance or nearer). Nothing follows the player.
--   SPAWN   the site had no node and now has.
--   RESET   the set went and the player stood at none of its nodes. Names read before are forgotten.
--   CLEARED the set went and the player stood within HARVEST_M of one of the last: harvested. The large line says
--           what was looted ("LOOTED 50: ~13K GOLD") at once; "SITE CLEARED" only when no loot was seen.
--   report  which survey report is this site's (site.item), so the header can say how many are left:
--             learned - the report one of which was used up while this site was being harvested;
--             Reset Markers' data, if that add-on is loaded: the held report whose place is nearest, within MARKER_M;
--             else, not kept: the one held report named after this zone (of the alchemist's, at a site of plants).
--   zone    the gold of every set looted in this zone is added up (SavedVars zoneGold) and shown in the header;
--           the sum starts over when the last was looted more than ZONE_GOLD_S ago.
--   HUD     under the compass: the distance, the reports left, the zone's gold and the nodes by name; under that what the set is worth (Value): what
--           was looted from it so far plus the estimate for the nodes that still stand, so the figure closes in on
--           the looted total as the nodes are harvested. A node's loot reaches the bag before its pin goes: from
--           that moment the node is left out of the estimate (`taken`), or it would count twice until it went; and a large line for four seconds at SPAWN, RESET,
--           CLEARED, when enough wanted nodes stand there, and for what was looted. No sound.
--   loot    what the player receives at the site while its nodes stand and just after: counted, priced, and each
--           node's yield learned (Value).
-- Log (LogUtils.Event): one line per site found, SPAWN, RESET, CLEARED and loot; while a report is held and no set
-- stands, a "scan" line whenever the pin picture changes - why no site is seen is read from those.
local Survey = {}

local NodeUtils = AlchemySurveyReroller.NodeUtils
local SiteUtils = AlchemySurveyReroller.SiteUtils
local LogUtils = AlchemySurveyReroller.LogUtils
local Detection = AlchemySurveyReroller.Detection
local Utils = AlchemySurveyReroller.DetectionUtils
local Bag = AlchemySurveyReroller.Bag
local Value = AlchemySurveyReroller.Value

Survey.CLUSTER_M = 12       -- nodes this close to one of them...
Survey.CLUSTER_MIN = 4      -- ...and this many of them, are a survey site (a report spawns six)
Survey.SITE_M = 25          -- a site's radius: a cluster's, and the least for one placed by a full set
Survey.LOOSE_M = 45         -- ...and the least while fewer than FULL_SET survey nodes have been read there together
Survey.FULL_SET = 6         -- a report spawns six
Survey.RICH_MIN = 2         -- survey nodes read near one another that make a new site: one alone is none
Survey.MAX_SITE_M = 70      -- ...and at most
Survey.EDGE_M = 8           -- the radius reaches this far past the farthest survey node
Survey.GROUP_M = 80         -- a survey node this close to a site's centre is that site's
Survey.SAME_SITE_M = 60     -- a cluster this close to a remembered site is that site
Survey.NEAR_M = 250         -- a remembered site this close is the active one
Survey.HARVEST_M = 10       -- the last node vanishing with the player this close to one of them was harvested
Survey.SIGHT_M = 185        -- farther than this the compass drops pins by itself (maxDistanceM 200)
Survey.LOOT_SETTLE_MS = 1500 -- loot counts this long after the last node went; then it is announced
local LOOT_EDGE_M = 15
local SCAN_MS = 2000
local FLASH_MS = 4000
local DOT_HEIGHT_M = 1.0
local HEIGHT_NEARER = 0.6    -- the site's height is taken again once the player is at this share of the distance it was taken at
local STAND_M = 3            -- standing this close to a node, the player's height is the ground's at its anchor
local SNAP_M = 4             -- a node this close to a free anchor stands on it
local FIRST_M = 1000         -- anchor.m of a place taken from a first place (not a good reading): any reading betters it
local NEARER = 0.7           -- an anchor takes a place read from this share of its own reading's distance or nearer
local STATUS_FONT, FLASH_FONT = "ZoFontGamepad27", "ZoFontGamepadBold48"

Survey.zoneId = nil
Survey.allianceWar = false  -- the zone is Cyrodiil or the Imperial City: it has no survey sites
Survey.sites = nil          -- SavedVars list of the zone's sites; nil until one is remembered here
Survey.site = nil           -- the active site (a SavedVars record)
Survey.nodes = {}           -- node -> true: the located nodes of the active site, this tick
Survey.counts = {}          -- node key -> how many
Survey.count, Survey.unread, Survey.wanted = 0, 0, 0
Survey.tally = ""           -- the last set seen, in words: "2 Columbine, 1 Wormwood, 3 unread"
Survey.present = nil        -- true: nodes stand there; false: seen without any; nil: not seen yet on this visit
Survey.distance = 0         -- player to the site's centre, metres
Survey.rolls = 0            -- sets seen on this visit
Survey.item = nil           -- item id of the survey report that is this site's, as far as known
Survey.loot = Value.NewLoot()
Survey.estimate = nil       -- what the set that stands is worth, in words (Value); nil without prices
Survey.statusText, Survey.valueText, Survey.flashText = nil, nil, nil
local spare = {}
local names = {}
local seenKeys = {}         -- node key -> true: every name read in the set that stands (or was just harvested)
local alerted, judged, harvesting = false, false, false
local tickCount = 0
local flashUntil = 0
local goneMs                -- when the last set went, frame ms
local clearedMs             -- when the last set was harvested, until its loot is announced
local lastCount = 0         -- how many nodes it had
local scanKey, scanMs = "", 0  -- the last scan line's picture, and when the picture was last looked at
local lootDirty = false     -- loot came in since the gold line was last worked out
local taken = {}            -- node key -> nodes of that name whose loot is in the bag while their pin still stands
local takenMs = {}          -- node key -> when that loot last came
local prevCounts = {}       -- node key -> how many stood last tick
local TAKEN_MS = 5000       -- a node still standing this long after its loot came was not the one looted
local MARKER_M = 150        -- Reset Markers' place of a report this close to the site's centre is this site's
local ZONE_GOLD_S = 2 * 3600 -- a zone's running total starts over after this long without a set looted there
local alertedN = 0          -- how many wanted nodes the alert last announced
local usedSeen              -- the Bag.used already looked at
local createdBy = {}        -- anchor -> the node whose place made it, on this visit
local anchorOf = {}         -- node -> the anchor (a record of site.anchors) its dot is drawn on
local occupant = {}         -- anchor -> the node on it
local candidates = {}       -- reused: { d2, node, anchor } for nodes without an anchor
local function Nearer(a, b) return a.d2 < b.d2 end

local function S() return AlchemySurveyReroller.state.savedVars.settings end
local function Wipe(t) for k in pairs(t) do t[k] = nil end end
local Dist = SiteUtils.Dist
local function Round(v) return math.floor(v + 0.5) end
local function Radius(site) return site.r or Survey.SITE_M end

local function EnsureHud()
    if Survey.status then return end
    local tl = WINDOW_MANAGER:CreateTopLevelWindow(AlchemySurveyReroller.name .. "_SurveyTL")
    tl:SetMouseEnabled(false)
    tl:SetAnchorFill(GuiRoot)
    local function Label(suffix, font, offsetY)
        local label = WINDOW_MANAGER:CreateControl(AlchemySurveyReroller.name .. suffix, tl, CT_LABEL)
        label:SetFont(font)
        label:SetAnchor(TOP, tl, TOP, 0, offsetY)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetColor(1, 1, 1, 1)
        label:SetHidden(true)
        return label
    end
    Survey.status = Label("_SurveyStatus", STATUS_FONT, 130)
    Survey.value = Label("_SurveyValue", STATUS_FONT, 162)
    Survey.flash = Label("_SurveyFlash", FLASH_FONT, 200)
    Survey.value:SetColor(1.0, 0.85, 0.2, 1)
    local fragment = ZO_HUDFadeSceneFragment:New(tl)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

---The large line, for FLASH_MS.
local function Flash(text, r, g, b)
    EnsureHud()
    Survey.flashText = text
    Survey.flash:SetText(text)
    Survey.flash:SetColor(r, g, b, 1)
    Survey.flash:SetHidden(false)
    flashUntil = GetFrameTimeMilliseconds() + FLASH_MS
end

local statusGood = false

---The line under the compass; nil hides it. `good`: enough wanted plants stand there, so it takes the wanted colour.
local function SetStatus(text, good)
    EnsureHud()
    good = good == true
    if text == Survey.statusText and good == statusGood then return end
    Survey.statusText, statusGood = text, good
    Survey.status:SetHidden(text == nil)
    if text then
        Survey.status:SetText(text)
        local c = S().wantedColor
        if good then Survey.status:SetColor(c.r, c.g, c.b, 1) else Survey.status:SetColor(1, 1, 1, 1) end
    end
end

---The gold line under it; nil hides it.
local function SetValue(text)
    EnsureHud()
    if text == Survey.valueText then return end
    Survey.valueText = text
    Survey.value:SetHidden(text == nil)
    if text then Survey.value:SetText(text) end
end

local function WantedFirst(a, b)
    local wanted = S().wanted
    local wa, wb = wanted[a] == true, wanted[b] == true
    if wa ~= wb then return wa end
    return a < b
end

---The site's nodes in words, wanted names first: "2 Columbine, 1 Wormwood, 3 unread".
---@return string
local function Tally()
    for i = #names, 1, -1 do names[i] = nil end
    for key in pairs(Survey.counts) do names[#names + 1] = key end
    table.sort(names, WantedFirst)
    local parts = {}
    for i = 1, #names do parts[i] = Survey.counts[names[i]] .. " " .. NodeUtils.Display(names[i]) end
    if Survey.unread > 0 then parts[#parts + 1] = Survey.unread .. " unread" end
    return table.concat(parts, ", ")
end

---The gold looted in this zone lately; 0 when none, or the last set was looted too long ago.
---@return number
local function ZoneGold()
    local z = AlchemySurveyReroller.state.savedVars.zoneGold[Survey.zoneId]
    if z and GetTimeStamp() - z.t <= ZONE_GOLD_S then return z.gold end
    return 0
end

---@return string
local function StatusText(d)
    local head = string.format("SURVEY %dm", Round(d))
    if Survey.item then
        local left = Bag.byId[Survey.item] or 0
        head = string.format("%s  |  %d %s left", head, left, left == 1 and "survey" or "surveys")
    end
    local zoneGold = ZoneGold()
    if zoneGold > 0 then head = string.format("%s  |  zone %s gold", head, SiteUtils.Gold(zoneGold)) end
    if Survey.count > 0 then
        return string.format("%s  |  %d %s: %s", head, Survey.count, Survey.count == 1 and "node" or "nodes", Survey.tally)
    elseif Survey.present == nil then
        return head .. "  |  no nodes seen yet"
    end
    return head .. "  |  no nodes"
end

---What the set is worth, in words: what was looted from it so far plus the estimate for the nodes that still
---stand. nil when there is nothing to say.
---@return string|nil text
local function EstimateText()
    if not Value.Available() then return nil end
    local avg, lo, hi, priced, unpriced, loading = Value.Estimate(Survey.counts, taken)
    local looted = Survey.loot.gold
    if priced == 0 and looted == 0 then return loading and "prices loading" or nil end
    local text
    if priced == 0 then text = string.format("~%s gold", SiteUtils.Gold(looted))
    else
        local least, most = SiteUtils.Gold(looted + lo), SiteUtils.Gold(looted + hi)
        -- the range closes as the nodes are harvested; once it says nothing more it is left out
        if least == most then text = string.format("~%s gold", SiteUtils.Gold(looted + avg))
        else text = string.format("~%s gold (%s-%s)", SiteUtils.Gold(looted + avg), least, most) end
    end
    if Survey.unread > 0 then text = text .. string.format(", %d unread", Survey.unread) end
    if unpriced > 0 then text = text .. string.format(", %d without a price", unpriced) end
    return text
end

---What was looted, in words.
---@return string
local function LootedText(loot)
    if Value.Available() and loot.gold > 0 then return string.format("looted %d: ~%s gold", loot.count, SiteUtils.Gold(loot.gold)) end
    return string.format("looted %d", loot.count)
end

---The gold line for the state the site is in.
---@return string|nil
local function ValueText()
    if not S().showValue then return nil end
    if Survey.count > 0 then return Survey.estimate end
    if Survey.present == false and Survey.loot.count > 0 then return LootedText(Survey.loot) end
    return nil
end

---Does a plant stand here? Only then does a set with too few wanted ones call for another roll.
local function HoldsReagent()
    for key in pairs(Survey.counts) do
        if NodeUtils.IsReagent(key) then return true end
    end
    return false
end

---The remembered site nearest to (x, z), no farther than `within`.
local function NearestSite(x, z, within)
    local sites, best, bestD = Survey.sites, nil, nil
    if not sites then return nil end
    for i = 1, #sites do
        local d = Dist(x, z, sites[i].x, sites[i].z)
        if d <= within and (not bestD or d < bestD) then best, bestD = sites[i], d end
    end
    return best
end

---The best that is known of where a node stands, and the distance it was read from (FIRST_M: a first place by
---the game's distance; nil: a first place by the pin's scale, which may lie metres off along the line of sight).
---@return number x, number z, number|nil m
local function PlaceOf(node)
    if node.bm then return node.bx, node.bz, node.bm end
    return node.x, node.z, node.exact and FIRST_M or nil
end

---Put the site's nodes that have no anchor yet on its anchors: nearest pairs first, one node per anchor. A survey
---node that no free anchor is near makes its own place an anchor, while the site has fewer than a full set.
---A node placed by the pin's scale waits while the game's distance is known: its place is about to be taken again
---(unless its level is not believed: then the scale's place is all there will be).
---@param cur table<table, boolean> the site's nodes this tick
local function Anchor(site, cur)
    local anchors = site.anchors
    if not anchors then anchors = {}; site.anchors = anchors end
    for anchor, node in pairs(occupant) do
        if node.removed or not cur[node] then occupant[anchor] = nil; anchorOf[node] = nil end
    end
    local calibrated = Detection.k ~= nil
    local k, snap2 = 0, SNAP_M * SNAP_M
    for node in pairs(cur) do
        local x, z, m = PlaceOf(node)
        if not anchorOf[node] and (m or not calibrated or node.unbelieved) then
            for i = 1, #anchors do
                local anchor = anchors[i]
                if not occupant[anchor] then
                    local dx, dz = anchor.x - x, anchor.z - z
                    local d2 = dx * dx + dz * dz
                    if d2 <= snap2 then
                        k = k + 1
                        local c = candidates[k]
                        if not c then c = {}; candidates[k] = c end
                        c.d2, c.node, c.anchor = d2, node, anchor
                    end
                end
            end
        end
    end
    for i = #candidates, k + 1, -1 do candidates[i] = nil end
    table.sort(candidates, Nearer)
    local snapped, far2, new = 0, 0, 0
    for i = 1, k do
        local c = candidates[i]
        if not anchorOf[c.node] and not occupant[c.anchor] then
            anchorOf[c.node], occupant[c.anchor] = c.anchor, c.node
            snapped = snapped + 1
            if c.d2 > far2 then far2 = c.d2 end
        end
        c.node, c.anchor = nil, nil
    end
    for node in pairs(cur) do
        local x, z, m = PlaceOf(node)
        if not anchorOf[node] and node.rich and #anchors < Survey.FULL_SET and (m or not calibrated or node.unbelieved) then
            local anchor = { x = x, z = z, m = m }
            anchors[#anchors + 1] = anchor
            anchorOf[node], occupant[anchor], createdBy[anchor] = anchor, node, node
            new = new + 1
        end
    end
    if snapped > 0 or new > 0 then
        LogUtils.Event("anchors: %d node(s) put on a known place (the farthest %.1fm from where the compass put it), %d new place(s); the site has %d",
            snapped, math.sqrt(far2), new, #anchors)
    end
end

---A node whose place was taken again (the game's distance became known) is matched to its place anew; the anchor
---its first, rough place had made goes with it.
local function Unanchor(site, node)
    local anchor = anchorOf[node]
    if not anchor then return end
    anchorOf[node], occupant[anchor] = nil, nil
    if createdBy[anchor] == node and not anchor.m then
        createdBy[anchor] = nil
        local anchors = site.anchors
        for i = #anchors, 1, -1 do
            if anchors[i] == anchor then table.remove(anchors, i) end
        end
    end
end

---An anchor takes the place of the survey node on it when that is better known than its own: read from markedly
---nearer. One log line per move.
---@param cur table<table, boolean> the site's nodes this tick
local function PlaceAnchors(site, cur)
    for node in pairs(cur) do
        local anchor = anchorOf[node]
        if anchor and node.rich then
            local x, z, m = PlaceOf(node)
            if m and (not anchor.m or m <= anchor.m * NEARER) then
                local moved = Dist(anchor.x, anchor.z, x, z)
                local was = anchor.m
                anchor.x, anchor.z, anchor.m = x, z, m
                local index = 0
                for i = 1, #site.anchors do if site.anchors[i] == anchor then index = i end end
                if m == FIRST_M then
                    LogUtils.Event("place %d: moved %.1fm, onto a first place by the game's distance", index, moved)
                else
                    LogUtils.Event("place %d: moved %.1fm, read from %.1fm (%s); the pin's scale said %.1fm, the camera %.1fm above the player",
                        index, moved, m, was == nil and "was a first place by the pin's scale" or was == FIRST_M and "was a first place" or string.format("was read from %.1fm", was),
                        node.bscale or 0, node.bup or 0)
                end
            end
        end
    end
end

---Remember a new site in this zone.
---@return AlchemySurveyRerollerSite
local function NewSite(x, z)
    local all = AlchemySurveyReroller.state.savedVars.sites
    all[Survey.zoneId] = all[Survey.zoneId] or {}
    Survey.sites = all[Survey.zoneId]
    local site = { x = x, z = z }
    Survey.sites[#Survey.sites + 1] = site
    return site
end

local function Reset()
    Wipe(Survey.nodes); Wipe(Survey.counts); Wipe(seenKeys)
    Survey.count, Survey.unread, Survey.wanted, Survey.tally, Survey.estimate = 0, 0, 0, "", nil
    Survey.present, alerted, judged, harvesting = nil, false, false, false
    alertedN = 0
    Survey.item = nil
    Survey.rolls = 0
    Survey.loot = Value.NewLoot()
    goneMs, clearedMs, lastCount, lootDirty = nil, nil, 0, false
    Wipe(anchorOf); Wipe(occupant); Wipe(createdBy)
    Wipe(taken); Wipe(takenMs); Wipe(prevCounts)
end

---Total up what was looted from the set just harvested, and say it.
local function AnnounceLoot()
    clearedMs = nil
    Value.Flush()
    local loot = Survey.loot
    if loot.count == 0 then
        LogUtils.Event("LOOT: no loot seen for the set harvested")
        return
    end
    local sv = AlchemySurveyReroller.state.savedVars
    local totals = sv.totals
    totals.sites, totals.items, totals.gold = totals.sites + 1, totals.items + loot.count, totals.gold + loot.gold
    local nowS = GetTimeStamp()
    local z = sv.zoneGold[Survey.zoneId]
    if not z or nowS - z.t > ZONE_GOLD_S then z = { gold = 0, sites = 0, t = nowS }; sv.zoneGold[Survey.zoneId] = z end
    z.gold, z.sites, z.t = z.gold + loot.gold, z.sites + 1, nowS
    LogUtils.Event("LOOT: %s; %d item(s), %d gold%s; %d gold in this zone over %d set(s)", Value.LootText(loot), loot.count, Round(loot.gold),
        loot.unpriced > 0 and string.format(" (%d item(s) without a price)", loot.unpriced) or "", Round(z.gold), z.sites)
    -- said when the last node went; said again only if more came in since
    local text = string.upper(LootedText(loot))
    if Survey.flashText ~= text then Flash(text, 1.0, 0.85, 0.2) end
end

local function Enter(site, why)
    if Survey.site == site then return end
    if clearedMs then AnnounceLoot() end
    Survey.site = site
    Reset()
    site.spots = nil   -- 0.2.0 kept heights there; the anchors hold them now
    LogUtils.Event("site %s at %.1f, %.1f, radius %dm; %s", why, site.x, site.z, Radius(site), Bag.Describe())
    for _, known in ipairs(Bag.ResetMarkerSites()) do
        LogUtils.Event("Reset Markers puts %s %dm from this site's centre", known.name, Round(Dist(known.x, known.z, site.x, site.z)))
    end
end

local function Leave(why)
    if not Survey.site then return end
    if clearedMs then AnnounceLoot() end
    LogUtils.Event("site left: %s", why)
    Survey.site = nil
    Reset()
    SetStatus(nil); SetValue(nil)
end

---Is the search on: the setting off, or a survey report in the bag?
local function ReportHeld()
    return not S().needReport or Bag.count > 0
end

---Which survey report is the active site's? Sets Survey.item; site.item where it is known for sure.
local function ResolveReport()
    local site = Survey.site
    -- a report was used up while this site was being harvested: it is this site's
    local used = Bag.used
    if used ~= usedSeen then
        usedSeen = used
        if used and site and harvesting and site.item ~= used.id then
            site.item = used.id
            LogUtils.Event("this site's report is %s (%d): one was used while it was harvested", tostring(used.name), used.id)
        end
    end
    if not site then return end
    if not site.item then
        local best, bestD
        for _, known in ipairs(Bag.ResetMarkerSites()) do
            local dm = Dist(known.x, known.z, site.x, site.z)
            if dm <= MARKER_M and (not bestD or dm < bestD) then best, bestD = known, dm end
        end
        if best then
            site.item = best.id
            LogUtils.Event("this site's report is %s (%d): Reset Markers puts it %dm from the centre", best.name, best.id, Round(bestD))
        end
    end
    if site.item then Survey.item = site.item; return end
    -- a guess, not kept: the one report held that is named after this zone. At a site of plants an alchemist's,
    -- at a site of anything else not an alchemist's (English names).
    local zone = string.lower(zo_strformat("<<1>>", GetZoneNameById(Survey.zoneId) or ""))
    local found, several = nil, false
    if zone ~= "" then
        for _, report in ipairs(Bag.reports) do
            local name = string.lower(report.name)
            local alchemist = string.find(name, "alchemist", 1, true) ~= nil
            if string.find(name, zone, 1, true) and (site.plants == nil or site.plants == alchemist) then
                if found then several = true end
                found = report.id
            end
        end
    end
    Survey.item = not several and found or nil
end

---While a report is held and no set stands: one line whenever the pin picture changes, so the log says why no
---site is seen (no pins, pins not located, nodes too far apart, names not read).
local function Scan(px, pz, now)
    if now - scanMs < SCAN_MS then return end
    scanMs = now
    local located, named, rich, nearest = Detection.locatedCount, 0, 0, nil
    for _, node in pairs(Detection.located) do
        if node.name then named = named + 1 end
        if node.rich then rich = rich + 1 end
        local d = Dist(px, pz, node.x, node.z)
        if not nearest or d < nearest then nearest = d end
    end
    local n12 = SiteUtils.DensestGroup(Detection.located, Survey.CLUSTER_M)
    local n30 = SiteUtils.DensestGroup(Detection.located, 30)
    local n60 = SiteUtils.DensestGroup(Detection.located, 60)
    local key = string.format("%d/%d/%d/%d/%d/%d/%d", Detection.liveCount, located, named, rich, n12, n30, n60)
    if key == scanKey then return end
    scanKey = key
    LogUtils.Event("scan: %d pin(s), %d located (%d named, %d a survey node), nearest %s; most together: %d within %dm, %d within 30m, %d within 60m%s",
        Detection.liveCount, located, named, rich, nearest and (Round(nearest) .. "m") or "none", n12, Survey.CLUSTER_M, n30, n60,
        Survey.site and string.format("; site %dm away", Round(Survey.distance)) or "; no site")
end

---Every 500 ms: is there a survey node or a cluster that is a site, or a remembered site near enough?
local function FindSite(px, pz, now)
    Bag.Refresh()
    local held = ReportHeld()
    Detection.paused = not held and Survey.site == nil
    if not held then return end
    local site = Survey.site
    local g2 = Survey.GROUP_M * Survey.GROUP_M
    -- With two sites in sight the nearer one is the active one: a site whose nodes stand is left for another only
    -- once the player is nearer to that.
    local function MayTake(x, z)
        return not site or Survey.count == 0 or Dist(px, pz, x, z) < Survey.distance
    end
    -- a survey node that is not the active site's
    for _, node in pairs(Detection.located) do
        if node.rich then
            local own = false
            if site then
                local dx, dz = node.x - site.x, node.z - site.z
                own = dx * dx + dz * dz <= g2
            end
            if not own and MayTake(node.x, node.z) then
                local known = NearestSite(node.x, node.z, Survey.GROUP_M)
                if known then Enter(known, "found again (survey node " .. NodeUtils.Display(node.name) .. ")"); return end
                -- One survey node alone is no site (the user, 0.7.0: a single Lush node in Cyrodiil): a report
                -- spawns six, so a second one read near it makes the site.
                local near = 0
                for _, other in pairs(Detection.located) do
                    if other.rich then
                        local dx, dz = other.x - node.x, other.z - node.z
                        if dx * dx + dz * dz <= g2 then near = near + 1 end
                    end
                end
                if near >= Survey.RICH_MIN then
                    local new = NewSite(node.x, node.z)
                    new.r = Survey.LOOSE_M
                    Enter(new, string.format("NEW (%d survey nodes, one a %s, zone %s)", near, NodeUtils.Display(node.name), tostring(Survey.zoneId)))
                    return
                end
            end
        end
    end
    -- a cluster that is not the active site's
    if Detection.locatedCount >= Survey.CLUSTER_MIN then
        local r2 = site and Radius(site) * Radius(site)
        local n, cx, cz = SiteUtils.DensestGroup(Detection.located, Survey.CLUSTER_M, function(a)
            if not site then return false end
            local dx, dz = a.x - site.x, a.z - site.z
            return dx * dx + dz * dz <= r2
        end)
        if n >= Survey.CLUSTER_MIN and MayTake(cx, cz) then
            local known = NearestSite(cx, cz, Survey.SAME_SITE_M)
            if known then
                if known ~= site then Enter(known, "found again (cluster)"); return end
            else
                local new = NewSite(cx, cz)
                new.cluster = true
                Enter(new, string.format("NEW (cluster of %d nodes, zone %s)", n, tostring(Survey.zoneId)))
                return
            end
        end
    end
    -- neither: the nearest remembered site, unless the active one still has nodes
    if Survey.count == 0 then
        local near = NearestSite(px, pz, Survey.NEAR_M)
        if near and near ~= site then Enter(near, "remembered") end
        Scan(px, pz, now)
    end
end

---The survey nodes read at a site say where it is: its centre is theirs, its radius reaches past the farthest.
---Only a larger set than any read there before moves it, so a set half harvested does not. Until a full set has
---been read together the radius stays loose: the nodes not read yet may stand farther out. (A site found as a
---cluster has shown its nodes stand together.)
local function Refine(site, n, cx, cz)
    local spread = SiteUtils.Spread(Detection.located, cx, cz, Survey.GROUP_M, function(node) return node.rich == true end)
    local least = (n >= Survey.FULL_SET or site.cluster) and Survey.SITE_M or Survey.LOOSE_M
    site.x, site.z, site.n = cx, cz, n
    site.r = math.min(Survey.MAX_SITE_M, math.max(least, math.ceil(spread + Survey.EDGE_M)))
    LogUtils.Event("site placed by %d survey node(s): centre %.1f, %.1f, farthest %dm out, radius %dm", n, cx, cz, Round(spread), site.r)
end

---100 ms: the active site's nodes, and what changed since the last tick.
local function Tick()
    local s = S()
    if not s.enabled then Leave("switched off"); Detection.paused = true; return end
    if not Survey.zoneId then return end
    local now = GetFrameTimeMilliseconds()
    if flashUntil ~= 0 and now >= flashUntil then
        Survey.flash:SetHidden(true)
        Survey.flashText, flashUntil = nil, 0
    end
    if Survey.allianceWar then Detection.paused = true; return end
    Value.Settle(now)
    if clearedMs and now - clearedMs >= Survey.LOOT_SETTLE_MS then AnnounceLoot() end
    local _, rx, ry, rz = GetUnitRawWorldPosition("player")
    local px, ph, pz = rx / 100, ry / 100, rz / 100
    tickCount = tickCount + 1
    if tickCount % 5 == 0 then
        FindSite(px, pz, now)
        ResolveReport()
    end
    local site = Survey.site
    if not site then return end
    local d = Dist(px, pz, site.x, site.z)
    Survey.distance = d
    if d > Survey.NEAR_M then Leave("out of range"); return end
    -- the site's height, for a dot whose anchor has none yet: the player's, taken at first sight and again each
    -- time he is markedly nearer the centre than when it was last taken. Kept, so the dots stand still.
    if not site.hd or (site.hd > STAND_M and d <= site.hd * HEIGHT_NEARER) then
        site.h, site.hd = ph, d
        LogUtils.Event("site height %.1f taken %dm from its centre", ph, Round(d))
    end

    local cur, counts, wantedKeys = spare, Survey.counts, s.wanted
    Wipe(cur); Wipe(counts)
    local n, unread, wanted, first = 0, 0, 0, nil
    local richN, richX, richZ, others, richIn, loose = 0, 0, 0, 0, 0, 0
    local r2, g2 = Radius(site) * Radius(site), Survey.GROUP_M * Survey.GROUP_M
    for _, node in pairs(Detection.located) do
        local dx, dz = node.x - site.x, node.z - site.z
        local d2 = dx * dx + dz * dz
        if node.rich and d2 <= g2 then richN, richX, richZ = richN + 1, richX + node.x, richZ + node.z end
        if d2 <= r2 and not node.outsider then
            if node.rich or not node.name or not site.rich then
                cur[node] = true
                n = n + 1
                if node.rich then richIn = richIn + 1 end
                if not first or node.addMs < first.addMs then first = node end
                if node.moved then
                    node.moved = nil
                    Unanchor(site, node)
                end
                local anchor = anchorOf[node]
                if not anchor then
                    loose = loose + 1
                elseif not anchor.h then
                    -- standing at the node: the ground's height at its anchor is the player's
                    local sx, sz = anchor.x - px, anchor.z - pz
                    if sx * sx + sz * sz <= STAND_M * STAND_M then anchor.h = ph end
                end
                local key = node.name
                if key then
                    counts[key] = (counts[key] or 0) + 1
                    seenKeys[key] = true
                    if wantedKeys[key] then wanted = wanted + 1 end
                else
                    unread = unread + 1
                end
            else
                others = others + 1
            end
        end
    end
    -- a set is six survey nodes: with six read, whatever else stands here is not the survey's
    if richIn >= Survey.FULL_SET and n > richIn then
        local out = 0
        for node in pairs(cur) do
            if not node.rich then
                node.outsider = true
                cur[node] = nil
                n, out = n - 1, out + 1
                local key = node.name
                if key then
                    counts[key] = counts[key] > 1 and counts[key] - 1 or nil
                    if wantedKeys[key] then wanted = wanted - 1 end
                else
                    unread = unread - 1
                end
            end
        end
        LogUtils.Event("%d survey nodes read: the set is whole, %d other node(s) here left out", richIn, out)
    end
    if loose > 0 then Anchor(site, cur) end
    PlaceAnchors(site, cur)
    spare, Survey.nodes = Survey.nodes, cur
    -- which of last tick's nodes are gone, and how near the player stood to one of them
    local prev, goneN, nearestGone = spare, 0, nil
    for node in pairs(prev) do
        if node.removed then
            goneN = goneN + 1
            local at = anchorOf[node] or node
            local dn = Dist(px, pz, at.x, at.z)
            if not nearestGone or dn < nearestGone then nearestGone = dn end
        end
    end
    -- the set's nodes go together: several gone at once, the player at none of them and no survey node left
    -- standing, so the set went, and what still stands is not the survey's
    if n > 0 and Survey.present == true and goneN >= 2 and richIn == 0 and nearestGone > Survey.HARVEST_M and d <= Survey.SIGHT_M then
        local stay = 0
        for node in pairs(cur) do
            if prev[node] then node.outsider = true; stay = stay + 1 end
            cur[node] = nil
        end
        Wipe(counts)
        n, unread, wanted = 0, 0, 0
        LogUtils.Event("the set went (%d node(s) at once) and %d node(s) still stand here: not the survey's, left out", goneN, stay)
    end
    if richIn > 0 and site.plants == nil then
        -- what kind of survey this is, for telling its report from another's
        for node in pairs(cur) do
            if node.rich then site.plants = NodeUtils.IsReagent(node.name); break end
        end
    end
    if richN > 0 and not site.rich then
        site.rich = true
        LogUtils.Event("a survey prefix was read here: nodes named without one are left out from now on (%d such within the radius)", others)
    end
    if richN > (site.n or 0) then Refine(site, richN, richX / richN, richZ / richN) end

    local changed = n ~= Survey.count or unread ~= Survey.unread or wanted ~= Survey.wanted
    -- a node whose loot came has gone (one fewer of its name stands), or was not the one looted after all
    for key, k in pairs(taken) do
        local fewer = (prevCounts[key] or 0) - (counts[key] or 0)
        if fewer > 0 then k = k - fewer end
        if k <= 0 or now - takenMs[key] > TAKEN_MS then taken[key], takenMs[key] = nil, nil; changed = true else taken[key] = k end
    end
    Wipe(prevCounts)
    for key, k in pairs(counts) do prevCounts[key] = k end
    if n > 0 and n < Survey.count - 1 and d > Radius(site) + LOOT_EDGE_M then
        LogUtils.Event("partial: %d of %d node(s) gone at once, the rest still stand; player %dm from the site", Survey.count - n, Survey.count, Round(d))
    end
    Survey.count, Survey.unread, Survey.wanted = n, unread, wanted
    if n > 0 and changed then Survey.tally = Tally() end
    -- prices arrive late (the price list loads after the UI), so the estimate is also looked at every five seconds
    local reprice = changed or lootDirty
    lootDirty = false
    if n > 0 and (reprice or tickCount % 50 == 0) then Survey.estimate = EstimateText() end

    local was = Survey.present
    if n > 0 and was ~= true then
        if clearedMs then AnnounceLoot() end
        Survey.present, alerted, judged, harvesting = true, false, false, false
        alertedN = 0
        Survey.rolls = Survey.rolls + 1
        Survey.loot = Value.NewLoot()
        Wipe(seenKeys); Wipe(taken); Wipe(takenMs)
        for key in pairs(counts) do seenKeys[key] = true end
        LogUtils.Event("SPAWN: %d node(s), set %d of this visit, handed over with the player %dm from the site, %s", n, Survey.rolls, Round(Dist(first.addX, first.addZ, site.x, site.z)),
            goneMs and string.format("%.1fs after the last set went", (first.addMs - goneMs) / 1000) or "first sight")
        Flash(was == false and "SPAWNED" or "SURVEY SITE", 0.2, 1.0, 0.3)
    elseif n == 0 and was == true then
        goneMs = now
        -- whatever stands on these spots next is read afresh: no pin inherits a name here
        Detection.ForgetLingeringNear(site.x, site.z, Radius(site))
        local estimate = Survey.estimate
        -- how near the player stood to one of the nodes that just went: at one of them, he harvested it
        if not nearestGone then
            Survey.present = false
            LogUtils.Event("no node of the site left: what stood here was read as ordinary nodes")
        elseif nearestGone <= Survey.HARVEST_M then
            Survey.present = false
            clearedMs = now
            LogUtils.Event("CLEARED: last node gone with the player %dm from it, %dm from the site's centre (harvested)", Round(nearestGone), Round(d))
            -- what the player waits for is the total: it is said now (the loot is in the bag before the node goes)
            if Survey.loot.count > 0 then Flash(string.upper(LootedText(Survey.loot)), 1.0, 0.85, 0.2)
            else Flash("SITE CLEARED", 1, 1, 1) end
        elseif d > Survey.SIGHT_M then
            Survey.present = nil
            LogUtils.Event("out of sight: nodes gone with the player %dm from the site, beyond compass range", Round(d))
        else
            Survey.present = false
            LogUtils.Event("RESET: %d node(s) gone (%s)%s, player %dm from the site", lastCount, Survey.tally, estimate and (", " .. estimate) or "", Round(d))
            Flash("RESET", 1.0, 0.85, 0.2)
        end
    end

    if n > 0 then
        lastCount = n
        if wanted >= s.alertAt and wanted > alertedN and not harvesting then
            -- said again each time another wanted node is read: two Columbine, then three
            alerted, alertedN = true, wanted
            local name = "WANTED"
            for key, k in pairs(counts) do
                if wantedKeys[key] and k == wanted then name = string.upper(NodeUtils.Display(key)) end
            end
            local c = s.wantedColor
            Flash(string.format("%d %s", wanted, name), c.r, c.g, c.b)
        elseif not alerted and not judged and wanted + math.max(0, Survey.FULL_SET - richIn) < s.alertAt then
            -- a set is six: even if every survey node not read yet were a wanted one, there would be too few.
            -- So the verdict comes as soon as it is certain, not only once all six are read.
            judged = true
            if not harvesting and HoldsReagent() then
                local c = s.rerollColor
                Flash(string.format("ONLY %d: RE-ROLL", wanted), c.r, c.g, c.b)
            end
        end
    end
    if tickCount % 5 == 0 or reprice or was ~= Survey.present then
        SetStatus(StatusText(d), alerted)
        SetValue(ValueText())
    end
end

---EVENT_LOOT_RECEIVED: what the player picks at the site counts toward the set being harvested.
local function OnLoot(_, _, itemLink, quantity, _, lootType, isSelf)
    if not isSelf or type(itemLink) ~= "string" then return end
    if lootType ~= nil and LOOT_TYPE_ITEM ~= nil and lootType ~= LOOT_TYPE_ITEM then return end
    local site = Survey.site
    if not site then return end
    local now = GetFrameTimeMilliseconds()
    if not (Survey.present == true or clearedMs) then return end
    local _, rx, _, rz = GetUnitRawWorldPosition("player")
    if Dist(rx / 100, rz / 100, site.x, site.z) > Radius(site) + LOOT_EDGE_M then return end
    harvesting, lootDirty = true, true
    local key = Value.AddLoot(Survey.loot, itemLink, quantity or 1, seenKeys, now)
    -- the node this came from still stands for a moment: it is looted, so it leaves the estimate now. Loot of one
    -- name within MERGE_MS is one node's.
    if key and (Survey.counts[key] or 0) > (taken[key] or 0) then
        if not (takenMs[key] and now - takenMs[key] < Value.MERGE_MS) then
            taken[key] = (taken[key] or 0) + 1
            -- the player stands at the plant he harvests: how far from him does its dot stand? (The check of the
            -- dots' places in the field: a plant is harvested from a metre or two.)
            local px, pz = rx / 100, rz / 100
            local best, bestD
            for node in pairs(Survey.nodes) do
                if node.name == key then
                    local at = anchorOf[node] or node
                    local dn = Dist(px, pz, at.bx or at.x, at.bz or at.z)
                    if not bestD or dn < bestD then best, bestD = at, dn end
                end
            end
            if best then
                LogUtils.Event("harvest: %s, its dot %.1fm from the player (%s)", NodeUtils.Display(key), bestD,
                    best.m == nil and (best.bm and string.format("no place of the site's, read from %.1fm", best.bm) or "a first place by the pin's scale")
                    or best.m == FIRST_M and "a first place" or string.format("read from %.1fm", best.m))
            end
        end
        takenMs[key] = now
    end
    -- loot that comes after the last node went: the total on screen follows
    if clearedMs then Flash(string.upper(LootedText(Survey.loot)), 1.0, 0.85, 0.2) end
end

---Draw the active site with `place(x, z, h, r, g, b, a)`; `ph` = the player's height. A dot's size says nothing:
---every dot of the site is the same size.
function Survey.Draw(place, ph)
    local site = Survey.site
    if not site then return end
    local s = S()
    local wantedKeys, c, unread, other, empty = s.wanted, s.wantedColor, s.unreadColor, s.otherColor, s.emptyColor
    local base = site.h or ph
    for node in pairs(Survey.nodes) do
        local key = node.name
        -- on its anchor; a node without one, where its best reading put it, or its first place
        local anchor = anchorOf[node]
        local x, z = node.bx or node.x, node.bz or node.z
        if anchor then x, z = anchor.x, anchor.z end
        local h = (anchor and anchor.h or base) + DOT_HEIGHT_M
        if key and wantedKeys[key] then
            place(x, z, h, c.r, c.g, c.b, c.a)
        elseif key then
            place(x, z, h, other.r, other.g, other.b, other.a)
        else
            place(x, z, h, unread.r, unread.g, unread.b, unread.a)
        end
    end
    -- no node there: one white dot on the site itself
    if Survey.count == 0 then place(site.x, site.z, base + DOT_HEIGHT_M, empty.r, empty.g, empty.b, empty.a) end
end

---One line for /asr.
---@return string
function Survey.Describe()
    local site = Survey.site
    local remembered = Survey.sites and #Survey.sites or 0
    if not S().enabled then return "switched off" end
    if Survey.allianceWar then return "resting: no survey report leads into the Alliance War, so no site is looked for here" end
    if not site then return string.format("no survey site near; %d remembered in this zone", remembered) end
    return string.format("survey site %dm away (radius %dm): %d node(s), %d wanted, %d unread%s; %d site(s) remembered in this zone",
        Round(Survey.distance), Radius(site), Survey.count, Survey.wanted, Survey.unread, Survey.count > 0 and (" (" .. Survey.tally .. ")") or "", remembered)
end

---SITE HERE: the site is where the player stands, as wide as the nodes around him.
function Survey.MarkHere()
    if not Survey.zoneId then return end
    if Survey.allianceWar then LogUtils.Log("no site set: no survey report leads into the Alliance War"); return end
    local _, rx, ry, rz = GetUnitRawWorldPosition("player")
    local px, ph, pz = rx / 100, ry / 100, rz / 100
    local site = NearestSite(px, pz, Survey.SAME_SITE_M) or NewSite(px, pz)
    local spread = SiteUtils.Spread(Detection.located, px, pz, Survey.MAX_SITE_M, function() return true end)
    site.x, site.z, site.h, site.hd, site.manual, site.n, site.rich, site.cluster, site.anchors = px, pz, ph, 0, true, nil, nil, nil, nil
    site.item, site.plants = nil, nil
    site.r = math.min(Survey.MAX_SITE_M, math.max(Survey.SITE_M, math.ceil(spread + Survey.EDGE_M)))
    if Survey.site == site then Survey.site = nil end
    Enter(site, "SET BY HAND")
    LogUtils.Log("survey site set here, radius %dm", site.r)
end

---Forget every remembered site, in every zone.
function Survey.Forget()
    local all = AlchemySurveyReroller.state.savedVars.sites
    for zoneId in pairs(all) do all[zoneId] = nil end
    Survey.sites = nil
    Leave("sites forgotten")
    LogUtils.Log("survey sites forgotten")
end

---Write every pin to the log: where it is from the player, what it is called, how long it has been there.
function Survey.Dump()
    local _, rx, _, rz = GetUnitRawWorldPosition("player")
    local px, pz = rx / 100, rz / 100
    local now = GetFrameTimeMilliseconds()
    local s = S()
    local wasLog = s.log
    s.log = true
    Bag.Scan()
    LogUtils.Event("dump: v%s, zone %s, player at %.1f, %.1f; %s; %s; %s", AlchemySurveyReroller.version, tostring(Survey.zoneId), px, pz, Bag.Describe(), Survey.Describe(),
        Detection.paused and "detection resting" or "detection running")
    LogUtils.Event("dump: pins shared with [%s]; prices %s", table.concat(Detection.chained, ", "), Value.Available() and "from TSC Price Fetcher" or "none (TSC Price Fetcher not loaded)")
    for _, known in ipairs(Bag.ResetMarkerSites()) do
        LogUtils.Event("dump: Reset Markers puts %s %dm from the player (%.1f, %.1f)", known.name, Round(Dist(known.x, known.z, px, pz)), known.x, known.z)
    end
    if Value.Available() then
        local prices = {}
        for i, name in ipairs(NodeUtils.FLOWERS) do
            local price, loading = Value.Price(NodeUtils.Key(name))
            prices[i] = name .. " " .. (price and tostring(Round(price)) or (loading and "loading" or "none"))
        end
        LogUtils.Event("dump: prices: %s", table.concat(prices, "; "))
    end
    local list, unlocated = {}, 0
    for _, node in pairs(Detection.pins) do
        if node.x then list[#list + 1] = node else unlocated = unlocated + 1 end
    end
    table.sort(list, function(a, b) return Dist(a.x, a.z, px, pz) < Dist(b.x, b.z, px, pz) end)
    for i = 1, math.min(#list, 40) do
        local node = list[i]
        LogUtils.Event("dump: node %dm from the player at %+.1f, %+.1f: %s; pin %.1fs old", Round(Dist(node.x, node.z, px, pz)), node.x - px, node.z - pz,
            node.name and (NodeUtils.Display(node.name) .. (node.rich and " (survey node)" or " (plain)")) or "unread", (now - node.addMs) / 1000)
    end
    LogUtils.Event("dump: %d located node(s)%s, %d pin(s) not located yet (never in view)", #list, #list > 40 and ", the nearest 40 listed" or "", unlocated)
    LogUtils.Event("dump: distance %s", Detection.k and string.format("%.1f levels per cm, %d pin(s) agreed, %d not believed", Detection.k, Detection.kPairs, Detection.unbelieved) or "by the pins' scale: no pin has been under the compass centre in this zone")
    local anchors = Survey.site and Survey.site.anchors
    for i = 1, anchors and #anchors or 0 do
        local anchor, on = anchors[i], occupant[anchors[i]]
        LogUtils.Event("dump: place %d at %+.1f, %+.1f, %s; %s", i, anchor.x - px, anchor.z - pz,
            anchor.m == nil and "a first place by the pin's scale" or anchor.m == FIRST_M and "a first place" or string.format("read from %.1fm", anchor.m),
            on and string.format("the node on it was first put %.1fm from it, from %dm%s", Dist(on.x, on.z, anchor.x, anchor.z), Round(on.firstM or 0),
                on.bm and string.format(", and best read %.1fm from it, from %.1fm", Dist(on.bx, on.bz, anchor.x, anchor.z), on.bm) or "") or "no node on it")
    end
    s.log = wasLog
    LogUtils.Log("%d node(s) written to the log, %d pin(s) not located", #list, unlocated)
end

function Survey.Initialize()
    EnsureHud()
    local name = AlchemySurveyReroller.name
    EVENT_MANAGER:RegisterForEvent(name .. "_SurveyActivated", EVENT_PLAYER_ACTIVATED, function()
        Leave("area loaded")
        Survey.zoneId = GetZoneId(GetUnitZoneIndex("player"))
        local all = AlchemySurveyReroller.state.savedVars.sites
        -- No survey report leads into the Alliance War (the survey reports' zones: every base-game country but
        -- Cyrodiil, and some chapters). So no site is there, whatever the pins look like: the user, 0.8.0, still
        -- saw one for a single Lush node in Cyrodiil.
        Survey.allianceWar = IsPlayerInAvAWorld()
        if Survey.allianceWar then
            local had = all[Survey.zoneId] and #all[Survey.zoneId] or 0
            all[Survey.zoneId] = nil
            LogUtils.Event("zone %s is the Alliance War: no survey report leads here, so no site is looked for; %d remembered site(s) forgotten", tostring(Survey.zoneId), had)
        end
        Survey.sites = all[Survey.zoneId]
        scanKey = ""
    end)
    EVENT_MANAGER:RegisterForEvent(name .. "_SurveyDeactivated", EVENT_PLAYER_DEACTIVATED, function() Leave("area unloading") end)
    EVENT_MANAGER:RegisterForEvent(name .. "_SurveyLoot", EVENT_LOOT_RECEIVED, OnLoot)
    EVENT_MANAGER:RegisterForUpdate(name .. "_Survey", 100, Tick)
end

AlchemySurveyReroller.Survey = Survey
