-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local newMock = dofile("tests/eso.lua")
local health = COMBAT_MECHANIC_FLAGS_HEALTH
local magicka = COMBAT_MECHANIC_FLAGS_MAGICKA
local stamina = COMBAT_MECHANIC_FLAGS_STAMINA
local mount = COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA
local passed = 0

local function equal(actual, expected)
    assert(actual == expected, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
end

local function near(actual, expected)
    assert(math.abs(actual - expected) < 0.00001, "expected " .. expected .. ", got " .. actual)
end

local function test(name, body)
    local ok, failure = xpcall(body, debug.traceback)
    if not ok then error(name .. "\n" .. failure, 0) end
    passed = passed + 1
    print("ok - " .. name)
end

local function getGroup(window, name)
    for _, child in ipairs(window.children) do
        if child.name == "$(parent)" .. name then return child end
    end
end

local function getHealth(window)
    local controls = window.children
    local offset = window.hudElementRef and 1 or 0
    local function child(index) return controls[index + offset] end
    return {
        health = {
            track = child(1), fill = child(2), divider = child(3), label = child(4), lowerLabel = child(5),
            trauma = child(6), damage = child(7), marker = child(13), outline = child(14), lowOutline = child(16),
        },
        healingSymbols = child(15),
        shield = { track = child(8), fill = child(9), divider = child(10), label = child(11), lowerLabel = child(12) },
    }
end

local function getResources(window)
    local controls = window.children
    return {
        resourceWindow = window,
        primary = {
            track = controls[1], fill = controls[2], label = controls[14], marker = controls[8], outline = controls[9],
            lowOutline = controls[16], thresholdMarker = controls[17],
        },
        secondary = {
            track = controls[3], fill = controls[4], label = controls[15], marker = controls[10], outline = controls[11],
            lowOutline = controls[19], thresholdMarker = controls[20],
        },
        mount = { track = controls[5], fill = controls[6], marker = controls[7], icon = controls[12] },
        resourceDivider = controls[13],
    }
end

local function getArcs(mock)
    local left = mock.windows.LFPlayerFramesLeft
    local right = mock.windows.LFPlayerFramesRight
    local group = getGroup(left, "OuterResources")
    local arcs = getHealth(left)
    local target = right.children
    arcs.target = { track = target[2], fill = target[3], divider = target[4], label = target[5],
        lowerLabel = target[6], damage = target[7] }
    for key, value in pairs(getResources(group)) do arcs[key] = value end
    return arcs
end

local function start(mock)
    mock:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    return getArcs(mock)
end

local function visibility(arcs, showHealth, showPlayer, showShield, showMount)
    equal(arcs.health.track.hidden, not showHealth)
    equal(arcs.primary.track.hidden, not showPlayer)
    equal(arcs.secondary.track.hidden, not showPlayer)
    equal(arcs.shield.track.hidden, not showShield)
    equal(arcs.mount.track.hidden, not showMount)
    equal(arcs.mount.icon.hidden, not showMount)
end

local function getOption(mock, name)
    for _, option in ipairs(mock.options) do
        if option.name == name then return option end
    end
    error("Missing option " .. name)
end

local function setOption(mock, name, value)
    getOption(mock, name).setFunc(value)
end

local function readTexture(path)
    local file = assert(io.open(path, "rb"))
    local data = file:read("*a")
    file:close()
    return data
end

local function paintedBounds(texture, tileX, y, width, minAlpha, minGray)
    -- Skip the DDS header and sample the alpha byte of each BGRA pixel in the tile.
    local first, last
    for x = tileX, tileX + 127 do
        local alphaOffset = 128 + 4 * ((width or 256) * y + x + 1)
        if texture:byte(alphaOffset) >= (minAlpha or 128) and texture:byte(alphaOffset - 1) >= (minGray or 0) then
            first, last = first or x, x
        end
    end
    return first, last
end

test("arc textures taper toward both tips and the mount track follows the inside edge", function()
    local atlas = readTexture("art/arcs.dds")
    local mountAtlas = readTexture("art/mount-arc.dds")
    local outsideAtlas = readTexture("art/mount-arc-outside.dds")
    local outlineAtlas = readTexture("art/health-outline.dds")
    for _, tile in ipairs({ { atlas, 128 }, { atlas, 384 }, { mountAtlas, 128 }, { outsideAtlas, 128 } }) do
        local texture, center = tile[1], tile[2]
        for _, x in ipairs({ 0, 128 }) do
            local function coverage(y)
                local alpha = 0
                for column = x, x + 127 do
                    alpha = alpha + texture:byte(128 + 4 * (256 * y + column + 1))
                end
                return alpha
            end
            for _, side in ipairs({ -1, 1 }) do
                local middle = coverage(center + side * 70)
                local tip = coverage(center + side * 94)
                assert(coverage(center) > middle and middle > tip, "Track and fill must taper toward each tip")
            end
        end
    end

    for _, texture in ipairs({ atlas, mountAtlas, outsideAtlas }) do
        local left, right = paintedBounds(texture, 0, 128)
        local lightLeft, lightRight = paintedBounds(texture, 0, 128, 256, 128, 1)
        equal(lightLeft - left, 1)
        equal(right - lightRight, 1)
    end
    for y = 35, 220 do
        -- Measure the tracks separately from the black antialiasing around them.
        local resourceLeft = paintedBounds(atlas, 0, y, 256, 128, 55)
        local _, mountRight = paintedBounds(mountAtlas, 0, y, 256, 128, 55)
        local gap = resourceLeft - mountRight - 1
        assert(gap >= 3 and gap <= 5, "Mount must follow the resource track with a small gap")
        local rimLeft = paintedBounds(atlas, 0, y)
        local _, mountRimRight = paintedBounds(mountAtlas, 0, y)
        assert(rimLeft - mountRimRight > 1, "Black rims must leave room between the tracks")
        local healthOutlineLeft, outlineRight = paintedBounds(outlineAtlas, 0, y, 128, 1)
        local brightLeft, brightRight = paintedBounds(outlineAtlas, 0, y, 128, 128, 160)
        local _, shieldRight = paintedBounds(mountAtlas, 0, y, 256, 1)
        assert(brightLeft - (shieldRight - 3) >= 2, "Shield needs to clear the bright part of the health outline")
        assert(brightLeft + 22 - outlineRight >= 1 and healthOutlineLeft + 22 - brightRight >= 1,
            "Health and resource outlines need to remain distinct")
        local outsideLeft = paintedBounds(outsideAtlas, 0, y, 256, 1)
        assert(outsideLeft - outlineRight > 1, "Outside mount arc must clear the stamina outline")
    end
end)

test("manifest initialization, HUD scenes, and stock frame replacement", function()
    local mock = newMock()
    mock:fire(EVENT_ADD_ON_LOADED, "LibAddonMenu-2.0")
    equal(next(mock.windows), nil)
    local arcs = start(mock)
    equal(mock.panel.data.author, "@flyingparchment")
    equal(#HUD_SCENE.fragments, 2)
    for index, fragment in ipairs(HUD_SCENE.fragments) do
        equal(HUD_UI_SCENE.fragments[index], fragment)
        equal(HUD_EDITOR_SCENE_KEYBOARD.fragments[index], fragment)
        equal(fragment.window.mouseEnabled, false)
    end
    for _, frame in ipairs({ ZO_PlayerAttributeHealth, ZO_PlayerAttributeMagicka,
        ZO_PlayerAttributeStamina, ZO_PlayerAttributeMountStamina }) do
        equal(frame.hidden, true)
        frame:SetHidden(false)
        equal(frame.hidden, true)
    end
    equal(ZO_PlayerAttributeSiegeHealth.hidden, false)
    equal(ZO_PlayerAttributeWerewolf.hidden, false)
    visibility(arcs, false, false, false, false)
    equal(next(mock.updates), nil)
end)

test("Edit HUD exposes both sides when full and drags each group independently", function()
    local mock = newMock()
    local arcs = start(mock)
    local left = mock.hudElements.keyboard.LFPlayerFramesLeft
    local right = mock.hudElements.keyboard.LFPlayerFramesRight
    equal(left.title, "LFPlayerFrames (Left)")
    equal(right.title, "LFPlayerFrames (Right)")
    equal(mock.hudElements.gamepad.LFPlayerFramesLeft.window, left.window)
    equal(mock.hudElements.gamepad.LFPlayerFramesRight.window, right.window)

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    visibility(arcs, true, true, true, true)
    equal(arcs.shield.fill.hidden, false)
    equal(arcs.mount.fill.hidden, false)
    equal(arcs.health.track.anchor[2], left.window)
    equal(arcs.health.divider.anchor[2], left.window)
    equal(arcs.shield.divider.anchor[2], left.window)
    equal(arcs.shield.label.anchor[2], arcs.shield.divider)
    equal(arcs.shield.lowerLabel.anchor[2], arcs.shield.divider)
    equal(arcs.resourceWindow.anchor[2], left.window)
    equal(arcs.primary.track.anchor[2], arcs.resourceWindow)
    equal(arcs.resourceDivider.anchor[2], arcs.resourceWindow)
    equal(arcs.primary.label.anchor[2], arcs.resourceDivider)
    equal(arcs.secondary.label.anchor[2], arcs.resourceDivider)
    equal(arcs.mount.icon.anchor[2], arcs.resourceWindow)

    local initialRightX = right.window.anchor[4]
    local initialLeftX = left.window.anchor[4]
    equal(initialLeftX + arcs.health.track.anchor[4], -102)
    equal(initialRightX + arcs.target.track.anchor[4], 102)
    equal(arcs.target.label.text, "75000")
    equal(left.window.anchor[5], 0)
    equal(right.window.anchor[5], 0)
    near(arcs.health.track.anchor[5] + arcs.health.track.height / 2, 0)
    equal(left.window.hudElementRef.height, 488)
    equal(right.window.hudElementRef.height, 488)
    assert(left.window.hudElementRef.width / 2 > arcs.shield.divider.anchor[4] + arcs.shield.divider.width)
    left:move(-275, -65)
    equal(right.window.anchor[4], initialRightX)
    right:move(235, -145)
    equal(left.window.anchor[4], -275)
    equal(left.window.anchor[5], -65)
    equal(right.window.anchor[5], -145)

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWN)
    equal(next(mock.updates), nil)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_HIDING)
    mock:flush()
    visibility(arcs, false, false, false, false)
    equal(arcs.target.track.hidden, true)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 5000, 1)
    mock:flush()
    visibility(arcs, true, false, true, false)
    equal(left.window.anchor[4], -275)
    equal(right.window.anchor[4], 235)
end)

test("curved health and shield readouts stay visible with resources fixed on the left", function()
    local mock = newMock(nil, nil, { layout = "split", resourceSide = "right" })
    local arcs = start(mock)
    local left = mock.windows.LFPlayerFramesLeft
    local right = mock.windows.LFPlayerFramesRight
    for _, option in ipairs(mock.options) do
        assert(option.name ~= "Display layout")
        assert(option.name ~= "Magicka and stamina side")
    end
    setOption(mock, "Track opacity (%)", 55)
    setOption(mock, "Fill opacity (%)", 65)
    mock:flush()

    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:target(45000, 60000)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 6000, 1)
    mock:flush()
    equal(getGroup(right, "OuterResources"), nil)
    equal(arcs.resourceWindow.hidden, false)
    equal(arcs.resourceWindow.anchor[2], left)
    assert(arcs.primary.track.coords[1] > arcs.primary.track.coords[2])
    equal(arcs.target.track.hidden, false)
    equal(arcs.health.track.hidden, false)
    near(arcs.target.track.anchor[4], -arcs.health.track.anchor[4])
    near(arcs.target.track.height, arcs.health.track.height)
    equal(arcs.target.track.alpha, 0.55)
    equal(arcs.primary.fill.alpha, 0.65)
    assert(arcs.target.track.coords[1] < arcs.target.track.coords[2])
    near(arcs.resourceWindow.anchor[4], -22)
    equal(arcs.shield.track.hidden, false)
    equal(arcs.shield.label.text, "6000")
    equal(arcs.target.label.text, "45000")
    equal(arcs.health.label.text, "30000")
    equal(arcs.target.label.hidden, false)
    equal(arcs.health.label.hidden, false)
    equal(arcs.mount.track.hidden, true)

    local unmountedReadout = arcs.resourceDivider.anchor
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 70, 100)
    mock:flush()
    equal(arcs.mount.track.hidden, false)
    equal(arcs.mount.track.texture, "/LFPlayerFrames/art/mount-arc-outside.dds")
    assert(arcs.mount.track.height < arcs.secondary.track.height)
    near(arcs.mount.track.anchor[5] + arcs.mount.track.height,
        arcs.secondary.track.anchor[5] + arcs.secondary.track.height)
    equal(arcs.mount.icon.anchor[1], RIGHT)
    equal(arcs.resourceDivider.anchor, unmountedReadout)
    near(arcs.mount.icon.anchor[5] - arcs.resourceDivider.anchor[5], 42)

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    local leftEdge = arcs.resourceWindow.anchor[4] + arcs.resourceDivider.anchor[4] - arcs.resourceDivider.width
    assert(leftEdge > -left.hudElementRef.width / 2)
    mock.hudElements.keyboard.LFPlayerFramesLeft:move(-300, 20)
    equal(arcs.resourceWindow.anchor[2], left)
    near(right.anchor[4], 250)

    mock:selectMenuOption("Show curved frames", false)
    mock:flush()
    equal(left.lfEnabled, false)
    equal(right.lfEnabled, false)
    mock:selectMenuOption("Show curved frames", true)
    mock:flush()
    equal(arcs.resourceWindow.hidden, false)
    near(left.anchor[4], -300)
    near(right.hudElementRef.width, 320)
end)

test("the outside mount arc clears the readout when stamina is the upper segment", function()
    local mock = newMock({ primary = "stamina" })
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:power(stamina, 28000, 36000)
    mock:flush()
    local unmountedReadout = arcs.resourceDivider.anchor

    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 90, 100)
    mock:flush()
    equal(arcs.resourceDivider.anchor, unmountedReadout)
    equal(arcs.mount.track.hidden, false)
    near(arcs.mount.track.anchor[5], arcs.primary.track.anchor[5])
    local mountBottom = arcs.mount.track.anchor[5] + arcs.mount.track.height
    near(arcs.resourceDivider.anchor[5] - mountBottom, 42)

    mock:power(stamina, 950, 1000)
    mock:flush()
    equal(arcs.mount.track.hidden, false)
    near(arcs.mount.track.height, 32)
    near(arcs.mount.icon.anchor[5] - arcs.resourceDivider.anchor[5], 42)
end)

test("the horse icon clears the painted mount track across its full height", function()
    local mock = newMock({ primary = "stamina" })
    local arcs = start(mock)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 90, 100)

    local function checkClearance()
        mock:flush()
        local track, icon = arcs.mount.track, arcs.mount.icon
        equal(icon.hidden, false)
        local texture = readTexture(track.texture:match("^/LFPlayerFrames/(.+)$"))
        local top, bottom = track.coords[3] * 256, track.coords[4] * 256
        local iconBottom = icon.anchor[5] + icon.height / 2
        local lastRow = math.ceil(math.min(bottom,
            top + (iconBottom - track.anchor[5]) * (bottom - top) / track.height)) - 1
        local iconEdge = icon.anchor[4]
        local mirrored = track.coords[1] > track.coords[2]
        local trackStart = track.anchor[4]
        for y = math.floor(top), lastRow do
            local left, right = paintedBounds(texture, 0, y, 256, 1)
            if left then
                local screenLeft = mirrored and trackStart - right - 1 or trackStart + left
                local screenRight = mirrored and trackStart - left or trackStart + right + 1
                local gap = icon.anchor[1] == LEFT and iconEdge - screenRight or screenLeft - iconEdge
                assert(gap >= 1, string.format("Horse icon overlaps the mount track at row %d", y))
            end
        end
    end

    mock:power(stamina, 28000, 36000)
    checkClearance()
    mock:power(stamina, 950, 1000) -- Check the readout clearance fallback too.
    checkClearance()
    mock:clickMenuButton("Recheck primary resource")
    checkClearance()
end)

test("target health follows the reticle independently of player visibility and damage", function()
    local mock = newMock(nil, nil, { healthThreshold = 90, tintLow = true })
    mock.targetPower = { 100000, 100000, 100000 }
    local arcs = start(mock)
    equal(arcs.health.track.hidden, true)
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.label.text, "100000")
    equal(arcs.target.lowerLabel.text, "100%")

    mock:fire(EVENT_POWER_UPDATE, "reticleover", 0, health, 30000, 60000, 75000)
    mock:flush()
    equal(arcs.target.label.text, "30000")
    equal(arcs.target.lowerLabel.text, "40%")
    assert(arcs.target.fill.height < arcs.target.track.height)
    equal(arcs.health.track.hidden, true)

    mock:target(12000, 40000)
    mock:flush()
    equal(arcs.target.label.text, "12000")
    equal(arcs.target.lowerLabel.text, "30%")

    mock:damage(ACTION_RESULT_DAMAGE, 6000)
    mock:power(health, 24000, 30000)
    mock:flush()
    equal(arcs.health.damage.hidden, false)
    equal(arcs.health.lowOutline.hidden, false)
    equal(arcs.target.label.text, "12000")
    equal(arcs.target.label.color[2], 1)

    mock:fire(EVENT_POWER_UPDATE, "reticleover", 0, health, 0, 40000, 40000)
    mock:flush()
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.fill.hidden, true)
    equal(arcs.target.lowerLabel.text, "0%")

    mock:target()
    mock:fire(EVENT_POWER_UPDATE, "reticleover", 0, health, 8000, 40000, 40000)
    mock:flush()
    equal(arcs.target.track.hidden, true)
    equal(arcs.target.label.hidden, true)
