-- ESO Lua has no access to the rendered scene pixels or arbitrary shaders.
-- This module composes optional, noninteractive color/wash/vignette UI effects.
local X=XBN
X.graphicsNames={"Natural","Fantasy","Dark Fantasy","Cinematic","Crystal Clear","WoW Classic"}
local presets={
    Natural={wash=0,warmth=0,tint=0,vignette=0},
    Fantasy={wash=3,warmth=17,tint=12,vignette=10},
    ["Dark Fantasy"]={wash=-15,warmth=-12,tint=9,vignette=33},
    Cinematic={wash=-8,warmth=10,tint=9,vignette=24},
    ["Crystal Clear"]={wash=3,warmth=-5,tint=0,vignette=0},
    ["WoW Classic"]={wash=2,warmth=22,tint=10,vignette=12},
}
X.graphicsSliders={{"wash","Aufhellen / Abdunkeln (Schleier)",-45,45},{"warmth","Warmer / kühler Farbton",-50,50},{"tint","Goldener Farbton",0,50},{"vignette","Vignette",0,75}}
function X.GraphicsValues()
    local g=X.db.graphics
    if not presets[g.profile]then g.profile="Natural"end
    if not g.profiles[g.profile]then g.profiles[g.profile]=X.Copy(presets[g.profile])end
    return g.profiles[g.profile]
end
function X.SetGraphicsProfile(name)
    if presets[name] then X.db.graphics.profile=name;X.GraphicsValues();X.UpdateGraphics(true)end
end
function X.SetGraphicsValue(k,v)
    for _,s in ipairs(X.graphicsSliders)do if s[1]==k then X.GraphicsValues()[k]=X.Clamp(v,s[3],s[4]);X.UpdateGraphics(true);return end end
end
function X.ResetGraphicsProfile()
    local g=X.db.graphics;g.profiles[g.profile]=X.Copy(presets[g.profile]);X.UpdateGraphics(true)
end
function X.UpdateGraphics(force)
    if not X.db then return end
    local g=X.db.graphics
    local show=g.enabled and X.NativeEnabled() and X.HudShowing() and not X.layoutPreview
    if not show then if X.graphicLayer then X.graphicLayer:SetHidden(true)end;return end
    local v=X.GraphicsValues()
    if not X.graphicLayer then
        local layer=WINDOW_MANAGER:CreateTopLevelWindow("XBNColorLook")
        layer:SetMouseEnabled(false);if layer.SetDrawTier and DT_LOW then layer:SetDrawTier(DT_LOW)end
        local wash=WINDOW_MANAGER:CreateControl("XBNColorWash",layer,CT_BACKDROP)
        wash:SetEdgeColor(0,0,0,0);wash:SetMouseEnabled(false);wash:SetDrawLayer(DL_BACKGROUND)
        local edge=WINDOW_MANAGER:CreateControl("XBNColorVignette",layer,CT_TEXTURE)
        edge:SetTexture(X.art.."chronik_vignette.dds");edge:SetMouseEnabled(false);edge:SetDrawLayer(DL_BACKGROUND)
        if edge.SetDrawLevel then edge:SetDrawLevel(2)end
        X.graphicLayer=layer;X.graphicWash=wash;X.graphicEdge=edge;force=true
    end
    local sw,sh=GuiRoot:GetDimensions()
    if force or X.graphicW~=sw or X.graphicH~=sh then
        X.graphicW,X.graphicH=sw,sh
        local layer=X.graphicLayer;layer:ClearAnchors();layer:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,0,0);layer:SetDimensions(sw,sh)
        for _,c in ipairs({X.graphicWash,X.graphicEdge})do c:ClearAnchors();c:SetAnchor(TOPLEFT,layer,TOPLEFT,0,0);c:SetDimensions(sw,sh)end
    end
    local signature=table.concat({v.wash,v.warmth,v.tint,v.vignette},":")
    if force or signature~=X.graphicSignature then
        X.graphicSignature=signature
        local r,g,b,a=0,0,0,0
        local function over(cr,cg,cb,ca)
            r=cr*ca+r*(1-ca);g=cg*ca+g*(1-ca);b=cb*ca+b*(1-ca);a=ca+a*(1-ca)
        end
        local wash=v.wash/100;local c=wash>=0 and 1 or 0
        over(c,c,c,math.abs(wash))
        if v.warmth>=0 then over(1,.54,.16,v.warmth/200)else over(.16,.51,1,-v.warmth/200)end
        over(.9,.65,.25,v.tint/200)
        if a>0 then X.graphicWash:SetCenterColor(r/a,g/a,b/a,a)end
        X.graphicWash:SetHidden(a==0)
        X.graphicEdge:SetColor(0,0,0,v.vignette/100);X.graphicEdge:SetHidden(v.vignette==0)
    end
    X.graphicLayer:SetHidden(false)
end
