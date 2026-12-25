-- Auto Decorator: what every furnishing of the game is used for. Pure data, no game calls.
--
-- All furnishings were sorted by hand and by eye into uses like "armchair" or "teapot". The
-- packed list at the end holds the item ids. What isn't in it (newer furnishings, collectibles)
-- is sorted by the game's own subcategories.

local AD = AutoDecorator
local Catalog = {}
AD.Catalog = Catalog

local function Split(text)
    local list = {}
    for word in text:gmatch("%S+") do list[#list + 1] = word end
    return list
end
AD.Split = Split

------------------------------------------------------------------------
-- The uses
------------------------------------------------------------------------

-- How a use is handled -> its uses. The planner's GetRole does the rest, with the real size.
local FAMILIES = {
    bed = "bed bedroll",
    table = "table nightstand endtable gametable kitchentable workbench",
    lowtable = "teatable",
    desk = "desk",
    seat = "chair armchair stool barstool throne sofa pew bench",
    footstool = "footstool",
    storage = "wardrobe dresser vanity cupboard sideboard rack winerack",
    counter = "counter stove",
    bookcase = "bookcase",
    shelf = "shelf",
    trunk = "trunk",
    hearth = "fireplace",
    -- Always on the floor.
    stand = "cradle lectern displaycase pedestal altar tub station workstation dummy coffin torture cage machine press "
        .. "foodrack easel standmirror buffet firepit",
    -- On the floor, or on a table when it's small.
    goods = "keg barrel crate sack basket cauldron plant amphora firewood gift statue bust clock basin terrarium instrument "
        .. "divider musicbox robe",
    picture = "painting map trophy plaque relief wreath garland notice wallfood",
    cloth = "tapestry banner curtain",
    mirror = "mirror",
    sconce = "sconce",
    chandelier = "chandelier hanglight",
    light = "candle lamp lantern magiclight",
    floorlight = "floorlight brazier",
    rug = "rug pelt",
    pillow = "pillow",
    book = "book",
    dish = "setting plate bowl platter cup goblet mug bottle pitcher teapot cutlery meal feast bread dessert meat cheese "
        .. "produce fruitbowl spice",
    small = "strongbox openbook bookpile bookrow paper scroll ink science hearthtool runner pot kitchentool producebox vase jar "
        .. "figurine trinket jewelry toiletry toy game pipe art incense towel tool alchemy material sacred urn remains magic",
    drop = "drop",
}
Catalog.FAMILY = {}               -- use -> family
for family, uses in pairs(FAMILIES) do
    for _, use in ipairs(Split(uses)) do Catalog.FAMILY[use] = family end
end

-- Where things can lie or stand on a furnishing, in percent of its height, when the list
-- doesn't know better. Without a number, nothing goes on it.
local TOPS = {
    bed = 45, sofa = 45, pew = 42, armchair = 42, chair = 42, bench = 100,
    table = 100, nightstand = 100, endtable = 100, teatable = 100, gametable = 100, kitchentable = 100, workbench = 100,
    desk = 100, dresser = 100, sideboard = 100, cupboard = 100, vanity = 50, counter = 100, stove = 100, trunk = 100,
    crate = 100, barrel = 100, pedestal = 100, altar = 100, shelf = 60, winerack = 100,
}

-- Magical, creepy and wild things: only used when you turn them on, or when a room style is
-- about them.
Catalog.ODD = {}
for _, use in ipairs(Split("magiclight magic machine remains torture cage coffin")) do Catalog.ODD[use] = true end

------------------------------------------------------------------------
-- Furnishings that aren't in the list
------------------------------------------------------------------------

-- Subcategories of the game, the same numbers in every language.
local SUBCATEGORIES = {
    [46] = "bed", [145] = "nightstand", [48] = "wardrobe", [146] = "dresser", [49] = "trunk", [50] = "mirror", [47] = "divider",
    [51] = "pillow", [176] = "basin", [53] = "rug", [52] = "tapestry", [58] = "banner", [57] = "vase", [56] = "trinket",
    [55] = "instrument", [133] = "sofa", [59] = "teatable", [61] = "desk", [62] = "book", [217] = "book", [60] = "bookcase",
    [63] = "ink", [64] = "map", [66] = "table", [132] = "chair", [134] = "bench", [67] = "counter", [135] = "stool",
    [93] = "throne", [54] = "painting", [92] = "painting", [89] = "trophy", [90] = "trophy", [157] = "trophy", [148] = "banner",
    [81] = "plate", [144] = "cup", [85] = "meal", [156] = "bread", [154] = "produce", [155] = "meat", [82] = "cutlery",
    [151] = "pot", [80] = "jar", [87] = "basket", [84] = "barrel", [83] = "cupboard", [95] = "crate", [129] = "candle",
    [120] = "lamp", [121] = "lantern", [124] = "brazier", [123] = "sconce", [125] = "chandelier", [126] = "magiclight",
    [109] = "plant", [111] = "vase", [78] = "urn", [105] = "incense", [70] = "statue", [107] = "sacred", [106] = "sacred",
    [75] = "remains", [96] = "tool", [97] = "material", [104] = "station", [98] = "dummy", [182] = "musicbox", [76] = "coffin",
    [77] = "torture", [161] = "magic", [199] = "magic", [159] = "machine", [170] = "machine",
}
-- The game files some chandeliers under magical lights, and a wall light under chandeliers.
-- Icon names are the same in every language, typos included.
local CHANDELIER_ICONS = { "chandelier", "chadelier", "chanelier" }

local function GuessUse(subcategoryId, icon)
    icon = icon and icon:lower() or ""
    for _, name in ipairs(CHANDELIER_ICONS) do
        if icon:find(name, 1, true) then return "chandelier" end
    end
    local use = SUBCATEGORIES[subcategoryId]
    if use == "chandelier" and icon:find("sconce", 1, true) then return "sconce" end
    return use
end

------------------------------------------------------------------------
-- Reading the list
------------------------------------------------------------------------

-- One entry has six characters, each a digit from 0 to 90: three for the item id, and three
-- for use, top and flags. The entries are in order, twenty to a line.
local BASE = 91
local ENTRY, LINE = 6, 20
local TOP_STEPS, NO_TOP, FLAGS = 52, 51, 8 -- tops are stored in steps of 2 percent

local function GetNumber(list, position)
    local a, b, c = list:byte(position, position + 2)
    -- "]" isn't used: it could end the text.
    a, b, c = a - (a > 93 and 36 or 35), b - (b > 93 and 36 or 35), c - (c > 93 and 36 or 35)
    return (a * BASE + b) * BASE + c
end

local function GetPosition(index)
    return index * ENTRY + math.floor(index / LINE) + 1
end

-- Returns the use, the top (0 to 1, nil when nothing goes on it) and the flags of an item.
-- The use is nil for what doesn't belong in a room.
function Catalog.Find(itemId, subcategoryId, icon)
    if itemId and itemId > 0 and itemId <= Catalog.newest then
        local list = Catalog.list
        local low, high = 0, Catalog.count - 1
        while low <= high do
            local middle = math.floor((low + high) / 2)
            local position = GetPosition(middle)
            local id = GetNumber(list, position)
            if id == itemId then
                local code = GetNumber(list, position + 3)
                local flags = code % FLAGS
                local top = math.floor(code / FLAGS) % TOP_STEPS
                local use = Catalog.USES[math.floor(code / FLAGS / TOP_STEPS) + 1]
                if top == NO_TOP then
                    top = TOPS[use]
                    top = top and top / 100
                else
                    top = top > 0 and top / 50 or nil
                end
                return use, top, flags
            elseif id < itemId then
                low = middle + 1
            else
                high = middle - 1
            end
        end
        return nil
    end
    local use = GuessUse(subcategoryId, icon)
    return use, use and TOPS[use] and TOPS[use] / 100, 0
end

-- Flags of an entry.
function Catalog.IsRound(flags) return flags % 2 == 1 end
function Catalog.IsFull(flags) return math.floor(flags / 2) % 2 == 1 end        -- filled bookcases, laid tables
function Catalog.HasPillows(flags) return math.floor(flags / 4) % 2 == 1 end

-- The uses in the order the list counts them.
Catalog.USES = Split(
    "bed bedroll table nightstand endtable gametable kitchentable workbench teatable desk chair armchair "
    .. "stool barstool throne sofa pew bench footstool wardrobe dresser vanity cupboard sideboard rack "
    .. "winerack counter stove bookcase shelf trunk fireplace cradle lectern displaycase pedestal altar tub "
    .. "station workstation dummy coffin torture cage machine press foodrack easel standmirror buffet "
    .. "firepit keg barrel crate sack basket cauldron plant amphora firewood gift statue bust clock basin "
    .. "terrarium instrument divider musicbox robe painting map trophy plaque relief wreath garland notice "
    .. "wallfood tapestry banner curtain mirror sconce chandelier hanglight candle lamp lantern magiclight "
    .. "floorlight brazier rug pelt pillow book setting plate bowl platter cup goblet mug bottle pitcher "
    .. "teapot cutlery meal feast bread dessert meat cheese produce fruitbowl spice strongbox openbook "
    .. "bookpile bookrow paper scroll ink science hearthtool runner pot kitchentool producebox vase jar "
    .. "figurine trinket jewelry toiletry toy game pipe art incense towel tool alchemy material sacred urn "
    .. "remains magic drop")

Catalog.count, Catalog.newest = 6200, 227623
Catalog.list =
[[
-Xp'[O.C|'a(.C}'a(.C~'a(.D#')5.D$')5.D%')5.D&#$,.D'#%9.D($'o.D)$LO.D*#R_.D+%Z\.D,$'o.D-#_:.D.#0T.D/#PT.D0#K}.D1$P|.D2'6w
.D5$mG.D6&;(.D:'a).D;'a).D<'a).D='a).DF'$\.DG'$\.DH'$\.DI'[O.DJ#$\.DK#%9.DL#nf.DM#v-.DN$LO.DO#V{.DP#RV.DQ$Q0.DR$.Q.DS$5T
.DT$'o.DU$C:.DV$M$.DW#PT.DX#0T.DY#0T.DZ#>;.D[#Bo.D`&;(.Db'[O.Dd'$\.Df'Mj.Dg$mG.Dh#nf.Di#v-.Dj$5T.Dk#RV.Dl#W'.Dm$,W.Dn$1(
.Do(o=.Dp$'o.Dr$C:.Ds%Lw.Dt#5-.Du&Hj.Dv&Hj.Dw#_:.Dx#PT.Dy#0T.Dz#0T.D{#e8.D|$UT.D}$#B.D~$>b.E&'a(.E''a(.E('a).E)'$\.E*')5
.E-#$,.E.$\h.E/$mX.E0$mX.E3&-B.E4&-B.E5&-B0mB#^n0mC#9b0mD#0T0mE#Bo0mF#0T0mG$P|0mH$P|0mI&;(0mJ()\0mK(;w0mL'ww0mM'a(0mN'$\
0mX#RN0mY#RN0mZ$C:0m[#PT0m\$'o0m^#9b0m_#0T0m`#Bo0ma#0T0mb$Q00mc$>90md(%(0me'a(0mf'a(0mg'$\0mh'$\0mi(;w0mj)S50mk(7B0ml(.5
0mm&;(0mo'I50mp#$,0mq#$u0mr#ua0ms#u,0mt$LG0mu$#B0mv$H#0mw$'o0mx#RN0my#RN0mz$Q00m{$C:0m|$5T0m}#PT0m~$'o0n#&Hj0n$&Hj0n%#K}
0n&#_*0n'#9b0n(#0T0n)#Bo0n*#0T0n+(%(0n,*O(0n-&;(0n.(%(0n/'a(0n0'$\0n1)S50n2(;w0n3(.50n4(.50n5'[O0n6';O0n7'Vw0n9'D\0n:'6w
0n;&e50n=&e50n>&e50nA#$e0nB$mG0nF')50nH'$\0u_'a)0vI#$,0vJ#%90vK#nf0vL#v-0vM#5-0vN$LO0vO#R_0vP#RN0vQ$:-0vR%Z\0vS$'o0vT#PT
0vU#0T0vV#0T0vW#Bp0vX$P|0vY(;w0vZ'a(0v['a(0v\%{\0v^)S50vb'6w0ve#$\0vf#%90vg#nf0vh#v-0vi$LO0vj#W'0vk$UT0vl$.Q0vm$5T0vn$'o
0vo$C:0vp%Z\0vq#_:0vr#PT0vs#K}0vt#0T0vu$P|0vv$>b0vw'a(0vx'a)0vy'a(0v{%{\0v|)Wj0v})S50v~)S50w)'6w0w+$5T0w,#RN0w-#Vs0w.$,W
0w/$1(0w0(o=0w1$'o0w3$C:0w4%Lw0w5#5-0w6&Hj0w7&Hj0w8#_:0w9#PT0w:#0T0w;#0T0w<$UT0w=$#B0w?)Wj0w@'a)0wA'a(0wB'a(0wC)@w0wD'$\
0wE'Vw0wF'Vw0wG'D\0wH'6w0wI'-j0wJ'I50wK';O0wN&-B0wO#$<0wP$\h0wQ)@w0wR'$\0wS';O0wT'-j0wU&e50wZ%#j0w[#e80wb&-B0wd&-B0we&-B
0wg%Z\0wh#W/0wi$'o0wj#$m0wk#0T0wl$P|0wm)Wj0wn&;(0wo'a(0wp'a(0wq'a(0wr'$\0ws'D\0wt'Mj0wy$&Q0wz$LO0w{#Ro0w|$C:0w}$#B0w~#PT
0x##$m0x$'j50x%#_:0x&#K}0x'#0T0x($:=0x)$M$0x*)Wj0x+(;w0x,(;w0x-')50x.%rO0x/'a(0x0'a(0x1'a)0x2&e50x3'Mj0x4'@(0x7#jA0x8#$,
0x:$C:0x;#5-0x<'j50x='j50x>&Hj0x?#9b0x@$UT0xA$#B0xB%rO0xC)Wj0xD'a(0xE'a)0xF'a)0xG&e50xH*O(0xI*%w0xK%rO0xL'Mj0xM'D\0xN'D\
0xO$r(0xZ$U,0x[$.Q0x\$'o0x^#5-0x_'Mj0x`)Wj0xa)Wj0xb#%b0xc#v-0xd#_*0xe#Bo0xf$P|0xg$P|0xh)EO0xi)EO0xj'D\0xk'D\0xn$UT0xo%rO
0xp)EO0xq%{\0xr)S50xs#$@0xt#v-0xu$LO0xv#RV0xw$C:0xx$'N0xy#_:0xz#0T0x{#K}0x|#0T0x}#0T0x~$Q00y#$#B0y$$>b0y%(N50y&)EO0y''$\
0y('6w0y)(2j0y*(2j0y,$U,0y-)Wj0y.#$80y/$LO0y0#RV0y2$C:0y3#PT0y4#5-0y5&Hj0y6#0T0y7#0T0y8#>;0y9#0T0y:'e\0y;)<B0y<')50y='$\
0y>'D\0y?';O0yB';O0yD'6w0yE$UT0yM$5e0yN$NQ0yO$NQ0yP&|(0yQ%Cj0yU$C:0yV%Cj0yW#_;0yX#R_0yY#0T0yZ()\0y[()\0y\'|O0y^'|O0y_(%(
0y`(2j0ya'|O0yb)EO0yc')50yf#(u0yh#(u0yk%mw0yl%mw0ym&-B0yo&-B0yp%6(0yq%6(0yr*O(0yt%my0yu#$u0yv#v-0yw#RV0yx$Q00yy$K*0yz$&r
0y{$O_0y|$LO0y}#_:0y~#0T0z##9b0z$(%(0z%()\0z&%mw0z''|O0z('|O0z)*AB0z*(%(0z+'-j0z,'-j0z-&e50z.&Hj0z/&Hj0z0&Hj0z6$Q00z7$UT
0z8*Ew0z9&-B0z:*Ew0z;*O(0z<%mw0z?#K|0z@'-j0zA'-j0zB&D50zC'|O0zD(;w0zE)Wj0zF)J(0zG#V20zH#V*0zI)J(0zJ)J(0zK$qS0zL*%w0zM*<j
0zN*<j0zO'j50zP&Hj0zQ#+|0zU&rw0zX'I50zY'[O0z\&-B0z^#(u0z_*<j0za*<j0zb)\B0zc*<j0zd&-B0zf'Vw0zk#_:0zl$C:0zm$:-0zn#0T0zt&Hj
0zu&Hj0zv)S50zw)Wj0zx)Wj0zy()\0zz()\0z{()\0z|$mG0z}&;(0{$#*c0{%)J(0{&'$\0{''$\0{('$\0{)'$\0{*(E(0{+(E(0{,%rO0{.#S30{/$LO
0{0#0T0{1%Ze0{2%Ze0{3*O(0{4%rO0{5#'W0{6#'W0{7$5e0{8$5e0{9&Hj0{:&Hj0{;)S50{<)S50{=(;w0{>(;w0{?)S50{@)S50{A(;w0{B(;w0{C'|O
0{E#*c0{F*O(0{H%Cj0{I&`\0{J&`\0{L%Ze0{M%Ze0{N%Ze0{O(I\0{P'$\0{Q'$\0{R'$\0{T#*c0{V'$\0{W&-B0{X$mG0{Y'e\0{Z*Ew0{[*O(0{\*O(
0{^*O(0{a%V(0{g%V(0{i$'o0{j#_*0{k#9b0{l'-j0{m(7B0{n(7B0{o'a(0{p)S50{q')50{r')50{s'D\0{u')50{v#+W0{w#+|0{y#$y0{z#v-0{{$H#
0{|$Q00{}$C:0{~#5-0|##0T0|$(;w0|%(;w0|&'a(0|''j50|('j50|)(;w0|*(;w0|+')50|-&;(0|.'@(0|2'-j0|3#cp0|4#cp0|5'[O0|6)xj0|8##p
0|9#kF0|:$LO0|;$Q00|<$C:0|=#PT0|>&Hj0|?#K}0|@$#B0|A'a)0|B'-j0|C'j50|D(7B0|E*AB0|F)S50|G'D\0|H&-B0|I#jA0|J'j50|K'a)0|L';O
0|N'6w0|O&e50|P&e50|Q&e50|R&e50|U'I51'L$LG1'M$C:1'N#PT1'O$'o1'Q#$e1'R#zr1'S$H#1'T#$<1'X$C:1'Y&;(1'Z#&V1'[#*{1'\#0T1'^#0T
1'_#Bo1'`$UT1'a#v-1'b$:-1'c$C:1'd$C:1'e$C:1'f$P|1'g$P|1'h#_:1'i'|O1'j(2j1'k)Wj1'l)Wj1'm'a(1'n'[O1'o'Mj1'q')51'r'D\1's'D\
1'w%iB1'x%iB1'y%iB1'z&;(1'{&Hj1'|&Hj1'}#Vs1'~#nM1(##%b1($$LO1(%#$$1(&#R>1('$U,1((#PT1()$C:1(*$C:1(+$5T1(,$'o1(-#5-1(.#0T
1(/#0T1(0#Bo1(1#0T1(2$U,1(3'|O1(4(.51(5'ww1(6'ww1(7*AB1(8)Wj1(9'@(1(:'[O1(;';O1(<'6w1(=')51(>(o=1(?$Q01(@$Q01(A#R>1(B#e@
1(C#e@1(D#e@1(E)Wj1(F$#B1(G#%b1(H$LO1(I$LO1(J$5T1(K$5T1(L$.Q1(M(s91(N$5T1(O#PT1(P$'o1(Q#5-1(S$5T1(T$:-1(U#5-1(V&Hj1(W&Hj
1(X#0T1(Y#>;1(Z#0T1([#0T1(\#e81(^(2j1(_(2j1(`)J(1(a)aw1(b'|O1(c(%(1(d)Wj1(e'$\1(f'$\1(g'$\1(h'$\1(i*AB1(j*AB1(k'D\1(l'D\
1(m'6w1(n'[O1(o';O1(p'[O1(q'[O1(r'6w1(s'6w1(t&-B1(u$\h1(v%Lw1(w#e@1(x)\B1(y)\B1(z(.51({(.51(|'$\1(}';O1(~'D\1)#$mG1)&&-B
1)))Wj1)*&e51)+&e51),&e51)-&1w1)6&-B1)=#0T1)C'a(1)D'$\1)G'[O1)I%#j16'%`-16(%`-16))Wj16*)Wj16+#O`16,%Z\16-$C:16.$UT16/#%b
160#%b161#jj162#tC163#Wh164#\@165#R>166#PT167#5-168#0T169#_:16:#_:16;$N116<*O(16=([w16>)S516?*AB16@)Wj16A'-j16B'-j16D'D\
16E'D\16F'D\16H()\16I()\16L)S516M)Wj16N%{\16O%`-16P%ZT16Q#jQ16R$,W16S#Vs16T$5T16U$*516W$C:16X$M$16Y#5-16Z&Hj16[#jU16\#zb
16^#_:16_#%916`#%916a*O(16b*AB16c$UT16d#0T16e#0T16f#9b16g$UT16h$>b16i$M\16j$#B16k(N516l'a(16m'a(16n'a(16o'$\16p)aw16q(.5
16r(.516s)Wj16t%rO16u'6w16v(2j16w(2j16x(2j16y(2j16}'[O16~'D\17#'D\17%'|O17&*O(17'*O(17(%mw17*'a(17+'a(17,'a(174'[O175*AB
176'j5177'j5178'j5179'j517:'j517<#$$17=#jn17>#tG17?$#B17@$LO17A$#B17B$H%17C$LQ17D#W/17E#\@17F#OW17G$*M17H#5-17I*O(17J#0T
17K#>;17L&Hj17M#_:17N#zc17O$4`17P$Mu17Q$>b17S'|O17T*O(17U(N517V'a(17W'a(17X'a(17Y'$\17Z(.517[(.517\)7j17^)Wj17_)S517`(7B
17a)Wj17b(;w17c'@(17e'D\17f'D\17g';O17h';O17k%V(17l$C:17m$C:17n$Go17o'[O17u'I517z'j517{'j517|'j517}#%Q17~#0T18##0T18$#9c
18%'j518&'j518'#zb18(#9b18)(;w18*(7B18+(7B18,'a(18-'a(18.'a(18/'Mj180'Mj181'Mj182'Mj183'$\189&-B18B'-j18G'j518H'j518I#%Q
18K'j518L'j518M#zb18Q#Vs18R#R.18S$UT18T&Hj18V$>b18W'a(18X'a(18Y$UT18Z)Wj18[%{\18\)Wj18^)S518_$Q018a*AB18c'D\18e';O18f';O
18t#'#18u#+/18v%`-18w%db18x%db18y%`=18{%`=18|%`=18}%`=18~%iB19#%iB19$%iB19%%iB19'*/(19))J(19*'|O19+(E(19-(E(19.(E(19/'D\
190'D\193'6w194%db195%db196%db197%db198%`=199%db19:%db19;%`=19>#+/19H%db19I#++19J#++19K#++19L#_;19O&$519P&$519Q&$519T(Rj
19Y#9b19Z#_:19`(f(19a(f(19b(f(19c&|(19d&|(19e(f(19f$C:19g%`-19h%mw19j%mw19k%mw19l&;(19m&;(19n%db19o%db19p&;(19q#zb19v(f(
19w)aw19x)aw19y(f(19z(I\19{(f(19|)J(19})EO19~(f(1:#)351:$'ww1:%'sB1:&(f(1:'(f(1:((%(1:)(I\1:*(%(1:+)EO1:,'D\1:-'D\1:.'D\
1:/$_r1:1'@(1:2'Mj1:5*/(1:6*/(1:7(f(1:8#,01:9%6(1:;%db1:<%db1:A%iB1:B%iB1:C%iB1:D%iB1:E(I\1:F(I\1:G)351:H%`-1:I%db1:J(I\
1:S')51:T')51:U')51:V')51:W')51:X#RN1:[%rO1:_%rO1:a%rO1:d%,w1:e%,w1:f%Z\1:g)J(1:h(Rj1:i(Rj1:j(aO1:k(%(1:l([w1:m)\B1:o)7j
1:t(WB1:u(I\1:v(I\1:w(%(1:x([w1:y(@O1:z([w1:{'D\1:|'Mj1:}'@(1:~#0T1;#'D\1;&)J(1;'%6(1;('e\1;)'e\1;*&e51;+&e51;,&e51;-'$\
1;0'e\1;2(f(1;3(f(1;4(f(1;5(f(1;6$d:1;7&VO1;8&VO1;9&VO1;:&VO1;;&VO1;<&VO1;=&VO1;>&VO1;?&$51;@&$51;A&$51;B&$51;I'a(1;J'a(
1;K'a(1;L'a(1;M'a(1;N'a(1;O'a(1;P'a(1;Q'a(1;R'a(1;S'a(1;T'a(1;^&|(1;_&|(1;`&|(1;a([w1;b([w1;c([w1;e%rO1;h%my1;i%my1;j%my
1;k%my1;l)N_1;m)N_1;n%1O1;o(7B1;p(7B1;q(7B1;r(WB1;s(7B1;u&D51;v([w1;|)t51<*&VO1<+&VO1<,&VO1<-&VO1<.&VO1</&VO1<0&VO1<1&VO
1<;%?51<<*3\1<=*/(1<>%#j1<@*/(1<A*3\1<B(WB1<E'$\1<F'e\1<J'j51<K'j51<L'j51<M'j51<N'j51<O'j51<P'j51<Q'j51<R'j51<S'j51<T'j5
1<U'j51<V'j51<W'j51<X#zb1<Y#zb1<Z#zb1<[&VO1<\&VO1<^&VO1<_&VO1<h&`\1<i&e51<j&`\1<l&|(1<m&|(1<n)\B1<o)\B1<p&|(1<q&|(1<r&|(
1<s&|(1<t&`\1<u&`\1<v&`\1<w&`\1<x&`\1<y&`\1<z&`\1<{&`\1<|&`\1<}&`\1<~(7B1=#(7B1=&(7B1='$P|1=(*/21=))J(1=+%Ze1=,%Ze1=-%Ze
1=.%`-1=/%Ze1=0%Ze1=1%Ze1=2%`51=3%`51=4%`51=5%`51=6%`51=7)Wj1=8)Wj1=:)Wj1=;)Wj1=<)Wj1=>${51=?${51=@${51=A${51=E%6(1=G%6(
1=H([w1=I([w1=J&|(1=K%1O1=L(Rj1=M(.51=N(Rj1=O(Rj1=P(Rj1=R(Rj1=S(Rj1=T)N\1=U)N\1=V)N\1=W)N\1=X)N\1=Y)N\1=Z(WB1=[#PT1=\([w
1=^([w1=_([w1?#(|w1?()*(1?*)*(1?+).\1?,).\1?Q)*(1?k%(B1@~%V(1AP)*(1AQ)*(1AR)*(1AS)*(1AT)*(1AU)*(1AV)*(1AW)*(1AX)*(1At&e5
1Ax'$\1Ay')51Az')51A{&e51A}')51A~&`\1B#'$\1B$')51B%')51B&&e51B(')51B)&`\1B*'$\1B+')51B,')51B-&e51B/')51B0&`\1B6')51B8')5
1B9')51B:'$\1B;'$\1B<')51B='$\1B@*Ew1BA*Ew1BD*Ew1BF*Ew1BH*Ew1BJ*Ew1BK*Ew1BL*Ew1BM*Ew1B^*Ew1Bj*Ew1C-*Ew1CB*Ew1CC*Ew1CH*Ew
1CI*Ew1CJ*Ew1CK*Ew1CL*Ew1CM*Ew1CN*Ew1CO*Ew1CP*Ew1CR*Ew1CS*Ew1CT*Ew1CU)aw1CV)aw1CW)aw1CX)aw1CY)aw1CZ)aw1C[)aw1C\)aw1Cb'Mj
1Cc*Ew1K7${51KH')51KI')51KK')51KM&`\1K`')51Ka')51Kc')51Ke&`\1Kw')51Kx')51Kz')51K|&`\1L6&-B1L7'$\1L8&-B1L9&-B1L:&;(1L<')5
1LC)aw1LL${51LM${51LN${51LO${51LP${51LQ${51LR${51LS${51LT${51LU${51LV${51LW${51LX${51LY${51LZ${51L[${51L\${51L^${51L_${5
1L`${51La${51Lb${51Lc${51Ld${51Le${51Lf${51Lg${51Lh${51Li${51Lj${51Lk${51Ll${51Lm${51Ln${51Lo${51Lp${51Lq${51Lr${51Ls${5
1Lt${51Lu${51Lv${51Lw${51Lx${51Ly${51Lz${51L{${51L|${51L}${51L~${51M#${51M$${51M%${51M&${51M'${51M(${51M)${51M*${51M+${5
1M,${51M-${51M.${51M/${51M0${51M1${51M2${51M3${51M4${51M5${51M6${51M7${51M8${51M9${51M:${51M;${51M<${51M=${51M>${51M?${5
1M@${51MA${51MB${51MC${51MD${51ME${51MF${51MG${51MH${51MI${51MJ${51MK${51ML${51MM${51MN${51MO${51MP${51MQ${51MR${51MS${5
1MT${51MU${51MV${51MW${51MX${51MY${51MZ${51M[${51M\${51M^${51M_${51M`${51Ma${51Me${51Mf${51Mg'RB1Mh'RB1Mi'[O1Mj#dt1Mk&-B
1Ml#d|1Mm%:\1Mn';O1Mo&-B1Mp'RB1Mq')51Mr%1O1Ms&-B1Mt&-B1Mu)7j1Mv'[O1Mw'[O1Mx')51My*Ew1M{*O(1M|')51M~$mH1N#&-B1N$'RB1N%$r(
1N&&-B1N'&e51N(&e51N)&e51N*&e51N,')51N-&-B1N2&-B1N3')51N4&-B1N5%1O1N6'RB1N7&-B1N8&e51N9&e51N:&e51N=%,w1N?&-B1N@'[O1NA*Ew
1NB&-B1NC&-B1ND&e51NF&-B1NH')51NI'|O1NK$mG1NL*Ew1NM'6w1NP*Ew1NU*Ew1NV)aw1NY&D51N^$r(1N_#eX1Nc*<j1Nd'a)1Nf$mW1Nh*Ew1Ni&-B
1Nm&-B1No')51Np&ij1Nr*<j1Nv&e51Nw&-B1Nx'$\1Nz'[O1N{'6w1N|')51N}*3\1N~%Z\1O#'D\1O$'a(1O%'6w1O&*3\1O)')51O*')51O,')51O/(WB
1O0'nj1O1*Ew1O2'nj1O3*<j1O9)Wj1O:)aw1O<$mO1O>')51O?')51OA*Ew1OB')51OC#0U1OD&-B1OG%mw1OI)aw1OJ&-B1OK&-B1OL#e@1OM&-B1ON#e8
1OP')51OQ')51OS&-B1OT*AB1OU*JO1OV*JO1OW*JO1OX*Ew1OY%`=1OZ'@(1O[*JO1O^*JO1O_&-B1Oa$Q01Oc$Q01Oe)J(1Og*JO1Oj*JO1Om')51Ou')5
1Oy')51O{)aw1P#)aw1P$)aw1P%)aw1P&$Q01P'(o=1P((2j1P)$Q01P*')51P+'RB1P,#dl1P.'|O1P2')51P3*3\1P4')51P6')51P8')51P9*JO1P:')5
1P;)J(1P<')51P>&[(1P?&$51P@&|(1PA*851PD)<B1PE&e51PF&e51PG&e51PH%iB1PQ).\1PX'nj1PY'nj1PZ'nj1P['nj1P\'nj1P^'nj1P_'nj1P`'nj
1Pa'nj1Pb'nj1Pc'nj1Pd'nj1Pe'nj1Pf'nj1Pg'nj1Ph'nj1Pi'nj1Pj'nj1Pk'nj1Pl'nj1Pm'nj1Pn'nj1Po'nj1Pp'nj1Pq'nj1Pr'nj1Ps'nj1Pt'nj
1Pu'nj1Pv'nj1Pw'nj1Px'nj1Py'nj1Pz'nj1P{'nj1P|'nj1P}'nj1P~'nj1Q#'nj1Q$'nj1Q%'nj1Q&'nj1Q''nj1Q('nj1Q)'nj1Q*'nj1Q+'nj1Q,'nj
1Q-'nj1Q.'nj1Q/'nj1Q0'nj1Q1'nj1Q2'nj1Q3'nj1Q4'nj1Q5'nj1Q6'nj1Q7'nj1Q8'nj1Q9'nj1Q:'nj1Q;'nj1Q<'nj1Q='nj1Q>'nj1Q?'nj1Q@'nj
1QA'nj1QB'nj1QC'nj1QD'nj1QE'nj1QF'nj1QG'nj1QH'nj1QI'nj1QJ'nj1QK'nj1QL'nj1QM'nj1QN'nj1QO'nj1QP'nj1QQ'nj1QR'nj1QS'nj1QT'nj
1QU'nj1QV'nj1QW'nj1QX'nj1QY'nj1QZ'nj1Q['nj1Q\'nj1Q^'nj1Q_'nj1Q`'nj1Qa'nj1Qb'nj1Qc'nj1Qd'nj1Qe'nj1Qf'nj1Qg'nj1Qh'nj1Qi'nj
1Qj'nj1Qk'nj1Ql'nj1Qm'nj1Qn'nj1Qo'nj1Qp'nj1Qq'nj1Qr'nj1Qs'nj1Qt'nj1Qu'nj1Qv'nj1Qw'nj1Qx'nj1Qy'nj1Qz'nj1Q{'nj1Q|'nj1Q}'nj
1Q~'nj1R#'nj1R$'nj1R%'nj1R&'nj1R''nj1R('nj1R)'nj1R*'nj1R+'nj1R,'nj1R-'nj1R.'nj1R/'nj1R0'nj1R1'nj1R2'nj1R3'nj1R4'nj1R5'nj
1R6'nj1R7'nj1R8'nj1R9'nj1R:'nj1R;'nj1R<'nj1R='nj1R>'nj1R?'nj1R@'nj1RA'nj1RB'nj1RC'nj1RD'nj1RE'nj1RF'nj1RG'nj1RH'nj1RI'nj
1RJ'nj1RK'nj1RL'nj1RM'nj1RN'nj1RO'nj1RP'nj1RQ'nj1RR'nj1RS'nj1RT'nj1RU'nj1RV'nj1RW'nj1RX'nj1RY'nj1RZ'nj1R['nj1R\'nj1R^'nj
1R_'nj1R`'nj1Ra'nj1Rb'nj1Rc'nj1Rd'nj1Re'nj1Rf'nj1Rg'nj1Rh'nj1Ri'nj1Rj'nj1Rk'nj1Rl'nj1Rm'nj1Rn'nj1Ro'nj1Rp'nj1Rq'nj1Rr'nj
1Rs'nj1Rt'nj1Ru'nj1Rv'nj1Rw'nj1Rx'nj1Ry'nj1Rz'nj1R{'nj1R|'nj1R}'nj1R~'nj1S#'nj1S$'nj1S%'nj1S&'nj1S''nj1S('nj1S)'nj1S*'nj
1S+'nj1S,'nj1S-'nj1S.'nj1S/'nj1S0'nj1S1'nj1S2'nj1S3'nj1S4)*(1S5'nj1S6'nj1S7'nj1S8'nj1S9'nj1S:'nj1S;'nj1S<'nj1S='nj1S>'nj
1S?'nj1S@'nj1SA'nj1SB'nj1SC'nj1SD'nj1SE'nj1SF'nj1SG'nj1SH'nj1SI'nj1SJ'nj1SK'nj1SL'nj1SM'nj1SN'nj1SO'nj1SP'nj1SQ'nj1SR'nj
1SS'nj1ST'nj1SU'nj1SV'nj1SW'nj1SX'nj1SY'nj1SZ'nj1S['nj1S\'nj1S^'nj1S_'nj1S`'nj1Sa'nj1Sb'nj1Sc'nj1Sd'nj1Se'nj1Sf'nj1Sg'nj
1Sh'nj1Si'nj1Sj'nj1Sk'nj1Sl'nj1Sm'nj1Sn'nj1T0'nj1T1'nj1T2%my1T3$5e1T4()\1T5(.51T6(.51T7(;w1T8(2j1T9(2j1T:&e51T;%`-1T>&e5
1TD%(B1TE%(B1Vh'-j1X+()\1X,()\1XK&Hj1XN'-j1XO'Mj1XP$mW1XQ##x1XS'a(1XT'D\1XV$mO1XW$mO1XX&-B1XY&-B1XZ&-B1X[&-B1X\&-B1X^*<j
1X_*<j1X`*<j1Xa*<j1Xb*<j1Xc*<j1Xd*<j1Xe*<j1Xf$l{1Xg%1O1Xh%1O1Xi%1O1Xj%1O1Xk%1O1Xl%1O1Xm'D\1Xn'RB1Xo'RB1Xp'RB1Xq'[O1Xr'D\
1Xs'Vw1Xt&VO1Xu&e51Xv$d*1Xw(s91Xx*AB1Xy#Vs1Xz*Ew1X{'[O1X|'6w1Y#$5e1Y'%1O1Y(%1O1Y*&wO1Y+%,w1Y,%,w1Y-'$\1Y.&e51Y/#e@1Y0&-B
1Y1')51Y4#0T1Y5'[O1Y6*Ew1Y:)S51Y;*Ew1Y<%,w1Y=%,w1Z.*O(1Z0$Q01Z5')51ZU'@(1ZW'[O1ZY)7j1[2)%O1[3'nj1[4)%O1[6&(j1[7*O(1[8*O(
1[9)S51[:*AB1[;(2j1[<(2j1[=(|w1[?'D\1^Y'Mj1^Z%my1^^')51^_'$\1^`*JO1^a*JO1^l'Mj1_.%(B1`(%(B1`)%(B1aX%mw1m;${51m<${51m=${5
1m>${51m?${51m@${51mA${51mB${51mC${520v')520|#v-21#'[O217%`=218%:\21>%:\21E%:\21F%:\21G%:\21H%:\21I%:\21J%:\21L%:\21M%:\
21N%:\21O%:\21Q%:\21S%:\21p'6w22J*O(22W*O(22X*O(22n'$\27#%(B27$%(B27%%(B27&%(B27'&-B27l%`=27m%`=27n%`=27s&-B27t&-B27u&-B
27v'$\27w')527x'RB27}*AB28#'D\28%'nj28)(WB28*%:\28,'6w28-'Mj28/'nj281#&/282#ey284&-B286&e5287')5288'[O28:'$\28;&ij28<&ij
28='nj28B'nj28C'nj28D'nj28E'nj28F'nj28G'nj28H'nj28I'nj2:A#\P2:B$5D2:C#%b2:D#%b2:E#\P2:F%Z\2:G$5D2:H$P|2:I$P|2:J(%(2:K'|O
2:L)Wj2:M()\2:N()\2:O*%w2:P)EO2:Q'a(2:R'a(2:S'a(2:T*AB2:U'Mj2:V'I52:W&e52:X'a(2:Y'a(2:Z'a(2:['$\2:\'$\2:^')52:_'[O2:`';O
2:a'6w2:b'D\2:d$UT2:e$UT2:f)Wj2:g)Wj2:h)Wj2:i*%w2:j*%w2:k*%w2:l)<B2:m%rO2:n**O2:o'|O2:p(I\2:q(%(2:r(N52:s'|O2:t(I\2:u()\
2:v()\2:w()\2:x()\2:y(E(2:z(E(2:{(E(2:|(E(2:}#%r2:~#%r2;##%r2;$#%r2;%#0T2;&#Bo2;'#Bo2;(#0T2;)$P|2;*$P|2;+$'_2;,$9y2;-$9y
2;.#k62;/#tC2;0#W'2;1#k62;2#tC2;3#W'2;4#9c2;5#9c2;6#$\2;7#RN2;8#Vs2;9#e(2;:#j12;;$'_2;<#N*2;=#9b2;>$H#2;?$982;@#_:2;A#>;
2;B#K|2;C#$<2;D#$<2;E'[O2;F'[O2;G#0T2;H#0T2;I#0T2;J#0T2;K&Hj2;L&Hj2;M&Hj2;N%Lw2;O#kF2;P#tS2;Q#\P2;R#W'2;S#kF2;T#tS2;U#\P
2;V#W'2;W#W'2;X#W'2;Y$UT2;Z$UT2;[$'o2;\$5T2;^)@w2;_)@w2;`)@w2;a)@w2;b)@w2;c&VO2;d&VO2;e&VO2;f&VO2;g&VO2;h&VO2;i&VO2;j&VO
2;k&VO2;l'Mj2;m'6w2;n'Vw2;p'Mj2;q'Vw2;t'6w2;u'D\2;v*%w2;w'@(2;x'@(2;y'@(2;z'6w2;|'[O2;}'Vw2;~'Vw2<#'6w2<$'6w2<%'D\2<&'D\
2<''D\2<($'_2<)$'_2<*$5D2<+$5D2<,$LO2<-$LQ2<.$#B2</$5D2<0$5D2<1$5D2<2#P,2<3$5D2<4#9c2<5#9c2<6%{\2<7*AB2<8*AB2<9*%w2<:)Wj
2<;)Wj2<<%{\2<=$UU2<>(sb2<?)S52<@*%w2<A*%w2<B*%w2<C(@O2<D)EO2<E(%(2<F'ww2<G(I\2<H()\2<I()\2<J()\2<K()\2<L(%(2<M)fO2<N)aw
2<O)aw2<P)fO2<Q'a(2<R'a(2<S'a(2<T'a(2<U'a(2<V'a(2<W'a)2<X'a)2<Y'a)2<Z'a(2<['a(2<\'a(2<^'a(2<_'a(2<`'$\2<a'$\2<b'$\2<c')5
2<d')52<e')52<i&ij2<l%:\2<m)7j2<n&6O2<p%,w2<r*AB2<s$Q02<t#e82<u';O2<v'$\2<w'D\2<x'a(2<y#_B2<z#v52<{$_t2<|*AB2<}$r(2=**O(
2=.&VO2=/&VO2=0&VO2=1&VO2=2'$\2=3&VO2=4&VO2=5&VO2=6'$\2=7&VO2=8&VO2=9&VO2=:&VO2=;&VO2=<'$\2==&VO2=>&VO2=?&VO2=C#e@2=D%:\
2=E'RB2=F)\B2=G&-B2=H'[O2=I&-B2=J')52=K')52=L')52=M')52=N')52=P%:\2=Q'$\2=R')52=S*Ew2=U*JO2=V*JO2=W*JO2=X'$\2=Y*Ew2=Z&-B
2=[&-B2=\$mW2=`*<j2=b)aw2=c*Ew2=d*Ew2=h')52=i')52=n)Wj2=o)Wj2=p*AB2=q%:\2=r%:\2=s%:\2=t#GG2=u#v-2=v&;(2=w)S52=x%{\2=y)Wj
2=z%{\2={(;w2=|(.52=}(%(2=~'|O2>#'ww2>$'D\2>%'D\2>&'D\2>''D\2>(#nv2>)#0T2>*';O2>+';O2>,';O2>-';O2>.'6w2>/'6w2>0%:\2>1$Q0
2>3#GG2>4%:\2>5%:\2>6%:\2>7%:\2>8$LQ2>:'Mj2>;$q|2>='[O2>>'[O2>?'$\2>@'$\2>A'$\2>B'$\2>C'$\2>D'$\2>E'$\2>K')52>L'$\2>M'$\
2>N'$\2>O'[O2>Q*Ew2>S')52>T*Ew2>U*Ew2>V*Ew2>W'|O2>t'$\2>u'$\2>v'$\2>w'$\2>x'$\2>y'$\2>z'a(2>{*<j2?$'a(2?+$_t2?,*<j2?-*AB
2?.'$\2?/'$\2?0'$\2?1'$\2?2'$\2?@'nj2?A'nj2?B'nj2?C'nj2?D'nj2?E'nj2?F'nj2?G'nj2?H'nj2?I'nj2?J'nj2?K'nj2?L'nj2?M'nj2?N'nj
2?O'nj2?P'nj2?Q'nj2?R'nj2?S'nj2?T'nj2?U'nj2?V'nj2?W'nj2?X'nj2?Y'nj2?Z'nj2?['nj2?\'nj2?^'nj2?_'nj2?`'nj2?a'nj2?b'nj2?c'nj
2?d'nj2?e'nj2?f'nj2?h)fO2C9')52dG$mW2dH'[O2dI%6(2dJ*JO2dK*JO2dL*JO2dO#_:2dP'$\2dQ')52dR')52dS';O2dT'RB2dV'6w2dW&-B2dY(xB
2d[%1O2e_'$\2e`')52ea(aO2eb&-B2ec%(B2ed%(B2ee%(B2eg$LQ2eh$LQ2ei$LG2ej$LI2em$mO2en'RB2eo&-B2ep'RB2eq$mO2er#v-2es#0,2et)%O
2eu)%O2ev'nj2ew%6(2ex'[O2ey${52ez*JO2e~${52f#%6(2f$&-B2f%'e\2f&'e\2f'*Ew2f(&|(2f*'nj2g'(f(2g((f(2g+%rO2g2&-B2g3*Ew2g7&-B
2g9&-B2g;*Ew2g<*Ew2g=*Ew2g>&-B2g?&-B2gT${52gU${52gV${52gW${52gX${52gY${52gZ${52g[${52g\${52s;&D52s@*Ew2sA&-B2sB)Wl2sE%:\
2{,*Ew2{/*<j2{1&ij2{2&-B2{3&1w2{4&-B2{5&-B2{6&-B2{7%,w2{9&-B2{<*Ew2{=*Ew2{>*3\2{?)7j2{@*/(2{A$v\2{B%QO2{C'D\2{D$v\2{E*Ew
2{e*Ew2{f*Ew2{l&-B2}E%(B3#F%w(3.s${5368$_t369*JO36:%:\36;&-B36<%:\36=$LQ36>$LQ36?$LQ36B$LQ36C(xB36D$_r36E&-B36F&ij36G&ij
36H&ij36I#eX36J'[O36K(|w36L(|w36M#0T36N'[O36T*JO36U*JO36V${536W${536X${536Y${536Z${536[${536\${536^&-B36_%:\36`%:\36a*/(
36c)aw36d%:\37#%`-37$%`-37%%Z,37&%db37'%db37(%db37)%`=37,%:\37-%:\37.%:\37/%:\370%:\371%:\372%#j373##t374#RV375#RN376#C#
377#GG378%6037;$_r37<$1(37=#_:37>#0T37?#0U37@#5.37A#0T37B$#B37C(I\37D(I\37E(sb37F()\37G()\37H(.537I(.537J)J(37K)J(37L(2j
37M(I\37N(I\37O)7j37P)*(37Q)*(37R)*(37S*3\37T*3\37U)7j37V'I537Z'I537['I537\%:\37^%:\37_%:\37`%:\37a%:\37b%:\37p%:\37q#GG
37r';O37s'6w37t%:\37u%:\37w*8537x*8537y*8537z*8537{*8537|%:\37}%:\37~%:\38#%:\38$%:\38%%:\38&%:\38'%:\38(%:\38)*/(38**/(
38+*/(38,*/(38-*/(38.)7j382)7j383)aw384)aw385)7j386)7j387)7j388')5389')538:')538;')538<')538=')538>*8538?%#j38@*8538A%#j
38B*3\38C*3\38D*3\38E%:\38I%,w38J%,w38U#+|38V'e\38Y%#j38Z)J(38^'RB38_'6w38`'RB38a%:\38f'$\38g')538h&-B39T'nj39U)*(39V)*(
39W)*(39X)*(39Y)*(39Z)*(39[)*(39\)*(39^)*(39_)*(39`)*(39a)*(39f$P|39g%:\39r'[O3:z${53;#(sb3;)&-B3;^&D53<W%(B3<`$q|3<a&;(
3<b%1O3<c%1O3<d*AB3<k&-B3<l&-B3<m&-B3<n'$\3<o'a(3<v&-B3<w'$\3<x')53<y*Ew3<z&ij3<{&ij3<|&ij3<}&ij3<~)*(3=$'6w3=%*Ew3=&*Ew
3='*Ew3=(*Ew3=)*Ew3=**Ew3=+$Q03=,*AB3=-'[O3=.$LO3=/$LO3=0*AB3=1*AB3=2*AB3=3*AB3=4&-B3=5(o=3=6'nj3=7)aw3=8)\B3=9)\B3=:)\B
3=;)\B3=<&-B3==&-B3=>&-B3=?&-B3=F'-j3=M&e53=O'[O3=P'RB3=Q')53=X#0T3=Y%(B3=Z#9t3=[)fO3=\*3\3=^&?\3=k*Ew3=u')53>#'a(3>+'nj
3>5'D\3>6'[O3>8'a(3_(${53_)${53_*${53_+${53_,${53_-${53_.${53_/${53_0${53_1${53_2${53_3${53_4${53_5${53_6${53_7${53_8${5
3_9${53_:${53_;${53_<${53_=${53_>${53_?${53_@${53_A${53_B${53_C${53_D${53_E${53_F${53_G${53_H${53_I${53_J${53_K${53_L${5
3_M${53_N${53_O${53_P${53_Q${53_R${53_v${53hX${53hY${53hZ${53h[${53h\${53h^${53h_${53h`${53ha${53hb${53hc${53hd${53l.)\B
3l1)\B3l2)\B3l8&VO3l9&VO3l:&VO3l;&VO3l<&VO3l=&VO3l>&VO3l?&VO3lI#N{3lJ#oB3lK)@w3lL)@w3lM)@w3lN&6O3lO%:\3lP*/(3lQ$mW3lS*AB
3lV'[O3lW$r(3lX'RB3lY'RB3lZ$dJ3l[&ij3l\*3\3l^*<j3l}'$\3l~')53m#&-B3m$*JO3m%*JO3m&*JO3m'*JO3m(*JO3m)*JO3m**JO3m4*Ew3m6'Vw
3m7';O3m8#VZ3m9#0,3m;&-B3m<)%O3m=(|w3m>#RN3m?#0U3m@'RB3mA#0U3mB')53mC#0U3mD'RB3mE')53mF#0U3mI$mG3mJ$LO3mN%,w3mO%,w3mP%,w
3mQ%,w3m\'6w3m^'6w3m_'@(3m`'Mj3ma'6w3mb'6w3mc'6w3md'[O3me'[O3mf'D\3mg'6w3mh'6w3mi'Vw3mj'Vw3mk';O3mn#$\3mo#$,3mp#$,3mq#$m
3mr#$m3ms#$\3mt$LO3mu$#B3mv#tW3mw#\@3mx#v-3my#VR3mz#V*3m{#Qj3m|#V{3m}#\@3m~#N{3n##Nk3n$#5.3n%#5.3n&#5-3n'$>b3n($C:3n*'2B
3n+'2B3n,'2B3n-$Q03n.$UT3n/$Q03n0$Sk3n1)fO3n2)fO3n3)fO3n4)fO3n5)\B3n6)\B3n7)\B3n8)fO3n9)fO3n:)\B3n;)\B3n<)\B3n=)\B3n>)fO
3n?*O(3n@'|O3nA&Hj3nB&Hj3nC)<B3nD)<B3nE$Z53nH#0U3nI#0T3nJ#0T3nK#0T3nL)Wj3nM%{\3nN%{\3nO)S53nP%{\3nQ)S53nS&;(3nT%{\3nU$mW
3nV$mW3nW%{\3nX$mG3nY$mG3nZ$mW3n['sB3n\'sB3n^(.53n_(.53n`(.53na(.53nb(.53nc(.53nd'ww3ne(%(3nf(I\3ng(%(3nh(WB3ni'|O3nj(j\
3nk$ho3nl$dJ3nm$dJ3nn$ho3no$ho3np%w(3nq%w(3nr%w(3ns%w(3nt%w(3nu%w(3nv'-j3nw'-j3nx'-j3ny'a(3nz'a(3n{'a(3n|'a)3n}'a(3n~'a(
3o#'$\3o$'$\3o%'$\3o&&-B3o'&-B3o(&-B3oO'RB3oQ$v\3oR&e53oS)\B3oT*JO3oU$mO3oW%?53oX'RB3oY%{\3oZ')53o[')53o\')53o_'RB3o`'RB
3ob'RB3od&e53oe')53of')53og')53oh*JO3oi$,W3oj')53ok')53ol')53xt'nj3yf#e(4-g&`\4-p')54-q')54-r')54-s')54.#%(B4.O')54.R%db
4.S#&g4.T$LO4.U#9u4.V)}B4.W%?74.X)\B4.a$q+4.i*Ew4.j*Ew4.k*Ew4.l*Ew4.m*Ew4.n*<j4.o&-B4.p'Mj4.q'Mj4.r)aw4.s*<j4.t')54/#%w(
4/$&nB4/V'[O4/W'|O4/X'ww4/Y%{\4/Z)Wj4/[$q|4/\$o140('Mj40)'Mj40*'Mj403(f(40N*Ew40O*Ew40P*Ew43%&MB4Tz&MB4T{#N{4T|#R>4T}#ok
4T~#oZ4U##$(4U$$mH4U%#0T4U&'[O4U'$LO4U($LQ4U)%,w4U*%,w4U+$LO4U,$LQ4U.$mG4U0'[O4U1$mY4U2$mY4U3$mY4U4$q|4U5$mY4U6$o14U7$mY
4U8%{\4U9(I\4U:(I\4U;(I\4U<(I\4U=&|(4U>)Wj4U?(f(4U@(f(4UA(I\4UB'ww4UD*O(4UE'Mj4UF';O4UG';O4UH'6w4UI'D\4UJ'D\4UK'Vw4UL'Vw
4UM'D\4UN'D\4UO'D\4UP#$u4UQ$#B4UR#RN4US$UT4UT$AP4UU$BE4UV#0T4UW$:-4UX$:-4UY$:-4Uc'$\4Ud'a)4Ue'a(4Uf'a(4Ug'a(4Uh'$\4Ui'$\
4Uj'a)4Uk'a(4Ul'a(4Um'a(4Un'$\4Uo([w4Up)*(4Uq')54Ut*JO4Uu$i#4Uv*O(4Uy*<j4V,*Ew4V<$o14V=&-B4V>'nj4VA#d|4VB&-B4VC&-B4VD$mY
4VE$mY4VL%#j4VT'nj4VU';O4VW)S54VX%{\4V^$mW4V_$q|4V`$mW4Va%1O4Vb*Ew4Vc*Ew4Vd*Ew4Ve*Ew4Vf&-B4Vg&-B4Vi')54Vj')54Vp${54Vq${5
4Vr${54Vs${54Vt${54Vu${54Vv${54Vw${54Vx${54Vy${54Vz${54V{${54WK&-B4WM%#j4W{'nj4W|'nj4[U'nj4[X'nj4[Y'nj4[Z'nj4\w'nj4\x%w(
4\y$Z54\z${54\{&-B4\|&-B4\}&-B4\~&rw4^#&nB4^$(WB4^()J(4^)')54^*&nB4^1%(B4my&MB4mz&MB4m{&MB4nc&ij4nd&ij4ne&ij4nf%:\4ng#ei
4nh%:\4ni'I54nj#GO4nk%:\4nl%:\4nm%:\4nn%:\4no%:\4np%:\4nq%:\4nr'[O4ns%#j4nt&-B4nu(@O4nv&D54nw%#j4nx*3\4ny'I54n{$CJ4n|')5
4n}'$\4oE')54oG'RB4oH'RB4oI'RB4oK&-B4oL&-B4oN%:\4oO&-B4oP%:\4oQ%:\4ob$jY4pX&1w4pY*JO4rV%(B51?${551@${551A${551B${551C${5
51D${551E${551F${551G${551H${551I${551J${555r')555s')55>n)7j5?(&-B5?7$LQ5?8$mO5?;'ww5?<(N55?='|O5?>(I\5??([w5?@'ww5?A(N5
5?B'|O5?C(I\5?D'|O5?E(I\5?F)EO5?G)EO5?H)J(5?I(j\5?J(o55?K(%(5?L)EO5?M&;(5?N(o55?O(o55?P(o55?Q)Wj5?R)Wj5?S)Wj5?T)Wj5?U)Wj
5?V)xj5?W'a)5?X'a)5?Y$q+5?Z*%w5?[*%w5?\)Wj5?^#$$5?_#$$5?`#$}5?a#$}5?b#$}5?c#$}5?d#$D5?e#$D5?f#$D5?g#$D5?h$>r5?i$>r5?j'-j
5?k'-j5?l'-j5?m'-j5?n'-j5?o')55?p')55?q')55?u#k&5?w#Vs5?x#e@5?y#W75?z#W75?{#c_5?|#co5?}#u85?~$LO5@#$LQ5@$$LO5@%$LQ5@&$LO
5@'$LQ5@($1(5@)$#B5@*$#B5@+$U,5@,$Q05@-$Q05@.$U,5@/$Ow5@0$Ow5@1$5T5@2$5T5@3&Hj5@4$>d5@5#5-5@6#PT5@7#0T5@8#0T5@9#K|5@:#K|
5@;#P,5@<#0T5@=#5.5@>#4y5@?#0T5@@#0T5@A#PD5@B'[O5@C'[O5@D'[O5@E'[O5@J'Vw5@K'@(5@L'Mj5@M'D\5@N'6w5@O'6w5@P'6w5@Q'6w5@R'Mj
5@S'@(5@T'@(5@U'@(5@V'a(5@W'a(5@X'a(5@Y'a)5@Z'a(5@['a(5@\'a(5@^'a(5@_'a(5@`'a(5@a'$\5@b'$\5@c'$\5@d'$\5@t&-B5@u&-B5@w')5
5@x')55@z)\B5@{)\B5@|)\B5@~&e55A%#0U5A'&-B5A/%6(5A0%`-5A1%db5A4$5e5AG'$\5AH'$\5AI'$\5AJ'$\5AK'$\5AL&-B5AM&Hj5AN)xj5AO'Mj
5AP'Mj5AR&-B5AS&-B5AT&-B5AV#jj5A\%w(5A^%w(5Ag%,w5Ah%,w5At&rw5B*)k(5B+)k(5B,)k(5B-)k(5B.)k(5B/)k(5B0)k(5B1)k(5B2'2B5B3*85
5B5*855B6'j55B7'j55B8'j55B9(o55B:%,w5B;%,w5B>%(B5BA&MB5BB&MB5BG)aw5Be'6w5Bh$r(5Bi*AB5Bj'[O5Bk'[O5Bl'RB5Bm$mO5B}&[(5Dt'[O
5Du'6w5Dv'6w5Dw%Lw5Dx'$\5Dy';O5Dz&-B5D{'$\5D|'[O5F1')55F2')55F3')55TF'$\5TG$'o5TH%Lw5TI#5-5TJ&Hj5TK$UT5TL$#B5TM#$,5TN$mX
5TP'[O5TQ%(B5U<&MB5U=&MB5UM'Vw5UO#jn5UQ&-B5UR*%w5US${55UT%6(5UZ*/(5U_(f(5U`(f(5Ug$q}5Uh%,w5Uw%,w5U{*Ew5U|&`\5U})7j5U~)7j
5V#')55V$')55V%&Hj5V&*JO5VV'RB5VW)\B5W;)aw5WV'$\5X)')55ic${55id${55ie${55if${55mm${55mn${55mo${55mp${55qw${55qx${55qy${5
5qz${55vD&MB5vE&MB5wD(|w5wE&-B5wF&-B5wG#d|5wH)\B5wN$mW5wO$mW5wP$mG5wQ'RB5wV')55wW')55w\*Ew5w^%(B5xU'RB5xV&D55xW%,w5xY&D5
5xZ')55x[')55x`&[(5xa')55xb)S55xc#R>5xd'a(5xe(WB5xf'D\5xg)o\5xh)o\5xi#0U5xj'a(5xk'a(5xl'$\5xm#$<5xn)S55xo)S56-c${56-d${5
6-e${56-f${561m${561n${561o${561p${565w${565x${565y${565z${56:'';O6:(&VO6:*&-B6:+&D56:,#$$6:/)J(6:0(Rj6:1)t56:2&-B6:3&-B
6:4$mH6:5$mG6:6')56:7*AB6:9%#j6::%:\6:C%QO6:D%QO6:E%QO6:F%QO6:I%QO6;m&MB6;o&MB6F4${56MN${56MO*JO6MP#e@6MQ*O(6MR&`\6MT'RB
6MV'RB6MW&-B6MX'RB6MY)aw6MZ$mW6M[${56M\${56M^${56M_${56Qf${56Qg${56Qh${56Qi${56bl${56bm${56bn${56bo${56fw&MB6fx&MB6fz&MB
6f{&MB6iz$Q06i{&D56i|&[(6i}&[(6i~&[(6j#&[(6j$&[(6j%&[(6j&&[(6j'&[(6j(&[(6j)&[(6j*&[(6j+&[(6j,&[(6j-&[(6j.&[(6j/&[(6j0&[(
6j1&[(6j2&[(6j3&[(6j4&[(6j5&[(6j6&[(6~U'a(6~V'a(6~W'a(6~X'a(6~Y'a)6~Z'a(6~[$:=6~\$106~^$LG6~_$LI6~`$LO6~a$LQ6~b$LO6~c$LQ
6~d#R.6~e#Vs6~f#nn6~g#K|6~i#0T6~j#0T6~k$5T6~l#0U6~m#PT6~n$'o6~o$P|6~p%Lw6~q'2B6~r&Hj6~s$Q06~t$UT6~u$#B6~v$,W6~w#$$6~x#$}
6~y#$u6~z'-j6~{'-j6~|'-j7##'I57#$'Vw7#%'6w7#&';O7#''[O7#((.57#)(.57#*$_r7#+';O7#,';O7#-'6w7#.'6w7#/'@(7#0'6w7#1'6w7#2'6w
7#3'6w7#4'6w7#5'Mj7#6'D\7#7'e\7#8'e\7#9'a(7#:'a(7#;'a(7#<'a(7#='a)7#>'a(7#?'a(7#@'a)7#A'a(7#B'a(7#C#VB7#D#VR7#E#Vc7#F#V{
7#G#b)7#H#b)7#I#zb7#J#W/7#K#W/7#L#R_7#M#R_7#N#oZ7#O#v-7#P#oZ7#Q#v-7#R#v-7#S#v-7#T#nv7#U#nv7#V#nv7#W#nv7#X#v-7#Y#0T7#Z#0T
7#[#0U7#\#0U7#^#5.7#_#K|7#`#0T7#a#5-7#b$5T7#c$#B7#d#5-7#e$'_7#f#5-7#h#0T7#i#0U7#j#0U7#k#K|7#l#0T7#m#0T7#n#0T7#o#PT7#p$#B
7#q$'>7#r$'>7#s#4a7#t#4a7#u#4a7#v$P|7#w$>d7#x%Lw7#y'2B7#z'2B7#{)k(7#|)k(7#}*%w7#~*%w7$#$UT7$$(sb7$%$UT7$&(s97$')fO7$()fO
7$)$LO7$*$LQ7$+$LO7$,$LQ7$-$LO7$.$LQ7$/$LO7$0$LQ7$1$LO7$2$LQ7$3$LO7$4$LQ7$5$LO7$6$LQ7$7$LO7$8$LQ7$9$LO7$:$LQ7$;$9H7$<$'o
7$=#5-7$>$C:7$@#$}7$A#%97$B#&F7$C#$m7$D#$}7$E#%r7$F)J(7$G*/(7$H*/(7$I*/(7$J*/(7$K*/(7$L)t57$M%Ze7$N&;(7$O%{\7$P%{\7$Q)Wj
7$R)Wj7$S)Wj7$T)Wj7$U%rO7$V(%(7$W(%(7$X(%(7$Y(%(7$Z(%(7$[(%(7$\(%(7$^%mw7$_%mw7$`%mw7$a%mw7$b%mw7$c)aw7$d%rO7$e%rO7$f)EO
7$g)EO7$h)EO7$i)EO7$j(j\7$k(N57$l(j\7$m(j\7$n(I\7$o(N57$p(N57$q(N57$r(I\7$s(N57$t(I\7$v(%(7$w(I\7$x(I\7$y(I\7$z(Rj7${(Rj
7$|(Rj7$}(Rj7$~(Rj7%#(.57%$(.57%%(.57%&(2j7%'(2j7%)%Cj7%*&$57%+&$57%;&VO7%<&VO7%=&VO7%>&VO7%?&VO7%@&VO7%A&VO7%B&VO7%C&VO
7%D&VO7%E&VO7%F&VO7%G&VO7%H&VO7%I&VO7%J&VO7%K&VO7%L&VO7%M&VO7%N&VO7%Q$r(7%R&VO7%S)7j7%T$q}7%U&1w7%X%,w7%Y*<j7%Z'[O7%[&D5
7%\)\B7%^';O7%_&e57%`$mW7%a&-B7%b$r(7%e*JO7%f%Lw7%g$mW7%h%1O7%i)\B7%j&VO7%k';O7%l*Ew7%m'RB7%n*<j7%p)aw7')%QO7'*&-B7'+&[(
7',&[(7'-&[(7'.&[(7'/&[(7'0&[(7'1'$\7'2'$\7'7*JO7'8*JO7'9&-B7'<'a(7'@)\B7'A&-B7'B'$\7'C&-B7'E)\B7'F#eX7'G')57'H')57'I')5
7'J')57'K')57'N*Ew7'Q'$\7+z&VO7+{#eX7+}&VO7+~&VO7,#&VO7,$&VO7,%&VO7,&&VO7,'&VO7,(&VO7,)&VO7,*&VO7,+&VO7,,&VO7,-&VO7,.$LQ
7,/#eH7,;&[(7,C*%w7,D&-B7,F$mW71f%(B728&MB729&MB74c)7j75K'6w75L';O75M'6w75O'[O75W&-B75d$Z575e$Z575n&VO75p%:\75r';O75s%#j
75t)t575v&VO75w%Cj75x*JO75})\B75~)\B76$*Ew76%*Ew76&'e\76s&MB76t&MB7<I%:\7<J)7j7<K'Vw7=,${57=-${57=.${57=/${57A6${57A7${5
7A8${57A9${57E@${57EA${57EB${57EC${57IJ%(B7U$'RB7bk%w(7bl'Vw7bm'Vw7bo'D\7bp'I57bq';O7br';O7bs'6w7bt#v-7bu#ok7bv#ok7bw#R>
7bx#%r7by#%r7bz#$$7b{&Hj7b|&Hj7b}%Lw7b~%6(7c#&ij7c$&ij7c%%{\7c&)Wj7c'(@O7c((2j7c)'ww7c*)J(7c+)J(7c,(I\7c-(N57c.(I\7c/$C:
7c0#PT7c1#0,7c2#0T7c3$5T7c4#Bp7c5#K|7c6#9c7c7#5-7c8$'o7c9$UT7c:$P|7c;$P|7c<$#B7c=$LO7c>$LQ7cB)J(7cD')57cE')57cF%:\7cG%:\
7cH&-B7cI*<j7cJ&-B7cL'RB7cM%:\7cN%:\7cO%:\7cP%:\7cQ%:\7cR%:\7cS%:\7cT%:\7cU%:\7cW*857cY$Z57cZ*3\7c[${57c\'Vw7c^%:\7c_%:\
7c`')57ca')57cb&Hj7cc)Wj7cg$5e7cj&Hj7cm'[O7co'6w7cr&[(7e*&MB7e+&MB7e,'RB7e.&ij7eD'nj7eE'nj7eG'nj7eH'nj7eI'nj7eJ'nj7ef%QO
7gR$Z57g_'RB7ga'nj7h#'nj7h,';O7h/)S57h0)S57h1%:\7h5'[O7h6'[O7h7%1O7h8*3\7h9$LQ7h;&-B7h<&-B7hg%(B7iD'6w7iE'Vw7iF'[O7iL&-B
7iO&MB7iP&MB7iQ'6w7iR%6(7iS';O7o)${57o*${57o+${57o,${57s3${57s4${57s5${57s6${57w=${57w>${57w?${57w@${585J')585O$5T85P$5T
85Q$Mu85S$C:85T$1(85U$0|85V$#B85W$#B85X$LG85Y$LO85Z$LQ85[$LO85\$LQ85^$LQ85_#%r85`#%r85a#%r85b'$\85c'$\85d'$\85e'$\85f'$\
85g'a(85h'a)85i'a(85j'a(85k'a(85l#9c85m#K|85n#0T85o#0U85p#0T85q#0T85r#0T85s#5-85t#5-85u#PT85v#R_85w#W'85x#\@85y#tS85z#tC
85{#tS85|#tC85})fO85~)fO86#$U,86$$Q086%$Q086('6w86)'6w86*'Mj86+'I586,'[O86-'[O86.'[O86/'[O860'I5861'I5862%V(863';O864';O
865';O866&Hj867&Hj86:**O86;'2B86<'2B86=%mw86>%mw86?%mw86@*%w86A*%w86B(;w86C(;w86D%{\86E)Wj86F)Wj86G)Wj86H)Wj86I%w(86J)k(
86K)k(86L(2j86M()\86N(.586O(f(86P(f(86Q(f(86R(N586S(I\86T(I\86U(I\86V(I\86W(%(86X(N586Y(I\86Z(I\86['sB86\'sB86^'ww86_(N5
86b$>r86e$mX86f'$\86g'$\86h&-B86i'6w86j';O86k*<j86l&-B86p&e586q')586r%1O86s$cn86t$LO86u$#B86v*AB86w#R>86x#0T86y#0T86z'[O
86{'[O86|'[O86}'[O87%'a(87&'a)87''a(87**<j87J')587K'-j87L%:\87M*AB87N*Ew87O'$\87R'[O87S&-B87W%w(87X%w(8Tv&VO8Tw&VO8Tx&VO
8Ty&VO8Tz&VO8T{&VO8T|&VO8T}&VO8T~&VO8U#&VO8U+&[(8U7')58U8')58U9')58U:')58U;')58U<')58U=$LQ8UQ)*(8UR'nj8US'nj8UT)*(8UU)*(
8UV)*(8Uj&MB8Uk&MB8Wa%(B8Xr${58Xs${58Xt${58Xu${58\|${58\}${58\~${58^#${58b*${58b+${58b,${58b-${58w;'6w8w<'6w8w='6w8w>'6w
8w?'6w8w@'6w8wA'6w8wB&-B8wD';O8wE&-B8wI*3\8wJ*3\8wK*3\8wL'I58wM'D\8wN'6w8wO*3\8wP*Ew8wQ*Ew8wR*Ew8wS%1O8wT&Hj8wU'$\8wV$Z5
8wW(I\8wX&VO8w[')58w`$Z58ws*Ew8wt*AB8wu*Ew8wv'RB8ww*JO8wz&ij8w|&-B8w}&-B8y#&MB8y$&MB8y*'RB9#C&rw9#D&rw9#E&rw9#F)*(9#G')5
9#H')59#I')59#J#v-9#K$Ay9#M$LO9#N(|w9#O'RB9#P([w9#Q([w9#R([w9#T(Rj9#U(Rj9#V(WB9#W([w9#X'[O9#Y'Vw9#Z'Vw9#['[O9#\'Vw9#^'6w
9#_&ij9#`*JO9#a'-j9#b'$\9#c'-j9#d'$\9#e#R.9#f$#B9#g$LO9#h%1O9#i#oZ9#j%1O9#k#0T9#l#0T9#o&?\9#p&?\9#q&?\9#r&?\9#s&?\9#t'a(
9#u'a)9#v'a)9$*$hw9$,'RB9$-&?\9$.(Rj9$0&?\9$1&?\9$2&?\9$5'6w9$9%V(9$:(Rj9$;)N\9$<([w9$=(f(9$>(f(9$?)N\9$@${59$A%1O9$C'6w
9$D$mW9$K)aw9'f$LQ9'i$mO9'k*Ew9'm$q|9'o')59'p')59'r(sb9'w'[O9'y&e59+&%w(9+'%w(9+(%w(9+)%w(9+*%w(9+-#v-9.0&[(9.4&MB9.5&MB
95G%(B95n$UT95v%QO97i&?\97j&?\97~'6w98%&-B98&#e@98''$\98('RB98)'6w98*%Cr98+&VO98,${599+'nj99,&Hj994'[O995'[O997'@(99^'[O
99_'[O99`'6w99a';O99b#o*99f')59?H${59?I${59?J${59?K${59CX${59CY${59CZ${59C[${59Gi${59Gj${59Gk${59Gl${59`5'6w9`6'RB9`7';O
9`8&`\9`9%(B9`:&-B9`;&MB9`<&MB9aW%1O9aX*Ew9aZ'D\9a[&-B9a\&-B9a^')59aa'[O9ab%6(9ac'[O9ad'Mj9ae)7j9af&[(9ai${59aj')59ak)\B
9al)\B9am)\B9an)\B9ao)\B9at)aw9aw#$D9ax#%b9ay$#B9az$#B9a{$C:9a|#nn9a}#RN9a~#0T9b##0T9b$#K}9b%#0T9b&$C:9b'#_:9b(#RN9b)#nv
9b*#_:9b+#_:9b,#0T9b-$.I9b.%mw9b/$U,9b0$U,9b1#5-9b2$LQ9b3$LQ9b4'[O9b5'[O9b7'6w9b8'6w9b9(%(9b:'sB9b;(I\9b<(N59b=(N59b>$.j
9b?#9b9b@'a(9bA'a)9bB&|(9bD&Hj9bE%Lw9bF'2B9bG)S59bH)7j9bI(|w9bJ(.59bK()\9bM')59bO&VO9bP&VO9bQ&VO9bR&VO9bS&VO9bT&VO9bU&VO
9bV&VO9bW&VO9bX&VO9c*&[(9f0)*(9f1).\9fx'$\9fy'$\9fz'$\9f{'$\9f|'$\9f}'$\9f~'$\9g#'$\9g$'$\9g%'$\9g&'$\9g''$\9g('$\9g)'$\
9gb'6w9t$&-B9t%&MB9t&&MB9t'%w(9t)'$\9t*$Z59t+)7j9t,*Ew9t-)\B9t/%w(9t0*Ew9t1$q}9t7'6w9{9'nj:(7&MB:(8&MB:(9&MB:(:&MB:(;&MB
:(?'RB:(D%(B:*_&-B:*`&-B:*b'Vw:*c$CJ:*d#u(:*e#oB:*f#oZ:*g#RV:*h#99:*i$LO:*j$LO:*k$'o:*l#$m:*m#$}:*n*%w:*o#RN:*p#0U:*q#$\
:*r$LO:*s%6(:*t$U,:*u$'.:*v#0U:*w#5.:*x(@O:*y#5.:*z#5.:*{$'o:*}'$\:*~&ij:+#&ij:+$&ij:+%'j5:+&#eX:+'#RN:+($LO:+)$LO:++*O(
:+,';O:+-'@(:+.*O(:+/*O(:+0*%w:+1)Wj:+2)t5:+3'|O:+4(2j:+H${5:+I${5:+J${5:+K${5:/X${5:/Y${5:/Z${5:/[${5:3i${5:3j${5:3k${5
:3l${5:8=%w(:8>'$\:8?'$\:8@'$\:8A'$\:8E$UT:8F${5:8G#Qz:8I'-j:8J#0U:8K#Vs:8O(2j:8P#ei:8Q'a):8S'a(:8T'a(:8U)fO:8V(@O:8W')5
:8X'I5:8Y'6w:8Z'6w:8[)\B:8\&[(:8^${5::0$5g::1'$\::2')5::3')5::4'I5::6')5::7&-B:::%`?::>%w(:GO'$\:GP'$\:GQ'$\:GR'$\:GU&D5
:GY';O:GZ%(B:G['RB:G\'RB:G^&-B:G_&-B:Gb&Hj:Ge%rO:Gg'6w:Gh'RB:Gi#e8:Gj${5:Gk'$\:Gm&-B:Gp$_r:Gr&-B:Gs&-B:H-&-B:H.&-B:H/&-B
:H0&-B:H1&-B:H2&-B:Mn%QO:N:&MB:NC%?5:ND%w(:NQ')5:NR')5:NX'nj:Nc'nj:Nd(xB:Ne'nj:Nf'nj:Ng'nj:Nh'nj:Ni'nj:Nj'nj:Nk(xB:Nl'nj
:Nm(xB:Nn'nj:No(xB:Np'nj:Nq'nj:Nr'nj:Ns'nj:Nt'nj:Nv'nj:Nw(xB:Nx'nj:Ol#'W:P#${5:P$${5:P%${5:P&${5:T3${5:T4${5:T5${5:T6${5
:XC${5:XD${5:XE${5:XF${5:c+'[O:c,'[O:c/%,w:c0%,w:c1%,w:c2&-B:c3&-B:c5'a):q.$LO:q/$LO:q0$#B:q1#9b:q2$UT:q3#%Q:q4#%Q:q5&Hj
:q6%Lw:q7$P|:q8#R>:q9#nM:q;$C::q<#0T:q=%V(:q?'6w:q@'I5:qA'Vw:qB)S5:qC)S5:qD'|O:qE*O(:qF*O(:qI*AB:qJ*AB:qK*%w:qL#$\:qM$&j
:qN$#B:qO%Lw:qP#4(:qQ$LO:qR$#J:qS$Q0:qT#0U:qU)fO:qV%w(:qW#R>:qX#_::qY'D\:qZ(;w:q[(I\:q\(I\:q^(2j:q_(@O:q`()\:qa(I\:qb';O
:qc'6w:qd'Vw:qe(I\:qf$H#:qg#P,:qh'D\:qi'6w:qj'6w:qk#RF:ql#48:qm#'#:qn(|w:qo(|w:qp'a(:qq'a(:qr'a(:r^'RB:r_#e8:r`$o1:ra)7j
:rb&-B:rc'RB:rd&MB:re$LQ:rf$LQ:rg$H%:rw(E(:rx(E(:ry(E(:rz(E(:sK';O:sM')5:sN')5:sO')5:sP')5:sS*Ew:sT*Ew:sU*Ew:sV*Ew:sX${5
:sY%Lw:s[*Ew:s\'6w:s^'nj:s_&[(:s`&[(:sa'a):se$mW:sh')5:si&ij:sj&ij:sl)t5:sm)aw:sn*JO:sp'D\:sq'D\:sr)\B:ss)\B:st)\B:sv&ij
:sw&ij:sx)\B:sy&ij:sz)\B:s{)\B:s|')5:s}')5:s~')5:t#')5:t$&-B:t%(|w:t&(|w:t'(|w:t)&VO:t*&VO:t+&VO:t,&VO:t-&VO:t.&VO:t/&VO
:tG).\:tH)*(:tI&VO:tJ&VO:tK&VO:ts'6w:tt$_r:tv&-B:tw&MB:tz&MB:t~&-B:u#&-B:u/$_r:u0%{\:u1'Vw:uv'RB:uw'nj:ux'nj:uy'nj:uz'nj
:u{'nj:vu%Lw:vy%,w:vz'Mj:v{';O:w#'6w:w5'6w:w6'6w:w=*JO:w@')5:wA')5:wF&-B:wG'Vw:wK*AB:wt%,w:zG&-B:zw)35:zx)35:zy)35:zz)35
:z{)35:z|)35:z})35:z~)35:{#)35:{$)35:{%*Ew:{&*Ew:{'*Ew:{(*Ew:{)*Ew:{**Ew:{+*Ew:{,*Ew:{-*Ew:{0(|w:{1$H#:{6#$u:{7#'#:{8#nf
:{9#ok:{:$LO:{;$LO:{<$LO:{=$LO:{>$LO:{?$LO:{@#RF:{A#PT:{B&Hj:{C&Hj:{D$'o:{E$&z:{F$LO:{G%Lw:{H#5-:{I#_::{J#_::{K#0T:{L#0T
:{M$H#:{N$#B:{O$H%:{P$LO:{Q$#B:{R(|w:{S(|w:{T%#j:{U%#j:{V*/(:{W*/(:{X*85:{Y'RB:{Z'I5:{['Vw:{\';O:{^'6w:{_'6w:{`(|w:{b*O(
:{c$.j:{d$'_:{e#_::{f#0U:{g$P|:{h%w(:{i%w(:{j*%w:{k*%w:{l*O(:{m'a(:{n%w(:{o)S5:{p(f(:{q'D\:{r'D\:{t'6w:{u'[O:{v$LQ:})&ij
:}*$p_:}+)\B:}-&ij:}.$r(:}/&;(:}1$Q*:}F'nj:}x%Cj:}y%Cj:}z%#j:}{%Cj:}~'|O:~#(.5:~$'ww:~%(%(:~&'ww:~''ww:~()Wj:~)(@O:~*(;w
:~+)Wj:~3&-B;''';O;'(&MB;')'$\;'*'$\;'+'$\;','$\;'-${5;'.'nj;'/&e5;'0*%w;'1(7B;'2$dJ;'3';O;'4#0T;'5'nj;'6&-B;'7'RB;'8*Ew
;'9*Ew;'<%(B;/Y'RB;0('[O;0)'[O;S;&-B;S?')5;S@*Ew;SA*Ew;SC'6w;SD')5;SE')5;SF$Q*;SG)\B;SK'6w;SL$i#;SM$mW;SN%#j;SO'RB;SX)aw
;SY&-B;S~')5;Ta'RB;Tc'RB;Td$i%;Tf#eX;Tg%(B;Ti#v-;Tj#RV;Tk)N\;Tl([w;Tm$'o;Tp'RB;Tq*/(;Ts%Lw;Tt'6w;Uw)*(;Ux(xB;Uy'nj;Uz'nj
;U{'nj;U|'nj;U}'nj;U~'nj;V#'nj;V$'nj;V%'nj;V&'nj;V''nj;V('nj;V)'nj;V*'nj;V+'nj;V,'nj;V-(xB;V.'nj;V/'nj;V0'nj;V1'nj;V2'nj
;V3'nj;V4'nj;V5'nj;V6'nj;V7'nj;V8'nj;V9'nj;V:(xB;V;'nj;V<'nj;V='nj;V>'nj;V?'nj;V@'nj;VA'nj;VB'nj;VC'nj;VD'nj;VE'nj;VF(xB
;VG'nj;VH'nj;VI'nj;VJ'nj;VK'nj;VL'nj;VM'nj;VN'nj;VO'nj;VP'nj;VQ'nj;VR'nj;VS'nj;VT(xB;VU'nj;VV'nj;VW'nj;VX'nj;VY'nj;VZ'nj
;V['nj;V\'nj;V^'nj;V_'nj;V`'nj;Va'nj;Vb'nj;Vc'nj;Vd'nj;Ve'nj;Vf'nj;Vg'nj;Vh'nj;Vi'nj;Vj'nj;Vk'nj;Vl'nj;Vm'nj;Vn'nj;Vo'nj
;Vp'nj;Vq'nj;Vr'nj;Vs'nj;Vt'nj;Vu'nj;Vv'nj;Vw'nj;Vx'nj;Vy'nj;Vz'nj;V{'nj;Wq${5;Wr${5;Ws${5;Wt${5;X<'[O;X='[O;X>%6(;X?%6(
;XD${5;XE$'o;XG&VO;XH$H%;XJ*Ew;XK#R_;Zt%QO;[K'Vw;[M(WB;[N(WB;[O(WB;[P(WB;[Q(WB;[R(WB;[S(WB;b8&-B;b9%(B;b;'nj;b<'RB;b>'$\
;b?'$\;b@'$\;bA'$\;bB&VO;bC)Wj;bD'RB;bE${5;bG&MB;bH&MB;bI&[(;bj${5;c9'nj;dW'RB;dX'RB;dY'RB;dZ'$\;d['$\;d\'$\;d`&-B;da&-B
;dc')5;de&-B;dh$LQ;di$LO;dj$LQ;dk$H%;dl$LQ;dm$#B;dn$#B;do$P|;dp$N1;dq%Cl;dr&Hj;ds&Hj;dt#%Q;du#'#;dv#'W;dw#0T;dx#0T;dy#K|
;dz$C:;d|$C:;d}#RV;d~#oB;e##\@;e$#t3;e%#Vs;e&#R&;e'#R>;e(#ua;e)#/`;e*$'o;e+$UT;e,$Q0;e-)fO;e.#)5;e/'a(;e0'a);e1'a(;e2'a)
;e3'Mj;e4'I5;e5'I5;e6'6w;e7';O;e8'[O;e9'6w;e;';O;e<'Mj;e='Mj;e>&rw;e?&rw;e@'@(;eA'6w;eB'RB;eC(%(;eD(aO;eE(N5;eF(I\;eG(j\
;eH(j\;eI%mw;eJ(aO;eK(aO;eL(N5;eM(N5;eN(I\;eO)Wj;eP)Wj;eQ%`?;eR%`?;eS(7B;eT(7B;eU(7B;eV(.5;eW()\;eX(;w;eY()\;eZ(;w;e[%rO
;e\%w(;e^%w(;e_)S5;e`)S5;ea*%w;eb'-j;ec'-j;ed'-j;ee)k(;ef'2B;ek%Z\;el$:?;em%Z\;en%`-;es)J(;et*/(;eu*/(;ev*/(;ew)J(;ex)J(
;ey)J(;ez)J(;e{)J(;e|(aO;e}(aO;e~(E(;f#(E(;f$(E(;f%(E(;f&)J(;f'&VO;f(&VO;f<%?7;f=%?5;fA'nj;fB')5;fC'nj;fD'nj;fE*JO;fG#e@
;fI%?5;fJ&-B;fK'nj;fM#0\;fO*JO;fS'2B;fT&VO;fU&VO;fV&VO;fW&VO;fX&VO;fY&VO;fZ&VO;f[&VO;f\&VO;f^&VO;fb%1O;fz%mw;m%${5;m&${5
;m'${5;m(${5;q5${5;q6${5;q7${5;q8${5;uE${5;uF${5;uG${5;uH${5;y`*JO;ya*JO;yb*JO;yc*JO;yd*JO<-='RB<.h$Z5<.i'6w<.j'6w<.t&`\
<.u*O(<.v(2j<.w(2j<.x(2j<.y%Z\<.z'a(<.{'a)<.|&rw<.}*3\<.~';O</#'$\</$%#j</%%Lw</&(N5</'%Z\</,&-B</-%M%</.${5</M')5</N&MB
<1_'nj<M9&ij<M:&VO<M;%w(<M=*%w<M>*AB<MB*JO<MK%w(<MN')5<MO')5<MP')5<MQ'a)<MR'a(<MS'a(<MT'$\<Oa'nj<Q|*%w<Q}%(B<R#'6w<R$&-B
<R[$mH<R\#oB<R^#nv<R_#uy<R`$C:<Ra#PT<Rb$#B<Rc)fO<Rd'Vw<Re%6(<Rf';O<Rg';O<Rh'RB<Ri'6w<Rk'RB<Rm%V(<Rn*Ew<Ro*O(<Rp*Ew<Rq%`=
<Rr%`=<Rs%mw<Rt%mw<Ru#)E<Rv&Hj<Rw#0U<Rx#0U<Ry()\<Rz(I\<R{)S5<R|(I\<R}(o=<R~%d9<S#(o=<S$&(j<S%'RB<S)*JO<S**JO<T1&MB<T2%(B
<T4$mG<T5%#j<T6)*(<T8)*(<T9*JO<TD&e5<TE&e5<TF&e5<TG&nB<TH&nB<TI&nB<TJ'a)<TK')5<TL(2j<TM')5<TN'a(<TO'a(<TP'a)<TQ')5<TR')5
<TS(2j<TT'a(<TU'a(<TV'a)<TW')5<TX')5<TY(2j<TZ'a(<T['a(<T\&rw<T^&rw<T_&rw<T`&rw<Ta&nB<Tb&nB<Tc*O(<Td'a(<Te')5<Tg&rw<Th&rw
<Ti&rw<Tj&e5<Tk&e5<Tl&nB<Tm'a(<Tn'a(<To')5<Tp*Ew<Tr&Hj<Tu*Ew<Tv%#l<Tw&e5<Tx&e5<U#$Q0<U$$Q0<U%$l|<U(%V(<[e&-B<[f&-B<[g&-B
<[t*JO<[u*JO<\%')5<\&#$<<^o&D5<_<'6w<_=&MB<_@$mW<`c&rw<`d&rw<`e')5<`f')5<`g&rw<`h';O<`j%?5<`k%?7<`n'Vw<`o)aw<`}'Vw<a''[O
<a('[O<a.')5<a/&D5<s?%QO<s@(WB<sA&wO<sB&wO<sC)aw<sD)aw<sE)aw<sF&-B<sG'a(<sL'nj<t=&-B<t>%V(<tA'RB<tC&-B<tI&MB<tU*Ew<tY&-B
<tZ&-B<t[&-B<t\&-B<t^&VO<t_&VO<t`&VO<ta&VO<tb&VO<tc&VO<td&VO<te&VO<tf&VO<tg&VO<th&VO<ti$Q0<tj$Q0<tk(o=<tl#$}<tm#$}<tn#nM
<to$5,<tp#R><tq%V(<tr$CJ<ts$83<tt$8S<tu#0T<tv#0T<tw)S5<tx)S5<tz&-B<t{)Wj<t|)aw<t}%mw<t~%mw<u#)@w<u$'a)<u%'a(<u&'a(<u''a(
<u(&D5<u))Wj<u*'2B<u+&e5<u,(f(<u-(f(<u.(f(<u/(f(<u0(j\<u1(f(<u2(I\<u3(I\<u4(N5<u5(N5<u6(I\<u7(f(<u8)J(<u9'ww<u:'ww<u;'ww
<u<(%(<u=(;w<u>';O<u?'D\<u@'D\<uA'6w<uB&e5<uC'-j<uE%w(<uF*O(<uG#0T<uH)t5<uI)}B<uJ)}B<uK)}B<uL)}B<uM)}B<uN)}B<uO)}B<uP*/(
<uR)\B<uS)\B<uT'Vw<uU'I5<uW&-B<uX&-B<uY&-B<uZ&-B<u[)aw<u\)aw<u^)aw<u_)aw<u`&D5<ua([w<ub([w<uc([w<ud([w<ue([w<uf([w<ug([w
<uh(f(<ui(E(<uj)J(<uk)J(<ul(E(<um)J(<un)J(<uo(E(<up(f(<uq(f(<ur(f(<us(f(<ut(f(<uu(f(<uv*JO<uw*JO<v$)aw<v%&rw<v&&rw<v')aw
<v(&wO<v-)aw<v.)aw<|b${5<|c${5<|d${5<|e${5=$r${5=$s${5=$t${5=$u${5=)&${5=)'${5=)(${5=))${5=<%%6(=<&%6(=<(%,w=<*&-B=<,*Ew
=<.'RB=<2')5=<5')5=<7&e5=<U'-j==.'6w==/&-B==0&rw==1'[O==2$mW==;&Hj==<&Hj===&Hj==>&rw==B&MB=@?&D5=@A(j\=@B%:\=@H'6w=@`&-B
=@c%:\=@d&-B=@g%w(=@i*O(=@k%w(=@m&D5=@n*AB=@o*JO=@p*JO=@r'$\=@s&-B=S>)}B=S?)}B=S@)}B=SA)}B=SR'nj=SW'RB=SX)*(=SY).\=SZ'6w
=S[*3\=S\'a(=S^'I5=S_*JO=S`)7j=Sa)7j=Sd')5=Sh)k(=U)&MB=U*#eX=U+';O=U.'@(=U/'@(=U0'@(=U1&[(=U2${5=U7%(B=YQ#$,=YR#%Q=YS#%Q
=YT$47=YU#5-=YV'RB=YW*Ew=YX#0D=YY$LQ=YZ$LQ=Y[$U,=Y\$'o=Y^&Hj=Y_&Hj=Y`$UT=Ya$LQ=Yb$UT=Yc#0T=Yd#0U=Ye%Lw=Yf$P|=Yg'a(=Yh'a(
=Yi'a(=Yj$U,=Yk'[O=Yl';O=Ym';O=Yn'Vw=Yo'Vw=Yp'I5=Yq'RB=Yr'6w=Yt'6w=Yu'6w=Yw%:\=Yy%#j=Yz%`-=Y{#ua=Y|#oB=Y}#RN=Y~#_;=Z##uy
=Z$#j1=Z%#R>=Z&#_:=Z'(|w=Z()%O=Z))%O=Z*)*(=Z+#_:=Z,*3\=Z-*Ew=Z.*3\=Z/).\=Z0*Ew=Z1*Ew=Z2$5g=Z5)\B=Z6)\B=Z7)\B=Z8#$m=Z9#W7
=Z:#W'=Z;#0T=Z<)\B=Z=%mw=ZA&ij=ZB'6w=ZC'6w=ZD'[O=ZE&D5=ZF*JO=ZG*JO=ZH*JO=ZI*JO=ZW'Vw=ZX&`\=Z\'[O=Z^*Ew=yv'@(=yw'@(=yx*Ew
=yy%w(=yz%w(=y{%M%=y|%M%=y}&rw=y~${5=z#&-B=z$'D\=z%&-B=z)')5=z*$r(=z,'6w=z-*JO=z.*JO=z4%:\=z5%:\=z6'RB=z9'RB=z;&-B=z@*/(
=zE*/(=zM&VO=zN&VO=zP*Ew=zT#VB=zV&-B=zW'RB>#o%:\>#p')5>$Y%(B>$\&MB>$_#%b>$a'nj>$b'Mj>$c'Mj>$d'Mj>$e&-B>$f)o\>$g*O(>$h)o\
>$i)o\>$j)o\>$k)o\>$l)o\>$m)o\>$u(WB>$w'6w>%m')5>%o&rw>%p&rw>%q&rw>%r&rw>%s&rw>%t&rw>%u&rw>%v&nB>%w*JO>%x)\B>%y$mW>%|%#j
>%}%1O>%~'@(>&#'@(>&$'@(>&%'@(>&&'@(>&''@(>&('@(>&)'@(>&+*Ew>&,&-B>&-&D5>&4&e5>&6'-j>&7)7j>&:#)E>&='I5>'>'nj>'M)*(>'N'nj
>'O'nj>'P(xB>'Q'nj>'R'nj>'S'nj>'T'nj>'U'nj>'V'nj>'W'nj>'X'nj>'Y'nj>'Z'nj>'['nj>(C$Z5>(D'6w>(E)<B>(J%QO>(P')5>(Q')5>(R')5
>(S')5>(T')5>(U')5>(\&-B>(^)7j>(_'RB>(`'RB>(a'RB>(b'RB>0t${5>0u&-B>0v&VO>0w&VO>0x${5>0y)aw>0z'$\>0{'6w>0|&-B>0}'[O>0~'[O
>1#%6(>1$%6(>1&)aw>1'&ij>1)&-B>1*&-B>1+'-j>1,'-j>1.$Z5>12&MB>15*O(>16*O(>18*O(>19$#B>1:$,W>1;$,W>1<$,W>1=$#B>1>$5T>1?$Q0
>1A#O7>1C)S5>1D%{\>1E)S5>1F%w(>1K(WB>1L%w(>1M%w(>1N%w(>1R'6w>1S'6w>1^$LO>2c)aw>2d)aw>2e*/(>2f*/(>2g(7B>2h&D5>2i&D5>2j)k(
>2k)*(>2l)aw>2m)o\>2n)aw>2o(aO>2p)aw>2t&$5>2x%db>2y%db>3P&VO>4P')5>4Q)aw>4R)aw>4S%QO>4T&VO>4U)xj>4a&-B>4b&-B>4c&-B>68%(B
>6?';O>6@$Z5>6A'Vw>6B'D\>6C'D\>6D'D\>6E'D\>6F&-B>6G&-B>6H&-B>6J%(B>6K%(B>6S'a(>6U(WB>6V(WB>6W'@(>6X'j5>6Y%my>6Z'a(>6['a(
>6}&Hj>7##e@>7$'$\>7&'-j>E\%:\>E_&1w>Eb${5>Ec%QO>Ed*<j>Ee&VO>Ef*Ew>Eg*Ew>Eh*Ew>Ei*Ew>Ej*Ew>Ek*Ew>El&?\>Em&D5>En'|O>Eo&Hj
>Ep&rw>Eq$Q2>Er'nj>Es')5>Et*Ew>Eu)\B>Ev)\B>Ew)\B>Ex)\B>Ez)aw>E{%:\>E|&-B>E}&?\>E~&-B>F#)7j>F$*JO>F''nj>GX'nj>GZ%(B>G`(aO
>Ga(aO>Gb(aO>Gc&|(>Gd&|(>Ge&|(>Gf&|(>Gg&|(>Gh&|(>Gi&|(>Gj%QO>Ju&rw>Jv&rw>Jw'RB>K$&-B>K&#v->K'$q|>K('RB>K+&-B>K,${5>LZ%,w
>L[%:\>L\*<j>L^%1O>L_&e5>M0%{\>M1%{\>M2)Wj>M3*3\>M4*3\>M5$P|>Mn$:->Mo$:->N)'-j>O2$UT>O3$UT>O4$UT>O<$mG>O=)S5>O>')5>OA*JO
]]