end)

test("compact target shows health, identity and difficulty and clears damage on a target change", function()
    local mock = newMock(nil, nil, { targetFrame = "alongside" })
    local arcs = start(mock)
    local bar = getGroup(mock.windows.LFPlayerFramesTarget, "Health")
    local fill, name, percent = getGroup(bar, "Fill"), getGroup(bar, "Name"), getGroup(bar, "Percent")
    local elite, boss, damage = getGroup(bar, "EliteBorder"), getGroup(bar, "BossBorder"), getGroup(bar, "Damage")
    equal(bar.hidden, true)

    mock.targetName = "A hostile target with a name too long for the bar"
    mock.targetDifficulty = MONSTER_DIFFICULTY_DEADLY
    mock.targetReaction, mock.targetMarker = UNIT_REACTION_HOSTILE, 1
    mock:target(64000, 100000)
    mock:flush()
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.lowerLabel.text, "64%")
    equal(bar.hidden, false)
    equal(name.text, "|t18:18:marker-1.dds|t " .. mock.targetName)
    equal(name.wrapMode, TEXT_WRAP_MODE_ELLIPSIS)
    equal(name.maxLineCount, 1)
    assert(name:GetTextWidth() > name.width)
    assert(name.width + percent:GetTextWidth() < bar.width)
    equal(percent.text, "64%")
    near(fill.width, bar.width * 0.64)
    equal(fill.height, bar.height)
    equal(elite.hidden, false)
    equal(boss.hidden, false)
    equal(boss.width, bar.width + 6)

    mock:targetHealth(35000, 100000)
    mock:flush()
    equal(arcs.target.lowerLabel.text, "35%")
    equal(arcs.target.damage.hidden, false)
    equal(damage.hidden, false)
    near(damage.width, bar.width * 0.29)
    mock.targetName, mock.targetDifficulty, mock.targetMarker = "Elite", MONSTER_DIFFICULTY_HARD, nil
    mock:target(35000, 100000) -- Identity changes even when health and reaction are identical.
    mock:flush()
    equal(name.text, "Elite")
    equal(elite.hidden, false)
    equal(boss.hidden, true)
    equal(arcs.target.damage.hidden, true)
    equal(damage.hidden, true)

    mock.targetPlayer, mock.targetPrimaryName = true, "@primary"
    mock:fire(EVENT_UNIT_CHARACTER_NAME_CHANGED, "reticleover")
    mock:flush()
    equal(name.text, "@primary")
    equal(elite.hidden, true)
    mock.targetMarker = 2
    mock:fire(EVENT_TARGET_MARKER_UPDATE)
    mock:flush()
    equal(name.text, "|t18:18:marker-2.dds|t @primary")

    mock.targetPlayer, mock.targetName, mock.targetCaption = false, "Nelvani", "Merchant"
    mock.targetReaction, mock.targetMarker = UNIT_REACTION_FRIENDLY, nil
    mock:target(10000, 10000)
    mock:flush()
    equal(name.text, "Nelvani  ·  Merchant")
    equal(fill.hidden, true)
    equal(percent.hidden, true)
    mock:target(0, 0)
    mock:flush()
    equal(bar.hidden, false)
    mock:fire(EVENT_PLAYER_DEACTIVATED)
    mock:flush()
    equal(bar.hidden, true)
end)

test("player target indicators flank the readout and can be toggled independently", function()
    local mock = newMock(nil, nil, { targetFrame = "replace", targetFrameHeight = 1, targetFrameWidth = 128 })
    start(mock)
    local window = mock.windows.LFPlayerFramesTarget
    local bar = getGroup(window, "Health")
    local name, percent = getGroup(bar, "Name"), getGroup(bar, "Percent")
    local barOffset = bar.anchor[5]
    equal(name.anchor[1], BOTTOMLEFT)
    equal(percent.anchor[1], BOTTOMRIGHT)

    mock.targetPlayer, mock.targetPrimaryName = true, "@leveling"
    mock.targetLevel, mock.targetChampion, mock.targetPoints = 42, true, 160
    mock.targetClassId, mock.targetClassIcon = 3, "target-class.dds"
    mock.targetAlliance = ALLIANCE_EBONHEART_PACT
    mock:target(64, 100)
    mock:flush()
    local function icon(path) return "|t18:18:" .. path .. "|t" end
    local classIcon = icon(mock.targetClassIcon)
    local allianceIcon = icon("alliance-" .. mock.targetAlliance .. ".dds")
    equal(name.text, classIcon .. allianceIcon .. " @leveling")
    equal(percent.text, "|t18:18:normal-dungeon-icon.dds|t 42 64%")

    mock.targetLevel = 50
    mock:fire(EVENT_LEVEL_UPDATE, "reticleover")
    mock:flush()
    equal(percent.text, "|t14:14:champion-icon.dds|t 160 64%")
    mock.targetPoints = 1500
    mock:fire(EVENT_CHAMPION_POINT_UPDATE, "reticleover")
    mock:flush()
    equal(percent.text, "|t14:14:champion-icon.dds|t 1500 64%")
    assert(name.width + percent:GetTextWidth() < bar.width)

    mock:selectMenuOption("Show target class icon", false)
    mock:flush()
    equal(name.text, allianceIcon .. " @leveling")
    equal(percent.text, "|t14:14:champion-icon.dds|t 1500 64%")
    mock:selectMenuOption("Show target alliance icon", false)
    mock:selectMenuOption("Show target class icon", true)
    mock:flush()
    equal(name.text, classIcon .. " @leveling")
    mock:selectMenuOption("Show target level", false)
    mock:flush()
    equal(name.text, classIcon .. " @leveling")
    equal(percent.text, "64%")

    mock.targetPlayer = false
    mock:target(64, 100)
    mock:flush()
    equal(name.text, "Test Target")
    equal(percent.text, "64%")
    equal(bar.anchor[5], barOffset)

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    equal(name.text, icon(mock.progression.classIcon) .. " Target Preview")
    equal(percent.text, "64%")
end)

test("the two target bars can be configured independently outside combat", function()
    local mock = newMock(nil, nil, { defaultFrames = "show" })
    HUD_SCENE:changeState(SCENE_SHOWN)
    local arcs = start(mock)
    local right = mock.windows.LFPlayerFramesRight
    local stock = mock.stockTarget
    local mode = "Horizontal target frame"
    local showCurved = "Show curved target bar out of combat"
    local showHorizontal = "Show horizontal target frame out of combat"
    stock:SetHiddenForReason("OtherAddon", true)
    equal(getOption(mock, mode).getFunc(), "curved")
    equal(getOption(mock, mode).choices[1], "Off")
    equal(getOption(mock, "Target frame width").disabled(), true)
    equal(getOption(mock, showHorizontal).disabled(), true)
    mock:selectMenuOption(mode, "alongside")
    mock:target(30, 100)
    mock:flush()
    local bar = getGroup(mock.windows.LFPlayerFramesTarget, "Health")
    equal(bar.hidden, false)
    equal(arcs.target.track.hidden, false)
    equal(stock.writes, 1)
    local damage = getGroup(bar, "Damage")
    mock:selectMenuOption(showCurved, false)
    mock:targetHealth(25, 100)
    mock:flush()
    equal(arcs.target.track.hidden, true)
    equal(arcs.target.damage.hidden, true)
    equal(bar.hidden, false)
    equal(damage.hidden, false)
    mock:selectMenuOption(showHorizontal, false)
    mock:selectMenuOption(showCurved, true)
    mock:targetHealth(20, 100)
    mock:flush()
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.damage.hidden, false)
    equal(bar.hidden, true)
    equal(damage.hidden, true)

    mock:selectMenuOption(mode, "replace")
    mock:selectMenuOption(showCurved, false)
    mock:flush()
    equal(stock.hiddenReasons.LFPlayerFrames, true)
    equal(bar.hidden, true)
    equal(right.hidden, true)
    equal(arcs.target.track.hidden, true)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(bar.hidden, false)
    equal(right.hidden, false)
    equal(arcs.target.track.hidden, false)
    equal(stock.writes, 2)
    equal(ZO_PlayerAttributeHealth.hidden, false)
    mock:selectMenuOption(mode, "alongside")
    mock:flush()
    equal(stock.hiddenReasons.LFPlayerFrames, nil)
    equal(stock.hiddenReasons.OtherAddon, true)
    equal(stock.writes, 3)
    mock:selectMenuOption("Show curved frames", false)
    mock:flush()
    equal(right.hidden, true)
    equal(bar.hidden, false)
    mock:selectMenuOption("Show curved frames", true)
    mock:selectMenuOption(mode, "curved")
    mock:flush()
    equal(right.hidden, false)
    equal(arcs.target.track.hidden, false)
    equal(bar.hidden, true)
    equal(stock.writes, 3)
end)

test("compact target preview resizes and keeps its own Edit HUD position across reloads", function()
    local mock = newMock(nil, nil, { targetFrame = "replace", targetFrameWidth = 192,
        targetFrameHeight = 22, showTargetOutOfCombat = false, showTargetClass = false, showTargetLevel = false })
    local arcs = start(mock)
    local element = mock.hudElements.keyboard.LFPlayerFramesTarget
    local window = element.window
    local bar = getGroup(window, "Health")
    local right = mock.hudElements.keyboard.LFPlayerFramesRight
    equal(mock.hudElements.gamepad.LFPlayerFramesTarget.window, window)
    equal(bar.hidden, true)
    equal(right:IsValid(), false)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    equal(bar.hidden, false)
    equal(right:IsValid(), true)
    equal(right.window.hidden, false)
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.lowerLabel.text, "75%")
    local name, percent = getGroup(bar, "Name"), getGroup(bar, "Percent")
    equal(name.text, "Target Preview")
    equal(getGroup(bar, "BossBorder").width, 198)
    local existingLeftX = mock.windows.LFPlayerFramesLeft.anchor[4]
    element:move(40, -180)
    mock:selectMenuOption("Target frame width", 320)
    local heightOption = getOption(mock, "Target frame height")
    equal(heightOption.min, 1)
    equal(heightOption.step, 1)
    mock:selectMenuOption("Target frame height", 19)
    mock:flush()
    equal(name.anchor[1], BOTTOMLEFT)
    equal(percent.anchor[1], BOTTOMRIGHT)
    mock:selectMenuOption("Target frame height", 20)
    mock:flush()
    equal(name.anchor[1], LEFT)
    equal(percent.anchor[1], RIGHT)

    mock:selectMenuOption("Target frame height", 36)
    mock:flush()
    equal(window.hudElementRef.width, 326)
    equal(window.hudElementRef.height, 42)
    equal(getGroup(bar, "Fill").height, 36)
    near(getGroup(bar, "Fill").width, 204.8)
    equal(window.anchor[4], 40)
    equal(mock.windows.LFPlayerFramesLeft.anchor[4], existingLeftX)

    mock:selectMenuOption("Target frame height", 1)
    mock:flush()
    equal(getGroup(bar, "Fill").height, 1)
    equal(getGroup(getGroup(bar, "Border"), "Left").height, 1)
    equal(getGroup(bar, "BossBorder").height, 7)
    equal(window.hudElementRef.height, 28)
    equal(name.anchor[3], TOPLEFT)
    equal(percent.anchor[3], TOPRIGHT)
    equal(name.anchor[5], -3)
    equal(percent.anchor[5], name.anchor[5])
    equal(percent.text, "64%")

    mock:selectMenuOption("Show curved frames", false)
    mock:flush()
    equal(right:IsValid(), false)
    equal(bar.hidden, false)
    mock:selectMenuOption("Show curved frames", true)
    mock:flush()
    equal(right:IsValid(), true)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_HIDING)
    mock:flush()
    equal(right:IsValid(), false)
    equal(arcs.target.track.hidden, true)
    local reloaded = newMock(nil, mock.savedHud, mock.settings)
    start(reloaded)
    local restored = reloaded.windows.LFPlayerFramesTarget
    equal(restored.anchor[4], 40)
    equal(restored.anchor[5], -180)
    equal(restored.hudElementRef.width, 326)
    equal(restored.hudElementRef.height, 28)
    local restoredBar = getGroup(restored, "Health")
    equal(restoredBar.hidden, true)
    equal(restoredBar.height, 1)
    equal(getGroup(restoredBar, "Name").anchor[1], BOTTOMLEFT)
end)

test("the curved target bar can be hidden outside combat and still previews in Edit HUD", function()
    local mock = newMock(nil, nil, { hideWhenFull = false })
    local arcs = start(mock)
    local arc = arcs.target
    local right = mock.hudElements.keyboard.LFPlayerFramesRight
    local option = "Show curved target bar out of combat"
    equal(getOption(mock, option).getFunc(), true)
    mock:target(60000, 60000)
    mock:flush()
    equal(arc.track.hidden, false)

    mock:selectMenuOption(option, false)
    mock:flush()
    for _, control in pairs(arc) do equal(control.hidden, true) end
    equal(arcs.primary.track.hidden, false)
    equal(right:IsValid(), false)

    mock:targetHealth(45000, 60000)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(arc.track.hidden, false)
    equal(arc.label.text, "45000")
    equal(arc.damage.hidden, true)

    mock:targetHealth(30000, 60000)
    mock:flush()
    equal(arc.damage.hidden, false)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, false)
    mock:flush()
    for _, control in pairs(arc) do equal(control.hidden, true) end

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    equal(arc.track.hidden, false)
    equal(arc.lowerLabel.text, "75%")
    equal(right:IsValid(), true)
    equal(right.window.hidden, false)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_HIDING)
    mock:flush()
    equal(arc.track.hidden, true)
    equal(right:IsValid(), false)

    mock:selectMenuOption(option, true)
    mock:flush()
    equal(arc.track.hidden, false)
    equal(arc.label.text, "30000")
    mock:selectMenuOption(option, false)
    mock:targetHealth(0, 60000)
    mock:flush()
    equal(arc.fill.hidden, true)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    equal(arc.track.hidden, false)
    equal(arc.fill.hidden, false)
    equal(arc.lowerLabel.text, "75%")
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_HIDDEN)
    mock:flush()
    equal(arc.track.hidden, true)
    equal(arc.fill.hidden, true)
end)

test("target health loss fades with the same timing as a player hit", function()
    local mock = newMock()
    local arcs = start(mock)
    local arc = arcs.target
    mock:target(60000, 60000)
    mock:targetHealth(51000, 60000)
    mock:targetHealth(42000, 60000)
    mock:flush()
    equal(arc.damage.hidden, false)
    near(arc.damage.coords[3], arc.track.coords[3])
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(arc.damage.alpha, 1)
    equal(mock.timelines[2].plays, 1)
    equal(arcs.health.damage.hidden, true)

    mock:advance(150)
    near(arc.damage.alpha, 0.5)
    mock:targetHealth(51000, 60000)
    mock:flush()
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(mock.timelines[2].plays, 1)
    mock:advance(150)
    equal(arc.damage.hidden, true)

    mock:targetHealth(42000, 60000)
    mock:flush()
    equal(arc.damage.hidden, false)
    mock:targetHealth(35000, 60000)
    mock:target(35000, 60000)
    mock:flush()
    equal(arc.damage.hidden, true)
    equal(mock.timelines[2].plays, 2)
    mock:targetHealth(30000, 50000)
    mock:flush()
    equal(arc.damage.hidden, true)
    mock:targetHealth(20000, 50000)
    mock:flush()
    equal(arc.damage.hidden, false)
    mock:target()
    mock:flush()
    equal(arc.damage.hidden, true)
end)

test("the target fill follows reaction and neutral targets turn red during combat", function()
    local mock = newMock()
    local arcs = start(mock)
    local arc = arcs.target
    mock:target(50000, 50000)
    mock:flush()
    local yellow = arc.fill.color
    assert(yellow[1] > 0.8 and yellow[2] > 0.7 and yellow[3] < 0.4)

    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    local red = arc.fill.color
    assert(red[1] > 0.8 and red[2] < 0.4 and red[3] < 0.4)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, false)
    mock:flush()
    equal(arc.fill.color[2], yellow[2])

    mock.targetReaction = UNIT_REACTION_HOSTILE
    mock:fire(EVENT_DISPOSITION_UPDATE, "group1")
    mock:flush()
    equal(arc.fill.color[2], yellow[2])
    mock:fire(EVENT_DISPOSITION_UPDATE, "reticleover")
    mock:flush()
    equal(arc.fill.color[2], red[2])

    for _, reaction in ipairs({ UNIT_REACTION_FRIENDLY, UNIT_REACTION_NPC_ALLY,
        UNIT_REACTION_PLAYER_ALLY, UNIT_REACTION_COMPANION }) do
        mock.targetReaction = reaction
        mock:target(50000, 50000)
        mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
        mock:flush()
        local green = arc.fill.color
        assert(green[1] < 0.4 and green[2] > 0.7 and green[3] < 0.5)
    end
end)

