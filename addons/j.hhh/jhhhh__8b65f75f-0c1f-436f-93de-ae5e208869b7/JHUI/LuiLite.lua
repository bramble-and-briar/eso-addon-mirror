-- Compact JH port of the supplied MIT-licensed LuiExtended 7.2.8.7:
-- UnitFrames CustomFrames Player/Target/Boss, _DefaultFrames, PowerShield, _AlternativeBar,
-- and SpellCastBuffs _ReloadEffects/_OnEffectChanged (player debuffs only).
-- No LUI namespace, media/data library, global hooks or separate update loop.
MyUIMover.Register(function()
    local M=MyUIMover
    local data=M.LuiDebuffData
    M.LuiDebuffData=nil -- keep only the local data reference
    local W,GAP=420,2
    -- Calibrated against the supplied in-combat screenshot at the existing
    -- 420-unit frame width. Health is slightly taller than the other powers.
    local HP_H,MP_H,SP_H,TARGET_H=34,30,30,34
    local PLAYER_GAP=0 -- LUI PlayerBarSpacing: adjoining resource frames
    local PLAYER_H=HP_H+MP_H+SP_H+2*PLAYER_GAP
    -- Both frame roots are vertically centered on their action buttons.
    -- Align the TOP of their health bars even with unequal resource heights.
    local TARGET_OFFSET_Y=(TARGET_H-PLAYER_H)/2
    local NAME_H,NAME_GAP=32,3
    local VALUE_FONT,NAME_FONT,DEAD_FONT=20,24,18
    local DEBUFF_TIMER_FONT,DEBUFF_STACK_FONT=24,20
    local ALT_W,ALT_H,ALT_XP_H,ALT_ICON=310,18*.65,18,18
    local BOSS_W,BOSS_H=W,30
    local ICON,ICON_GAP=44,2
    local DEBUFF_W=W
    local COLS=math.max(1,math.floor((DEBUFF_W+ICON_GAP)/(ICON+ICON_GAP)))
    local HP,MP,SP=COMBAT_MECHANIC_FLAGS_HEALTH,COMBAT_MECHANIC_FLAGS_MAGICKA,COMBAT_MECHANIC_FLAGS_STAMINA
    local MOUNT,WOLF=COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA,COMBAT_MECHANIC_FLAGS_WEREWOLF
    local mountSupported=MOUNT~=nil and type(IsMounted)=="function"
    local wolfSupported=WOLF~=nil and type(IsPlayerInWerewolfForm)=="function"
    local ns="JHUI_LuiLite"
    local wm=WINDOW_MANAGER
    local player,target,boss,debuff
    local units,fragments,icons,active,ordered={},{},{},{},{}
    local preview,activeReady=false,false
    local snapshotGeneration,nextSnapshot=0,0
    local nativeTarget
    local nativeStopped={}
    local nativeAttributes={"ZO_PlayerAttributeHealth","ZO_PlayerAttributeMagicka","ZO_PlayerAttributeStamina"}
    local nativeAux={}
    if wolfSupported then nativeAttributes[#nativeAttributes+1]="ZO_PlayerAttributeWerewolf" else nativeAux[#nativeAux+1]="ZO_PlayerAttributeWerewolf" end
    if mountSupported then nativeAttributes[#nativeAttributes+1]="ZO_PlayerAttributeMountStamina" else nativeAux[#nativeAux+1]="ZO_PlayerAttributeMountStamina" end
    local bossFirst,bossLast=BOSS_RANK_ITERATION_BEGIN or 1,BOSS_RANK_ITERATION_END or 6
    local healthColor={.79,.08,0}
    local magickaColor={0,.33,.82}
    local staminaColor={.11,.69,0}
    -- Preserve original LUI palette; calibrate visible intensity to the
    -- provided darker in-combat reference without changing label opacity.
    local HEALTH_SHADE,MAGICKA_SHADE,STAMINA_SHADE=.63,.67,.58
    local function fillShade(color)
        if color==magickaColor then return MAGICKA_SHADE end
        if color==staminaColor then return STAMINA_SHADE end
        return HEALTH_SHADE
    end
    local function hidden(c,h) if c and c:IsHidden()~=h then c:SetHidden(h) end end
    local function text(c,s) if c:GetText()~=s then c:SetText(s) end end
    local function size(c,w,h)
        if math.abs(c:GetWidth()-w)>.05 or math.abs(c:GetHeight()-h)>.05 then c:SetDimensions(w,h) end
    end
    local function anchor(c,p,r,rp,x,y)
        local ok,ap,ar,arp,ax,ay=c:GetAnchor(0)
        if ok and ap==p and ar==r and arp==rp and math.abs((ax or 0)-x)<.05 and math.abs((ay or 0)-y)<.05 and c:GetNumAnchors()==1 then return end
        c:ClearAnchors();c:SetAnchor(p,r,rp,x,y)
    end
    local function control(parent,kind,w,h)
        local c=wm:CreateControl(nil,parent,kind)
        c:SetMouseEnabled(false)
        if w then c:SetDimensions(w,h) end
        return c
    end
    local function root(name,w,h)
        local c=wm:CreateTopLevelWindow(name)
        c:SetDimensions(w,h);c:SetMouseEnabled(false);c:SetHidden(true)
        c:SetDrawTier(DT_LOW)
        c:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
        local f=ZO_SimpleSceneFragment:New(c)
        fragments[#fragments+1]=f
        return c
    end
    -- Same default-face resolution as LuiMedia. Keep JH's chosen sizes
    -- (20 / 24 / 18) and use the original LUI unit-frame thin shadow.
    local fontReference=(M.IsGamepad() or M.UseNativeMedia()) and ZoFontGamepadBold18 or ZoFontHeader
    local fontFace=(M.IsGamepad() or M.UseNativeMedia()) and "$(GAMEPAD_BOLD_FONT)" or "$(BOLD_FONT)"
    if fontReference and fontReference.GetFontInfo then
        local face=fontReference:GetFontInfo()
        if type(face)=="string" and face~="" then fontFace=face end
    end
    local function unitFont(n)
        return fontFace.."|"..n.."|soft-shadow-thin"
    end
    local function label(parent,w,h,align,font,unitFrame)
        local c=control(parent,CT_LABEL,w,h)
        c:SetFont(unitFrame and unitFont(font) or "$(BOLD_FONT)|"..font.."|soft-shadow-thick")
        c:SetColor(1,1,1,1);c:SetHorizontalAlignment(align);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        c:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE);c:SetMaxLineCount(1)
        c:SetDrawTier(DT_HIGH);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(10)
        return c
    end
    local function backdrop(parent,alpha,edge)
        local bg=control(parent,CT_BACKDROP)
        bg:SetAnchorFill(parent);bg:SetCenterColor(0,0,0,alpha)
        bg:SetEdgeTexture(nil,1,1,edge);bg:SetEdgeColor(0,0,0,1)
        bg:SetDrawLayer(DL_BACKGROUND);bg:SetDrawLevel(0)
        return bg
    end
    -- LUI's original Minimalistic texture on native status bars. Keep the
    -- background, fill, mitigation and labels on distinct rendering layers.
    local barTexture=M.HudArt.Path("lui")
    local fills,tracks={},{}
    local fileAvailable
    local function verifiedFile(parent)
        if fileAvailable~=nil then return fileAvailable end
        local c=control(parent,CT_TEXTURE,1,1)
        c:SetAnchor(TOPLEFT,parent,TOPLEFT,0,0)
        fileAvailable=M.HudArt.VerifiedFile(c,"lui")
        c:SetHidden(true)
        return fileAvailable
    end
    local function fillColour(c,r,g,b,a)
        local f=fills[c]
        if f then M.HudArt.Tint(f.art,r,g,b,a);c:SetColor(0,0,0,0)
        else c:SetColor(r,g,b,a) end
    end
    local function trackColour(c,r,g,b,a)
        local art=tracks[c]
        if art then M.HudArt.Tint(art,r,g,b,a);c:SetCenterColor(0,0,0,0)
        else c:SetCenterColor(r,g,b,a) end
    end
    local function updateFillArt(c,w,h,fraction)
        local f=fills[c]
        if not f then return end
        if fraction~=nil then f.fraction=fraction end
        M.HudArt.Resize(f.art,w,h)
        size(f.clip,math.max(.001,w*(f.fraction or 0)),h)
        hidden(f.clip,not f.fraction or f.fraction<=0)
    end
    local function status(parent,w,h,level,r,g,b,a,nativeTexture)
        local c=control(parent,CT_STATUSBAR,w,h)
        c:SetAnchor(TOPLEFT,parent,TOPLEFT,1,1)
        c:SetDrawTier(DT_MEDIUM);c:SetDrawLayer(DL_CONTROLS);c:SetDrawLevel(level)
        c:SetBarAlignment(0)
        if not nativeTexture then
            local clip=control(c,CT_CONTROL,w,h)
            clip:SetAnchor(TOPLEFT,c,TOPLEFT,0,0)
            clip:SetDrawTier(DT_MEDIUM);clip:SetDrawLayer(DL_CONTROLS);clip:SetDrawLevel(level)
            if clip.SetAutoRectClipChildren then
                clip:SetAutoRectClipChildren(true)
                local art=M.HudArt.Create(clip,"lui",w,h,DT_MEDIUM,DL_CONTROLS,level,r,g,b,a)
                if art then
                    art.control:SetAnchor(TOPLEFT,clip,TOPLEFT,0,0)
                    fills[c]={clip=clip,art=art,fraction=0}
                end
            end
            clip:SetHidden(true)
        end
        -- If both exact drawing backends failed, only use the original DDS
        -- when the client confirms it has loaded. During initialization an
        -- error leaves the native HUD intact, rather than transparent bars.
        if not fills[c] and not nativeTexture then assert(verifiedFile(parent),"LUI source art unavailable") end
        c:SetTexture(fills[c] and "" or nativeTexture or barTexture)
        fillColour(c,r,g,b,a)
        c:SetMinMax(0,1);c:SetValue(0)
        return c
    end
    local function setFill(c,w,h,value,maximum)
        maximum=math.max(1,maximum)
        value=math.max(0,math.min(maximum,value))
        size(c,w,h)
        c:SetMinMax(0,maximum);c:SetValue(value)
        updateFillArt(c,w,h,value/maximum)
        hidden(c,value<=0 or w<=0)
    end
    local function makeBar(parent,width,height,y,color,mitigation,font,noLabels)
        local c=control(parent,CT_BACKDROP,width,height)
        c:SetAnchor(TOPLEFT,parent,TOPLEFT,0,y)
        c:SetDrawTier(DT_LOW);c:SetDrawLayer(DL_BACKGROUND);c:SetDrawLevel(0)
        local art=M.HudArt.Create(c,"lui",width-2,height-2,DT_LOW,DL_BACKGROUND,1,color[1]*.1,color[2]*.1,color[3]*.1,1)
        if art then art.control:SetAnchor(TOPLEFT,c,TOPLEFT,1,1);tracks[c]=art end
        if not art then assert(verifiedFile(c),"LUI source art unavailable") end
        c:SetCenterTexture(art and "" or barTexture)
        c:SetBlendMode(TEX_BLEND_MODE_ALPHA)
        -- Original LUI resource track: 10% of the corresponding fill colour.
        trackColour(c,color[1]*.1,color[2]*.1,color[3]*.1,1)
        c:SetEdgeTexture(nil,1,1,1);c:SetEdgeColor(0,0,0,1)
        c:SetPixelRoundingEnabled(true)
        local shade=noLabels and 1 or fillShade(color)
        local f=status(c,width-2,height-2,2,color[1]*shade,color[2]*shade,color[3]*shade,1)
        local b={control=c,fill=f,w=width-2,h=height-2}
        if not noLabels then
            -- LUI anchors labels to the bar's left/right centre, with a
            -- five-unit inset and a label rectangle two units shorter.
            b.left=label(c,width-80,height-2,TEXT_ALIGN_LEFT,font or VALUE_FONT,true)
            b.left:SetAnchor(LEFT,c,LEFT,5,0)
            b.right=label(c,70,height-2,TEXT_ALIGN_RIGHT,font or VALUE_FONT,true)
            b.right:SetAnchor(RIGHT,c,RIGHT,-5,0)
        end
        if mitigation then
            b.mit=status(c,b.w,b.h,4,.65,.65,.65,.22)
            b.mit:SetHidden(true)
        end
        return b
    end
    local function exact(v)
        return string.format("%.0f",v)
    end
    local function effect(tag,kind,eventKind,eventValue,eventSequence,playerShieldBar)
        if not kind then return 0 end
        local value,sequence
        if type(GetUnitAttributeVisualizerEffectInfo)=="function" then
            local v,_,seq=GetUnitAttributeVisualizerEffectInfo(tag,kind,STAT_MITIGATION,ATTRIBUTE_HEALTH,HP)
            value,sequence=v,seq
        end
        -- A visual event's amount is authoritative until the snapshot catches
        -- up. For the player's shield only, bridge immediately following
        -- health updates for a short time without another update registration.
        local b=playerShieldBar
        if b and b.shieldEventUntil then
            if (type(sequence)=="number" and type(b.shieldEventSequence)=="number" and sequence>=b.shieldEventSequence)
                or GetGameTimeSeconds()>=b.shieldEventUntil then
                b.shieldEventUntil=nil
            else
                value=b.shieldEventValue
                sequence=b.shieldEventSequence
            end
        end
        if kind==eventKind and type(eventValue)=="number"
            and (type(eventSequence)~="number" or type(sequence)~="number" or sequence<=eventSequence) then
            value=eventValue
            if b then b.shieldEventValue,b.shieldEventSequence,b.shieldEventUntil=eventValue,eventSequence,GetGameTimeSeconds()+.35 end
        end
        return math.abs(tonumber(value) or 0)
    end
    local function paint(b,current,maximum,shield,trauma,name,condition,immuneVisual)
        maximum=tonumber(maximum) or 0
        current=math.max(0,tonumber(current) or 0)
        if maximum<=0 then maximum,current=1,0 end
        shield,trauma=shield or 0,trauma or 0
        local fraction=math.min(1,current/maximum)
        local changed=b.curr~=current or b.max~=maximum
        if changed then
            setFill(b.fill,b.w,b.h,current,maximum)
        end
        -- Original LUI: a guard or active Unwavering Power uses a separate
        -- brown fill and native console inlay, not an IMM text replacement.
        -- Allocate only on the first relevant encounter; reuse on all updates.
        if b.enemyHealth then
            local immune=immuneVisual==true and current>0
            if immune then
                if not b.invulnerable then
                    b.invulnerable=status(b.control,b.w,b.h,2,.37,.27,.24,1)
                    b.invulnerableInlay=status(b.control,b.w-4,b.h-4,3,.37,.27,.24,1,"EsoUI/Art/UnitAttributeVisualizer/Gamepad/gp_attributeBar_dynamic_invulnerable_munge.dds")
                    anchor(b.invulnerableInlay,TOPLEFT,b.control,TOPLEFT,3,3)
                end
                if changed or not b.invulnerableActive then
                    setFill(b.invulnerable,b.w,b.h,current,maximum)
                    setFill(b.invulnerableInlay,b.w-4,b.h-4,current,maximum)
                end
                hidden(b.fill,true)
            else
                if b.invulnerable then hidden(b.invulnerable,true);hidden(b.invulnerableInlay,true) end
                hidden(b.fill,current<=0)
            end
            b.invulnerableActive=immune
        end
        if b.mit and (b.curr~=current or b.max~=maximum or b.shield~=shield or b.trauma~=trauma) then
            -- Preserve JH priority: trauma excludes shield, actual HP is independent.
            -- One overlay per unit. Shield spans up to max HP; trauma extends
            -- from the current HP boundary into missing health.
            local isTrauma=trauma>0
            local amount=isTrauma and trauma or shield
            local x=isTrauma and fraction or 0
            local width=b.w*(1-x)
            local range=isTrauma and math.max(0,maximum-current) or maximum
            if amount>0 and range>0 and width>0 then
                anchor(b.mit,TOPLEFT,b.control,TOPLEFT,1+b.w*x,1)
                if b.traumaMode~=isTrauma then
                    if isTrauma then fillColour(b.mit,.65,.21,.78,.22)
                    elseif b.playerShield then fillColour(b.mit,.92,.85,.82,.50)
                    else fillColour(b.mit,.65,.65,.65,.22) end
                    b.traumaMode=isTrauma
                end
                setFill(b.mit,width,b.h,amount,range)
            else hidden(b.mit,true) end
        end
        if b.curr~=current or b.max~=maximum or b.shield~=shield or b.trauma~=trauma or b.name~=name or b.condition~=condition then
            if b.left then
                if b.enemyHealth and (b.condition=="dead")~=(condition=="dead") then
                    local statusLabel=b.nameOnly and b.right or b.left
                    statusLabel:SetFont(unitFont(condition=="dead" and DEAD_FONT or VALUE_FONT))
                end
                local v
                if b.nameOnly then
                    v=name or ""
                    if condition=="noheal" then v=v.."  [NH]" end
                else
                    if condition=="guard" then v=" - Invulnerable - "
                    elseif condition=="critter" then v=" - Critter - "
                    elseif condition=="dead" then v="DEAD"
                    else
                        v=exact(current)
                        if trauma>0 then v=v.." - "..exact(trauma)
                        elseif shield>0 then v=v.." + "..exact(shield) end
                        if condition=="noheal" then v=v.."  [NH]" end
                    end
                    if name then v=name.."    "..v end
                end
                text(b.left,v)
                local suppress=b.enemyHealth and not b.nameOnly and (condition=="guard" or condition=="critter" or condition=="dead")
                hidden(b.right,not not suppress)
                text(b.right,suppress and "" or condition=="dead" and b.nameOnly and "DEAD" or condition=="immune" and "IMM" or string.format("%d%%",math.floor(fraction*100)))
                for _,labelControl in ipairs({b.left,b.right}) do
                    local measured=labelControl.GetTextHeight and labelControl:GetTextHeight() or 0
                    local labelHeight=math.max(b.h,type(measured)=="number" and measured or 0)
                    size(labelControl,labelControl:GetWidth(),labelHeight)
                end
            end
            b.curr,b.max,b.shield,b.trauma,b.name,b.condition=current,maximum,shield,trauma,name,condition
        end
    end
    local updateTargetColour
    local function refreshBar(tag,power,b,name,current,maximum,effective,eventKind,eventValue,eventSequence)
        if type(current)~="number" or type(maximum)~="number" then current,maximum,effective=GetUnitPower(tag,power) end
        local cap=tonumber(effective) or 0
        if cap<=0 then cap=tonumber(maximum) or 0 end
        local shield,trauma,condition,immuneVisual=0,0,nil,false
        if power==HP and (tonumber(current) or 0)>0 then
            shield=effect(tag,ATTRIBUTE_VISUAL_POWER_SHIELDING,eventKind,eventValue,eventSequence,b.playerShield and b or nil)
            trauma=effect(tag,ATTRIBUTE_VISUAL_TRAUMA,eventKind,eventValue,eventSequence)
            local unwavering=effect(tag,ATTRIBUTE_VISUAL_UNWAVERING_POWER,eventKind,eventValue,eventSequence)
            local guard=tag=="reticleover" and IsUnitInvulnerableGuard and IsUnitInvulnerableGuard(tag)
            immuneVisual=b.enemyHealth and (guard or unwavering==1) or false
            if guard then condition="guard"
            elseif tag=="reticleover" and cap>0 and cap<=9 then condition="critter"
            elseif b.enemyHealth and unwavering==1 then condition="unwavering"
            elseif not b.enemyHealth and unwavering>0 then condition="immune"
            elseif effect(tag,ATTRIBUTE_VISUAL_NO_HEALING,eventKind,eventValue,eventSequence)>0 then condition="noheal" end
        elseif power==HP then
            b.shieldEventUntil=nil
            if b.showDead and current==0 and (cap>0 or (IsUnitDead and IsUnitDead(tag))) then
                -- Do not mark missing/unknown power data as death.
                condition="dead"
            end
        end
        paint(b,current,cap,shield,trauma,name,condition,immuneVisual)
        if tag=="reticleover" and power==HP then updateTargetColour(tag,condition) end
    end
    local function unitName(tag)
        local name=GetUnitName(tag) or ""
        return zo_strformat and zo_strformat("<<1>>",name) or name
    end
    -- Character name for self, account name for player targets, unit name
    -- for NPCs. No level/CP controls; keep class or native NPC elite icon.
    local function headerTexture(c,path)
        if path and path~="" then
            if c.path~=path then c:SetTexture(path);c.path=path end
            hidden(c,false)
        else hidden(c,true) end
    end
    local function headerIcon(parent)
        local c=control(parent,CT_TEXTURE,19,19)
        c:SetDrawTier(DT_HIGH);c:SetDrawLayer(DL_OVERLAY);c:SetDrawLevel(10)
        return c
    end
    local function buildHeader(frame,health)
        -- LUI PlayerFrame.xml/TargetFrame.xml: top-info bottom to health
        -- top with a three-unit gap. Keep the existing mover root unchanged.
        frame.name=label(frame.content,W-24,NAME_H-NAME_GAP,TEXT_ALIGN_LEFT,NAME_FONT,true)
        frame.name:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
        frame.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        frame.name:SetAnchor(BOTTOMLEFT,health.control,TOPLEFT,0,-NAME_GAP)
        frame.classIcon=headerIcon(frame.content)
        frame.headerHealth=health.control
        frame.classIcon:SetAnchor(RIGHT,health.control,TOPRIGHT,-1,-NAME_GAP-(NAME_H-NAME_GAP)/2)
    end
    local function updateHeader(frame,tag,previewName)
        local isPlayer=not previewName and (tag=="player" or IsUnitPlayer and IsUnitPlayer(tag))
        local name=previewName or unitName(tag)
        local classIcon
        if isPlayer then
            if tag~="player" and GetUnitDisplayName then
                local account=GetUnitDisplayName(tag)
                if account and account~="" then name=account end
            end
            if GetUnitClassId and GetClassIndexById and GetClassInfo then
                local id=GetUnitClassId(tag)
                local index=id and id>0 and GetClassIndexById(id)
                if index and index>0 then
                    local kb,gp=select(7,GetClassInfo(index))
                    classIcon=M.IsGamepad() and gp or kb
                end
            end
        elseif not previewName and tag=="reticleover" then
            -- LUI console's native elite icon and default monster highlighting.
            -- Unit difficulty is not the dungeon's veteran mode.
            local difficulty=GetUnitDifficulty and GetUnitDifficulty(tag) or 0
            local monster=IsUnitMonster and IsUnitAttackable and IsUnitMonster(tag) and IsUnitAttackable(tag)
            if difficulty>1 or monster then
                classIcon="/esoui/art/icons/poi/poi_groupboss_complete.dds"
            end
        end
        headerTexture(frame.classIcon,classIcon)
        local width=W-(classIcon and 24 or 0)
        local nameChanged=frame.name:GetText()~=name or frame.name:GetWidth()~=width
        if nameChanged then
            size(frame.name,width,NAME_H-NAME_GAP)
            text(frame.name,name)
            -- LUI measures its actual text height, rather than assuming glyph
            -- metrics match the nominal font size on every console resolution.
            local measured=frame.name.GetTextHeight and frame.name:GetTextHeight() or 0
            if type(measured)=="number" and measured>0 then
                size(frame.name,width,math.max(NAME_H-NAME_GAP,math.min(NAME_FONT*2,measured)))
            end
        end
        anchor(frame.classIcon,RIGHT,frame.headerHealth,TOPRIGHT,-1,-NAME_GAP-frame.name:GetHeight()/2)
    end
    -- Original LUIE palette and opacity, with JH target-colour overrides.
    -- Keep native attackability separate from faction/reaction colour.
    local reactionColours={}
    local function addReaction(key,r,g,b)
        local reaction=_G[key]
        if reaction~=nil then reactionColours[reaction]={r,g,b} end
    end
    addReaction("UNIT_REACTION_COLOR_PLAYER_ALLY",.70,.70,1)
    addReaction("UNIT_REACTION_COLOR_DEFAULT",0,1,0)
    addReaction("UNIT_REACTION_COLOR_FRIENDLY",0,1,0)
    addReaction("UNIT_REACTION_COLOR_NPC_ALLY",0,1,0)
    local enemyColour=healthColor -- player, hostile target, critter and boss share the same red
    if UNIT_REACTION_COLOR_HOSTILE~=nil then reactionColours[UNIT_REACTION_COLOR_HOSTILE]=enemyColour end
    addReaction("UNIT_REACTION_COLOR_NEUTRAL",.59,.59,.59)
    addReaction("UNIT_REACTION_COLOR_COMPANION",.79,.08,0)
    local guardColour={.37,.27,.24}
    local function targetColour(colour)
        local r,g,b=colour[1],colour[2],colour[3]
        if target.r~=r or target.g~=g or target.b~=b then
            -- Health red matches the player and boss exactly, including
            -- opacity. Preserve existing non-health reaction colors.
            local isHealth=r==healthColor[1] and g==healthColor[2] and b==healthColor[3]
            local opacity=isHealth and 1 or .9
            fillColour(target.bar.fill,r*HEALTH_SHADE,g*HEALTH_SHADE,b*HEALTH_SHADE,opacity)
            trackColour(target.bar.control,r*.1,g*.1,b*.1,opacity)
            target.r,target.g,target.b=r,g,b
        end
    end
    local function position(c,p,r,rp,x,y)
        local a=M.Vars[c:GetName()]
        if type(a)=="table" and type(a[1])=="number" and type(a[2])=="number" and type(a[3])=="number" and type(a[4])=="number" then
            anchor(c,a[1],GuiRoot,a[2],a[3],a[4])
        else anchor(c,p,r,rp,x,y) end
    end
    -- Upstream LUIE TargetFrame.xml BotInfo: NPC caption under health,
    -- left aligned, two UI units below the bar. Keep the mover root at
    -- its original dimensions so the target health never shifts on reticle change.
    local function positionBoss()
        if not boss or not target then return end
        local captionHeight=target.title and not target.title:IsHidden() and (2+target.title:GetHeight()) or 0
        position(boss.root,TOP,target.root,BOTTOM,0,4+captionHeight)
    end
    local function setTargetCaption(value)
        value=type(value)=="string" and value or ""
        if not value:find("%S") then value="" end
        text(target.title,value)
        hidden(target.title,value=="")
        if activeReady then positionBoss() end
    end
    local function npcCaption(tag)
        -- Player titles / AvA ranks are intentionally not added: this
        -- port retains the existing account-name-only player header.
        if (IsUnitPlayer and IsUnitPlayer(tag)) or type(GetUnitCaption)~="function" then return "" end
        local caption=GetUnitCaption(tag)
        if type(caption)~="string" or not caption:find("%S") then return "" end
        local fmt=ZO_CachedStrFormat or zo_strformat
        if fmt then
            if SI_TOOLTIP_UNIT_CAPTION then caption=fmt(SI_TOOLTIP_UNIT_CAPTION,caption) or "" end
            if caption~="" then caption=fmt(SI_UNIT_NAME or "<<1>>",caption) or "" end
        end
        return caption
    end
    updateTargetColour=function(tag,condition)
        local reaction=GetUnitReactionColorType and GetUnitReactionColorType(tag)
        local colour=reactionColours[reaction] or healthColor
        if condition=="critter" then
            colour=enemyColour
        elseif (IsUnitInvulnerableGuard and IsUnitInvulnerableGuard(tag))
            or (IsUnitJusticeGuard and IsUnitJusticeGuard(tag)) then
            colour=guardColour
        elseif (IsUnitPlayer and IsUnitPlayer(tag))
            or (IsUnitAttackable and IsUnitAttackable(tag)) then
            colour=enemyColour
        end
        targetColour(colour)
    end
    local function updateTarget()
        local present=DoesUnitExist("reticleover")
        hidden(target.content,not present)
        if not present then setTargetCaption("");return end
        updateHeader(target,"reticleover")
        local tag="reticleover"
        setTargetCaption(npcCaption(tag))
        refreshBar("reticleover",HP,target.bar)
    end
    local function bossRow(i)
        local tag="boss"..i
        local b=boss.rows[i]
        if not b then
            b=makeBar(boss.content,BOSS_W,BOSS_H,0,healthColor,true,VALUE_FONT)
            b.nameOnly=true;b.showDead=true;b.enemyHealth=true
            boss.rows[i]=b;units[tag]=b
        end
        return b
    end
    local function updateBosses()
        local shown=0
        for i=bossFirst,bossLast do
            local tag="boss"..i
            if DoesUnitExist(tag) then
                local b=bossRow(i)
                anchor(b.control,TOPLEFT,boss.content,TOPLEFT,0,shown*(BOSS_H+GAP))
                hidden(b.control,false)
                refreshBar(tag,HP,b,unitName(tag))
                shown=shown+1
            elseif boss.rows[i] then hidden(boss.rows[i].control,true) end
        end
        size(boss.root,BOSS_W,math.max(BOSS_H,shown*(BOSS_H+GAP)-GAP))
        hidden(boss.content,shown==0)
    end
    -- One permanently allocated alternative bar, like LUIE. No extra scenes,
    -- recurring timer, saved settings or mouse tooltips.
    local function altStyle(mode,color,icon,discipline,lightColor)
        local a=player.alt
        local height=mode=="xp" and ALT_XP_H or ALT_H
        if a.h~=height-2 then
            a.h=height-2
            size(a.control,ALT_W,height)
            size(a.fill,a.w,a.h)
            size(a.enlight,a.w,a.h)
            if tracks[a.control] then M.HudArt.Resize(tracks[a.control],a.w,a.h) end
            updateFillArt(a.fill,a.w,a.h)
            updateFillArt(a.enlight,a.w,a.h)
        end
        if a.mode~=mode or a.discipline~=discipline then
            fillColour(a.fill,color[1],color[2],color[3],1)
            trackColour(a.control,color[1]*.1,color[2]*.1,color[3]*.1,1)
            if lightColor then fillColour(a.enlight,lightColor[1],lightColor[2],lightColor[3],.40) end
            a.mode,a.discipline=mode,discipline
        end
        headerTexture(a.icon,icon)
        hidden(a.control,false)
        if mode~="cp" then hidden(a.enlight,true) end
    end
    local wolfColor,mountColor,xpColor={.8,0,0},{.15,.66,.23},{.12,.60,.76}
    local function xpColors(discipline)
        local xp=ZO_XP_BAR_GRADIENT_COLORS and ZO_XP_BAR_GRADIENT_COLORS[2]
        local colors=discipline and ZO_CP_BAR_GRADIENT_COLORS and ZO_CP_BAR_GRADIENT_COLORS[discipline]
        local c=colors and colors[2] or xp
        local light=colors and colors[1] or xp
        return c and {c.r,c.g,c.b} or xpColor,light and {light.r,light.g,light.b} or xpColor
    end
    local function cpIcon(discipline)
        local manager=CHAMPION_DATA_MANAGER
        local d=discipline and manager and manager.FindChampionDisciplineDataByType and manager:FindChampionDisciplineDataByType(discipline)
        return d and d.GetHUDIcon and d:GetHUDIcon() or (ZO_GetGamepadChampionPointsIcon and ZO_GetGamepadChampionPointsIcon()) or (ZO_GetChampionPointsIconSmall and ZO_GetChampionPointsIconSmall())
    end
    local function altMode(werewolf,mounted)
        if werewolf==nil then werewolf=wolfSupported and IsPlayerInWerewolfForm() end
        if mounted==nil then mounted=mountSupported and IsMounted() end
        if wolfSupported and werewolf then return "wolf" end
        -- Existing native siege health is intentionally preserved.
        if (IsPlayerControllingSiegeWeapon and IsPlayerControllingSiegeWeapon()) or (IsPlayerEscortingRam and IsPlayerEscortingRam()) then return "hidden" end
        if mountSupported and mounted then return "mount" end
        if (IsUnitChampion and IsUnitChampion("player")) or (GetUnitLevel and GetMaxLevel and GetUnitLevel("player")>=GetMaxLevel()) then
            if GetPlayerChampionPointsEarned and GetPlayerChampionXP and GetNumChampionXPInChampionPoint then return "cp" end
            return "hidden"
        end
        if GetUnitXP and GetUnitXPMax then return "xp" end
        return "hidden"
    end
    local function updateAlternative(werewolf,mounted,current,maximum)
        local a=player.alt
        local mode=altMode(werewolf,mounted)
        if mode=="hidden" then a.mode=mode;hidden(a.control,true);hidden(a.enlight,true);return end
        if mode=="wolf" or mode=="mount" then
            local kind=mode=="wolf" and WOLF or MOUNT
            local icon=mode=="wolf" and "/esoui/art/armory/buildicons/buildicon_45.dds" or "/esoui/art/icons/servicemappins/servicepin_stable.dds"
            altStyle(mode,mode=="wolf" and wolfColor or mountColor,icon)
            refreshBar("player",kind,a)
            return
        end
        if mode=="cp" then
            local cp=GetPlayerChampionPointsEarned() or 0
            local xp=GetPlayerChampionXP() or 0
            local cap=GetNumChampionXPInChampionPoint(cp)
            local capped=not cap or cap<=0
            local discipline=GetChampionPointPoolForRank and GetChampionPointPoolForRank(capped and math.max(1,cp) or cp+1)
            if a.mode~=mode or a.discipline~=discipline or a.icon:IsHidden() then
                local c,light=xpColors(discipline)
                altStyle(mode,c,cpIcon(discipline),discipline,light)
            else hidden(a.control,false) end
            local range=capped and math.max(1,xp) or math.max(1,cap)
            local shown=capped and range or math.max(0,math.min(range,xp))
            local enlightened=math.min(range,shown+4*math.max(0,GetEnlightenedPool and GetEnlightenedPool() or 0))
            if a.enlightMax~=range or a.enlightValue~=enlightened or (enlightened>0 and a.enlight:IsHidden()) then
                setFill(a.enlight,a.w,a.h,enlightened,range)
                a.enlightMax,a.enlightValue=range,enlightened
            end
            paint(a,shown,range,0,0)
        else
            if a.mode~=mode then
                local c=xpColors()
                local icon=ZO_GetGamepadDungeonDifficultyIcon and ZO_GetGamepadDungeonDifficultyIcon(DUNGEON_DIFFICULTY_NORMAL)
                altStyle(mode,c,icon)
            else hidden(a.control,false);hidden(a.enlight,true) end
            if type(current)~="number" or type(maximum)~="number" then current,maximum=GetUnitXP("player"),GetUnitXPMax("player") end
            paint(a,current,maximum,0,0)
        end
    end
    local function updatePlayer()
        updateHeader(player,"player")
        for i=1,3 do local b=player.bars[i];refreshBar("player",b.power,b) end
        updateAlternative()
    end

    -- Player-only real debuffs; like LUIE ReloadEffects, seed from actual
    -- GetUnitBuffInfo values and keep identity by buff slot. The small numeric
    -- LUIE incoming-effect subset supplies missing combat-event auras.
    local function effectKey(slot,id)
        if type(slot)=="number" and slot>0 then return slot end
        if type(id)=="number" and id>0 then return -id end
    end
    local function classifiedType(id,kind)
        local override=data.types[id]
        if override~=nil then return override and BUFF_EFFECT_TYPE_DEBUFF or BUFF_EFFECT_TYPE_BUFF end
        return kind
    end
    local function fakeKey(id) return -1000000000-id end
    local function setEffect(slot,id,start,finish,count,texture,kind)
        kind=classifiedType(id,kind)
        if type(id)=="number" and id>0 then active[fakeKey(id)]=nil end
        local key=effectKey(slot,id)
        if not key then return end
        if kind~=BUFF_EFFECT_TYPE_DEBUFF or not texture or texture=="" then active[key]=nil;return end
        local e=active[key]
        if not e then e={key=key};active[key]=e end
        e.id,e.start,e.finish,e.count,e.texture=id,tonumber(start) or 0,tonumber(finish) or 0,tonumber(count) or 0,texture
        return e
    end
    local function snapshot()
        snapshotGeneration=snapshotGeneration+1
        for i=1,GetNumBuffs("player") do
            local _,start,finish,slot,count,texture,_,kind,_,_,id=GetUnitBuffInfo("player",i)
            local e=setEffect(slot,id,start,finish,count,texture,kind)
            if e then e.seen=snapshotGeneration end
        end
        for k,e in pairs(active) do
            if not e.synthetic and e.seen~=snapshotGeneration then active[k]=nil end
        end
        nextSnapshot=GetGameTimeSeconds()+2
    end
    local function iconAt(i)
        local icon=icons[i]
        if icon then return icon end
        local c=control(debuff.content,CT_CONTROL,ICON,ICON)
        backdrop(c,.65,2)
        local tex=control(c,CT_TEXTURE,ICON-4,ICON-4)
        tex:SetAnchor(CENTER,c,CENTER,0,0);tex:SetDrawTier(DT_MEDIUM);tex:SetDrawLayer(DL_CONTROLS);tex:SetDrawLevel(2)
        local timer=label(c,ICON,28,TEXT_ALIGN_CENTER,DEBUFF_TIMER_FONT)
        timer:SetVerticalAlignment(TEXT_ALIGN_BOTTOM);timer:SetAnchor(BOTTOM,c,BOTTOM,0,-2)
        local stack=label(c,ICON-3,24,TEXT_ALIGN_RIGHT,DEBUFF_STACK_FONT)
        stack:SetVerticalAlignment(TEXT_ALIGN_TOP);stack:SetAnchor(TOPRIGHT,c,TOPRIGHT,-3,1)
        icon={c=c,tex=tex,timer=timer,stack=stack};icons[i]=icon
        return icon
    end
    local function timerStr(left)
        if left<=0 then return "" end
        if left>=3600 then return math.ceil(left/3600).."h" end
        if left>=60 then return math.ceil(left/60).."m" end
        return tostring(math.ceil(left))
    end
    local function showIcon(i,texture,left,count)
        local icon=iconAt(i)
        local row=math.floor((i-1)/COLS)
        anchor(icon.c,BOTTOMLEFT,debuff.content,BOTTOMLEFT,((i-1)%COLS)*(ICON+ICON_GAP),-row*(ICON+ICON_GAP))
        if icon.texture~=texture then icon.tex:SetTexture(texture);icon.texture=texture end
        text(icon.timer,left and timerStr(left) or "")
        text(icon.stack,count>1 and tostring(count) or "")
        hidden(icon.c,false)
    end
    local function compareEffects(a,b)
        return a.order==b.order and a.key<b.key or a.order<b.order
    end
    local function rescaleDebuffs(n)
        local rows=math.max(1,math.ceil(n/COLS))
        size(debuff.root,DEBUFF_W,rows*(ICON+ICON_GAP)-ICON_GAP)
        for i=n+1,#icons do hidden(icons[i].c,true) end
        hidden(debuff.content,n==0)
    end
    local debuffDirty=true
    local function renderDebuffs(now)
        if not debuffDirty and #ordered==0 then return end
        for k,e in pairs(active) do
            if e.finish>e.start and e.finish<=now then active[k]=nil;debuffDirty=true end
        end
        if debuffDirty then
            for i=#ordered,1,-1 do ordered[i]=nil end
            for _,e in pairs(active) do
                e.order=e.finish>e.start and e.finish or math.huge
                ordered[#ordered+1]=e
            end
            table.sort(ordered,compareEffects)
            debuffDirty=false
        end
        for i,e in ipairs(ordered) do
            showIcon(i,e.texture,e.finish>e.start and e.finish-now or nil,e.count)
        end
        rescaleDebuffs(#ordered)
    end
    local rebuildDebuffs
    local function onEffect(_,change,slot,_,tag,start,finish,count,texture,_,kind,_,_,_,_,id)
        if tag~="player" then return end
        if change==EFFECT_RESULT_FULL_REFRESH then rebuildDebuffs(); return end
        kind=classifiedType(id,kind)
        local key=effectKey(slot,id)
        if change==EFFECT_RESULT_FADED then
            if key and active[key] and (active[key].id==id or not id or id==0) then active[key]=nil;debuffDirty=true end
        elseif kind==BUFF_EFFECT_TYPE_DEBUFF or (key and active[key]) or (type(id)=="number" and active[fakeKey(id)]) then
            setEffect(slot,id,start,finish,count,texture,kind);debuffDirty=true
        else return end
        if not preview then renderDebuffs(GetGameTimeSeconds()) end
    end
    rebuildDebuffs=function()
        snapshot();debuffDirty=true
        if not preview then renderDebuffs(GetGameTimeSeconds()) end
    end

    local function clearFakeEffects()
        for k,e in pairs(active) do if e.synthetic then active[k]=nil end end
        debuffDirty=true
    end
    -- Incoming combat-event fallback: source-configured durations only.
    -- Filter to player natively, and ignore all IDs outside the extracted map.
    local function onCombat(_,result,isError,_,_,_,sourceName,_,_,targetType,hitValue,_,_,_,_,_,id)
        if isError or targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
        local encoded=data.fake[id]
        if encoded==nil then return end
        if result~=ACTION_RESULT_BEGIN and result~=ACTION_RESULT_EFFECT_GAINED and result~=ACTION_RESULT_EFFECT_GAINED_DURATION and result~=ACTION_RESULT_EFFECT_FADED then return end
        local flags=encoded%16
        local status=math.floor(flags/4)%2==1
        local key=fakeKey(id)
        if result==ACTION_RESULT_EFFECT_FADED then
            if math.floor(flags/8)%2==1 then return end
            if active[key] then active[key]=nil;debuffDirty=true end
        else
            if not status and (not sourceName or sourceName=="") then return end
            if result==ACTION_RESULT_BEGIN and (flags%2==1 or math.floor(flags/2)%2==1) then return end
            if result==ACTION_RESULT_EFFECT_GAINED and math.floor(flags/2)%2==1 then return end
            -- A real aura always takes precedence over a synthetic one.
            for i=1,GetNumBuffs("player") do
                local _,_,_,_,_,_,_,_,_,_,realId=GetUnitBuffInfo("player",i)
                if realId==id then
                    if active[key] then active[key]=nil;debuffDirty=true end
                    if not preview then renderDebuffs(GetGameTimeSeconds()) end
                    return
                end
            end
            local texture=data.icons[id] or GetAbilityIcon(id)
            -- Keep a configured incoming timer even if an NPC has no icon.
            if not texture or texture=="" then texture="/esoui/art/icons/icon_missing.dds" end
            local duration=math.floor(encoded/16)
            if status and result==ACTION_RESULT_EFFECT_GAINED_DURATION and type(hitValue)=="number" and hitValue>0 then duration=hitValue end
            local now=GetGameTimeSeconds()
            local e=active[key]
            if not e then e={key=key,id=id,synthetic=true};active[key]=e end
            e.start,e.finish,e.count,e.texture=now,now+duration/1000,0,texture
            debuffDirty=true
        end
        if not preview then renderDebuffs(GetGameTimeSeconds()) end
    end

    local function nativeHide()
        if not activeReady then return end
        for _,name in ipairs(nativeAttributes) do
            local c=_G[name]
            if c then
                -- As in the supplied LUIE default-player suppression, stop the
                -- redundant individual resource handlers once. Do not touch the
                -- shared player attribute container or native siege/progression.
                if not nativeStopped[c] then
                    nativeStopped[c]=true
                    if c.UnregisterForEvent then
                        c:UnregisterForEvent(EVENT_POWER_UPDATE)
                        c:UnregisterForEvent(EVENT_INTERFACE_SETTING_CHANGED)
                        c:UnregisterForEvent(EVENT_PLAYER_ACTIVATED)
                    end
                    if EVENT_MANAGER.UnregisterForUpdate then EVENT_MANAGER:UnregisterForUpdate(name.."FadeUpdate") end
                end
                hidden(c,true)
            end
        end
        -- Use the same accessor as the upstream LUIE default-target module.
        local f=ZO_UnitFrames_GetUnitFrame and ZO_UnitFrames_GetUnitFrame("reticleover")
        if not f and UNIT_FRAMES and UNIT_FRAMES.GetFrame then f=UNIT_FRAMES:GetFrame("reticleover") end
        if f and f~=nativeTarget and f.SetHiddenForReason then
            f:SetHiddenForReason("JHUI_LuiLite",true);nativeTarget=f
        elseif not nativeTarget then hidden(ZO_TargetUnitFramereticleover,true) end
    end
    local function layout(skipNative)
        if not activeReady or preview then return end
        local qs=QuickslotButton
        local ult=ActionButton8
        if qs and qs:GetWidth()>0 then position(player.root,RIGHT,qs,LEFT,-22,0)
        else position(player.root,RIGHT,GuiRoot,BOTTOM,-245,-75) end
        if ult and ult:GetWidth()>0 then
            local companion=CompanionUltimateButton
            if companion and not companion:IsHidden() and companion:GetWidth()>0 then ult=companion end
            position(target.root,LEFT,ult,RIGHT,22,TARGET_OFFSET_Y)
        else position(target.root,LEFT,GuiRoot,BOTTOM,245,-75+TARGET_OFFSET_Y) end
        position(debuff.root,BOTTOMLEFT,player.name,TOPLEFT,0,-5)
        -- Boss rows follow the target by default; reserve a caption row only when shown.
        positionBoss()
        -- Keep a native auxiliary fallback only if its API is unavailable.
        if not skipNative then
            for _,name in ipairs(nativeAux) do
                local c=_G[name]
                if c then anchor(c,TOP,player.root,BOTTOM,0,3) end
            end
            nativeHide()
        end
        if not debuff.root:IsHidden() then
            local now=GetGameTimeSeconds()
            -- Reconcile missed aura, power and visual events with live state
            -- every two seconds, without a new update registration.
            if now>=nextSnapshot then
                updatePlayer();updateTarget();updateBosses();snapshot();debuffDirty=true
            end
            renderDebuffs(now)
        end
    end

    local function attachScenes()
        for _,f in ipairs(fragments) do
            for _,name in ipairs({"HUD_SCENE","HUD_UI_SCENE","SIEGE_BAR_SCENE","SIEGE_BAR_UI_SCENE"}) do
                local scene=_G[name];if scene then scene:AddFragment(f) end
            end
        end
    end
    local function addMoverScene(scene)
        for _,f in ipairs(fragments) do scene:AddFragment(f) end
    end
    local function content(rootControl)
        local c=control(rootControl,CT_CONTROL)
        c:SetAnchorFill(rootControl)
        return c
    end
    local function build()
        player={root=root("JHUI_LuiPlayerFrame",W,NAME_H+PLAYER_H),bars={}}
        player.content=content(player.root)
        -- Keep the shared alternative row attached below the main resources.
        if player.root.SetAutoRectClipChildren then player.root:SetAutoRectClipChildren(false) end
        if player.content.SetAutoRectClipChildren then player.content:SetAutoRectClipChildren(false) end
        local y=NAME_H
        for i,power in ipairs({HP,MP,SP}) do
            local color= i==1 and healthColor or i==2 and magickaColor or staminaColor
            local height= i==1 and HP_H or i==2 and MP_H or SP_H
            local b=makeBar(player.content,W,height,y,color,i==1)
            b.power=power;b.playerShield=i==1 or nil;player.bars[i]=b;player[power]=b
            y=y+height+PLAYER_GAP
        end
        buildHeader(player,player.bars[1])
        local a=makeBar(player.content,ALT_W,ALT_H,NAME_H+PLAYER_H+3,xpColor,false,16,true)
        player.alt=a
        anchor(a.control,TOP,player.content,BOTTOM,0,3)
        a.enlight=status(a.control,a.w,a.h,1,.12,.60,.76,.40)
        hidden(a.enlight,true)
        a.icon=control(a.control,CT_TEXTURE,ALT_ICON,ALT_ICON)
        a.icon:SetAnchor(RIGHT,a.control,LEFT,-3,0);a.icon:SetDrawLayer(DL_OVERLAY)
        hidden(a.control,true)
        target={root=root("JHUI_LuiTargetFrame",W,TARGET_H+NAME_H)}
        target.content=content(target.root)
        target.bar=makeBar(target.content,W,TARGET_H,NAME_H,healthColor,true)
        target.bar.showDead=true;target.bar.enemyHealth=true
        buildHeader(target,target.bar)
        -- The caption extends below the unchanged mover root.
        if target.root.SetAutoRectClipChildren then target.root:SetAutoRectClipChildren(false) end
        if target.content.SetAutoRectClipChildren then target.content:SetAutoRectClipChildren(false) end
        target.title=label(target.content,W,NAME_H-NAME_GAP,TEXT_ALIGN_LEFT,NAME_FONT,true)
        target.title:SetVerticalAlignment(TEXT_ALIGN_TOP)
        target.title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        target.title:SetAnchor(TOPLEFT,target.bar.control,BOTTOMLEFT,0,2)
        hidden(target.title,true)
        boss={root=root("JHUI_LuiBossFrame",BOSS_W,BOSS_H),rows={}}
        boss.content=content(boss.root)
        debuff={root=root("JHUI_LuiPlayerDebuffs",DEBUFF_W,ICON)}
        debuff.content=content(debuff.root)
        updatePlayer();updateTarget();updateBosses();rebuildDebuffs()
    end
    -- Build successfully before hiding native controls. If control/scene or
    -- event setup fails, leave the base HUD intact and remove custom fragments.
    local registered={}
    local function fallback(err)
        for _,event in ipairs(registered) do pcall(EVENT_MANAGER.UnregisterForEvent,EVENT_MANAGER,ns,event) end
        for _,f in ipairs(fragments) do
            for _,name in ipairs({"HUD_SCENE","HUD_UI_SCENE","SIEGE_BAR_SCENE","SIEGE_BAR_UI_SCENE"}) do
                local scene=_G[name];if scene and scene.RemoveFragment then pcall(scene.RemoveFragment,scene,f) end
            end
        end
        for _,entry in ipairs({player or false,target or false,boss or false,debuff or false}) do if entry then hidden(entry.root,true) end end
        M.SetLuiFramesPreview=nil
        if d then d("JH UI: LUI frame fallback ("..tostring(err)..")") end
    end
    local ok,err=pcall(function() build();attachScenes() end)
    if not ok then fallback(err);return end
    M.SetLuiFramesPreview=function(show)
        preview=show
        if not show then
            updatePlayer();updateTarget();updateBosses();rebuildDebuffs()
            layout();return
        end
        paint(player.bars[1],23200,24680,3400,0)
        paint(player.bars[2],15100,17160,0,0)
        paint(player.bars[3],11200,36100,0,0)
        local a=player.alt
        altStyle("preview",mountColor,"/esoui/art/icons/servicemappins/servicepin_stable.dds")
        paint(a,6500,10000,0,0)
        hidden(target.content,false);updateHeader(target,"reticleover","Target preview")
        setTargetCaption("NPC title preview")
        targetColour(healthColor)
        paint(target.bar,36200,452500,0,0)
        for i=bossFirst,bossLast do if boss.rows[i] then hidden(boss.rows[i].control,true) end end
        for j=0,math.min(1,bossLast-bossFirst) do
            local b=bossRow(bossFirst+j)
            anchor(b.control,TOPLEFT,boss.content,TOPLEFT,0,j*(BOSS_H+GAP))
            hidden(b.control,false);paint(b,720000-j*250000,1000000,0,0,"Boss "..(j+1))
        end
        size(boss.root,BOSS_W,2*BOSS_H+GAP);hidden(boss.content,false)
        local paths={"/esoui/art/icons/ability_debuff_major_breach.dds","/esoui/art/icons/ability_debuff_minor_vulnerability.dds"}
        for i=1,10 do showIcon(i,paths[(i-1)%2+1],6+i,i%3) end
        rescaleDebuffs(10)
    end
    local function reg(event,handler,unit)
        if not event then return end
        assert(EVENT_MANAGER:RegisterForEvent(ns,event,handler)~=false,"could not register event "..event)
        registered[#registered+1]=event
        if unit then assert(EVENT_MANAGER:AddFilterForEvent(ns,event,REGISTER_FILTER_UNIT_TAG,unit)~=false,"could not filter event "..event) end
    end
    local function powerUpdate(_,tag,_,power,current,maximum,effective)
        if preview then return end
        if tag=="player" then
            local b=player[power];if b then refreshBar(tag,power,b,nil,current,maximum,effective)
            elseif power==MOUNT or power==WOLF then
                if (power==MOUNT and player.alt.mode=="mount") or (power==WOLF and player.alt.mode=="wolf") then
                    refreshBar(tag,power,player.alt,nil,current,maximum,effective)
                end
            end
        elseif power==HP then
            if tag=="reticleover" then if DoesUnitExist(tag) then if target.content:IsHidden() then updateTarget() else refreshBar(tag,HP,target.bar,nil,current,maximum,effective) end end
            elseif units[tag] and DoesUnitExist(tag) then if units[tag].control:IsHidden() then updateBosses() else refreshBar(tag,HP,units[tag],unitName(tag),current,maximum,effective) end
            elseif type(tag)=="string" and tag:match("^boss%d+$") and DoesUnitExist(tag) then updateBosses() end
        end
    end
    local function visualUpdate(event,tag,kind,stat,attribute,power,first,second,third,fourth,fifth)
        if preview or stat~=STAT_MITIGATION or attribute~=ATTRIBUTE_HEALTH or power~=HP then return end
        if kind~=ATTRIBUTE_VISUAL_POWER_SHIELDING and kind~=ATTRIBUTE_VISUAL_TRAUMA
            and kind~=ATTRIBUTE_VISUAL_UNWAVERING_POWER and kind~=ATTRIBUTE_VISUAL_NO_HEALING then return end
        if not DoesUnitExist(tag) then return end
        local b
        if tag=="player" then b=player[HP]
        elseif tag=="reticleover" then
            if target.content:IsHidden() then updateTarget() end
            b=target.bar
        elseif type(tag)=="string" and tag:match("^boss%d+$") then
            if not units[tag] or units[tag].control:IsHidden() then updateBosses() end
            b=units[tag]
        end
        if not b then return end
        -- API 101051: ADD/REMOVE value,max,seq; UPDATE old,new,oldMax,newMax,seq.
        local value,sequence
        if event==EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED then value,sequence=second,fifth
        elseif event==EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED then value,sequence=0,third
        else value,sequence=first,third end
        refreshBar(tag,HP,b,b.nameOnly and unitName(tag) or nil,nil,nil,nil,kind,value,sequence)
    end
    local function refreshUnit(_,tag)
        if preview then return end
        if tag=="player" then updatePlayer()
        elseif tag=="reticleover" then updateTarget()
        elseif type(tag)=="string" and tag:match("^boss%d+$") then updateBosses() end
    end
    local function activated()
        if preview then return end
        player[HP].shieldEventUntil=nil
        clearFakeEffects();updatePlayer();updateTarget();updateBosses();rebuildDebuffs();layout()
    end
    ok,err=pcall(function()
        reg(EVENT_POWER_UPDATE,powerUpdate)
        local function refreshAlt() if not preview then updateAlternative();updateHeader(player,"player") end end
        if wolfSupported then reg(EVENT_WEREWOLF_STATE_CHANGED,function(_,state) if not preview then updateAlternative(state,nil) end end) end
        if mountSupported then reg(EVENT_MOUNTED_STATE_CHANGED,function(_,state) if not preview then updateAlternative(nil,state) end end) end
        reg(EVENT_BEGIN_SIEGE_CONTROL,refreshAlt);reg(EVENT_END_SIEGE_CONTROL,refreshAlt);reg(EVENT_LEAVE_RAM_ESCORT,refreshAlt)
        reg(EVENT_EXPERIENCE_UPDATE,function(_,tag,current,maximum)
            if not preview and tag=="player" then updateAlternative(nil,nil,current,maximum) end
        end,"player")
        reg(EVENT_CHAMPION_POINT_GAINED,refreshAlt);reg(EVENT_ENLIGHTENED_STATE_GAINED,refreshAlt);reg(EVENT_ENLIGHTENED_STATE_LOST,refreshAlt)
        reg(EVENT_LEVEL_UPDATE,refreshAlt,"player")
        reg(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED,visualUpdate)
        reg(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED,visualUpdate)
        reg(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED,visualUpdate)
        reg(EVENT_RETICLE_TARGET_CHANGED,function() if not preview then updateTarget() end end)
        reg(EVENT_BOSSES_CHANGED,function() if not preview then updateBosses() end end)
        reg(EVENT_UNIT_CREATED,refreshUnit);reg(EVENT_UNIT_DESTROYED,refreshUnit)
        reg(EVENT_UNIT_DEATH_STATE_CHANGED,refreshUnit);reg(EVENT_UNIT_CHARACTER_NAME_CHANGED,refreshUnit)
        reg(EVENT_PLAYER_ACTIVATED,activated);reg(EVENT_PLAYER_ALIVE,activated)
        reg(EVENT_EFFECT_CHANGED,onEffect,"player");reg(EVENT_EFFECTS_FULL_UPDATE,rebuildDebuffs)
        reg(EVENT_COMBAT_EVENT,onCombat)
        assert(EVENT_MANAGER:AddFilterForEvent(ns,EVENT_COMBAT_EVENT,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER,REGISTER_FILTER_IS_ERROR,false)~=false,"could not filter player combat events")
        reg(EVENT_PLAYER_DEAD,function() clearFakeEffects();if not preview then rebuildDebuffs() end end)
    end)
    if not ok then fallback(err);return end
    -- Retire the obsolete compass-side boss position once. The new anchor
    -- follows the target; subsequent independently moved positions are kept.
    if M.Vars.JHUI_LuiBossLayoutVersion~=1 then
        M.Vars.JHUI_LuiBossFrame=nil
        M.Vars.JHUI_LuiBossLayoutVersion=1
    end
    activeReady=true
    ok,err=pcall(layout,true) -- validate layout before touching native controls
    if not ok then activeReady=false;fallback(err);return end
    M.LuiFramesActive=true
    M.DefaultFrames.JHUI_LuiPlayerFrame="Player Frame"
    M.DefaultFrames.JHUI_LuiTargetFrame="Target Frame"
    M.DefaultFrames.JHUI_LuiBossFrame="Boss Frame"
    M.DefaultFrames.JHUI_LuiPlayerDebuffs="Player Debuffs"
    for _,n in ipairs(nativeAttributes) do M.DefaultFrames[n]=nil end
    M.ApplyLuiLayout=layout
    M.AddLuiFramesEditorScene=addMoverScene
    registered=nil
    layout()
end)
