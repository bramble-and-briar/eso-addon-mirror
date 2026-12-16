local env = dofile("tests/addon.lua")
env.setCombat(false)
local saved = env.saved()
saved.trackers = {
    {key=1,id=61771,unit="player",scale=1,x=0,y=0},
    {key=2,id=61771,unit="group",scale=1,x=0,y=60},
}
ZO_SavedVars.NewAccountWide = function() return saved end
env.setBuffs("player", {{61771,100,120}})
env.setClock(100)
dofile("LiveBuffUptime2.lua")
env.events[EVENT_ADD_ON_LOADED](nil,"LiveBuffUptime2")
local reads, groups, percentages = 0, 0, 0
local read, group, percent = GetNumBuffs, LiveBuffUptime2Group.Update, LiveBuffUptime2Meter.Percent
GetNumBuffs = function(...) reads=reads+1; return read(...) end
LiveBuffUptime2Group.Update = function(...) groups=groups+1; return group(...) end
LiveBuffUptime2Meter.Percent = function(...) percentages=percentages+1; return percent(...) end
for i=1,100 do env.setClock(100+i/10); env.events.tick() end
assert(reads==0 and groups==0 and percentages==0,"Idle ticks must not scan buffs, update groups or calculate uptime")
assert(env.controls.LiveBuffUptime2Tracker1.labels[1].text=="10.0","Known countdowns remain live outside combat")
env.setClock(121); env.events.tick()
assert(env.controls.LiveBuffUptime2Tracker1.labels[1].text=="--","Idle timers expire without measuring")
env.setClock(130); env.setCombat(true)
env.events[EVENT_PLAYER_COMBAT_STATE](nil,true)
env.events.tick()
assert(reads>0 and groups>0 and percentages>0,"The full measurement resumes in combat")
env.setClock(140); env.setCombat(false)
env.events[EVENT_PLAYER_COMBAT_STATE](nil,false)
local final = env.controls.LiveBuffUptime2Tracker1.labels[2].text
reads,groups,percentages=0,0,0
for i=1,100 do env.setClock(140+i/10); env.events.tick() end
assert(reads==0 and groups==0 and percentages==0,"After finalization, idle work stops again")
assert(env.controls.LiveBuffUptime2Tracker1.labels[2].text==final,"The finalized percentage is retained")
print("Combat-only updates: no idle scans/group measurements/percent calculation, live HUD countdowns, combat resume and frozen final results passed")