test("each saved native position is restored when the active HUD profile is ready", function()
    local mock = newMock(nil, {
        keyboard = { LFPlayerFramesLeft = { x = -275, y = -65 }, LFPlayerFramesRight = { x = 235, y = -145 } },
        gamepad = { LFPlayerFramesLeft = { x = -310, y = -80 }, LFPlayerFramesRight = { x = 320, y = -85 } },
    })
    mock.hudProfileReady = false
    mock.gamepad = true
    start(mock)
    equal(mock.windows.LFPlayerFramesLeft.anchor[4], -250)
    equal(mock.windows.LFPlayerFramesRight.anchor[4], 250)
    mock:loadHudProfile()
    equal(mock.windows.LFPlayerFramesLeft.anchor[4], -310)
    equal(mock.windows.LFPlayerFramesRight.anchor[4], 320)
    equal(mock.windows.LFPlayerFramesLeft.anchor[5], -80)
    equal(mock.windows.LFPlayerFramesRight.anchor[5], -85)

    local reload = newMock(nil, mock.savedHud)
    start(reload)
    equal(reload.windows.LFPlayerFramesLeft.anchor[4], -275)
    equal(reload.windows.LFPlayerFramesRight.anchor[4], 235)
end)

test("combat, player depletion and settings control the player curves", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    visibility(arcs, true, true, false, false)
    equal(arcs.health.label.text, "30000")
    equal(arcs.health.lowerLabel.text, "100%")
    mock:fire(EVENT_PLAYER_COMBAT_STATE, false)
    mock:flush()
    visibility(arcs, false, false, false, false)
    mock:power(magicka, 6000, 24000)
    mock:flush()
    visibility(arcs, true, true, false, false)
    equal(arcs.primary.label.text, "6000 - 25%")
    mock:power(magicka, 24000, 24000)
    setOption(mock, "Hide when full", false)
    mock:flush()
    visibility(arcs, true, true, false, false)
    setOption(mock, "Curved resource readout", "percent")
    mock:flush()
    equal(arcs.health.label.text, "100%")
    setOption(mock, "Curved resource readout", "number")
    mock:flush()
    equal(arcs.health.label.text, "30000")
    setOption(mock, "Curved resource readout", "none")
    mock:flush()
    equal(arcs.health.label.hidden, true)
    equal(arcs.health.fill.hidden, false)
end)

test("travel keeps full bars hidden through provisional stats and regeneration", function()
    local mock = newMock()
    mock.powers[health] = { 30534, 30534, 30534 }
    mock.powers[magicka] = { 28394, 28394, 28394 }
    mock.powers[stamina] = { 20604, 20604, 20604 }
    local arcs = start(mock)
    visibility(arcs, false, false, false, false)

    mock:fire(EVENT_PLAYER_DEACTIVATED)
    mock:power(magicka, 1027, 16072)
    mock:flush()
    visibility(arcs, false, false, false, false)
    mock.powers[health] = { 20464, 20464, 20464 }
    mock.powers[stamina] = { 1027, 12520, 12520 }
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    visibility(arcs, false, false, false, false)

    mock:advance(100)
    mock:power(health, 30534, 30534)
    mock:power(magicka, 26320, 28394)
    mock:power(stamina, 20604, 20604)
    mock:flush()
    visibility(arcs, false, false, false, false)
    mock:advance(1900)
    mock:power(magicka, 27804, 28394)
    mock:flush(1000)
    visibility(arcs, false, false, false, false)
    mock:advance(1000)
    mock:power(magicka, 28394, 28394)
    mock:flush()
    visibility(arcs, false, false, false, false)
    equal(next(mock.updates), nil)
end)

test("travel grace expires or ends for combat or a new resource loss", function()
    for _, reason in ipairs({ "timeout", "combat", "loss" }) do
        local mock = newMock()
        local arcs = start(mock)
        mock:fire(EVENT_PLAYER_DEACTIVATED)
        mock.powers[magicka] = { 1000, 16000, 16000 }
        mock:fire(EVENT_PLAYER_ACTIVATED)
        mock:flush()
        mock:advance(100)
        -- Zone scaling changes the maximum from the departure value.
        mock:power(magicka, 25000, 27000)
        mock:flush()
        visibility(arcs, false, false, false, false)

        if reason == "timeout" then
            mock:flush(4899)
            visibility(arcs, false, false, false, false)
            mock:advance(1)
        elseif reason == "combat" then
            mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
        else
            mock:advance(300)
            mock:power(magicka, 20000, 27000)
        end
        mock:flush()
        visibility(arcs, true, true, false, false)
        equal(next(mock.updates), nil)
    end
end)

test("travel grace applies only when player bars were already hidden", function()
    for _, hideWhenFull in ipairs({ true, false }) do
        local mock = newMock(nil, nil, { hideWhenFull = hideWhenFull })
        local arcs = start(mock)
        mock:power(stamina, 9000, 18000)
        mock:flush()
        visibility(arcs, true, true, false, false)
        mock:fire(EVENT_PLAYER_DEACTIVATED)
        mock:fire(EVENT_PLAYER_ACTIVATED)
        mock:flush()
        visibility(arcs, true, true, false, false)
        equal(next(mock.updates), nil)
    end
end)

test("only mounted depletion shows mount stamina, independently of the other curves", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:flush()
    visibility(arcs, false, false, false, false)
    mock:power(mount, 0, 100)
    mock:flush()
    visibility(arcs, false, false, false, true)
    equal(arcs.mount.fill.hidden, true)
    mock:power(health, 22000, 30000)
    mock:flush()
    visibility(arcs, true, true, false, true)
    mock:power(mount, 100, 100)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    visibility(arcs, true, true, false, false)
    mock:power(mount, 40, 100)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, false)
    mock:power(mount, 20, 100)
    mock:flush()
    visibility(arcs, true, true, false, false)
    mock.powers[mount] = { 100, 100, 100 }
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:flush()
    visibility(arcs, true, true, false, false)
end)

test("mount stamina follows either stamina segment and has only its horse icon at the top", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    local unmountedReadout = arcs.resourceDivider.anchor
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    setOption(mock, "Low mount stamina threshold (%)", 20)
    mock:power(mount, 50, 100)
    mock:flush()
    local function verifyAlignment(staminaArc, upper)
        near(arcs.mount.track.anchor[4], staminaArc.track.anchor[4])
        near(arcs.mount.track.width, staminaArc.track.width)
        local top = arcs.mount.track.anchor[5]
        local bottom = top + arcs.mount.track.height
        if upper then
            near(top, staminaArc.track.anchor[5])
            near(arcs.resourceDivider.anchor[5] - bottom, 42)
        else
            near(top - arcs.resourceDivider.anchor[5], 42)
            near(bottom, staminaArc.track.anchor[5] + staminaArc.track.height)
        end
        equal(arcs.mount.track.texture, "/LFPlayerFrames/art/mount-arc-outside.dds")
        equal(arcs.mount.icon.anchor[1], RIGHT)
        near(arcs.mount.icon.anchor[5], arcs.mount.track.anchor[5])
        equal(arcs.mount.fill.hidden, false)
        assert(arcs.mount.fill.height < arcs.mount.track.height, "Mount fill must use its own percentage")
    end
    verifyAlignment(arcs.secondary)
    equal(arcs.mount.icon.texture, "/LFPlayerFrames/art/horse.dds")
    local labelCount = 0
    for _, control in ipairs(arcs.resourceWindow.children) do
        if control.font then labelCount = labelCount + 1 end
    end
    equal(labelCount, 2)

    local initialIconY = arcs.mount.icon.anchor[5]
    local initialMarkerY = arcs.mount.marker.anchor[5]
    local mountedReadout = arcs.resourceDivider.anchor
    equal(mountedReadout, unmountedReadout)
    mock:power(stamina, 16000, 18000, 36000)
    mock:flush()
    verifyAlignment(arcs.secondary)
    assert(arcs.mount.icon.anchor[5] < initialIconY, "Mount icon should follow a moving split")
    assert(arcs.mount.marker.anchor[5] < initialMarkerY, "Mount marker should follow a moving split")
    mountedReadout = arcs.resourceDivider.anchor
    mock:power(mount, 100, 100)
    mock:flush()
    equal(arcs.resourceDivider.anchor, mountedReadout)
    mock:power(mount, 50, 100)

    mock.powers[stamina] = { 32000, 38000, 38000 }
    mock:clickMenuButton("Recheck primary resource")
    mock:flush()
    verifyAlignment(arcs.primary, true)
    setOption(mock, "Curved resource readout", "none")
    mock:flush()
    equal(arcs.mount.icon.hidden, false)
    mock:power(mount, 100, 100)
    mock:flush()
    equal(arcs.mount.icon.hidden, true)
end)

test("always-visible resources show full mount stamina only while mounted", function()
    local mock = newMock()
    local arcs = start(mock)
    setOption(mock, "Hide when full", false)
    mock:flush()
    visibility(arcs, true, true, false, false)

    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:flush()
    visibility(arcs, true, true, false, true)
    near(arcs.mount.fill.height, arcs.mount.track.height)

    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    setOption(mock, "Hide when full", true)
    mock:flush()
    visibility(arcs, true, true, false, false)

    setOption(mock, "Hide when full", false)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, false)
    mock:flush()
    visibility(arcs, true, true, false, false)
end)

test("late load reads existing mount, player, and shield state", function()
    local mock = newMock()
    mock.activated = true
    mock.mounted = true
    mock.powers[mount] = { 45, 100, 100 }
    mock.powers[stamina] = { 34000, 34000, 34000 }
    mock.visuals[ATTRIBUTE_VISUAL_POWER_SHIELDING] = { 12000, 15000, 5 }
    mock:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    mock:flush()
    local arcs = getArcs(mock)
    visibility(arcs, true, false, true, true)
    equal(arcs.shield.label.text, "12000")
    equal(arcs.shield.lowerLabel.text, "40%")
    equal(arcs.mount.fill.hidden, false)
    equal(mock.character.primary, "stamina")
end)

test("shields wake only health and shield, taking the current total once per redraw", function()
    local mock = newMock()
    local arcs = start(mock)
    local shield = ATTRIBUTE_VISUAL_POWER_SHIELDING
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, shield, 6000, 1)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, shield, 9000, 2, 3000, 0)
    mock:flush()
    visibility(arcs, true, false, true, false)
    equal(arcs.health.label.text, "30000")
    equal(arcs.health.lowerLabel.text, "100%")
    equal(arcs.shield.label.text, "9000")
    equal(arcs.shield.lowerLabel.text, "30%")
    equal(mock.visualReads[shield], 2)
    equal(mock.visualReads[ATTRIBUTE_VISUAL_TRAUMA], 1)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, shield, 37500, 4)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, shield, 1000, 3)
    mock:flush()
    equal(arcs.shield.label.text, "37500")
    equal(arcs.shield.lowerLabel.text, "125%")
    near(arcs.shield.fill.height, arcs.shield.track.height)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, shield, 6000, 5, 0, 31500)
    mock:flush()
    equal(arcs.shield.label.text, "6000")
    equal(arcs.shield.lowerLabel.text, "20%")
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, shield, 0, 6, 6000)
    mock:flush()
    visibility(arcs, false, false, false, false)
end)

test("Defile, Trauma, and grouped healing-blocked cues can coexist", function()
    local mock = newMock()
    mock.buffs = { { slot = 1, id = 61726 } }
    mock.buffTypes[12345] = BUFF_TYPE_MAJOR_DEFILE
    mock.visuals[ATTRIBUTE_VISUAL_TRAUMA] = { 7500, 7500, 1 }
    mock.visuals[ATTRIBUTE_VISUAL_NO_HEALING] = { 1, 1, 1 }
    local arcs = start(mock)
    visibility(arcs, false, false, false, false)
    mock:power(health, 15000, 30000)
    mock:flush()
    local normalTrack = arcs.health.track.color
    local defileColor = arcs.health.fill.color
    equal(defileColor[2], 0.61)
    equal(arcs.health.trauma.hidden, false)
    equal(arcs.health.label.text, "15000")
    equal(arcs.health.lowerLabel.text, "50%")
    mock.grouped = true
    mock:fire(EVENT_GROUP_UPDATE)
    mock:flush()
    equal(arcs.health.track.color[2], 0.39)
    equal(arcs.health.fill.color, defileColor)
    mock:effect(EFFECT_RESULT_GAINED, 2, 12345)
    mock:effect(EFFECT_RESULT_FADED, 1, 61726)
    mock:flush()
    equal(arcs.health.fill.color, defileColor)
    mock:effect(EFFECT_RESULT_FADED, 2, 12345)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, ATTRIBUTE_VISUAL_TRAUMA, 0, 2, 7500)
    mock.grouped = false
    mock:fire(EVENT_GROUP_UPDATE)
    mock:flush()
    equal(arcs.health.fill.color[2], 0.27)
    near(arcs.health.track.color[2], normalTrack[2])
    equal(arcs.health.trauma.hidden, true)
end)

test("buffs and build events keep the primary stable until you recheck it", function()
    local mock = newMock()
    local arcs = start(mock)
    equal(mock.character.primary, "magicka")
    mock:power(stamina, 24000, 28000, 30000)
    mock:flush()
    equal(mock.character.primary, "magicka")
    equal(arcs.secondary.label.text, "24000 - 80%")
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:fire(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, 0, 0)
    mock:fire(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, BAG_WORN, 0)
    mock:fire(EVENT_ATTRIBUTE_UPGRADE_UPDATED)
    mock:fire(EVENT_ARMORY_BUILD_RESTORE_RESPONSE, ARMORY_BUILD_RESTORE_RESULT_SUCCESS)
    mock:flush()
    equal(mock.character.primary, "magicka")
    mock:power(stamina, 18000, 18000)
    mock:flush()
    equal(mock.character.primary, "magicka")
    equal(next(mock.updates), nil)

    mock.powers[stamina] = { 24000, 28000, 30000 }
    mock:clickMenuButton("Recheck primary resource")
    mock:flush()
    equal(mock.character.primary, "stamina")
    equal(arcs.primary.label.text, "24000 - 80%")
    mock.powers[stamina] = { 18000, 24000, 24000 }
    mock:clickMenuButton("Recheck primary resource")
    mock:flush()
    equal(mock.character.primary, "stamina")
    local reload = newMock(mock.character)
    start(reload)
    equal(reload.character.primary, "stamina")
    reload:clickMenuButton("Recheck primary resource")
    reload:flush()
    equal(reload.character.primary, "magicka")
end)

test("resource segments split their screen height by maximum and fill independently", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:power(magicka, 30000, 60000)
    mock:power(stamina, 40000, 40000)
    mock:flush()
    near(arcs.primary.track.anchor[4], arcs.secondary.track.anchor[4])
    local function verifyShare(expected)
        local primaryHeight = arcs.primary.track.height
        local secondaryHeight = arcs.secondary.track.height
        near(primaryHeight / (primaryHeight + secondaryHeight), expected)
        local primaryBottom = arcs.primary.track.anchor[5] + primaryHeight
        near(arcs.resourceDivider.anchor[5], (primaryBottom + arcs.secondary.track.anchor[5]) / 2)
    end
    verifyShare(0.6)
    near(arcs.primary.fill.height, (arcs.primary.fill.coords[4] - arcs.primary.fill.coords[3]) * 1024)
    near(arcs.secondary.fill.height, arcs.secondary.track.height)
    assert(arcs.primary.fill.height < arcs.primary.track.height)
    assert(arcs.health.track.coords[1] > arcs.health.track.coords[2], "Left arc must be mirrored")

    local primaryAnchor = arcs.primary.track.anchor
    local secondaryAnchor = arcs.secondary.track.anchor
    mock:power(stamina, 35000, 40000)
    mock:flush()
    equal(arcs.primary.track.anchor, primaryAnchor)
    equal(arcs.secondary.track.anchor, secondaryAnchor)

    mock:power(stamina, 35000, 40000, 60000)
    mock:flush()
    verifyShare(0.5)
    equal(mock.character.primary, "magicka")

    mock:power(stamina, 500, 1000)
    mock:flush()
    verifyShare(60 / 61)

    mock:power(stamina, 0, 0)
    mock:flush()
    verifyShare(0.5)
end)

