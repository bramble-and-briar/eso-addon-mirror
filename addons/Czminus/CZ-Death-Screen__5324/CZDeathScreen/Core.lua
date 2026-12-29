-- CZ Death Screen: independently drawn cosmetic screen-space UI effects.
local A={name="CZDeathScreen",version="1.1.1"}
CZDeathScreen=A

A.defaults={
    enabled=true,language="auto",duration=2600,introDuration=550,shade=76,vignette=95,
    banner=85,textSize=100,opacity=100,grain=false,flash=true,deathSoundEnabled=false,deathSoundId="death",styleId="gta5",allowInstances=false,allowPvP=false,
}
-- Native ESO UI cues only. Values are defined in the live client's SOUNDS
-- table (API 101051 soundids.lua); no sound file, sequence, or custom asset.
A.soundChoices={
    {key="death", id=SOUNDS.DEATH_RECAP_KILLING_BLOW_SHOWN,
        en="Death recap: killing blow",zh="死亡回顾：致命一击"},
    {key="trial", id=SOUNDS.RAID_TRIAL_FAILED,
        en="Trial failed",zh="试炼失败"},
    {key="bg", id=SOUNDS.BATTLEGROUND_MATCH_LOST,
        en="Battleground defeat",zh="战场失败"},
    {key="round", id=SOUNDS.BATTLEGROUND_ROUND_RECAP_SCREEN_LOSE,
        en="Battleground round defeat",zh="战场回合失败"},
    {key="quest", id=SOUNDS.QUEST_STEP_FAILED,
        en="Quest step failed",zh="任务阶段失败"},
    {key="tribute", id=SOUNDS.TRIBUTE_SUMMARY_BEGIN_DEFEAT,
        en="Tales of Tribute defeat",zh="望族传奇败北"},
    {key="alert", id=SOUNDS.GENERAL_ALERT_ERROR,
        en="Warning / error",zh="警告提示"},
    {key="recap", id=SOUNDS.DEATH_RECAP_ATTACK_SHOWN,
        en="Death recap: attack",zh="死亡回顾：攻击"},
}
function A:getSoundChoice(key)
    for _,choice in ipairs(self.soundChoices) do
        if choice.key==key then return choice end
    end
    return self.soundChoices[1]
end
function A:playSelectedSound(preview)
    if not self.sv.deathSoundEnabled or not self.active then return false end
    if not preview and (not self.sv.enabled or not self.dead) then return false end
    -- Play one public UI sound at the user's existing native interface volume.
    PlaySound(self:getSoundChoice(self.sv.deathSoundId).id)
    return true
end

local function clamp(x,lo,hi)
    return math.max(lo,math.min(hi,x))
end
local function ease(x)
    x=clamp(x,0,1)
    return x*x*(3-2*x)
end
local function ramp(t,a,b)
    return ease((t-a)/(b-a))
end

-- Pure animation sampler. Actual death holds its settled UI pose indefinitely;
-- deliberate preview fades independently. No game-time manipulation.
function A.sample(elapsed,sv,preview,introOverride,previewOverride)
    local intro=math.max(1,introOverride or sv.introDuration)
    local t=clamp(elapsed/intro,0,1)
    local fade=1
    if preview then
        local endTime=math.max(intro+1,previewOverride or sv.duration)
        local fadeStart=math.min(endTime-1,math.max(intro,endTime*.74))
        fade=1-ramp(elapsed,fadeStart,endTime)
    end
    local shade=ramp(t,0,.52)*fade
    local band=ramp(t,.055,.60)*fade
    local word=ramp(t,.12,.72)*fade
    local textScale=1+.105*(1-ramp(t,.12,.94))
    local impact=sv.flash and .11*(1-ramp(t,0,.30))*ramp(t,0,.055) or 0
    local alpha=sv.opacity/100
    return {
        shade=shade*sv.shade/100*alpha,
        vignette=shade*sv.vignette/100*alpha,
        grain=sv.grain and shade*.35*alpha or 0,
        band=band*sv.banner/100*alpha,
        word=word*alpha,
        scale=textScale,
        flash=impact*alpha,
    }
end

function A:tr(en,zh)
    local language=self.sv.language
    if language=="auto" then language=GetCVar("language.2"):lower() end
    return (language:sub(1,2)=="zh" or language=="cn") and zh or en
end
