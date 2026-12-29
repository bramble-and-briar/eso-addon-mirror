-- Internal, data-driven registry for future bundled death-screen styles.
-- Registrations are authored locally in this addon; no external code or files are loaded.
local A=CZDeathScreen
A.styleOrder={}
A.styles={}
A.maxExtras=0
A.layerKeys={"shade","vignette","grain","band","shadow","word","flash"}

-- A style supplies its own textures/colors, layout proportions, and sampler.
-- A sampler has the same contract as Core.sample (elapsed, settings, preview).
-- Future styles may reuse Core.sample or supply their own pure UI animation.
function A:registerStyle(style)
    assert(type(style.id)=="string" and not self.styles[style.id],"duplicate or invalid style ID")
    assert(type(style.en)=="string" and type(style.zh)=="string")
    assert(type(style.sample)=="function" and type(style.layout)=="table")
    for _,key in ipairs(self.layerKeys) do
        local l=style.layers[key]
        assert(type(l)=="table" and type(l.file)=="string" and type(l.color)=="table",key)
    end
    style.extras=style.extras or {}
    self.maxExtras=math.max(self.maxExtras,#style.extras)
    for _,l in ipairs(style.extras) do
        assert(type(l.file)=="string" and type(l.color)=="table" and type(l.level)=="number")
    end
    self.styles[style.id]=style
    self.styleOrder[#self.styleOrder+1]=style
end

function A:getStyle(id)
    return self.styles[id] or self.styles[self.defaults.styleId]
end

-- Default built-in GTA V-inspired WASTED style, visually identical to 1.0.2.
local ART="CZDeathScreen/art/"
local function layer(file,fill,r,g,b,a,x,y)
    return {file=ART..file..".dds",fill=fill,color={r,g,b,a or 1},x=x or 0,y=y or 0}
end
A:registerStyle({
    id="gta5",en="GTA V-inspired (WASTED)",zh="GTA5 风格（WASTED）",
    layout={bandHeight=.235,wordHeight=.118,wordRatio=4,maxWordWidth=.92,shadowOpacity=.16},
    sample=A.sample,
    layers={
        shade=layer("solid",true,.22,.22,.22),
        vignette=layer("vignette",true,1,1,1),
        grain=layer("grain",true,1,1,1),
        band=layer("band",false,1,1,1),
        shadow=layer("wasted",false,.08,.025,.025,1,2,3),
        word=layer("wasted",false,.68,.18,.16,.92),
        flash=layer("solid",true,.90,.90,.90),
    },
})

-- Shared UI-only interpolation helpers for the five additional original styles.
local function sat(v) return math.max(0,math.min(1,v)) end
local function ease(v) v=sat(v);return v*v*(3-2*v) end
local function ramp(t,a,b) return ease((t-a)/(b-a)) end
local function phase(elapsed,sv,preview,intro,finish)
    intro=math.max(1,intro or sv.introDuration)
    finish=math.max(intro+1,finish or sv.duration)
    local t=sat(elapsed/intro)
    local fade=preview and (1-ramp(elapsed,math.min(finish-1,math.max(intro,finish*.74)),finish)) or 1
    return t,sv.opacity/100*fade
end
local function base(t,a,sv,shadeBoost)
    local appear=ramp(t,0,.40)
    return {
        shade=sat(sv.shade/100*(shadeBoost or 1))*appear*a,
        vignette=sv.vignette/100*appear*a,
        grain=sv.grain and appear*.35*a or 0,
        band=0,word=0,scale=1,flash=0,extras={},
    }
end
local function fx(file,level,height,ratio,r,g,b,alpha,fill,maxWidth)
    return {file=ART..file..".dds",level=level,height=height,ratio=ratio,
        color={r,g,b,alpha or 1},fill=fill,maxWidth=maxWidth}
end
local function common(word,band,shade,wordColor,flashColor)
    return {
        shade=layer("solid",true,shade[1],shade[2],shade[3]),
        vignette=layer("vignette",true,1,1,1),
        grain=layer("grain",true,1,1,1),
        band=layer(band or "solid",false,1,1,1),
        shadow=layer(word,false,.10,.02,.02,1,2,3),
        word=layer(word,false,wordColor[1],wordColor[2],wordColor[3],wordColor[4] or 1),
        flash=layer("solid",true,flashColor[1],flashColor[2],flashColor[3]),
    }
end

A:registerStyle({
    id="sekiro",en="Sekiro-inspired (DEATH)",zh="只狼风格（死）",
    introFactor=1.55,
    layout={bandHeight=.12,wordHeight=.49,wordRatio=1,maxWordWidth=.72,shadowOpacity=.10},
    layers=common("sekiro_word",nil,{.10,.035,.035},{1,1,1,1},{.80,.14,.10}),
    extras={
        fx("sekiro_glow",31,.70,1,1,1,1,1,false,.90),
        fx("sekiro_ink",35,.63,1,1,1,1,1,false,.90),
    },
    sample=function(elapsed,sv,preview,intro,finish)
        local t,a=phase(elapsed,sv,preview,intro,finish)
        local f=base(t,a,sv,1.12)
        local impact=ramp(t,.055,.30)
        f.word=impact*a
        f.scale=1+.18*(1-ramp(t,.10,.78))
        f.flash=sv.flash and .10*ramp(t,0,.045)*(1-ramp(t,.045,.25))*a or 0
        f.extras={
            {alpha=ramp(t,.02,.35)*(.75-.30*ramp(t,.32,.91))*a,height=.54+.18*ramp(t,.05,.85)},
            {alpha=ramp(t,.05,.27)*(.85-.52*ramp(t,.25,1))*a,height=.48+.18*ramp(t,.04,.80),rotation=.06*(1-ramp(t,.05,1))},
        }
        return f
    end,
})
A:registerStyle({
    id="souls",en="Dark Souls-inspired (YOU DIED)",zh="黑暗之魂风格（YOU DIED）",
    introFactor=1.9,
    layout={bandHeight=.23,wordHeight=.16,wordRatio=4,maxWordWidth=.88,shadowOpacity=.12},
    layers=common("souls_word","souls_band",{.08,.07,.07},{1,1,1,1},{.30,.05,.03}),
    extras={fx("souls_dust",34,.9,1,1,1,1,1,true)},
    sample=function(elapsed,sv,preview,intro,finish)
        local t,a=phase(elapsed,sv,preview,intro,finish)
        local f=base(t,a,sv,1.10)
        f.band=ramp(t,.07,.85)*sv.banner/100*a
        f.word=ramp(t,.20,.97)*a
        f.scale=1+.025*(1-ramp(t,.20,1))
        f.extras={{alpha=ramp(t,.12,.80)*.40*a,rotation=.03*ramp(t,0,1)}}
        return f
    end,
})
A:registerStyle({
    id="cyberpunk",en="Cyberpunk-inspired (FLATLINED)",zh="赛博朋克2077风格（FLATLINED）",
    introFactor=1.55,
    layout={bandHeight=.24,bandWidth=.84,bandRatio=4,wordHeight=.22,wordRatio=4,maxWordWidth=.84,shadowOpacity=.05},
    layers=common("cyber_word","cyber_panel",{.055,.075,.08},{.96,.19,.25,1},{.68,.10,.16}),
    extras={
        fx("cyber_grid",25,1,1,1,1,1,1,true),
        fx("cyber_word",57,.22,4,.16,.86,.91,1,false,.84),
        fx("cyber_scan",65,.24,4,1,1,1,1,false,.84),
    },
    sample=function(elapsed,sv,preview,intro,finish)
        local t,a=phase(elapsed,sv,preview,intro,finish)
        local f=base(t,a,sv,.93)
        local gate=ramp(t,.08,.26)*(1-ramp(t,.45,.90))
        f.band=ramp(t,.03,.42)*sv.banner/100*a
        f.word=ramp(t,.13,.47)*a
        f.scale=1+.03*(1-ramp(t,.15,.80))
        f.flash=sv.flash and .075*ramp(t,0,.04)*(1-ramp(t,.04,.24))*a or 0
        f.extras={
            {alpha=ramp(t,0,.48)*.60*a},
            {alpha=.35*gate*a,height=.22*sv.textSize/100,x=gate*.012*math.sin(t*math.pi*8),y=.008*gate},
            {alpha=.60*gate*a,height=.24,x=.018*gate*math.cos(t*math.pi*4),y=-.07+.14*ramp(t,.08,.85)},
        }
        return f
    end,
})
A:registerStyle({
    id="hades",en="Hades-inspired (THERE IS NO ESCAPE)",zh="Hades 风格（无处可逃）",
    introFactor=2.0,
    layout={bandHeight=.22,bandWidth=.9,bandRatio=4,bandY=-.17,wordHeight=.19,wordRatio=4,maxWordWidth=.90,wordY=-.17,shadowOpacity=.12},
    layers=common("hades_word","hades_band",{.13,.035,.025},{1,1,1,1},{.72,.14,.04}),
    extras={
        fx("hades_vortex",32,.83,1,1,1,1,1,false,.92),
        fx("hades_embers",35,.77,1,1,1,1,1,false,.92),
    },
    sample=function(elapsed,sv,preview,intro,finish)
        local t,a=phase(elapsed,sv,preview,intro,finish)
        local f=base(t,a,sv,1.06)
        f.band=ramp(t,.14,.58)*sv.banner/100*a
        f.word=ramp(t,.26,.78)*a
        f.scale=.93+.07*ramp(t,.26,.84)
        f.flash=sv.flash and .09*ramp(t,0,.06)*(1-ramp(t,.06,.30))*a or 0
        f.extras={
            {alpha=ramp(t,.02,.70)*.78*a,height=.58+.26*ramp(t,0,.90),y=.09,rotation=-.9+.95*ramp(t,0,1)},
            {alpha=ramp(t,.12,.78)*.65*a,height=.51+.26*ramp(t,0,.95),y=.10,rotation=.50-.68*ramp(t,0,1)},
        }
        return f
    end,
})
local underExtras={
    fx("under_heart",56,.20,1,1,1,1,1,false,.6),
    fx("under_left",56,.20,1,1,1,1,1,false,.6),
    fx("under_right",56,.20,1,1,1,1,1,false,.6),
}
for i=1,6 do underExtras[#underExtras+1]=fx("under_shard",57,.034,1,1,1,1,1,false,.17) end
A:registerStyle({
    id="undertale",en="Undertale-inspired (GAME OVER)",zh="Undertale 风格（心碎）",
    introFactor=2.7,
    layout={bandHeight=.12,wordHeight=.23,wordRatio=4,maxWordWidth=.86,wordY=-.025,shadowOpacity=0},
    layers=common("under_word",nil,{.015,.015,.015},{1,1,1,1},{.50,.06,.07}),
    extras=underExtras,
    sample=function(elapsed,sv,preview,intro,finish)
        local t,a=phase(elapsed,sv,preview,intro,finish)
        local f=base(t,a,sv,1.25)
        -- The pixel-heart sequence begins against a darkened screen, not a
        -- bright character view. This is still just our neutral UI layer.
        f.shade=sat(sv.shade/100*1.25)*ramp(t,0,.12)*a
        f.vignette=sv.vignette/100*ramp(t,0,.18)*a
        f.word=ramp(t,.64,.94)*a
        f.scale=1
        local half=ramp(t,.29,.335)*(1-ramp(t,.48,.68))
        local split=ramp(t,.30,.63)
        f.extras={
            {alpha=ramp(t,0,.09)*(1-ramp(t,.285,.325))*a,height=.20+.012*math.sin(math.pi*ramp(t,.10,.24))},
            {alpha=half*a,x=-.035*split,y=.018*split,rotation=-.25*split},
            {alpha=half*a,x=.035*split,y=.018*split,rotation=.25*split},
        }
        local burst=ramp(t,.43,.84)
        local shards=ramp(t,.40,.47)*(1-ramp(t,.55,.86))*a
        for i=1,6 do
            local angle=(i-1)*math.pi/3+.27
            f.extras[#f.extras+1]={
                alpha=shards,x=math.cos(angle)*(.028+.085*burst),y=math.sin(angle)*(.05+.13*burst)+.025*burst*burst,
                height=.033*(1-.32*burst),rotation=angle+.55*burst,
            }
        end
        return f
    end,
})