test("health, magicka and stamina share readout modes and use matching dividers", function()
    local mock = newMock()
    local arcs = start(mock)
    equal(arcs.resourceDivider.hidden, true)
    equal(arcs.primary.label.hidden, true)
    equal(arcs.secondary.label.hidden, true)

    local dropdown = getOption(mock, "Curved resource readout")
    equal(dropdown.type, "dropdown")
    equal(#dropdown.choices, 4)
    equal(dropdown.default, "both")
    equal(dropdown.getFunc(), "both")
    equal(arcs.primary.label.anchor[1], BOTTOMRIGHT)
    assert(arcs.primary.label.anchor[5] < 0)
    equal(arcs.secondary.label.anchor[1], TOPRIGHT)
    assert(arcs.secondary.label.anchor[5] > 0)
    equal(arcs.primary.label.font, "ZoFontWinT2")
    equal(arcs.secondary.label.font, "ZoFontWinT2")
    equal(arcs.health.label.anchor[1], BOTTOMLEFT)
    equal(arcs.health.lowerLabel.anchor[1], TOPLEFT)
    equal(arcs.health.label.anchor[2], arcs.health.divider)
    equal(arcs.health.lowerLabel.anchor[2], arcs.health.divider)
    equal(arcs.health.label.font, arcs.primary.label.font)
    equal(arcs.health.divider.height, arcs.resourceDivider.height)

    setOption(mock, "Abbreviate resource values", true)
    mock:power(magicka, 24000, 40000)
    mock:power(stamina, 4500, 18000)
    mock:flush()
    equal(arcs.resourceDivider.hidden, false)
    equal(arcs.primary.label.text, "24.0k - 60%")
    equal(arcs.secondary.label.text, "4.5k - 25%")
    equal(arcs.resourceDivider.width, arcs.primary.label:GetTextWidth())
    equal(arcs.health.label.text, "30.0k")
    equal(arcs.health.lowerLabel.text, "100%")
    equal(arcs.health.lowerLabel.hidden, false)

    mock:power(stamina, 18000, 18000)
    mock:flush()
    equal(arcs.secondary.label.text, "18.0k - 100%")
    equal(arcs.resourceDivider.width, arcs.secondary.label:GetTextWidth())
    equal(arcs.health.divider.width, arcs.health.label:GetTextWidth())
    mock:power(stamina, 4500, 18000)
    dropdown.setFunc("number")
    mock:flush()
    equal(arcs.primary.label.text, "24.0k")
    equal(arcs.secondary.label.text, "4.5k")
    equal(arcs.resourceDivider.width, arcs.primary.label:GetTextWidth())
    equal(arcs.health.label.text, "30.0k")
    equal(arcs.health.divider.width, arcs.health.label:GetTextWidth())
    equal(arcs.health.lowerLabel.hidden, true)
    equal(arcs.health.divider.hidden, false)
    dropdown.setFunc("percent")
    mock:flush()
    equal(arcs.primary.label.text, "60%")
    equal(arcs.secondary.label.text, "25%")
    equal(arcs.resourceDivider.width, arcs.primary.label:GetTextWidth())
    equal(arcs.health.label.text, "100%")
    equal(arcs.health.divider.width, arcs.health.label:GetTextWidth())
    equal(arcs.health.lowerLabel.hidden, true)
    equal(arcs.health.divider.hidden, false)
    dropdown.setFunc("none")
    mock:flush()
    equal(arcs.primary.label.hidden, true)
    equal(arcs.secondary.label.hidden, true)
    equal(arcs.resourceDivider.hidden, true)
    equal(arcs.primary.track.hidden, false)
    equal(arcs.secondary.track.hidden, false)
    equal(arcs.health.label.hidden, true)
    equal(arcs.health.lowerLabel.hidden, true)
    equal(arcs.health.divider.hidden, true)
end)

test("compact readouts handle unabridged stamina after a dodge", function()
    local mock = newMock()
    local arcs = start(mock)
    setOption(mock, "Abbreviate resource values", true)
    mock:power(stamina, 1900, 18000)
    mock:flush()
    equal(arcs.secondary.label.text, "1.9k - 10%")

    mock:dodge()
    mock:power(stamina, 875, 18000)
    mock:flush()
    equal(arcs.secondary.label.text, "875 - 4%")

    setOption(mock, "Curved resource readout", "number")
    mock:power(stamina, 0, 18000)
    mock:flush()
    equal(arcs.secondary.label.text, "0")
    equal(arcs.secondary.label.hidden, false)
end)

test("number-only dividers fit the displayed unabridged values", function()
    local mock = newMock()
    function ZO_CommaDelimitNumber(value)
        return (tostring(value):gsub("^(%d+)(%d%d%d)$", "%1,%2"))
    end
    local arcs = start(mock)
    setOption(mock, "Curved resource readout", "number")
    mock:power(health, 30534, 31000)
    mock:power(magicka, 28394, 30000)
    mock:power(stamina, 20604, 22000)
    mock:flush()
    equal(arcs.health.label.text, "30,534")
    equal(arcs.health.divider.width, arcs.health.label:GetTextWidth())
    equal(arcs.primary.label.text, "28,394")
    equal(arcs.secondary.label.text, "20,604")
    equal(arcs.resourceDivider.width, arcs.primary.label:GetTextWidth())

    mock:power(magicka, 8394, 30000)
    mock:power(stamina, 604, 22000)
    mock:flush()
    equal(arcs.primary.label.text, "8,394")
    equal(arcs.resourceDivider.width, arcs.primary.label:GetTextWidth())
end)

test("the half-height shield sits below the inside health readout", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:power(stamina, 24000, 24000)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    local healthAnchor = arcs.health.divider.anchor
    equal(healthAnchor[1], LEFT)
    assert(healthAnchor[5] < 0)

    local shield = ATTRIBUTE_VISUAL_POWER_SHIELDING
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, shield, 6000, 1)
    mock:flush()
    equal(arcs.health.divider.anchor, healthAnchor)
    equal(arcs.shield.track.texture, "/LFPlayerFrames/art/mount-arc.dds")
    near(arcs.shield.track.height, arcs.health.track.height / 2)
    near(arcs.shield.track.anchor[5], 0)
    assert(healthAnchor[5] + arcs.health.lowerLabel.anchor[5] + arcs.health.lowerLabel:GetTextHeight()
        < arcs.shield.track.anchor[5])
    equal(arcs.health.label.hidden, false)
    equal(arcs.health.lowerLabel.hidden, false)
    near(arcs.shield.track.anchor[4], arcs.health.track.anchor[4] + 3)
    near(arcs.shield.track.coords[3], 0.5)
    near(arcs.shield.track.coords[4], 2 * arcs.health.track.coords[4])
    assert(arcs.shield.track.coords[1] > arcs.shield.track.coords[2])
    equal(arcs.shield.divider.anchor[1], LEFT)
    assert(arcs.shield.divider.anchor[4] > healthAnchor[4])
    equal(arcs.shield.label.anchor[1], BOTTOMLEFT)
    equal(arcs.shield.lowerLabel.anchor[1], TOPLEFT)
    equal(arcs.shield.label.font, arcs.health.label.font)

    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, shield, 9000, 2, 3000, 6000)
    mock:flush()
    equal(arcs.health.divider.anchor, healthAnchor)

    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, shield, 0, 3)
    mock:flush()
    equal(arcs.health.divider.anchor, healthAnchor)
    equal(arcs.shield.divider.hidden, true)
end)

test("legacy readout preferences carry over and an explicit selection wins on reload", function()
    local mock = newMock(nil, nil, { showValue = false, showPercent = true })
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(arcs.primary.label.text, "100%")
    equal(getOption(mock, "Curved resource readout").getFunc(), "percent")

    setOption(mock, "Curved resource readout", "number")
    local reload = newMock(nil, nil, mock.settings)
    local restored = start(reload)
    reload:fire(EVENT_PLAYER_COMBAT_STATE, true)
    reload:flush()
    equal(restored.primary.label.text, "24000")
    equal(restored.health.label.text, "30000")
end)

local scopeOption = "Settings scope"
local copyButton = "Copy from global settings"
local copyToGlobalButton = "Copy to global settings"

test("each profile inherits its old target visibility once and saves the two options independently", function()
    local showCurved = "Show curved target bar out of combat"
    local showHorizontal = "Show horizontal target frame out of combat"
    local mock = newMock({ settings = { targetFrame = "alongside", showTargetOutOfCombat = true } }, nil,
        { targetFrame = "replace", showTargetOutOfCombat = false })
    start(mock)
    equal(getOption(mock, showCurved).getFunc(), false)
    equal(getOption(mock, showHorizontal).getFunc(), false)
    mock:selectMenuOption(showCurved, true)
    mock:selectMenuOption(scopeOption, "character")
    equal(getOption(mock, showCurved).getFunc(), true)
    equal(getOption(mock, showHorizontal).getFunc(), true)
    mock:selectMenuOption(showCurved, false)

    local reloaded = newMock(mock.character, nil, mock.settings)
    start(reloaded)
    equal(getOption(reloaded, showCurved).getFunc(), false)
    equal(getOption(reloaded, showHorizontal).getFunc(), true)
    reloaded:selectMenuOption(scopeOption, "global")
    equal(getOption(reloaded, showCurved).getFunc(), true)
    equal(getOption(reloaded, showHorizontal).getFunc(), false)
end)

test("existing characters default to the shared settings without creating a character profile", function()
    local mock = newMock({ primary = "stamina" }, nil, { scale = 115, showValue = false, showPercent = false })
    start(mock)
    equal(getOption(mock, scopeOption).getFunc(), "global")
    equal(mock.panel.disabledOptions[copyButton], true)
    equal(getOption(mock, "Curved resource readout").getFunc(), "none")
    equal(mock.character.settings, nil)
    equal(mock.character.primary, "stamina")
    near(mock.windows.LFPlayerFramesLeft.scale, 1.15)

    mock:selectMenuOption("Scale (%)", 125)
    local other = newMock(nil, nil, mock.settings)
    start(other)
    equal(getOption(other, scopeOption).getFunc(), "global")
    equal(getOption(other, "Scale (%)").getFunc(), 125)
    equal(other.character.settings, nil)
    equal(other.character.primary, "magicka")
end)

test("first opt-in copies every global setting and switching characters preserves independent profiles", function()
    local first = newMock({ primary = "stamina" }, nil, {
        showValue = false, showPercent = false, hideWhenFull = false, compactValues = true,
        scale = 115, trackOpacity = 0, fillOpacity = 65, resourceReadout = "number",
        healthThreshold = 25, magickaThreshold = 30, staminaThreshold = 35, mountThreshold = 40, tintLow = true,
        showHealingSymbols = true, showDodgeMarker = true, showThresholdMarkers = false,
    })
    start(first)
    first:selectMenuOption(scopeOption, "character")
    for key, value in pairs(first.settings) do equal(first.character.settings[key], value) end
    equal(first.panel.disabledOptions[copyButton], false)
    first:selectMenuOption("Scale (%)", 145)
    equal(first.settings.scale, 115)
    first:selectMenuOption(scopeOption, "global")
    equal(first.panel.disabledOptions[copyButton], true)
    first:selectMenuOption(scopeOption, "character")
    equal(getOption(first, "Scale (%)").getFunc(), 145)
    first:selectMenuOption(scopeOption, "global")

    local second = newMock(nil, nil, first.settings)
    start(second)
    equal(getOption(second, scopeOption).getFunc(), "global")
    second:selectMenuOption("Scale (%)", 80)
    second:selectMenuOption(scopeOption, "character")
    equal(getOption(second, "Scale (%)").getFunc(), 80)
    second:selectMenuOption("Scale (%)", 90)

    local reloadFirst = newMock(first.character, nil, second.settings)
    start(reloadFirst)
    equal(getOption(reloadFirst, scopeOption).getFunc(), "global")
    equal(getOption(reloadFirst, "Scale (%)").getFunc(), 80)
    reloadFirst:selectMenuOption(scopeOption, "character")
    reloadFirst:flush()
    near(reloadFirst.windows.LFPlayerFramesLeft.scale, 1.45)
    equal(reloadFirst.character.primary, "stamina")

    local reloadSecond = newMock(second.character, nil, reloadFirst.settings)
    start(reloadSecond)
    equal(getOption(reloadSecond, scopeOption).getFunc(), "character")
    near(reloadSecond.windows.LFPlayerFramesLeft.scale, 0.9)
end)

test("copying from global waits for confirmation and refreshes the menu and HUD", function()
    local mock = newMock({ primary = "stamina" }, nil, { scale = 125, showValue = false, showPercent = true })
    start(mock)
    mock:selectMenuOption(scopeOption, "character")
    equal(getOption(mock, "Curved resource readout").getFunc(), "percent")
    mock:selectMenuOption("Scale (%)", 85)
    mock:selectMenuOption("Curved resource readout", "none")
    mock:selectMenuOption("Show shield value", true)
    mock:flush()
    mock:clickMenuButton(copyButton)
    near(mock.windows.LFPlayerFramesLeft.scale, 0.85)
    equal(getOption(mock, "Scale (%)").getFunc(), 85)
    mock:answerMenuConfirmation(false)
    equal(getOption(mock, "Curved resource readout").getFunc(), "none")

    mock:selectMenuOption(scopeOption, "global")
    mock:selectMenuOption("Scale (%)", 135)
    mock:selectMenuOption(scopeOption, "character")
    mock:clickMenuButton(copyButton)
    mock:answerMenuConfirmation(true)
    mock:flush()
    near(mock.windows.LFPlayerFramesLeft.scale, 1.35)
    equal(getOption(mock, "Scale (%)").getFunc(), 135)
    equal(getOption(mock, "Show shield value").getFunc(), false)
    equal(getOption(mock, "Curved resource readout").getFunc(), "percent")
    equal(mock.character.primary, "stamina")
    for key, value in pairs(mock.settings) do equal(mock.character.settings[key], value) end

    local reload = newMock(mock.character, nil, mock.settings)
    start(reload)
    equal(getOption(reload, scopeOption).getFunc(), "character")
    equal(getOption(reload, "Scale (%)").getFunc(), 135)
    reload:selectMenuOption("Scale (%)", 140)
    equal(reload.settings.scale, 135)
end)

test("copying to global requires a saved profile and confirmation in Global mode", function()
    local mock = newMock({ primary = "stamina" }, nil, { scale = 130, otherGlobalData = "keep" })
    start(mock)
    equal(mock.panel.disabledOptions[copyToGlobalButton], true)
    mock:selectMenuOption(scopeOption, "character")
    equal(mock.panel.disabledOptions[copyToGlobalButton], true)
    mock:selectMenuOption("Scale (%)", 85)
    mock:selectMenuOption("Show shield value", false)
    mock:selectMenuOption("Fill opacity (%)", 0)
    mock:selectMenuOption("Curved resource readout", "none")
    mock:selectMenuOption(scopeOption, "global")
    mock:flush()
    equal(mock.panel.disabledOptions[copyToGlobalButton], false)

    mock:clickMenuButton(copyToGlobalButton)
    assert(mock.menuConfirmation.warning:find("Overwrite global settings", 1, true))
    assert(mock.menuConfirmation.warning:find("every character using Global", 1, true))
    near(mock.windows.LFPlayerFramesLeft.scale, 1.3)
    mock:answerMenuConfirmation(false)
    equal(mock.settings.scale, 130)
    equal(mock.settings.showValue, true)

    mock:clickMenuButton(copyToGlobalButton)
    mock:selectMenuOption(scopeOption, "character")
    mock:answerMenuConfirmation(true)
    equal(mock.settings.scale, 130)
    mock:selectMenuOption(scopeOption, "global")
    mock:clickMenuButton(copyToGlobalButton)
    mock:answerMenuConfirmation(true)
    mock:flush()
    equal(getOption(mock, scopeOption).getFunc(), "global")
    near(mock.windows.LFPlayerFramesLeft.scale, 0.85)
    for key, value in pairs(mock.character.settings) do equal(mock.settings[key], value) end
    equal(mock.settings.otherGlobalData, "keep")
    equal(mock.character.primary, "stamina")

    local other = newMock(nil, nil, mock.settings)
    start(other)
    equal(getOption(other, scopeOption).getFunc(), "global")
    equal(getOption(other, "Show shield value").getFunc(), false)
    equal(getOption(other, "Fill opacity (%)").getFunc(), 0)
    equal(getOption(other, "Curved resource readout").getFunc(), "none")
    near(other.windows.LFPlayerFramesLeft.scale, 0.85)
    other:selectMenuOption("Scale (%)", 95)

    local reload = newMock(mock.character, nil, other.settings)
    start(reload)
    near(reload.windows.LFPlayerFramesLeft.scale, 0.95)
    reload:selectMenuOption(scopeOption, "character")
    reload:flush()
    near(reload.windows.LFPlayerFramesLeft.scale, 0.85)
end)

test("copying a saved partial profile uses its effective defaults", function()
    local mock = newMock({ settings = { showValue = false, fillOpacity = 0 } }, nil,
        { scale = 130, resourceReadout = "percent" })
    start(mock)
    equal(mock.panel.disabledOptions[copyToGlobalButton], false)
    mock:clickMenuButton(copyToGlobalButton)
    mock:answerMenuConfirmation(true)
    equal(mock.settings.showValue, false)
    equal(mock.settings.fillOpacity, 0)
    equal(mock.settings.scale, 100)
    equal(mock.settings.resourceReadout, "both")
    equal(mock.character.settings.scale, nil)
end)

test("resetting to defaults only resets the active profile", function()
    local mock = newMock({ primary = "stamina" }, nil, { scale = 145, showValue = false })
    start(mock)
    mock:selectMenuOption(scopeOption, "character")
    mock:selectMenuOption("Scale (%)", 80)
    mock:resetMenuDefaults()
    equal(getOption(mock, scopeOption).getFunc(), "character")
    equal(getOption(mock, "Scale (%)").getFunc(), 100)
    equal(mock.settings.scale, 145)
    equal(mock.settings.showValue, false)
    mock:selectMenuOption("Scale (%)", 80)
    mock:selectMenuOption(scopeOption, "global")
    mock:resetMenuDefaults()
    equal(getOption(mock, scopeOption).getFunc(), "global")
    equal(getOption(mock, "Scale (%)").getFunc(), 100)
    equal(mock.character.settings.scale, 80)
    equal(mock.character.primary, "stamina")
end)

