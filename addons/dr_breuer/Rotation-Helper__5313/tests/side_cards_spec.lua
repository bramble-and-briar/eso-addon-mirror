-- 0.11.127: the left and the right card can each be switched off, and the
-- dark boxes' transparency changes nothing but the boxes.
local file = assert(io.open("tests/addon_spec.lua", "r"))
local source = file:read("*a"); file:close()
local ending = assert(source:find("local manifest = assert(io.open", 1, true))
local scenario = [=[
bars[0], bars[1] = {[3] = 114108, [4] = 40382}, {}
fixture.inCombat, fixture.target = true, true
local manifest = assert(io.open("Rotation Helper.txt", "r"))
for line in manifest:lines() do
    local path = line:match("^%s*([^#%s].-%.lua)%s*$")
    if path then dofile(path) end
end
manifest:close(); emit(EVENT_ADD_ON_LOADED, "Rotation Helper")
local RH = RotationHelper
local UI, Panel = RH.UI, RH.Panel
assert(RH.saved.showPreviousCard == true and RH.saved.showNextCard == true and RH.saved.hudBackground == 20)
local function shown()
    return not UI.previousCard.control.hidden, not UI.backgrounds.previous.hidden,
        not UI.nextCard.control.hidden, not UI.backgrounds.next.hidden, not UI.centerCard.control.hidden
end
local clock = 100
local function cast() clock = clock + 1.2; fixture.now, fixture.gcdRemaining = clock, 1000; emit(EVENT_ACTION_SLOT_ABILITY_USED, 3); RH.Update() end
local function check(left, right, why)
    for _ = 1, 2 do
        cast()
        for step = 0, 4 do -- during and after the slide
            fixture.now = clock + step * 0.1
            if UI.window.handlers.OnUpdate then UI.window.handlers.OnUpdate() end
            RH.Update()
            local a, b, c, d, center = shown()
            assert(a == left and b == left and c == right and d == right and center, why)
            assert(left or UI.outgoingCard.control.hidden, "nothing slides out of a missing left card")
            local model = UI.nextCard.model
            assert(model and model.skill, "the next skill is still planned behind the hidden card")
        end
        assert(UI.centerCard.x == 0 and UI.centerCard.scale == 1 and UI.centerCard.alpha == 1, "the centre settles")
    end
end
fixture.now = clock; RH.Refresh(); RH.Update()
check(true, true, "both by default")
RH.saved.showPreviousCard = false; check(false, true, "left off")
RH.saved.showNextCard = false; check(false, false, "both off")
RH.saved.showPreviousCard = true; check(true, false, "right off")
RH.saved.showNextCard = true; check(true, true, "both back")

-- The boxes: 20 % is the look from before, 100 % is gone, 0 % is solid.
local function near(a, b) return math.abs(a - b) < 0.011 end
local item = UI.centerCard
local function rest() return {item.icon.alpha or 1, item.skillKey.alpha or 1, item.skillCap.centerColor[4], item.control.alpha, item.swapIcon.color and item.swapIcon.color[4] or 1} end
local before = table.concat(rest(), "|")
for _, case in ipairs({{20, 0.78, 0.9, 0.68}, {100, 0, 0, 0.68}, {0, 0.975, 1, 1}, {60, 0.39, 0.45, 0.68}, {"x", 0.78, 0.9, 0.68}}) do
    RH.saved.hudBackground = case[1]; UI.ApplyStyle(); RH.Update()
    for role, frame in pairs(UI.backgrounds) do
        assert(near(frame.centerColor[4], case[2]) and near(frame.edgeColor[4], case[3]), role .. " at " .. tostring(case[1]))
        assert(near(frame.alpha or 1, role == "center" and 1 or case[4]), role .. " strength at " .. tostring(case[1]))
    end
    assert(near(UI.bashBackground.centerColor[4], case[2]))
    assert(near(item.progress.alpha, math.min(1, case[2] / 0.78)), "the GCD bar goes with its box")
    assert(table.concat(rest(), "|") == before, "icons, keys and texts keep their strength")
end
RH.saved.hudBackground = 20

-- The settings page.
Panel.Toggle(); Panel.ShowPage("settings")
local function click(control) control.handlers.OnClicked(control, 1) end
assert(Panel.leftBox.checked and Panel.rightBox.checked and Panel.background.value.text == "20")
click(Panel.leftBox); assert(RH.saved.showPreviousCard == false and not Panel.leftBox.checked and Panel.rightBox.checked)
click(Panel.rightBox); assert(RH.saved.showNextCard == false)
click(Panel.leftBox); click(Panel.rightBox); assert(RH.saved.showPreviousCard == true and RH.saved.showNextCard == true)
for _ = 1, 12 do click(Panel.background.plus) end
assert(RH.saved.hudBackground == 100 and not Panel.background.plus.enabled and near(UI.backgrounds.center.centerColor[4], 0))
print("Side cards and boxes: left/right switches, slides, transparency and settings passed")
]=]
assert(loadstring(source:sub(1, ending - 1) .. scenario, "@sidecards"))()
