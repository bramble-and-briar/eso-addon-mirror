local env = dofile("tests/addon.lua")
COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET, COMBAT_UNIT_TYPE_GROUP = 1, 2, 3
ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE = 10, 11
local reports, saved = LiveBuffUptime2Reports, { uptimeHistory = {}, skillBossesOnly = true }
local parent
for _, setting in ipairs(env.panel.descriptors) do
    if setting.type == LibHarvensAddonSettings.ST_SECTION then parent = setting.label end
    if setting.label == "Skill-Schaden berechnen" or setting.label == "Skill-Schaden nur fuer Bosse" then
        assert(parent == "Skill-Schaden", "Both controls have their own visible menu section")
    end
end
assert(env.setting("Skill-Schaden berechnen").getFunction())
assert(not env.setting("Skill-Schaden nur fuer Bosse").getFunction())
reports.Init(saved)
local lastCaptured
local save = reports.Save
reports.Save = function(report) lastCaptured = report; return save(report) end
local function capture(trackers)
    reports.CaptureFallback(trackers or {}, 100, 110, 10, false, tostring, {}, function() return false end)
    return assert(lastCaptured)
end
reports.BeginEncounter(100, true, "player")
-- All hits precede the final boss classification, including two boss phases.
reports.RecordDamage(1, 4, 900, "Boss A", 100, 101, "Skill", false, 100, 10)
reports.RecordDamage(2, 4, 901, "Boss B", 300, 101, "Skill", false, 102, 11)
reports.RecordDamage(1, 4, 902, "Add", 9000, 101, "Skill", false, 104, 11)
reports.RecordDamage(1, 4, 902, "Add", 1000, 102, "Add skill", false, 105, 10)
saved.skillBossesOnly = false -- Changes apply to the next encounter only.
reports.SkillDamageSummary(10, { [900] = { name="Boss A", bossId=1 }, [901] = { name="Boss B", bossId=2 } })
local bossReport = capture()
assert(bossReport.skillBossesOnly and bossReport.ownDamage == 400)
assert(#bossReport.skills == 1 and bossReport.skills[1].damage == 400)
assert(bossReport.skills[1].hits == 2 and bossReport.skills[1].criticalHits == 1)
assert(bossReport.skills[1].maxHit == 300 and bossReport.skills[1].statHits == 2)
local targets = reports.SkillTargets(bossReport)
assert(#targets == 3 and targets[1].name == "Alle Bosse" and targets[1].damage == 400)
assert(#bossReport.enemies == 3, "Keep add metadata for buff/debuff reports")
for _, enemy in ipairs(bossReport.enemies) do
    if enemy.id == 902 then assert(enemy.damage == 0 and #enemy.skills == 0) end
end
local list = dofile("tests/helpers/report-console-ui.lua")(env)
reports.Open(); reports.ShowZone(); reports.ShowBuffs(); reports.SetCategory("skills")
assert(#list.entries == 3)
assert(env.controls.LiveBuffUptime2ReportTotal.text == "Boss-Schaden  400")
assert(env.controls.LiveBuffUptime2ReportTimes.text == "Boss-DPS  40")
reports.Close()
reports.BeginEncounter(100, true, "player")
reports.RecordDamage(1, 4, 902, "Add", 1000, 102, "Add skill", false, 105, 10)
reports.SkillDamageSummary(10, {})
local allReport = capture()
assert(not allReport.skillBossesOnly and allReport.ownDamage == 1000)
assert(bossReport.ownDamage == 400, "Existing history is immutable")
saved.skillDamageEnabled = false
reports.BeginEncounter(100, true, "player")
saved.skillDamageEnabled = true -- Still disabled until the next encounter.
reports.RecordDamage(1, 4, 900, "Boss A", 1000, 101, "Skill", false, 100, 11)
reports.SkillDamageSummary(10, {[900]={name="Boss A",bossId=1}},
    { total=1000, skills={[101]={damage=1000,hits=1}}, targets={} })
reports.RecordDebuff(39077, 900, "Boss A", 1, 102, 110, true)
local disabled = capture({{config={id=39077,unit="reticleover"}},
    {config={id=61771,unit="group"},group={members={}},displayPercent=0}})
assert(#disabled.buffs == 1 and #disabled.debuffs == 1)
assert(disabled.debuffs[1].covered == 8 and disabled.debuffs[1].percent == 80,
    "Debuff window remains unchanged with skill collection disabled")
assert(disabled.skillDamageEnabled == false and disabled.ownDamage == 0 and #disabled.skills == 0)
assert(#disabled.enemies == 1 and disabled.enemies[1].isBoss, "Retain enemy identity with skills disabled")
saved.skillDamageEnabled = false
reports.BeginNativeDamage(100)
reports.RecordNativeDamage(101, 1, 4, 900, "Boss A", 1000, 101, "Skill", 11)
local native = reports.FinishNativeDamage()
assert(native == nil or (native.total == 0 and not next(native.skills)))
print("Skill options: default compatibility, delayed boss classification, pets, two bosses, adds excluded, crit/max, next-fight settings, disabled snapshots/native stream and retained enemy metadata passed")