test("a partial saved character profile supplies defaults while preserving false and zero values", function()
    local mock = newMock({ useCharacterSettings = true, settings = { showValue = false, fillOpacity = 0 } }, nil,
        { scale = 130, resourceReadout = "percent" })
    start(mock)
    equal(getOption(mock, scopeOption).getFunc(), "character")
    equal(getOption(mock, "Show shield value").getFunc(), false)
    equal(getOption(mock, "Fill opacity (%)").getFunc(), 0)
    equal(getOption(mock, "Scale (%)").getFunc(), 100)
    equal(getOption(mock, "Curved resource readout").getFunc(), "both")
    equal(mock.settings.scale, 130)
    equal(mock.settings.resourceReadout, "percent")
end)

test("malformed settings fall back individually and stay repaired after a copy and reload", function()
    local mock = newMock({ useCharacterSettings = "false", settings = {
        scale = "broken", fillOpacity = 0, customLayout = "missing", targetBarMaterial = "innerShadow",
        resourceSaturation = math.huge, showCurvedFrames = false, customBarWidth = 200,
    } }, nil, {
        defaultFrames = "custom", customLayout = {}, scale = 122, fillOpacity = -1,
        showPercent = false, resourceReadout = false, trackOpacity = 0 / 0, tintLow = "false",
        showTargetOutOfCombat = false, showCurvedTargetOutOfCombat = "invalid", customBarMaterial = "unknown",
    })
    start(mock)
    equal(getOption(mock, scopeOption).getFunc(), "global")
    equal(mock.settings.customLayout, "separate")
    equal(mock.settings.scale, 122)
    equal(mock.settings.fillOpacity, 100)
    equal(mock.settings.trackOpacity, 100)
    equal(mock.settings.tintLow, false)
    equal(mock.settings.showPercent, false)
    equal(mock.settings.resourceReadout, "both")
    equal(mock.settings.showCurvedTargetOutOfCombat, true)
    equal(mock.settings.showTargetOutOfCombat, false)
    equal(mock.settings.customBarMaterial, "satin")
    mock:clickMenuButton(copyToGlobalButton)
    mock:answerMenuConfirmation(true)
    mock:flush()
    local reload = newMock(mock.character, nil, mock.settings)
    start(reload)
    for _, profile in ipairs({ reload.settings, reload.character.settings }) do
        equal(profile.scale, 100)
        equal(profile.fillOpacity, 0)
        equal(profile.customLayout, "separate")
        equal(profile.targetBarMaterial, "default")
        equal(profile.resourceSaturation, 100)
        equal(profile.showCurvedFrames, false)
        equal(profile.customBarWidth, 200)
    end
end)

test("a malformed character profile recovers in either scope", function()
    for _, active in ipairs({ true, false }) do
        local mock = newMock({ useCharacterSettings = active, settings = true, primary = "stamina" },
            nil, { scale = 120 })
        start(mock)
        equal(mock.settings.scale, 120)
        equal(mock.character.primary, "stamina")
        if active then
            equal(mock.character.settings.scale, 100)
            equal(getOption(mock, scopeOption).getFunc(), "character")
        else
            equal(mock.character.settings, nil)
            equal(mock.panel.disabledOptions[copyToGlobalButton], true)
        end
    end
end)

test("malformed saved containers are repaired only on the current account and character paths", function()
    local mock = newMock()
    local account = {
        ["$AccountWide"] = { Settings = { version = "broken", fillOpacity = 0 }, Other = true },
        [GetCurrentCharacterId()] = { Character = true, Other = false },
        [GetUnitName("player")] = 123,
        otherCharacter = { Character = "untouched" },
    }
    LFPlayerFramesSavedVariables = { Default = { [GetDisplayName()] = account, otherAccount = false } }
    start(mock)
    equal(account["$AccountWide"].Settings.version, 1)
    equal(account["$AccountWide"].Settings.fillOpacity, 0)
    equal(account["$AccountWide"].Other, true)
    equal(account[GetCurrentCharacterId()].Character, nil)
    equal(account[GetCurrentCharacterId()].Other, false)
    equal(account[GetUnitName("player")], nil)
    equal(account.otherCharacter.Character, "untouched")
    equal(LFPlayerFramesSavedVariables.Default.otherAccount, false)
end)

test("switching to a profile with the dodge marker disabled stops pending cost checks", function()
    local mock = newMock(nil, nil, { hideWhenFull = false, showDodgeMarker = true })
    local arcs = start(mock)
    mock:selectMenuOption(scopeOption, "character")
    mock:selectMenuOption("Show roll dodge cost marker", false)
    mock:selectMenuOption(scopeOption, "global")
    mock:flush()
    equal(arcs.secondary.marker.hidden, false)
    mock:dodge()
    mock:flush()
    assert(next(mock.updates) ~= nil, "Expected a pending dodge cost check")
    mock:selectMenuOption(scopeOption, "character")
    mock:flush()
    equal(arcs.secondary.marker.hidden, true)
    equal(next(mock.updates), nil)
end)

test("fill at the end of an arc approaches zero without jumping at the tip", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:power(health, 1, 30000)
    mock:flush()
    assert(arcs.health.fill.height < 0.1, "One point of health should not leave a visible sliver")
    mock:power(health, 0, 30000)
    mock:flush()
    equal(arcs.health.fill.hidden, true)
end)

test("incoming damage highlights exactly the lost section and fades once", function()
    local mock = newMock()
    local arcs = start(mock)
    local arc = arcs.health
    mock:damage(ACTION_RESULT_DAMAGE, 6000)
    mock:power(health, 24000, 30000)
    mock:flush()
    equal(arc.damage.hidden, false)
    equal(arc.damage.color[1], 1)
    equal(arc.damage.color[2], 1)
    equal(arc.damage.color[3], 1)
    near(arc.damage.coords[3], arc.track.coords[3])
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(arc.damage.alpha, 1)
    equal(arc.label.text, "24000")
    equal(arc.lowerLabel.text, "80%")
    equal(next(mock.updates), nil)
    mock:advance(150)
    near(arc.damage.alpha, 0.5)
    mock:advance(150)
    equal(arc.damage.hidden, true)
    equal(next(mock.updates), nil)
end)

test("batched hits and a combat event arriving after a redraw reuse the fade", function()
    local mock = newMock()
    local arcs = start(mock)
    local arc = arcs.health
    mock:power(health, 28500, 30000)
    mock:damage(ACTION_RESULT_DOT_TICK, 1500)
    mock:damage(ACTION_RESULT_BLOCKED_DAMAGE, 4500)
    mock:power(health, 24000, 30000)
    mock:flush()
    near(arc.damage.coords[3], arc.track.coords[3])
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(mock.timelines[1].plays, 1)

    mock:advance(80)
    mock:power(health, 18000, 30000)
    mock:flush()
    local oldBoundary = arc.damage.coords[4]
    assert(oldBoundary < arc.fill.coords[3], "Unmatched loss should leave the previous white segment alone")
    mock:advance(35)
    mock:damage(ACTION_RESULT_CRITICAL_DAMAGE, 8000)
    mock:flush()
    equal(mock.timelines[2].plays, 0)
    equal(mock.timelines[1].plays, 2)
    near(arc.damage.coords[3], oldBoundary)
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(arc.damage.alpha, 1)

    mock:power(health, 21000, 30000)
    mock:flush()
    near(arc.damage.coords[4], arc.fill.coords[3])
    equal(mock.timelines[1].plays, 2)
    mock:power(health, 24000, 30000)
    mock:flush()
    equal(arc.damage.hidden, true)
end)

test("shielded hits, health costs and changes to the maximum do not flash", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:damage(ACTION_RESULT_DAMAGE_SHIELDED, 5000)
    mock:flush()
    equal(arcs.health.damage.hidden, true)

    mock:damage(ACTION_RESULT_DAMAGE, 4000, COMBAT_UNIT_TYPE_PLAYER)
    mock:damage(ACTION_RESULT_DAMAGE, 4000, COMBAT_UNIT_TYPE_OTHER, COMBAT_UNIT_TYPE_OTHER)
    mock:damage(ACTION_RESULT_DAMAGE, 4000, COMBAT_UNIT_TYPE_OTHER, COMBAT_UNIT_TYPE_PLAYER, true)
    mock:power(health, 26000, 30000)
    mock:flush()
    equal(arcs.health.damage.hidden, true)

    mock:damage(ACTION_RESULT_DAMAGE, 6000)
    mock:power(health, 24000, 24000)
    mock:flush()
    equal(arcs.health.damage.hidden, true)
    equal(mock.timelines[1].plays, 0)
end)

test("a health cost after partial healing cannot enlarge the previous hit's flash", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "row" })
    local arc = start(mock).health
    local bar = getGroup(mock.windows.LFPlayerFramesCustomRow, "Health")
    local damage = getGroup(bar, "Damage")
    mock:damage(ACTION_RESULT_DAMAGE, 6000)
    mock:power(health, 24000, 30000)
    mock:flush()
    local hitEdge, hitWidth = arc.damage.coords[4], damage.width
    mock:advance(50)
    mock:power(health, 28000, 30000)
    mock:flush()
    local healedEdge, healedWidth = arc.damage.coords[4], damage.width
    assert(healedEdge < hitEdge and healedWidth < hitWidth)
    mock:advance(50)
    mock:power(health, 25000, 30000)
    mock:flush()
    near(arc.damage.coords[4], healedEdge)
    near(damage.width, healedWidth)
    equal(mock.timelines[1].plays, 1)
    mock:damage(ACTION_RESULT_DAMAGE, 5000)
    mock:power(health, 20000, 30000)
    mock:flush()
    equal(mock.timelines[1].plays, 2)
    near(damage.width, bar.width * 5000 / 30000)
    mock:advance(300)
    equal(arc.damage.hidden, true)
    equal(damage.hidden, true)
end)

test("late unmatched events expire and activation clears a live highlight", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:power(health, 28500, 30000)
    mock:flush()
    mock:advance(101)
    mock:damage(ACTION_RESULT_DAMAGE, 1500)
    mock:flush()
    equal(arcs.health.damage.hidden, true)

    mock:advance(101)
    mock:damage(ACTION_RESULT_FALL_DAMAGE, 2000, COMBAT_UNIT_TYPE_PLAYER)
    mock:power(health, 26500, 30000)
    mock:flush()
    equal(arcs.health.damage.hidden, false)
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    equal(arcs.health.damage.hidden, true)
end)

test("scale and fill opacity apply independently of track opacity and position", function()
    local mock = newMock()
    local arcs = start(mock)
    local left = mock.windows.LFPlayerFramesLeft
    local right = mock.windows.LFPlayerFramesRight
    mock.hudElements.keyboard.LFPlayerFramesRight:move(265, -135)
    setOption(mock, "Scale (%)", 80)
    setOption(mock, "Track opacity (%)", 25)
    setOption(mock, "Fill opacity (%)", 60)
    mock:flush()
    near(left.scale, 0.8)
    near(right.scale, 0.8)
    equal(right.anchor[4], 265)
    equal(right.anchor[5], -135)
    for _, arc in ipairs({ arcs.health, arcs.shield, arcs.primary, arcs.secondary, arcs.mount }) do
        near(arc.track.alpha, 0.25)
        near(arc.fill.alpha, 0.60)
    end
    near(arcs.health.trauma.alpha, 0.60)
    mock:power(health, 20000, 30000)
    mock:damage(ACTION_RESULT_DAMAGE, 10000)
    mock:flush()
    equal(arcs.health.damage.alpha, 1)

    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    setOption(mock, "Scale (%)", 110)
    mock:flush()
    near(right.scale, 1.1)
    equal(mock.editorRefreshes, 1)
end)

test("low thresholds are fixed ticks and can outline health while tinting mount stamina", function()
    local mock = newMock()
    local arcs = start(mock)
    equal(arcs.health.marker.hidden, true)
    setOption(mock, "Low health threshold (%)", 25)
    setOption(mock, "Low mount stamina threshold (%)", 20)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(arcs.health.marker.hidden, false)
    equal(arcs.mount.marker.hidden, true)
    local markerAnchor = arcs.health.marker.anchor
    mock:power(health, 7500, 30000)
    mock:flush()
    equal(arcs.health.marker.anchor, markerAnchor)
    equal(arcs.health.marker.centerColor[2], 0.46)
    equal(arcs.health.fill.color[2], 0.27)
    equal(arcs.health.lowOutline.hidden, true)

    setOption(mock, "Highlight low resources", true)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 19, 100)
    mock:flush()
    equal(arcs.health.fill.color[2], 0.27)
    equal(arcs.health.lowOutline.hidden, false)
    equal(arcs.health.lowOutline.texture, "/LFPlayerFrames/art/health-outline.dds")
    equal(arcs.health.lowOutline.anchor[2], arcs.health.track.anchor[2])
    near(arcs.health.lowOutline.anchor[4], arcs.health.track.anchor[4])
    near(arcs.health.lowOutline.anchor[5] + arcs.health.lowOutline.height / 2,
        arcs.health.track.anchor[5] + arcs.health.track.height / 2)
    assert(arcs.health.lowOutline.coords[1] > arcs.health.lowOutline.coords[2])
    equal(arcs.mount.fill.color[2], 0.46)
    equal(arcs.mount.marker.hidden, false)
    local mountTop, mountBottom = arcs.mount.track.anchor[5], arcs.mount.track.anchor[5] + arcs.mount.track.height
    assert(mountTop < arcs.mount.marker.anchor[5] and arcs.mount.marker.anchor[5] < mountBottom)
    assert(arcs.mount.marker.rotation[3] < 0, "Bottom left tick must angle outward")
    mock:effect(EFFECT_RESULT_GAINED, 1, 61726)
    mock:flush()
    equal(arcs.health.fill.color[2], 0.61)
    equal(arcs.health.marker.centerColor[2], 0.46)
    equal(arcs.health.lowOutline.hidden, false)

    mock:power(health, 7501, 30000)
    mock:flush()
    equal(arcs.health.lowOutline.hidden, true)
    equal(arcs.mount.fill.color[2], 0.46)

    mock:power(health, 0, 30000)
    mock:flush()
    equal(arcs.health.lowOutline.hidden, false)
    equal(arcs.health.fill.hidden, true)

    setOption(mock, "Low health threshold (%)", 0)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, false)
    mock:flush()
    equal(arcs.health.marker.hidden, true)
    equal(arcs.health.lowOutline.hidden, true)
    equal(arcs.mount.marker.hidden, true)
end)

test("health threshold stays horizontal and meets the fill near either tip", function()
    local mock = newMock()
    local arc = start(mock).health
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    for _, threshold in ipairs({ 90, 5 }) do
        setOption(mock, "Low health threshold (%)", threshold)
        mock:power(health, 300 * threshold, 30000)
        mock:flush()
        equal(arc.marker.hidden, false)
        equal(arc.marker.rotation, nil)
        assert(arc.marker.anchor[4] > 0, "Health marker must follow the mirrored arc")
        near(arc.marker.anchor[5], arc.fill.anchor[5])
        equal(arc.outline.hidden, false)
        near(arc.outline.anchor[4], arc.marker.anchor[4])
        near(arc.outline.anchor[5], arc.marker.anchor[5])
    end
    setOption(mock, "Low health threshold (%)", 0)
    mock:flush()
    equal(arc.marker.hidden, true)
    equal(arc.outline.hidden, true)
end)

test("magicka and stamina thresholds follow their resources and outline only their own segments", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(arcs.primary.thresholdMarker.hidden, true)
    equal(arcs.secondary.thresholdMarker.hidden, true)
    local magickaOption = getOption(mock, "Low magicka threshold (%)")
    local staminaOption = getOption(mock, "Low stamina threshold (%)")
    equal(magickaOption.default, 0)
    equal(staminaOption.default, 0)
    magickaOption.setFunc(25)
    staminaOption.setFunc(40)
    setOption(mock, "Show roll dodge cost marker", true)
    mock:power(magicka, 6000, 24000)
    mock:power(stamina, 9000, 18000)
    mock:flush()
    equal(arcs.primary.thresholdMarker.hidden, false)
    equal(arcs.secondary.thresholdMarker.hidden, false)
    equal(arcs.primary.thresholdMarker.rotation, nil)
    equal(arcs.secondary.thresholdMarker.rotation, nil)
    near(arcs.primary.thresholdMarker.anchor[5], arcs.primary.fill.anchor[5])
    equal(arcs.primary.lowOutline.hidden, true)
    equal(arcs.secondary.marker.hidden, false)
    assert(arcs.secondary.thresholdMarker.level < arcs.secondary.marker.level)

    setOption(mock, "Highlight low resources", true)
    mock:flush()
    equal(arcs.primary.lowOutline.hidden, false)
    equal(arcs.secondary.lowOutline.hidden, true)
    local primaryBottom = arcs.primary.track.anchor[5] + arcs.primary.track.height
    near(arcs.primary.lowOutline.anchor[5] + arcs.primary.lowOutline.height, primaryBottom)

    mock:power(magicka, 6001, 24000)
    mock:power(stamina, 7200, 18000)
    mock:flush()
    equal(arcs.primary.lowOutline.hidden, true)
    equal(arcs.secondary.lowOutline.hidden, false)
    near(arcs.secondary.thresholdMarker.anchor[5], arcs.secondary.fill.anchor[5])
    near(arcs.secondary.lowOutline.anchor[5], arcs.secondary.track.anchor[5])

    mock.powers[stamina] = { 14400, 36000, 36000 }
    getOption(mock, "Recheck primary resource").func()
    mock:flush()
    equal(mock.character.primary, "stamina")
    equal(arcs.primary.lowOutline.hidden, false)
    equal(arcs.secondary.lowOutline.hidden, true)
    near(arcs.primary.thresholdMarker.anchor[5], arcs.primary.fill.anchor[5])
    equal(arcs.primary.marker.hidden, false)
    equal(arcs.secondary.marker.hidden, true)

    staminaOption.setFunc(0)
    mock:flush()
    equal(arcs.primary.thresholdMarker.hidden, true)
    equal(arcs.primary.lowOutline.hidden, true)
    equal(arcs.primary.marker.hidden, false)
end)

