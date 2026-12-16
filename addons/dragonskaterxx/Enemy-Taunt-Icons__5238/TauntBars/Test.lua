--[[
  /tauntbars test      watches a fight for 60 seconds and says what works on this client
  /tauntbars status    what the addon has seen so far
]]
local TB = TauntBars
local X = {}
TB.Test = X

function X.Start()
    if X.rec then X.Finish() return end
    X.rec = { untilTime = TB.Now() + 60, facts = {} }
    for k, v in pairs(TB.sv.facts) do X.rec.facts[k] = v end
    TB.Print("test started, 60 seconds. Please taunt an enemy and keep the crosshair on it for 2 seconds. If you can, let another tank taunt something too.")
    TB.Wake()
end

function X.Tick(now)
    if X.rec and now > X.rec.untilTime then X.Finish() end
end

function X.Finish()
    local before = X.rec.facts
    X.rec = nil
    local facts = TB.sv.facts
    local function New(key) return (facts[key] or 0) - (before[key] or 0) end
    local function Say(ok, good, bad) TB.Print((ok and "|c33DD55yes|r  " or "|cFF5544no|r   ") .. (ok and good or bad)) end
    TB.Print("test finished:")
    Say(New("taunts mine") > 0, "your taunts are seen", "no taunt of yours was seen")
    Say(New("markers placed") > 0, "enemies you taunt get a marker", "no marker was placed (taunted enemy not under the crosshair, or it had one already)")
    Say(New("ring pictures") > 0, "rings were put over enemies' heads", "no ring was put over an enemy's head")
    local others = 0
    for k in pairs(facts) do
        if k:find("^taunts by others") then others = others + New(k) end
    end
    Say(others > 0, "other players' taunts are seen", "no taunt by another player was seen")
end

function X.Status()
    local sv = TB.sv
    local rings = 0
    for _, u in pairs(TB.Taunts.units) do if TB.Ring.IsDrawn(u) then rings = rings + 1 end end
    TB.Print("version %s, %s", TB.version, sv.enabled and "on" or "OFF")
    TB.Print("enemies tracked: %d, rings: %d, in the list: %d", TB.Taunts.count, rings, TB.Display.listed or 0)
    for _, u in pairs(TB.Taunts.units) do
        TB.Print("   %s: %s, %.1f s, marker %s", u.name ~= "" and u.name or "(out of range)", TB.WhoText(u), math.max(0, u.finish - TB.Now()), tostring(u.marker or "none"))
    end
    TB.Print("target markers on the compass: %s", GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_COMPASS_TARGET_MARKERS) and "on" or "OFF (should be on)")
    local names = {}
    for key in pairs(TB.Share.sharers) do names[#names + 1] = key end
    TB.Print("sharing: %s; members heard from: %s", TB.Share.status, #names > 0 and table.concat(names, ", ") or "none")
    local keys = {}
    for k in pairs(sv.facts) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do TB.Print("   %s: %d", k, sv.facts[k]) end
    if #sv.log > 0 then TB.Print("your last taunts:") end
    for i = math.max(1, #sv.log - 7), #sv.log do
        local e = sv.log[i]
        TB.Print("   %s: skill %d, flew %d ms, marker: %s%s, ring after %s", e.name, e.skill, e.flight, e.marked, e.marker and " (took " .. e.marker .. " ms)" or "", e.ring and e.ring .. " ms" or "-")
    end
    if sv.lastError then TB.Print("last error: %s", sv.lastError) end
end