test("low readouts turn red and threshold ticks can hide independently", function()
    local mock = newMock()
    local arcs = start(mock)
    setOption(mock, "Low health threshold (%)", 50)
    setOption(mock, "Low magicka threshold (%)", 50)
    setOption(mock, "Low stamina threshold (%)", 50)
    setOption(mock, "Low mount stamina threshold (%)", 20)
    mock:power(health, 15000, 30000)
    mock:power(magicka, 12000, 24000)
    mock:power(stamina, 9001, 18000)
    mock:flush()
    equal(arcs.health.label.color[2], 0.33)
    equal(arcs.health.lowerLabel.color[2], 0.33)
    equal(arcs.primary.label.color[2], 0.33)
    equal(arcs.secondary.label.color[2], 1)
    equal(arcs.primary.lowOutline.hidden, true)

    setOption(mock, "Show roll dodge cost marker", true)
    setOption(mock, "Highlight low resources", true)
    mock:power(stamina, 9000, 18000)
    mock:flush()
    equal(arcs.health.marker.hidden, false)
    equal(arcs.primary.thresholdMarker.hidden, false)
    equal(arcs.secondary.thresholdMarker.hidden, false)
    setOption(mock, "Show low resource ticks", false)
    mock:flush()
    equal(arcs.health.marker.hidden, true)
    equal(arcs.primary.thresholdMarker.hidden, true)
    equal(arcs.secondary.thresholdMarker.hidden, true)
    equal(arcs.secondary.marker.hidden, false)
    equal(arcs.health.lowOutline.hidden, false)
    equal(arcs.primary.lowOutline.hidden, false)
    equal(arcs.secondary.lowOutline.hidden, false)
    equal(arcs.secondary.label.color[2], 0.33)

    local unchangedWidth = arcs.health.divider.width
    setOption(mock, "Low health threshold (%)", 0)
    mock:flush()
    equal(arcs.health.label.color[2], 1)
    equal(arcs.health.lowerLabel.color[2], 1)
    equal(arcs.health.divider.width, unchangedWidth)

    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 15, 100)
    mock:flush()
    equal(arcs.mount.marker.hidden, true)
    equal(arcs.mount.fill.color[2], 0.46)
    setOption(mock, "Show low resource ticks", true)
    mock:flush()
    equal(arcs.mount.marker.hidden, false)
    equal(arcs.primary.thresholdMarker.hidden, false)
    equal(arcs.secondary.thresholdMarker.hidden, false)
end)

test("shield labels retain independent value and percentage settings", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 24813, 1)
    mock:flush()
    equal(arcs.shield.label.text, "24813")
    equal(arcs.shield.lowerLabel.text, "82%")
    setOption(mock, "Abbreviate resource values", true)
    mock:flush()
    equal(arcs.shield.label.text, "24.8k")
    equal(arcs.shield.lowerLabel.text, "82%")
    setOption(mock, "Show shield value", false)
    mock:flush()
    equal(arcs.shield.label.text, "82%")
    equal(arcs.shield.lowerLabel.hidden, true)
    setOption(mock, "Show shield value", true)
    setOption(mock, "Show shield percentage", false)
    mock:flush()
    equal(arcs.shield.label.text, "24.8k")
    equal(arcs.shield.lowerLabel.hidden, true)
end)

test("optional healing symbols distinguish Defile and group-only healing blocks", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:power(health, 29000, 30000)
    mock:effect(EFFECT_RESULT_GAINED, 1, 61726)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_NO_HEALING, 1, 1)
    mock:flush()
    equal(arcs.healingSymbols.hidden, true)
    setOption(mock, "Show healing debuff symbols", true)
    mock:flush()
    equal(arcs.healingSymbols.text, "|cFFB34AD|r")
    mock.grouped = true
    mock:fire(EVENT_GROUP_UPDATE)
    mock:flush()
    equal(arcs.healingSymbols.text, "|cFFB34AD|r  |cFF83AEX|r")
    mock:effect(EFFECT_RESULT_FADED, 1, 61726)
    mock:flush()
    equal(arcs.healingSymbols.text, "|cFF83AEX|r")
    mock:power(health, 30000, 30000)
    mock:flush()
    equal(arcs.healingSymbols.hidden, true)
end)

test("roll marker uses current cost, follows stamina and shows affordability", function()
    local mock = newMock()
    local arcs = start(mock)
    mock:fire(EVENT_PLAYER_COMBAT_STATE, true)
    mock:flush()
    equal(mock.dodgeCostReads, 0)
    equal(arcs.secondary.marker.hidden, true)
    setOption(mock, "Show roll dodge cost marker", true)
    mock:flush()
    equal(mock.dodgeCostReads, 1)
    equal(arcs.primary.marker.hidden, true)
    equal(arcs.secondary.marker.hidden, false)
    equal(arcs.secondary.marker.centerColor[2], 1)
    equal(arcs.secondary.marker.rotation, nil)
    equal(arcs.secondary.outline.hidden, false)
    equal(arcs.secondary.outline.centerColor[1], 0)
    assert(arcs.secondary.outline.width > arcs.secondary.marker.width)
    assert(arcs.secondary.outline.height > arcs.secondary.marker.height)
    near(arcs.secondary.outline.anchor[4], arcs.secondary.marker.anchor[4])
    near(arcs.secondary.outline.anchor[5], arcs.secondary.marker.anchor[5])
    assert(arcs.primary.outline.hidden)
    local initialY = arcs.secondary.marker.anchor[5]
    mock:power(health, 29000, 30000)
    mock:flush()
    equal(mock.dodgeCostReads, 1)

    mock:power(stamina, 5000, 18000)
    mock:effect(EFFECT_RESULT_GAINED, 1, 69143)
    mock:effect(EFFECT_RESULT_GAINED, 2, 151113)
    mock:dodge()
    mock:flush()
    equal(mock.dodgeCostReads, 2)
    equal(arcs.secondary.marker.anchor[5], initialY)
    local redraws = mock.redraws
    mock:flush(74)
    equal(mock.dodgeCostReads, 2)
    mock:flush(1)
    equal(mock.dodgeCostReads, 3)
    equal(mock.redraws, redraws)

    mock.dodgeCost = 6000
    mock:flush(75)
    equal(mock.dodgeCostReads, 4)
    assert(arcs.secondary.marker.anchor[5] < initialY, "Higher cost must move the marker up the arc")
    equal(arcs.secondary.marker.centerColor[2], 0.46)
    equal(next(mock.updates), nil)

    local beforeRetry = arcs.secondary.marker.anchor[5]
    mock.dodgeCost = 6500
    mock:dodge()
    mock:flush()
    equal(mock.dodgeCostReads, 5)
    assert(arcs.secondary.marker.anchor[5] < beforeRetry, "An immediate cost change must render without waiting")
    mock:flush(75)
    equal(mock.dodgeCostReads, 5)
    equal(next(mock.updates), nil)

    mock:dodge()
    mock:flush()
    local readsBeforeRetries = mock.dodgeCostReads
    for _ = 1, 14 do mock:flush(75) end
    equal(mock.dodgeCostReads, readsBeforeRetries + 14)
    equal(next(mock.updates), nil)

    mock.dodgeCost = 0
    mock:effect(EFFECT_RESULT_FADED, 2, 151113)
    mock:flush()
    equal(arcs.secondary.marker.hidden, false)
    equal(arcs.secondary.marker.centerColor[2], 1)
    assert(arcs.secondary.marker.anchor[5] > initialY, "A free roll belongs at the bottom of the segment")
    mock.dodgeCost = 5500
    mock.powers[stamina] = { 5000, 36000, 36000 }
    mock:clickMenuButton("Recheck primary resource")
    mock:fire(EVENT_STATS_UPDATED, "player")
    mock:flush()
    equal(arcs.primary.marker.hidden, false)
    equal(arcs.secondary.marker.hidden, true)
    equal(arcs.primary.marker.centerColor[2], 0.46)

    mock:dodge()
    mock:flush()
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:flush()
    equal(arcs.primary.marker.hidden, true)
    equal(next(mock.updates), nil)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, false)
    mock:flush()
    equal(arcs.primary.marker.hidden, false)
    mock:power(stamina, 5500, 36000)
    mock:flush()
    equal(arcs.primary.marker.centerColor[2], 1)
    near(arcs.primary.marker.anchor[5], arcs.primary.fill.anchor[5])
    mock:dodge()
    mock:flush()
    setOption(mock, "Show roll dodge cost marker", false)
    mock:flush()
    equal(arcs.primary.marker.hidden, true)
    equal(arcs.primary.outline.hidden, true)
    equal(next(mock.updates), nil)
    local reads = mock.dodgeCostReads
    mock:dodge()
    mock:fire(EVENT_STATS_UPDATED, "player")
    mock:flush()
    equal(mock.dodgeCostReads, reads)
end)

test("power bursts produce one redraw and unrelated events leave no work queued", function()
    local mock = newMock()
    local arcs = start(mock)
    local left, right = mock.windows.LFPlayerFramesLeft, mock.windows.LFPlayerFramesRight
    local controls = #left.children + #right.children + #arcs.resourceWindow.children
    local redraws = mock.redraws
    mock:power(health, 25000, 30000)
    mock:power(magicka, 22000, 24000)
    mock:power(magicka, 12000, 24000)
    mock:flush()
    equal(mock.redraws, redraws + 1)
    mock:power(health, 25000, 30000)
    mock:fire(EVENT_POWER_UPDATE, "reticleover", 0, health, 10, 100, 100)
    mock:fire(EVENT_POWER_UPDATE, "player", 0, 0, 100, 100, 100)
    mock:effect(EFFECT_RESULT_GAINED, 1, 7)
    mock:flush(100)
    equal(mock.redraws, redraws + 1)
    equal(next(mock.updates), nil)
    equal(#left.children + #right.children + #arcs.resourceWindow.children, controls)
end)

test("show mode leaves all stock bars to ESO and changing suppression requires a reload", function()
    local mock = newMock(nil, nil, { defaultFrames = "show" })
    local stockBars = { ZO_PlayerAttributeHealth, ZO_PlayerAttributeMagicka,
        ZO_PlayerAttributeStamina, ZO_PlayerAttributeMountStamina }
    stockBars[1]:SetHidden(true) -- Another addon is allowed to keep a bar hidden.
    stockBars[2]:SetAnchor(CENTER, GuiRoot, CENTER, 70, 40)
    start(mock)
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    equal(stockBars[1].hidden, true)
    equal(stockBars[1].hiddenWrites, 1)
    for i = 2, #stockBars do equal(stockBars[i].hiddenWrites, nil) end
    for _, bar in ipairs(stockBars) do equal(bar.OnShow, nil) end
    equal(stockBars[2].anchor[4], 70)
    equal(mock.panel.disabledOptions["Reload UI"], true)

    mock:selectMenuOption("Default player frames", "custom")
    mock:flush()
    equal(mock.panel.disabledOptions["Reload UI"], false)
    equal(mock.windows.LFPlayerFramesCustomHealth, nil)
    mock:clickMenuButton("Reload UI")
    equal(mock.reloads, 1)

    local reloaded = newMock(nil, nil, mock.settings)
    start(reloaded)
    equal(ZO_PlayerAttributeHealth.hidden, true)
    equal(ZO_PlayerAttributeWerewolf.hiddenWrites, nil)
    equal(ZO_PlayerAttributeSiegeHealth.hiddenWrites, nil)
    assert(reloaded.windows.LFPlayerFramesCustomHealth)
    reloaded:selectMenuOption("Default player frames", "show")
    reloaded:flush()
    assert(reloaded.hudElements.keyboard.LFPlayerFramesCustomHealth:IsValid())
    equal(reloaded.panel.disabledOptions["Reload UI"], false)
    reloaded:selectMenuOption("Default player frames", "hide")
    reloaded:flush()
    equal(reloaded.panel.disabledOptions["Reload UI"], true)
    assert(not reloaded.hudElements.keyboard.LFPlayerFramesCustomHealth:IsValid())
end)

test("separate bars have three saved movers and grouped layouts each have one", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", showCurvedFrames = false })
    mock:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    local elements = mock.hudElements.keyboard
    local left, center, right = elements.LFPlayerFramesCustomMagicka, elements.LFPlayerFramesCustomHealth,
        elements.LFPlayerFramesCustomStamina
    local curved = elements.LFPlayerFramesLeft
    assert(not curved:IsValid())
    local function checkSeparate()
        for _, element in ipairs({ left, center, right }) do
            assert(element:IsValid())
            equal(element.window.hidden, false)
        end
    end
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    checkSeparate()
    equal(curved.window.hidden, true)
    assert(center.window.anchor[4] - left.window.anchor[4] > left.window.width)
    assert(right.window.anchor[4] - center.window.anchor[4] > center.window.width)
    local centerY = center.window.anchor[5]
    left:move(-325, -220)
    equal(center.window.anchor[5], centerY)
    equal(right.window.anchor[5], centerY)
    mock:selectMenuOption("Custom scale (%)", 125)
    mock:flush()
    equal(left.window.scale, 1.25)
    equal(right.window.scale, 1.25)
    equal(left.window.anchor[4], -325)
    assert(right.window.anchor[4] - center.window.anchor[4] > center.window.width * 1.25)
    equal(mock.editorRefreshes, 1)

    mock:selectMenuOption("Custom layout", "stack")
    mock:flush()
    equal(mock.editorRebuilds, 1)
    assert(not left:IsValid() and not center:IsValid() and not right:IsValid())
    local stack = elements.LFPlayerFramesCustomStack
    assert(stack:IsValid())
    local top = getGroup(stack.window, "Health")
    local middle = getGroup(stack.window, "Primary")
    local bottom = getGroup(stack.window, "Secondary")
    equal(top.width, middle.width)
    equal(middle.width, bottom.width)
    equal(top.anchor[4], middle.anchor[4])
    equal(middle.anchor[4], bottom.anchor[4])
    assert(top.anchor[5] < middle.anchor[5] and middle.anchor[5] < bottom.anchor[5])
    stack:move(10, -460)

    mock:selectMenuOption("Custom layout", "pyramid")
    mock:flush()
    equal(stack.window.hidden, true)
    local pyramid = elements.LFPlayerFramesCustomPyramid
    assert(pyramid:IsValid())
    top = getGroup(pyramid.window, "Health")
    local primary = getGroup(pyramid.window, "Primary")
    local secondary = getGroup(pyramid.window, "Secondary")
    equal(primary.width, secondary.width)
    equal(top.width, primary.width)
    equal(primary.anchor[5], secondary.anchor[5])
    equal(secondary.anchor[4] - primary.anchor[4], primary.width)
    equal(top.anchor[4], (primary.anchor[4] + secondary.anchor[4]) / 2)
    assert(top.anchor[5] < primary.anchor[5])
    mock:selectMenuOption("Custom layout", "separate")
    mock:flush()
    checkSeparate()
    equal(left.window.anchor[4], -325)
    equal(left.window.anchor[5], -220)
    equal(stack.window.anchor[5], -460)
    assert(not pyramid:IsValid())
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_HIDDEN)
    HUD_SCENE:changeState(SCENE_SHOWN)
    mock:flush()
    equal(getGroup(center.window, "Health").hidden, true)
    equal(getGroup(right.window, "Mount").hidden, true)

    local reloaded = newMock(nil, mock.savedHud, mock.settings)
    reloaded:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    reloaded:fire(EVENT_PLAYER_ACTIVATED)
    reloaded:flush()
    equal(reloaded.windows.LFPlayerFramesCustomMagicka.anchor[4], -325)
    equal(reloaded.windows.LFPlayerFramesCustomMagicka.anchor[5], -220)
end)

test("custom bars use vertical ticks, low outlines and independent readout modes", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "pyramid", customReadout = "percent",
        healthThreshold = 40, staminaThreshold = 30, tintLow = true, showDodgeMarker = true })
    local arcs = start(mock)
    local window = mock.windows.LFPlayerFramesCustomPyramid
    local hp = getGroup(window, "Health")
    local mp = getGroup(window, "Primary")
    local sp = getGroup(window, "Secondary")
    local hpTick = getGroup(hp, "Threshold")
    local timer = getGroup(sp, "Dodge")
    local outline = getGroup(hp, "LowOutline")
    local function readout(bar)
        for _, child in ipairs(bar.children) do if child.kind == CT_LABEL then return child end end
    end
    mock:power(health, 12000, 30000)
    mock:power(stamina, 3000, 18000)
    mock:flush()
    equal(readout(hp).text, "40%")
    equal(arcs.health.label.text, "12000")
    equal(readout(hp).font, "$(BOLD_FONT)|$(KB_16)|outline")
    equal(getGroup(sp, "Fill").texture, "/LFPlayerFrames/art/straight-bar.dds")
    equal(getGroup(sp, "Track").texture, "/LFPlayerFrames/art/straight-bar.dds")
    assert(getGroup(sp, "Fill").color[2] < arcs.secondary.fill.color[2])
    near(getGroup(hp, "Fill").width, hp.width * 0.4)
    equal(hpTick.width, 2)
    equal(hpTick.height, hp.height)
    near(hpTick.anchor[4], hp.width * 0.4)
    equal(#hpTick.children, 0)
    equal(hpTick.hidden, false)
    equal(outline.hidden, false)
    equal(#outline.children, 4)
    equal(timer.hidden, false)
    equal(timer.centerColor[2], 0.46)
    near(timer.anchor[4], sp.width * 3500 / 18000)
    equal(getGroup(mp, "Dodge").hidden, true)

    mock:selectMenuOption("Bar width", 240)
    mock:flush()
    equal(hp.width, 240)
    equal(getGroup(hp, "Track").width, 240)
    equal(outline.width, 240)
    equal(getGroup(outline, "Top").width, 240)
    equal(getGroup(outline, "Bottom").width, 240)
    near(getGroup(hp, "Fill").width, 240 * 0.4)
    near(hpTick.anchor[4], 240 * 0.4)
    near(timer.anchor[4], 240 * 3500 / 18000)
    equal(mp.width, 240)
    equal(sp.width, 240)
    equal(sp.anchor[4] - mp.anchor[4], 240)
    equal(window.width, 480)

    mock:selectMenuOption("Show low resource ticks", false)
    mock:selectMenuOption("Custom resource readout", "number")
    mock:flush()
    equal(hpTick.hidden, true)
    equal(outline.hidden, false)
    equal(readout(hp).text, "12000")
    mock:selectMenuOption("Custom resource readout", "both")
    mock:flush()
    equal(readout(hp).text, "12000 - 40%")
    mock:selectMenuOption("Custom resource readout", "none")
    mock:power(health, 13000, 30000)
    mock:power(magicka, 14000, 14000)
    mock:clickMenuButton("Recheck primary resource")
    mock:flush()
    equal(readout(hp).hidden, true)
    equal(outline.hidden, true)
    equal(timer.hidden, true)
    equal(getGroup(mp, "Dodge").hidden, false)
    equal(getGroup(window, "Mount").anchor[2], mp)
end)

test("custom-only bars retain shields, debuffs, damage fades, and mount stamina", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack", showCurvedFrames = false,
        showHealingSymbols = true, showDodgeMarker = true, mountThreshold = 35, tintLow = true })
    mock:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    mock:fire(EVENT_PLAYER_ACTIVATED)
    HUD_SCENE:changeState(SCENE_SHOWN)
    mock:flush()
    local window = mock.windows.LFPlayerFramesCustomStack
    local hp = getGroup(window, "Health")
    local shield = getGroup(window, "Shield")
    local mountBar = getGroup(window, "Mount")
    local damage = getGroup(hp, "Damage")
    equal(hp.hidden, true)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 6000, 1)
    mock:flush()
    equal(hp.hidden, false)
    equal(shield.hidden, false)
    equal(getGroup(window, "Primary").hidden, true)
    near(getGroup(shield, "Fill").width, shield.width * 0.2)

    mock.grouped = true
    mock:fire(EVENT_GROUP_UPDATE)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_NO_HEALING, 1, 1)
    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_TRAUMA, 3000, 1)
    mock.buffTypes[1234] = BUFF_TYPE_MINOR_DEFILE
    mock:effect(EFFECT_RESULT_GAINED, 1, 1234)
    mock:damage(ACTION_RESULT_DAMAGE, 6000)
    mock:power(health, 24000, 30000)
    mock:flush()
    near(getGroup(hp, "Trauma").width, hp.width * 0.1)
    equal(getGroup(hp, "Fill").color[1], 1)
    equal(getGroup(hp, "Track").color[2], 0.39)
    near(damage.anchor[4], hp.width * 0.8)
    near(damage.width, hp.width * 0.2)
    equal(damage.hidden, false)
    mock:selectMenuOption("Bar width", 160)
    mock:selectMenuOption("Bar height", 30)
    mock:flush()
    equal(hp.width, 160)
    equal(getGroup(window, "Primary").width, 160)
    equal(getGroup(window, "Secondary").width, 160)
    equal(window.width, 160)
    equal(shield.width, 160)
    equal(mountBar.width, getGroup(window, "Experience").width)
    near(getGroup(shield, "Fill").width, 160 * 0.2)
    near(damage.anchor[4], 160 * 0.8)
    near(damage.width, 160 * 0.2)
    equal(damage.height, 30)
    equal(getGroup(hp, "Trauma").height, 30)
    equal(shield.height, 4)
    equal(mountBar.height, 8)
    mock:flush(300)
    equal(damage.hidden, true)

    mock.mounted = true
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 30, 100)
    mock:flush()
    equal(mountBar.hidden, false)
    equal(getGroup(mountBar, "Fill").color[2], 0.46)
    near(getGroup(mountBar, "Threshold").anchor[4], mountBar.width * 0.35)
    equal(getGroup(getGroup(window, "Secondary"), "Dodge").hidden, true)
end)

test("profile copy and reset include custom frame settings and the stock-frame handoff", function()
    local mock = newMock(nil, nil, { defaultFrames = "show", customLayout = "pyramid", customScale = 125,
        customReadout = "number", showCurvedFrames = false, customBarGap = 48, customBarWidth = 240,
        customBarHeight = 30, customBarMaterial = "matte", curvedBarMaterial = "softBevel", targetBarMaterial = "satin",
        resourcePalette = "deep", resourceSaturation = 65,
        customReadoutLayout = "split", showCharacterInfo = true, showExperienceBar = true })
    mock:fire(EVENT_ADD_ON_LOADED, "LFPlayerFrames")
    mock:fire(EVENT_PLAYER_ACTIVATED)
    mock:flush()
    mock:selectMenuOption("Settings scope", "character")
    local profile = mock.character.settings
    equal(profile.defaultFrames, "show")
    equal(profile.customLayout, "pyramid")
    equal(profile.customScale, 125)
    equal(profile.customReadout, "number")
    equal(profile.customBarGap, 48)
    equal(profile.customBarWidth, 240)
    equal(profile.customBarHeight, 30)
    equal(profile.customBarMaterial, "matte")
    equal(profile.curvedBarMaterial, "softBevel")
    equal(profile.targetBarMaterial, "satin")
    equal(profile.resourcePalette, "deep")
    equal(profile.resourceSaturation, 65)
    equal(profile.customReadoutLayout, "split")
    equal(profile.showCharacterInfo, true)
    equal(profile.showExperienceBar, true)
    equal(profile.showCurvedFrames, false)
    mock:resetMenuDefaults()
    mock:flush()
    equal(profile.defaultFrames, "hide")
    equal(profile.customLayout, "separate")
    equal(profile.customScale, 100)
    equal(profile.customReadout, "both")
    equal(profile.customBarGap, 20)
    equal(profile.customBarWidth, 192)
    equal(profile.customBarHeight, 22)
    equal(profile.customBarMaterial, "satin")
    equal(profile.curvedBarMaterial, "satin")
    equal(profile.targetBarMaterial, "default")
    equal(profile.resourcePalette, "light")
    equal(profile.resourceSaturation, 100)
    equal(profile.customReadoutLayout, "centered")
    equal(profile.showCharacterInfo, false)
    equal(profile.showExperienceBar, false)
    equal(profile.showCurvedFrames, true)
    equal(mock.settings.defaultFrames, "show")
    equal(mock.panel.disabledOptions["Reload UI"], false)
    equal(ZO_PlayerAttributeHealth.hiddenWrites, nil)
    mock:selectMenuOption("Settings scope", "global")
    equal(mock.panel.disabledOptions["Reload UI"], true)
end)

test("Grouped row changes both gaps around the saved health position", function()
    local mock = newMock({ primary = "stamina" }, nil, { defaultFrames = "custom" })
    start(mock)
    local elements = mock.hudElements.keyboard
    local separate = elements.LFPlayerFramesCustomHealth
    assert(separate:IsValid())
    assert(mock.panel.disabledOptions["Gap between bars"])
    mock:selectMenuOption("Custom layout", "row")
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()

    local row = elements.LFPlayerFramesCustomRow
    assert(row:IsValid())
    assert(not separate:IsValid())
    assert(not mock.panel.disabledOptions["Gap between bars"])
    local window = row.window
    local first = getGroup(window, "Primary")
    local center = getGroup(window, "Health")
    local last = getGroup(window, "Secondary")
    assert(getGroup(first, "Fill").color[3] > getGroup(first, "Fill").color[2]) -- Magicka stays on the left.
    assert(getGroup(last, "Fill").color[2] > getGroup(last, "Fill").color[3])
    equal(getGroup(window, "Mount").anchor[2], last)
    local function checkGap(gap)
        equal(first.anchor[2], window)
        equal(center.anchor[2], window)
        equal(last.anchor[2], window)
        equal(first.anchor[5], center.anchor[5])
        equal(last.anchor[5], center.anchor[5])
        equal(center.anchor[4], 0)
        equal(center.anchor[4] - first.anchor[4], first.width + gap)
        equal(last.anchor[4] - center.anchor[4], last.width + gap)
        equal(window.width, first.width + center.width + last.width + 2 * gap)
        equal(window.hudElementRef.width, window.width)
    end
    checkGap(20)
    row:move(37, -201)
    mock:selectMenuOption("Gap between bars", 72)
    mock:flush()
    checkGap(72)
    equal(window.anchor[4], 37)
    equal(window.anchor[5], -201)
    equal(mock.editorRefreshes, 1)
    mock:selectMenuOption("Bar width", 264)
    mock:flush()
    checkGap(72)
    equal(center.width, 264)
    equal(first.width, 264)
    equal(last.width, 264)
    equal(window.anchor[4], 37)
    equal(window.anchor[5], -201)
    equal(mock.editorRefreshes, 2)
    mock:selectMenuOption("Gap between bars", 0)
    mock:flush()
    checkGap(0)

    mock:selectMenuOption("Custom layout", "separate")
    mock:flush()
    assert(separate:IsValid())
    assert(not row:IsValid())
    assert(mock.panel.disabledOptions["Gap between bars"])
    equal(separate.window.width, 264)
    mock:selectMenuOption("Custom layout", "row")
    mock:flush()
    checkGap(0)
    equal(window.anchor[4], 37)
    equal(window.anchor[5], -201)
end)

test("Separate updates default spacing and keeps manually saved positions when width changes", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom" })
    start(mock)
    local elements = mock.hudElements.keyboard
    local left = elements.LFPlayerFramesCustomMagicka
    local center = elements.LFPlayerFramesCustomHealth
    local right = elements.LFPlayerFramesCustomStamina
    equal(center.window.width, 192)
    left:move(-360, -100)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    mock:selectMenuOption("Bar width", 256)
    mock:flush()
    for _, element in ipairs({ left, center, right }) do
        equal(element.window.width, 256)
        equal(element.window.hudElementRef.width, 256)
    end
    equal(getGroup(left.window, "Magicka").width, 256)
    equal(getGroup(right.window, "Stamina").width, 256)
    equal(getGroup(center.window, "Health").height, 22)
    equal(center.window.anchor[4], 0)
    equal(right.window.anchor[4], 276)
    equal(left.window.anchor[4], -360)
    equal(left.window.anchor[5], -100)
    equal(mock.editorRefreshes, 1)

    local reloaded = newMock(nil, mock.savedHud, mock.settings)
    start(reloaded)
    equal(reloaded.windows.LFPlayerFramesCustomMagicka.anchor[4], -360)
    equal(reloaded.windows.LFPlayerFramesCustomStamina.anchor[4], 276)
    equal(reloaded.windows.LFPlayerFramesCustomHealth.width, 256)
end)

test("Stack and Pyramid meet edge to edge at each height with inset borders", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack", showDodgeMarker = true,
        healthThreshold = 25 })
    start(mock)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    local stack = mock.hudElements.keyboard.LFPlayerFramesCustomStack
    stack:move(18, -205)

    local function checkBars(window, height)
        local top = getGroup(window, "Health")
        local first = getGroup(window, "Primary")
        local second = getGroup(window, "Secondary")
        for _, bar in ipairs({ top, first, second }) do
            equal(bar.height, height)
            equal(getGroup(bar, "Track").height, height)
            equal(getGroup(bar, "Fill").height, height)
            local border = getGroup(bar, "Border")
            equal(border.height, height)
            equal(border.width, bar.width)
            equal(getGroup(border, "Top").height, 1)
            equal(getGroup(border, "Bottom").height, 1)
            equal(getGroup(border, "Left").height, height - 2)
            equal(getGroup(border, "Top").centerColor[1], 0)
            assert(getGroup(border, "Top").level < getGroup(getGroup(bar, "LowOutline"), "Top").level)
        end
        equal(window.hudElementRef.height, window.height)
        equal(getGroup(top, "Threshold").height, height)
        local dodge = getGroup(second, "Dodge")
        equal(dodge.anchor[1], BOTTOM)
        equal(dodge.anchor[5], height / 2 - 1)
        equal(dodge.height, 10)
        return top, first, second
    end

    local function checkStack(height)
        local top, first, second = checkBars(stack.window, height)
        equal(first.anchor[5] - top.anchor[5], height)
        equal(second.anchor[5] - first.anchor[5], height)
        equal(stack.window.anchor[4], 18)
        equal(stack.window.anchor[5], -205)
    end

    checkStack(22)
    mock:selectMenuOption("Bar height", 34)
    mock:flush()
    checkStack(34)
    equal(mock.editorRefreshes, 1)
    mock:selectMenuOption("Custom layout", "pyramid")
    mock:flush()
    local top, first, second = checkBars(mock.windows.LFPlayerFramesCustomPyramid, 34)
    equal(first.anchor[5] - top.anchor[5], 34)
    equal(second.anchor[5], first.anchor[5])
    equal(second.anchor[4] - first.anchor[4], first.width)
    mock:selectMenuOption("Custom layout", "row")
    mock:flush()
    checkBars(mock.windows.LFPlayerFramesCustomRow, 34)
    mock:selectMenuOption("Custom layout", "separate")
    mock:flush()
    local magicka = getGroup(mock.windows.LFPlayerFramesCustomMagicka, "Magicka")
    equal(magicka.height, 34)
    equal(getGroup(getGroup(magicka, "Border"), "Top").height, 1)
end)

test("material choices use installed LuiMedia textures when available and keep a standalone fallback", function()
    local matte = "/LFPlayerFrames/art/matte-bar.dds"
    local satin = "/LFPlayerFrames/art/straight-bar.dds"
    local minimalistic = "LuiMedia/media/unitframes/textures/Minimalistic.dds"
    local innerShadow = "LuiMedia/media/unitframes/textures/InnerShadow.dds"
    local function checkTextures(mock, windowName, texture)
        local window = mock.windows[windowName]
        for _, name in ipairs({ "Health", "Primary", "Secondary", "Shield", "Mount" }) do
            local bar = getGroup(window, name)
            equal(getGroup(bar, "Track").texture, texture)
            equal(getGroup(bar, "Fill").texture, texture)
        end
    end

    local standalone = newMock(nil, nil, { defaultFrames = "custom", customLayout = "row",
        customBarMaterial = "minimalistic" })
    start(standalone)
    local option = getOption(standalone, "Bar material")
    equal(table.concat(option.choicesValues, ","), "satin,matte,softBevel")
    equal(option.getFunc(), "satin")
    equal(standalone.settings.customBarMaterial, "minimalistic")
    checkTextures(standalone, "LFPlayerFramesCustomRow", satin)
    standalone:selectMenuOption("Bar material", "matte")
    standalone:flush()
    checkTextures(standalone, "LFPlayerFramesCustomRow", matte)

    local withMedia = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack",
        customBarMaterial = "minimalistic" })
    LuiMedia = { GetStatusbarTextures = function()
        return { Minimalistic = minimalistic, ["Inner Shadow"] = innerShadow }
    end }
    start(withMedia)
    option = getOption(withMedia, "Bar material")
    equal(table.concat(option.choicesValues, ","), "satin,matte,softBevel,minimalistic,innerShadow")
    equal(option.getFunc(), "minimalistic")
    checkTextures(withMedia, "LFPlayerFramesCustomStack", minimalistic)
    withMedia:selectMenuOption("Bar material", "innerShadow")
    withMedia:flush()
    checkTextures(withMedia, "LFPlayerFramesCustomStack", innerShadow)
end)

test("player and target materials change independently in both target layouts", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "row", hideWhenFull = false })
    local arcs = start(mock)
    local playerBar = getGroup(mock.windows.LFPlayerFramesCustomRow, "Health")
    local art = "/LFPlayerFrames/art/"
    mock:target(64, 100)
    mock:selectMenuOption("Curved bar material", "softBevel")
    mock:selectMenuOption("Bar material", "matte")
    mock:flush()
    for _, arc in ipairs({ arcs.health, arcs.primary, arcs.secondary }) do
        equal(arc.track.texture, art .. "arcs-soft-bevel.dds")
        equal(arc.fill.texture, arc.track.texture)
    end
    equal(arcs.health.trauma.texture, arcs.health.fill.texture)
    equal(arcs.health.lowOutline.texture, art .. "health-outline.dds")
    equal(arcs.shield.fill.texture, art .. "mount-arc-soft-bevel.dds")
    equal(arcs.mount.fill.texture, art .. "mount-arc-outside-soft-bevel.dds")
    equal(arcs.target.fill.texture, art .. "arcs.dds")
    equal(getGroup(playerBar, "Fill").texture, art .. "matte-bar.dds")

    mock:selectMenuOption("Horizontal target frame", "alongside")
    mock:flush()
    local targetBar = getGroup(mock.windows.LFPlayerFramesTarget, "Health")
    local targetFill = getGroup(targetBar, "Fill")
    equal(targetFill.texture, art .. "matte-bar.dds")
    mock:selectMenuOption("Target bar material", "softBevel")
    mock:flush()
    equal(targetFill.texture, art .. "soft-bevel-bar.dds")
    mock:selectMenuOption("Curved bar material", "matte")
    mock:flush()
    equal(arcs.target.track.hidden, false)
    equal(arcs.target.fill.texture, art .. "arcs-soft-bevel.dds")
    equal(arcs.target.damage.texture, arcs.target.fill.texture)
    equal(arcs.health.fill.texture, art .. "arcs-matte.dds")
    mock:selectMenuOption("Bar material", "softBevel")
    mock:selectMenuOption("Target bar material", "satin")
    mock:flush()
    equal(getGroup(playerBar, "FillCap").texture, art .. "soft-bevel-cap.dds")
    equal(arcs.health.fill.texture, art .. "arcs-matte.dds")
    equal(arcs.target.fill.texture, art .. "arcs.dds")
    equal(targetFill.texture, art .. "straight-bar.dds")
end)

test("Soft Bevel keeps the straight fill endpoint through damage, resizing and material changes", function()
    local mock = newMock(nil, nil, { targetFrame = "replace", targetBarMaterial = "softBevel", fillOpacity = 60 })
    start(mock)
    local bar = getGroup(mock.windows.LFPlayerFramesTarget, "Health")
    local fill, cap, damage = getGroup(bar, "Fill"), getGroup(bar, "FillCap"), getGroup(bar, "Damage")
    mock:target(60, 100)
    mock:flush()
    near(fill.width + cap.width, bar.width * 0.6)
    near(fill.coords[2], fill.width / bar.width)
    near(cap.anchor[4], fill.width)
    near(cap.width, bar.height / 3)
    near(cap.alpha, 0.6)
    for channel = 1, 4 do near(cap.color[channel], fill.color[channel]) end

    mock:targetHealth(1, 100)
    mock:selectMenuOption("Target frame height", 16)
    mock:selectMenuOption("Fill opacity (%)", 30)
    mock:flush()
    near(fill.width, bar.width * 0.005)
    near(cap.width, fill.width)
    near(cap.height, 16)
    near(cap.alpha, 0.3)
    near(damage.anchor[4], bar.width * 0.01)
    mock:targetHealth(0, 100)
    mock:flush()
    equal(cap.hidden, true)
    mock:targetHealth(100, 100)
    mock:flush()
    near(fill.width + cap.width, bar.width)
    equal(cap.hidden, false)
    mock:selectMenuOption("Target bar material", "matte")
    mock:flush()
    equal(cap.hidden, true)
    near(fill.coords[2], 1)
    near(fill.width, bar.width)
end)

test("resource palettes and saturation apply live to both frame styles", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack", hideWhenFull = false,
        healthThreshold = 50, tintLow = true, customBarMaterial = "matte" })
    local arcs = start(mock)
    mock:power(health, 12000, 30000)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:flush()

    local window = mock.windows.LFPlayerFramesCustomStack
    local customHealth = getGroup(window, "Health")
    local function fill(name) return getGroup(getGroup(window, name), "Fill") end
    local pairsOfFills = {
        { arcs.health.fill, fill("Health"), 1 },
        { arcs.primary.fill, fill("Primary"), 3 },
        { arcs.secondary.fill, fill("Secondary"), 2 },
    }
    local lightColors = {}
    for i, pair in ipairs(pairsOfFills) do
        lightColors[i] = { pair[1].color, pair[2].color }
    end
    equal(table.concat(getOption(mock, "Resource colours").choices, ","), "Light,Deep")
    equal(arcs.health.fill.color[1], 0.98)
    equal(fill("Health").color[1], 0.83)
    local mountColor = arcs.mount.fill.color
    local warningColor = arcs.health.marker.centerColor

    mock:selectMenuOption("Resource colours", "deep")
    mock:flush()
    for i, pair in ipairs(pairsOfFills) do
        local curved, custom, channel = pair[1], pair[2], pair[3]
        assert(curved.color[channel] < lightColors[i][1][channel])
        assert(custom.color[channel] < lightColors[i][2][channel])
        for rgb = 1, 3 do equal(curved.color[rgb], custom.color[rgb]) end
    end
    equal(fill("Health").texture, "/LFPlayerFrames/art/matte-bar.dds")
    equal(getGroup(customHealth, "LowOutline").hidden, false)
    equal(arcs.health.marker.centerColor, warningColor)
    equal(arcs.mount.fill.color, mountColor)

    local deepRed = fill("Health").color[1]
    mock:selectMenuOption("Colour saturation (%)", 150)
    mock:flush()
    assert(fill("Health").color[1] > deepRed)
    for _, pair in ipairs(pairsOfFills) do
        for index = 1, 3 do assert(pair[1].color[index] >= 0 and pair[1].color[index] <= 1) end
    end

    mock:selectMenuOption("Colour saturation (%)", 0)
    mock:flush()
    for _, pair in ipairs(pairsOfFills) do
        for _, control in ipairs({ pair[1], pair[2] }) do
            equal(control.color[1], control.color[2])
            equal(control.color[2], control.color[3])
        end
    end
    mock.buffTypes[1234] = BUFF_TYPE_MINOR_DEFILE
    mock:effect(EFFECT_RESULT_GAINED, 1, 1234)
    mock:flush()
    equal(fill("Health").color[2], 0.61)
    equal(arcs.health.fill.color[2], 0.61)
    mock:effect(EFFECT_RESULT_FADED, 1, 1234)
    mock:selectMenuOption("Resource colours", "light")
    mock:selectMenuOption("Colour saturation (%)", 100)
    mock:flush()
    for i, pair in ipairs(pairsOfFills) do
        for channel = 1, 3 do
            equal(pair[1].color[channel], lightColors[i][1][channel])
            equal(pair[2].color[channel], lightColors[i][2][channel])
        end
    end
end)

test("split readouts put current and maximum at the left and keep the percentage clear", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack", customBarWidth = 128,
        customReadoutLayout = "split", healthThreshold = 60 })
    local arcs = start(mock)
    mock:power(health, 15000, 30000)
    mock:flush()
    local bar = getGroup(mock.windows.LFPlayerFramesCustomStack, "Health")
    local value = getGroup(bar, "Value")
    local percent = getGroup(bar, "Percent")
    equal(value.text, "15000 / 30000")
    equal(value.anchor[1], LEFT)
    equal(value.alignment, TEXT_ALIGN_LEFT)
    equal(value.wrapMode, TEXT_WRAP_MODE_ELLIPSIS)
    equal(percent.text, "50%")
    equal(percent.anchor[1], RIGHT)
    equal(percent.alignment, TEXT_ALIGN_RIGHT)
    equal(value.color[2], 0.72)
    equal(percent.color[2], 0.72)
    assert(value.anchor[4] + value.width + percent:GetTextWidth() < bar.width + percent.anchor[4])
    equal(arcs.health.label.text, "15000")

    mock:selectMenuOption("Custom resource readout", "number")
    mock:flush()
    equal(value.hidden, false)
    equal(percent.hidden, true)
    equal(value.width, bar.width - 12)
    mock:selectMenuOption("Custom resource readout", "percent")
    mock:flush()
    equal(value.hidden, true)
    equal(percent.hidden, false)
    mock:selectMenuOption("Readout layout", "centered")
    mock:flush()
    equal(percent.hidden, true)
    for _, child in ipairs(bar.children) do
        if child.kind == CT_LABEL and child.anchor[1] == CENTER then
            equal(child.text, "50%")
            equal(child.hidden, false)
        end
    end
    mock:selectMenuOption("Custom resource readout", "none")
    assert(mock.panel.disabledOptions["Readout layout"])
end)

test("character info and XP are independent, follow the custom HUD, and preview in Edit HUD", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "stack" })
    start(mock)
    local stack = mock.windows.LFPlayerFramesCustomStack
    local healthBar, bottomBar = getGroup(stack, "Health"), getGroup(stack, "Secondary")
    local info, xp = getGroup(stack, "CharacterInfo"), getGroup(stack, "Experience")
    equal(info.hidden, true)
    equal(xp.hidden, true)
    equal(mock.progressionReads, 0)

    mock:selectMenuOption("Show character info", true)
    mock:power(health, 29000, 30000)
    mock:flush()
    equal(info.hidden, false)
    local classIcon = getGroup(info, "ClassIcon")
    local characterName = getGroup(info, "Name")
    equal(characterName.text, "Test Character")
    equal(classIcon.texture, "/esoui/art/icons/class/class_warden.dds")
    equal(classIcon.width, 24)
    equal(classIcon.height, 24)
    equal(classIcon.anchor[5], characterName.anchor[5] - 4)
    assert(characterName.anchor[4] > classIcon.anchor[4] + classIcon.width)
    equal(getGroup(info, "Rank").text, "Lv. 21")
    equal(info.anchor[2], healthBar)
    equal(info.anchor[3], TOP)
    equal(xp.hidden, true)
    local widthWithIcon = characterName.width
    mock.progression.classId, mock.progression.classIcon = 2, "/esoui/art/icons/class/class_sorcerer.dds"
    mock:fire(EVENT_LEVEL_UPDATE, "player", 21)
    mock:flush()
    equal(classIcon.texture, "/esoui/art/icons/class/class_sorcerer.dds")
    equal(classIcon.anchor[5], characterName.anchor[5] - 1)
    equal(characterName.width, widthWithIcon)

    mock.progression.classId = 0
    mock:fire(EVENT_LEVEL_UPDATE, "player", 21)
    mock:flush()
    equal(classIcon.hidden, true)
    assert(characterName.width > widthWithIcon)
    mock.progression.classId, mock.progression.classIcon = 4, "/esoui/art/icons/class/class_warden.dds"
    mock:fire(EVENT_LEVEL_UPDATE, "player", 21)
    mock:flush()
    equal(classIcon.hidden, false)
    equal(classIcon.anchor[5], characterName.anchor[5] - 4)
    equal(characterName.width, widthWithIcon)

    mock:selectMenuOption("Show XP bar", true)
    mock:flush()
    equal(xp.hidden, false)
    equal(getGroup(xp, "Caption").text, "|t18:18:normal-dungeon-icon.dds|t")
    near(getGroup(xp, "Fill").width / xp.width, 0.25)
    equal(xp.anchor[2], stack)
    assert(xp.anchor[5] > bottomBar.anchor[5] + bottomBar.height / 2)
    equal(stack.hudElementRef.height, stack.height)

    mock.progression.xp = 4000
    mock:fire(EVENT_EXPERIENCE_UPDATE, "group1", 4000, 8000)
    mock:flush()
    near(getGroup(xp, "Fill").width / xp.width, 0.25)
    mock:fire(EVENT_EXPERIENCE_UPDATE, "player", 4000, 8000)
    mock:flush()
    near(getGroup(xp, "Fill").width / xp.width, 0.5)

    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 3000, 1)
    mock:fire(EVENT_MOUNTED_STATE_CHANGED, true)
    mock:power(mount, 50, 100)
    mock:flush()
    equal(info.anchor[2], getGroup(stack, "Shield"))
    assert(info.anchor[5] < -16)
    assert(xp.anchor[5] > bottomBar.anchor[5] + bottomBar.height / 2 + 16)
    local mountBar, caption = getGroup(stack, "Mount"), getGroup(xp, "Caption")
    local horse = getGroup(mountBar, "Icon")
    equal(mountBar.anchor[2], bottomBar)
    equal(mountBar.anchor[4] + bottomBar.anchor[4], xp.anchor[4])
    equal(mountBar.width, xp.width)
    local mountBorder, xpBorder = getGroup(mountBar, "Border"), getGroup(xp, "Border")
    equal(mountBar.anchor[4] + mountBorder.width / 2, bottomBar.width / 2)
    equal(getGroup(mountBorder, "Right").width, getGroup(xpBorder, "Right").width)
    equal(mountBorder.alpha, xpBorder.alpha)
    equal(horse.anchor[1], RIGHT)
    equal(horse.anchor[2], mountBar)
    equal(horse.anchor[3], LEFT)
    equal(horse.anchor[4], caption.anchor[4])
    assert(horse.anchor[4] < 0)
    assert(getGroup(xp, "Fill").color[2] < getGroup(mountBar, "Fill").color[2])

    mock:visual(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, ATTRIBUTE_VISUAL_POWER_SHIELDING, 0, 2)
    mock:power(health, 30000, 30000)
    mock:flush()
    equal(info.hidden, true)
    equal(xp.hidden, true)
    HUD_EDITOR_SCENE_KEYBOARD:changeState(SCENE_SHOWING)
    mock:flush()
    equal(info.hidden, false)
    equal(xp.hidden, false)

    for _, preset in ipairs({ { "pyramid", "Pyramid" }, { "row", "Row" }, { "separate", "Health" } }) do
        mock:selectMenuOption("Custom layout", preset[1])
        mock:flush()
        local window = mock.windows["LFPlayerFramesCustom" .. preset[2]]
        info, xp = getGroup(window, "CharacterInfo"), getGroup(window, "Experience")
        equal(info.hidden, false)
        equal(xp.hidden, false)
        equal(xp.anchor[2], window)
        equal(window.hudElementRef.height, window.height)
    end
    mock:selectMenuOption("Show character info", false)
    mock:flush()
    equal(info.hidden, true)
    equal(xp.hidden, false)
end)

test("XP follows the next level or Champion Point, including beyond the gear cap", function()
    local mock = newMock(nil, nil, { defaultFrames = "custom", customLayout = "row", hideWhenFull = false,
        showCharacterInfo = true, showExperienceBar = true })
    local progress = mock.progression
    progress.points = 1234 -- A low-level character on an account that has earned Champion Points.
    start(mock)
    local window = mock.windows.LFPlayerFramesCustomRow
    local rank = getGroup(getGroup(window, "CharacterInfo"), "Rank")
    local xp = getGroup(window, "Experience")
    local fill = getGroup(xp, "Fill")
    local function checkColor(red, green, blue)
        equal(fill.color[1], red)
        equal(fill.color[2], green)
        equal(fill.color[3], blue)
    end
    equal(rank.text, "Lv. 21")
    local caption = getGroup(xp, "Caption")
    equal(caption.text, "|t18:18:normal-dungeon-icon.dds|t")
    checkColor(0.93, 0.42, 0.10)
    equal(progress.iconRank, nil)
    progress.level, progress.xp, progress.xpMaximum = 22, 150, 15000
    mock:fire(EVENT_LEVEL_UPDATE, "player", 22)
    mock:flush()
    equal(rank.text, "Lv. 22")
    near(fill.width / xp.width, 0.01)

    progress.level, progress.canGainChampion = 50, true
    progress.points, progress.cpXP, progress.cpMaximum = 0, 0, 22000
    mock:fire(EVENT_CHAMPION_LEVEL_ACHIEVED, true)
    mock:flush()
    equal(rank.text, "|t18:18:champion-icon.dds|t 0")
    equal(fill.hidden, true)
    equal(progress.iconRank, 1)
    equal(caption.text, "|t18:18:EsoUI/Art/Champion/champion_points_stamina_icon-HUD-32.dds|t")
    checkColor(0.66, 0.88, 0.30)

    progress.points, progress.cpXP = 12, 5500
    mock:fire(EVENT_EXPERIENCE_UPDATE, "player", 5500, 22000)
    mock:flush()
    equal(rank.text, "|t18:18:champion-icon.dds|t 12")
    near(fill.width / xp.width, 0.25)
    progress.points, progress.cpXP, progress.cpMaximum = 13, 8000, 40000
    mock:fire(EVENT_CHAMPION_POINT_UPDATE, "player", 12, 13)
    mock:flush()
    equal(rank.text, "|t18:18:champion-icon.dds|t 13")
    equal(progress.iconRank, 14)
    equal(caption.text, "|t18:18:EsoUI/Art/Champion/champion_points_magicka_icon-HUD-32.dds|t")
    checkColor(0.33, 0.74, 0.96)
    near(fill.width / xp.width, 0.2)

    progress.points, progress.cpXP, progress.cpMaximum = 2036, 75000, 2500000
    mock:fire(EVENT_CHAMPION_POINT_UPDATE, "player", 13, 2036)
    mock:flush()
    equal(rank.text, "|t18:18:champion-icon.dds|t 2036")
    equal(progress.iconRank, 2037)
    equal(caption.text, "|t18:18:EsoUI/Art/Champion/champion_points_health_icon-HUD-32.dds|t")
    checkColor(0.90, 0.36, 0.17)
    near(fill.width / xp.width, 0.03)

    progress.points, progress.cpMaximum = 3600, nil
    progress.canGainChampion, progress.champion = false, true
    mock:fire(EVENT_CHAMPION_POINT_UPDATE, "player", 2036, 3600)
    mock:flush()
    equal(rank.text, "|t18:18:champion-icon.dds|t 3600")
    equal(progress.iconRank, 3600)
    equal(fill.width, xp.width)
    checkColor(0.90, 0.36, 0.17)
end)

print(string.format("%d tests passed", passed))
