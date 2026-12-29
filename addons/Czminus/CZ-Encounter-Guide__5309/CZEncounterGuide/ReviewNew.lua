-- Update 51 reference review; original bilingual explanations, source index in Sources.txt.
-- The old stable encounter indices remain intact; names with unverified client translations retain English.
local A=CZEncounterGuide
local function m(enTitle,zhTitle,en,zh) return {{enTitle,zhTitle},{en,zh}} end
local function set(k,i,brief,hbrief,base,hm)
    local b=assert(A.byKey[k].bosses[i])
    b.brief=brief
    b.hbrief=hbrief
    b.base=base
    b.hm=hm or {}
end
local function rename(k,i,n)
    local b=A.byKey[k].bosses[i]
    b.aliases=b.aliases or {}
    b.aliases[#b.aliases+1]=b.name[1]
    if b.name[2]==b.name[1] then b.name[2]=n end
    b.name[1]=n
    return b
end
-- Shipwright's Regret
set("sr",1,{"Block Soul Bash; interrupt Flame Shapers; separate Possession circles and pair for bombs.","挡 Soul Bash 重击；打断火法；消失阶段分散，炸弹两人分摊。"},{"HM: two simultaneous bombs after Colossus; two pairs stay apart.","HM：第二轮巨怪后双炸弹，两对分开站圈。"},{
m("Soul Bash / Paralyzing Fear","灵魂重击 / 麻痹恐惧","Tank blocks or rolls the heavy; keep the boss facing away. Move sideways between outward-traveling circles: getting caught also stuns.","坦克格挡或翻滚重击，首领面向朝外。向侧方穿过向外移动的圆圈空档，被击中会眩晕。"),
m("Possession / Flesh Colossus","附身 / 血肉巨像","Around 60% and 30% Bradiggan disappears: spread personal blasts, then focus the Colossus while tank controls it. Interrupt fire casters and regain boss aggro when he returns.","约六成与三成血首领消失，全员分开个人爆炸圈；坦克接血肉巨像，输出转火。火法持续打断；首领回场重新嘲讽。"),
m("Marked bomb","炸弹分摊","A growing circle targeting a player requires a nearby unmarked partner. Do not stack everybody or run away from the marked player; healer prepares heals for the impact.","一个队员身上出现扩张炸弹圈时，另一位无点名者进去分摊。不要全队堆在同处或远离被点名者；治疗提前铺治疗。")
},{
m("Two simultaneous bombs","双炸弹","After the second Colossus, two circles can appear simultaneously. Marked players stay apart; each other player joins one circle. Assign pairs before pull, and preserve clean ground to regroup.","第二轮巨像后可能同时出现两个炸弹圈，两名点名者彼此分开，另外两人各自进一个圈；开打前分组，留空地以便重新集合。")
})
set("sr",2,{"Step out of Locust Rain; pull boss off immunity; when red roots spread, kill a target to open a safe sector.","躲蝗雨；紫圈拉首领出圈；红根出现转火末端红怪，清出安全区。"},{"HM: four Untamed Kindreds; kill two on opposite sides before explosion.","HM：四只红色 Untamed Kindred；爆炸前击杀对边两只。"},{
m("Locust Rain / Liquidate","蝗雨 / 液化","Keep frontal cleaves on tank and dodge out of the falling purple ground attacks. Drag Nazaray away from the purple field if damage becomes immune.","坦克独自处理正面重击；躲紫色落地伤害。当紫圈使首领免疫时迅速拉出。"),
m("Kindred Spirit and wasps","同族灵体与黄蜂","Cleaving wasps is reasonable if they die quickly. Tank takes the dangerous cone from Kindred Spirit while damage dealers kill it, rather than dragging it through the team.","黄蜂可随首领顺劈；同族灵体出现时坦克及时接住，危险锥形朝外，输出优先处理。"),
m("Untamed Kindreds","红根与狂野同族","Staff is planted and red roots lead to explosive creatures. Choose one red target together and move into the space freed by killing it before the sector explodes.","插杖后顺着红根找会爆炸的红色怪物，全队转火同一只，赶在扇区爆炸前站到清空的一侧。")
},{
m("Four Kindreds","四目标硬性机制","Four explosive creatures replace the three. Kill two that stand across from each other, not adjacent. Reserve damage ultimates and preassign sectors; stand only in the cleared area.","四只爆炸怪替代三只。必须杀正对面的两只，不能相邻；提前分区并保留爆发大招，爆炸前站入清空的安全区。")
})
set("sr",3,{"Dodge Drown; kill Drowned Corpses and Hulks; move boss along edge and cross waves through their openings.","翻滚躲 Drown；杀船员与巨怪；沿边缘带首领，交叉水浪找空档。"},{"HM: two Drowned Hulks around 40%; tank taunts both, DDs kill one at a time.","HM：四成血双巨怪；坦克接双怪，输出逐只击杀。"},{
m("Drown / Tidal Blow","溺水 / 潮汐斩击","Dodge the water-hand cast on the tank or it lifts and drops aggro. Retake taunt immediately afterward. Keep the sword cone away from allies and leave spouts.","水手抬起坦克的读条要翻滚，命中可能使仇恨丢失；落地立刻接回。剑锥形朝外，水柱出现移开。"),
m("Drowned Corpses / Bilepools","溺亡船员 / 胆汁池","Walk the boss along the rim to ranged Corpses and kill them before they carpet the floor. Interrupt casting as possible. Do not park on persistent pools.","沿场边把首领带到远程船员处顺劈，别让他们把地面铺满；能打断则及时打断，不站持续水池。"),
m("Waves / Drowned Hulk","浪潮 / 溺亡巨怪","At roughly 80 and 40%, waves sweep the platform as a Hulk appears. Find a clear lane; tank collects the Hulk and DDs burn it prior to pushing again.","约八成与四成血水浪扫场，同时出现巨怪。先找安全通道，坦克接巨怪，输出击杀后再压首领。")
},{
m("Second wave: extra Hulk","第二次浪潮：双巨怪","At about 40%, two Hulks arrive. Tank maintain both taunts; focus a single Hulk and clear nearby Corpses before the arena fills. Prioritize movement over boss damage.","约四成血两只巨怪同时到场，坦克维持双仇恨，集火一只并顺带清岸边船员；优先躲浪而非压本体。")
})
set("sr",4,{"Keep frost cone off group; clear three copies after ice pillars.","冰霜扇形朝外；躲冰柱，三影依次杀。"},nil,{
m("Frost fields / Mirrored Images","冰霜地面 / 镜像","Optional encounter. Tank keeps her directed damage facing empty floor. Spread out from clustered ice pillars and regain position when the copies appear; call one and focus the three in turn.","隐藏战斗。坦克把首领面朝空地；密集冰柱区及时撤出，分身出现时全队选定同一目标，三只依次击杀。")
})
set("sr",5,{"Keep axes off team; let hound blast finish before re-entering; dodge lightning during disappearance.","斧击朝外；狗爆结束再归位；本体消失时避雷。"},nil,{
m("Hounds and lightning phase","骨犬与雷电阶段","Optional fight. Kite away from the dogs' blast circles; keep the tank near the boss but let others flank. During disappearance avoid the lightning enemies rather than committing damage against invulnerable targets; resume when the axeman returns.","隐藏首领。离开骨犬爆炸圈，坦克定住首领，队友绕侧面。首领消失后的雷影阶段先躲技能，不向无法攻击的目标交大招；本体出现再输出。")
})
set("sr",6,{"Spread enough for storm damage; heal continuously during lightning form.","雷形态拉开站，持续治疗覆盖。"},nil,{
m("Storm transformation","雷形态","Optional fight. Keep stationary cone and heavy attacks away from the group. When the captain becomes lightning, reach an open spot inside healing range and layer healing; melee players move out of dangerous pulsating area if necessary.","隐藏首领。正面攻击坦克接，雷形态时找治疗覆盖内的空地，近战必要时出持续伤害圈，生命稳定后再回来。")
})
-- Coral Aerie
set("ci",1,{"Take the marked personal circle into the hollow ring; use stream synergy to land and kill adds.","点名圈进空心环；水流阶段用协同上岸清怪。"},{"HM: lightning stacks on land; re-enter water to reset before returning.","HM：陆上雷伤叠层，扛不住就回流水消层再上岸。"},{
m("Marked circle / hollow ring","个人圈与空心环","A target receives a moving area; promptly locate the hollow donut and bring the circle inside it. If it expires unremoved the target is endangered; others maintain spaced healing formation.","个人脚下出现跟随圆圈时快速寻找空心环，把个人圈带进去抵消。其余人在治疗范围内分散，勿妨碍路线。"),
m("Heavy attack and marked bugs","重击与标记虫","Tank blocks the heavy, non-tank rolls if targeted. A matching overhead symbol identifies player and pursuing bug; kill bug before contact or move away from allies to avoid the blast.","坦克格挡重击，非坦克被点重击翻滚；头顶标记对应追踪虫，尽快杀虫，否则带离队友躲爆炸。"),
m("Water vortex","水流旋涡","When swept around the room, use the interaction synergy at each bank to jump ashore. Tank exits first; focus all mobs on a bank before moving to the next, then return to the main arena.","全队卷入旋涡后到平台旁用协同上岸；坦克先落地接怪，其余跟进。一座平台清完再进流水去下一座，完成后回场。")
},{
m("Island lightning stacks","平台雷电叠层","Damage stacks during time ashore. Put healing-over-time on everyone before crossing; if stacks become unsafe, all return to the current and let them expire, then remount the same bank. No need to race the adds at the cost of a wipe.","陆地持续雷伤会越叠越高。进水前提前挂持续治疗；叠高时全员跳回流水等消层，再上同一个平台继续打。不能为了抢输出硬撑。")
})
set("ci",2,{"Marked player lays mines outward; sidestep dash; split to interrupt shadow copies.","点名向外放雷；躲冲刺；分区打断引导分身。"},{"HM: all four marked in add phases; two side mages from ~60%, assign interrupts.","HM：转场四人全点名；约六成两侧法师常驻，固定打断。"},{
m("Marked mines / dagger cast","头顶标记 / 飞刀","A marked player drops a series of mines at their feet; back away to a free edge until placements stop, then return. Avoid the dash path and leave the expanding impact. Interrupt the dagger channel after the boss stops.","标记者沿空地边缘后退放下一连串地雷，停止后回队。冲刺线与扩张爆炸及时躲开，停下后的飞刀读条立即打断。"),
m("Adds / Shadows","增援 / 影像","At roughly 75 and 40%, she disappears and spawns waves; tank gathers adds, prioritize the shield wielding enemy when present. When room fills with casting shadows, split four directions and interrupt; do not wait for everybody to find the same target.","约七成半与四成血消失出增援，坦克聚怪，盾卫出现优先处理。多个分身在房间同时引导时全员分区打断，不要四人追同一个影像。")
},{
m("Four mine lanes / side casters","四人放雷 / 两侧法师","During add phases all players can be marked. Back away in separate directions, return after the mines settle. At 60% two mages enter; use two designated interrupters or one ranged interrupter with both in view.","增援阶段所有人都可能放雷，各向不同方向退，落雷结束再回中。约六成出现两侧法师；提前分配左右打断位或一名可覆盖两边的远程打断。")
})
set("ci",3,{"Kill one gryphon before pushing; Mafremare winds, Ofallo bleed, Illiata tracking lightning; dodge wave gaps.","每次先清一只狮鹫：Mafremare 风、Ofallo 流血、Illiata 追踪雷；躲横浪。"},{"HM: stay close on tether; extra large gryphon and moving sector; preserve safe gaps.","HM：连线靠近同行；额外大狮鹫与旋转安全扇区，留走位路。"},{
m("Gryphon sequence","随机狮鹫阶段","Gryphon order varies; avoid pushing into simultaneous ones. Mafremare leaves rotating winds: use close or distant clear ground. Ofallo bleeds: heal its victim and focus the bird. Illiata's large tracking lightning must be led away; move the rest of party to clean ground.","狮鹫随机顺序出现，不要压血使多只叠在一起。Mafremare 旋风：靠近或远离转圈范围；Ofallo 流血：治疗持续抬血并优先击杀；Illiata 追踪大电圈：点名者把雷带离队友，其余换到安全地面。"),
m("Wave / curse / orb","水浪 / 诅咒 / 球","Move through gaps in traveling waves. Take personal ground drop away from the group, avoid chasing orb paths, heal the unpurgeable curse. Tank keeps gryphon and boss cones facing outside.","横浪从空档走过；点名地面留到空处，避追踪球路线，无法驱散的诅咒靠持续治疗。坦克把狮鹫和首领正面朝外。")
},{
m("Tether and late overlap","连线与终场重叠","Two linked players move together; separating raises damage. Late fight adds a large gryphon and a rotating safe sector; focus it while matching movement to the gap, never cross the damaging wedge for uptime.","两名连线者保持近距离同步移动，距离过远会加伤。低血出现额外大狮鹫与旋转安全扇区；优先清鸟，跟安全缺口移动，勿为输出踩进伤害区。")
})
set("ci",4,{"Four corners; keep pulsing lightning off each other; tank blocks cleave and stomps.","四角分站，个人电圈不碰队友；坦克格挡横扫与踩踏。"},nil,{
m("Cleave Shock","电击横扫与个人雷圈","Optional guardian. Assign one player per corner of the central square. Block the shock cleave on tank; afterwards each player pulses lightning, so keep individuals far enough that no other character occupies their circle. Healer covers all four, tank holds facing.","隐藏守卫。一人一个中央方形角点，坦克挡电斩。随后全员带持续电击圈，彼此不要踩进对方圈内，治疗保持覆盖四人。坦克固定朝向格挡重击和踩踏。")
})
set("ci",5,{"Stay off traps; after meteor teleport, reposition on clean ground and reacquire.","躲地面陷阱；陨石传送后重新找安全地面。"},nil,{
m("Trap array and meteor teleport","陷阱阵列与陨石传送","Optional guardian. Establish four-corner spacing; traps are laid around the arena. On meteor teleport old traps are removed, but a new set follows. Wait to identify safe tiles before closing in, tank re-taunts and blocks heavy.","隐藏守卫。四角疏散，场上会出现陷阱。陨石传送时清除旧陷阱，之后重新布置；先找干净地面再靠近，坦克重新嘲讽并挡重击。")
})
set("ci",6,{"Tank blocks; marked player leads pursuing orb along edge, nobody touches blast.","坦克挡盾击；追踪球点名带外，其他人远离爆炸。"},nil,{
m("Shield strikes and chasing orb","盾击与追踪球","Optional guardian. Hold the middle safely with players spaced. Block shield heavies; marked player steers the pursuing orb to unused ground, away from healer and allies; others allow space to escape as it detonates.","隐藏守卫。全队分散、坦克守中央格挡盾击。追踪点名把球引向未使用地面，离治疗和队友远些，爆炸时留撤离通道。")
})
set("ci",7,{"Tank faces Mind Blast away; kite orbs; shield means burn the supplying tentacle.","心灵冲击朝外；带球离队；起盾先杀供盾触手。"},nil,{
m("Hidden encounter / tentacle shield","隐藏终局 / 触手护盾","After the guardians and main finale, enter the secret portal. Face the mind attack away, spread personal tracking orbs. When Z'Baza moves and gains immunity near a tentacle, kill the contributing tentacle before using boss ultimates; advance only through safe floor.","完成守卫和主线尾王后进隐藏传送门。坦克保持心灵攻击朝外，点名球带开。首领移到触手旁起盾时先转火对应触手，不要向免疫本体交大招；走位避持续范围。")
})
set("ci",8,{"Block fast shield heavy; pull S'zarzo outside its banner near half health.","快速盾击格挡；约半血军旗落下时把首领拉离旗圈。"},nil,{
m("Shield swing / banner","盾牌横扫 / 军旗","This is a miniboss, not a separate banner-enabled HM. Tank holds facing away; if a non-tank gets the rapid heavy, roll it. Around half health move S'zarzo out of its ground banner and establish a new safe stack.","支线小首领没有独立HM旗。坦克固定朝向，非坦克遭快速重击要翻滚；约半血放军旗后把首领拉出范围，全队重新定位。")
})
-- Earthen Root Enclave
rename("ed",4,"Scalded Roots")
set("ed",1,{"Block heavy and heal absorb; hide behind stone twice at burst; interrupt petrifying beams from Stone Atronachs.","挡重击抬吸收；爆发找石墙遮挡；分工打断岩石元素石化射线。"},{"HM: avoid rolling heavy into enrage; same mechanics hit much harder, protect cover routes.","HM：重击不要乱翻触发狂暴，先抬吸收，保留躲石墙路线。"},{
m("Heavy attack / heal check","重击 / 治疗吸收","Tank block and self-heal through the absorption; healer tops up. Rolling the heavy enrages the boss. Keep teammates out of tank's path when following ground stomp circles.","坦克格挡重击并自疗解除治疗吸收，奶妈补足。翻滚重击会使首领狂暴；追踪砸地圈沿坦克路线移动，队友不要站坦克旁。"),
m("Cover explosions","石墙遮挡爆炸","At roughly 80, 60, 30%, the boss leaves the floor. Look for raised stone and align the rock between yourself and the boss; after a detonation immediately spot and move to next cover.","约八成、六成、三成血首领离场，找到升起石墙，让石墙挡住自己与首领。一次爆炸后立刻观察下一块石墙并移动。"),
m("Stone Atronachs / Rock Tornado","岩石元素 / 岩石风暴","After cover phases kill the stone atronachs. Their channeled beam slows then stuns; interrupt it before petrification. Tank or healer covers interrupts on far adds while DPS focuses one; late tornado requires group healing.","遮挡阶段后出现岩石元素，引导射线逐渐减速至眩晕，及时打断。坦克或治疗负责远处断法，输出集火一只。尾段岩石风暴持续伤害需要团疗。")
},{
m("Same mechanics, more pressure","机制相同，伤害提高","No verified additional encounter mechanic beyond increased pressure. Do not voluntarily enrage the boss by evading its heal-check heavy; mitigate and remove absorb. Use defensive ultimates after the last cover phase; clear dangerous adds if needed.","未证实独有新增机制，主要是伤害与压力上升。重击治疗吸收尽量格挡并抬掉，不要主动翻滚触发狂暴。最后一次躲石后安排团队减伤，危险增援应及时清。")
})
set("ed",2,{"Kill Fauns before they enter trees; if possessed destroy tree; group adds, avoid permanent roots.","羊人进树前击杀；已附体先破红树；聚怪躲永久根圈。"},{"HM: extra graft-root senches and bear, kill them away from traversal routes.","HM：腐根猫与熊更多，死前拉边，避免根圈封场。"},{
m("Faun / possessed tree","羊人与附体树","Kill the faun before it possesses a tree. Do not interrupt its harmless preparation if that would shorten the kill window. If it reaches a tree, attack the possessed tree first to extract the faun, then finish it.","羊人进树前优先击杀；准备附体的引导无直接伤害，贸然打断会浪费击杀窗口。已进树则先拆附体红树把羊人打出来，再杀。"),
m("Graft-Root Senche / Distributaries","腐根猫与分体","Their deaths leave persistent root circles; tank place them so the arena remains traversable. Around 70 and 40%, boss splits in three; control the dangerous targets, coordinate focus and avoid overlapping circles.","腐根猫死亡留下持续根须圈，坦克提前拉到场边以保留通道。约七成和四成血分成三只分体，坦克控住，输出顺次集中火力。")
},{
m("More root beasts","更多腐根野兽","Each phase adds three senches rather than two plus a graft-root bear. Their death hazards compete for space, so tank moves them to existing edges and DDs pace damage until clear.","每阶段猫从两只变三只，并加一只腐根熊；它们死亡会更多占地，坦克尽量拉到边缘空处，输出清完再压血。")
})
set("ed",3,{"Bash lightning pillars; block marked wolves, face breath away; bait bear charge through stone pillars.","打断雷柱；点名狼扑格挡，熊吐息朝外；红线冲锋撞石柱。"},{"HM: eight wolves instead of three, more lightning pillars; bear breath cannot be dodged.","HM：狼从3只变8只、雷柱更多；熊吐息必须格挡并抬血。"},{
m("Human form / exploding pillars","人形 / 石柱爆炸","Avoid expanding pillar circles and block shrapnel afterward. Tank faces ordinary heavy attacks away. After first bear phase the boss gains lightning waves; give each other space and maintain healing.","石柱扩张圈躲开，爆炸后注意飞石格挡；重击坦克接。首轮熊形态后出现雷波，分散避免重叠并保持治疗。"),
m("Lightning pillars / exploding wolves","雷柱 / 自爆狼","Kill lightning pillars or interrupt their casting first. Overhead mark identifies the player chased by wolves; block each wolf impact rather than rolling through teammates.","优先打断并摧毁雷柱。头顶标记是被狼群追逐的队员；各次撞击要格挡，别拖狼横穿队友。"),
m("Malicious Mauling / bear breath","恶意撕咬冲锋 / 雷息","Two bear transitions; health jumps up as the form changes, so follow current health rather than assuming lost progress. If the red charge line targets you, align it through a stone pillar. Tank turns breath away and blocks with heals.","两次变熊时首领会回血，按实际血量处理。红线冲锋点到谁就把线路对准石柱以摧毁它；坦克将雷息朝外，格挡同时抬血。")
},{
m("Eight wolves / stronger breath","八只狼 / 高伤雷息","More lightning pillars and eight wolves per phase rather than three; distribute interrupts. Bear lightning breath cannot be dodged. Tank layers block, mitigation and self heals; healer focuses tank until breath ends.","雷柱更频繁，狼每阶段由3只增至8只，分配打断。熊雷息无法翻滚规避；坦克叠减伤、格挡并自疗，治疗优先照看坦克。")
})
set("ed",4,{"Block fire cone, kite persistent fire; taunt and kill two wolves.","格挡火焰锥形，火圈带边；接两只火狼。"},nil,{
m("Fire cone / fire wolves","火焰锥形 / 火狼","Optional Scalded Roots. Ground fires follow current positions, so step out and leave the center free. Tank holds cone away from group and picks up summoned fire wolves before DDs cleave; interrupt when convenient.","可选 Scalded Roots。脚下火圈移动躲开，中央留空。坦克锥形朝外并接两只召唤火狼，输出顺劈；看到引导可打断。")
})
set("ed",5,{"Block descending water orb; stand outside lightning donut band.","头顶水球落下时格挡；站雷电甜甜圈的安全内外侧。"},nil,{
m("Water orb / Lightning Swirl","水球 / 雷电环","Optional guardian: water sphere floats over you and drops; time the block as it reaches you. Lightning donut appears around boss and elsewhere; stand in safe center or outside ring rather than within the damaging band.","隐藏守卫：头顶浮现水球，落下来时格挡。雷电甜甜圈在首领与场地出现，站安全内圈或外圈，不踩电环本身。")
})
set("ed",6,{"Kite large laser AoEs backwards; retake after teleport; keep frontal directed away.","大型追踪射线向后风筝；瞬移后回嘲；小射线及正面朝外。"},nil,{
m("Indrik guardian / lasers","英德里克守卫 / 射线","Optional Jodoro is summoned by activating three altars reached along cliff paths. Kite large laser effects backwards away from the group, keep small aimed beams on tank. When Jodoro teleports to the edge, reacquire and check frontal cleave before closing.","隐藏英德里克 Jodoro：沿山崖路线激活三座祭坛。大追踪射线沿空处后退风筝，小射线坦克承受；首领传送到场边后重新嘲讽，确认正面锥形，勿盲追。")
})
-- Graven Deep
rename("gd",1,"Mzugru, the Security Drone")
rename("gd",5,"Xzyviian, Defense Crawler")
rename("gd",6,"Chralzak, Sphere 9402-A")
set("gd",1,{"Wait out shield; leave lightning and spinning contact zone.","电盾免疫停手；躲雷圈、离旋转区域。"},nil,{
m("Security Drone / Shield Generator","安保无人机 / 护盾发生器","Secret boss in Security Depot, summoned by the console sequence. Stay clear of active shock floor and spinning effects; tank blocks and holds facing; when shield reduces damage, save burst for a usable target. Defeat grants shared protection buff.","隐藏安全仓库内按顺序操作控制装置召唤。避开电场与旋转伤害；坦克固定朝向按重击格挡，护盾阶段保留爆发。击杀可获得团队保护增益。")
})
set("gd",2,{"Poison synergy seals Pangrit holes; avoid charge and teleport blast; kill mirrored add before explosion.","毒协同封蜥蜴洞；躲冲锋和传送爆炸；分身自爆前击杀。"},{"HM: faster burrow and teleport hazards; dedicate poison coverage, focus clone before it detonates.","HM：封洞与传送压力更高；分区封洞，优先击杀低血分身。"},{
m("Pangrit burrows / poison synergy","Pangrit 洞穴与毒协同","Before boss appears, obtain poison from Pangrits and press the synergy on each burrow opening. Repeat during combat when more Pangrits arrive. Never let poison expire on you; close the nearest open hole rather than dropping randomly.","开战前蜥蜴会给玩家中毒，带毒到冒怪洞口按协同封洞才能召唤首领。战斗中再刷洞仍然尽快封，不要随意丢毒或拖到中毒结束。"),
m("Charge / teleport / mirror","冲锋 / 传送 / 镜像","Step aside of charge lines and expanding teleport impact. Tank re-taunts after movement and avoids facing group. Low-health mirror explodes shortly if left alone, so DDs change targets while tank watches heavy windup.","冲刺线与传送前扩张爆炸立刻横移。首领位移后坦克再嘲讽并朝外；低血分身出现立即转火否则自爆，坦克仍要盯本体重击。")
},{
m("Higher tempo","更密集的封洞与位移","No unique extra mechanic was confirmed; speed and damage are higher. Assign separate burrow coverage, keep tank clear of allies during repeated charges, and remove each mirror promptly.","未确认其他专属机制，主要是频率与伤害加强。预先分区封洞，连续冲刺时坦克不带朝向扫队友，分身出现即击杀。")
})
set("gd",3,{"Intercept bright-blue Skeletal Sacrifices; retreat from stomp, stack for targeted meteors.","蓝色献祭骷髅截杀；砸地退开，流星阶段集合治疗。"},{"HM: 3 blue sacrifices instead of 2; slam spreads in three T-shaped lanes.","HM：每波蓝献祭骷髅2变3；砸地三条T形线路，横移。"},{
m("Skeletal Sacrifices","蓝色献祭骷髅","Ordinary skeletons are cleave targets. Bright blue ones rush to Varzunon and increase his size and damage on arrival. DDs interrupt their approach by killing them; tank gathers others without turning frontal strikes into group.","普通骷髅拉近顺劈；蓝光骷髅会跑向首领，接触会让首领变大加伤。输出优先截杀，坦克固定首领朝向并接普通怪。"),
m("Stomp / blue meteors","砸地 / 蓝色流星","Leave boss-centered stomp. Meteors hit individuals directly rather than stacking overlapping AoEs; group within healer coverage to survive their impact.","离开首领砸地半径。蓝色流星直接攻击个人，不是叠圈，队友保持治疗覆盖共同抬血。")
},{
m("T-shaped barrage / extra sacrifice","T形地面轰击 / 额外献祭","Overhead smash triggers three T-shaped lines of ground circles; move into adjacent clear lane. Three blue skeletal sacrifices per wave rather than two require coordinated target priority.","头顶砸击后出现三条T形地面圆圈，横移到安全空档。每波蓝色献祭骷髅从2只增到3只，全队明确集火击杀顺序。")
})
set("gd",4,{"Sea Orbs must never touch floor; light attack upward. Turn character away from fear skull; chase stolen golden soul.","灵魂球不可落地，远程轻击托起；恐惧骷髅背对；追金魂取回。"},{"HM: 4 Sea Orbs, 2 souls stolen; wait at 80/30% before pushing split until souls return; graves spawn on death.","HM：4球、双人追魂；80/30%等追魂完成再压分场；死人出墓碑。"},{
m("Sea Orb","海之球（落地团灭）","Two floating orbs sink over time in Veteran. Assign lane watchers with ranged attacks and hit them whenever low to reset height. An orb hitting the floor can wipe everybody. Backup covers missed casts, movement and soul retrieval.","非HM两个漂浮灵魂球会下坠，提前安排远程轻击按半场看球，低了马上击打托起；落地是灭团机制。被点名、转场或追魂时由备用看球者接手。"),
m("Fear / Sundered Soul","恐惧 / 灵魂撕裂","When the boss speaks then summons the ominous skull fear, turn the character away from the threat; ordinary break-free is not a solution. Sundered Soul applies damage and disables normal healing; follow the escaped golden ghost and collect your own soul promptly.","首领喊话后出现恐惧提示时让角色背对骷髅方向，不能指望挣脱。被抽魂会受持续伤害且难受疗，马上追自己的金色幽魂取回。"),
m("Shades and solo realm","四角幻影与单人转场","Approximately 75 and 25%, each member takes one corner shade and interrupts. At 50% inside Zelvraak's realm, collect healing ghosts, kill Fractured Souls heading toward the center to weaken the returning Colossus, and avoid the middle impact zone. Upon return, tank secures Flesh Colossus and DDs remove it before pushing while maintaining orb duty.","约七成半与四分之一血，四人一人一个角落打断吟唱；半血进入领域各自碰回血幽灵，清往中央跑的 Fractured Souls 以削弱回场血肉巨像，勿进中央爆炸区。回场坦克接血肉巨像，输出先杀，仍需安排看球。"),
m("Tank Cleave / Inferno","坦克扇形 / 地狱火","Tank holds long cone directed outside; everyone else stays out. Move from ice pools and healer prepares sustained group heals for consecutive projectiles.","坦克保持长锥形向外，不让扫队友。及时移出冰池，治疗对连续火焰投射物提前铺团疗。")
},{
m("Four Sea Orbs / dual Sundered Soul","四球与双抽魂","Four orbs replace two. Tank can handle two with ranged direct attacks, healer watches two others; when healer is stolen, assign available DD as backup. Two non-tanks lose souls at once. Wait around 80% and 30% until souls return before pushing 75 and 25% shade splits.","HM四球替代两球。坦克可用远程直伤接管两球、治疗看两球；奶被抽魂时由未点名输出补位。两非坦克同时被抽魂。约80%、30%先停首领输出等两人归魂，再打进75%、25%四角分裂。"),
m("Death penalty and ability theft","死亡惩罚与技能偷取","Death in main phase creates a grave that spawns enemies until revival. The boss gains a defensive skill as well as normal stolen offense: sorcerer/dragonknight shields, necromancer healing summons, templar/nightblade/warden healing ground effects. Break shields, kill healing summons, drag boss away from healing circles. The source predates subclassing; later class mappings not verified.","本体阶段队友死亡会出墓碑不断生怪，复活后消失。HM除普通偷来的进攻技能外，还偷防御技能：法师/龙骑盾、死灵治疗召唤、圣殿/夜刃/守望者回血圈。破盾、先杀治疗怪、拉离回血圈。资料早于职业副分类更新，其它职业映射尚未核实。")
})
set("gd",5,{"Block strikes, avoid fire meteors and landing area when crawler jumps.","挡重击，避火陨石与构装体跃起后的落地圈。"},nil,{
m("Mortar impacts / jump","迫击伤害 / 跳跃","Optional crawler reached through laser traps. Don't stand in fire meteors; when it jumps, leave the old location and give the new landing room. Tank repositions and aims cone away; pressure adds only when safe.","隐藏首领需过激光陷阱；躲火陨石，跳跃时离开旧位置并预留落点。坦克重新定位将锥形朝外，先安全再输出。")
})
set("gd",6,{"Avoid shock and moving spheres; use block on aimed heavy.","避电圈与游走球；正面重击格挡。"},nil,{
m("Sphere guardian","球体守卫","Optional encounter. Watch shock bursts and moving hazards; leave open pathways around the sphere and keep its facing on tank. Exact current attack labels are not verified.","隐藏守卫。躲电击爆发和移动危险，在球体周围留通道，坦克接仇恨并定朝向。当前版本技能标签未核验。")
})
-- Bal Sunnar
set("bs",1,{"Teleport lanes sidestep; boss immune at 65/45/20%; clear shades and adds instead of pushing.","横躲传送长条，65/45/20%免疫转火小怪。"},{"HM: every player carries poison, do not overlap; execute has shadow lanes from room edges.","HM：全队个人毒圈不能重叠；斩杀注意边缘分身扫长条。"},{
m("Teleport / poison blast","闪现长条 / 毒爆","When Kovan ports to a wall, watch his facing and run perpendicular to his long rectangular attack; look for the second port before moving back in. Leave expanding boss-centered poison circle.","首领闪到场边时观察朝向，向长条矩形伤害垂直方向移动；第二次传送和长条也躲完再回来。首领脚下毒圈扩张时立即离开。"),
m("Shadow phase","暗影阶段","Near 65, 45 and 20% boss goes immune in the middle. Tank gathers new enemies, DDs clear them, healer keeps team grouped; watch boss reappearance rather than continuing to hit the immune body.","约65%、45%、20%进入中央免疫阶段；坦克聚怪，输出清增援，奶妈团疗。等待首领重新出现再压血，不要打无敌本体。")
},{
m("Poison phase / execute lanes","全员毒圈 / 斩杀长条","Personal poison follows each player and cannot be purged; soft-spread in healing range, never overlap. At execute, shaded copies around the edge cast teleport-style lanes; reserve an escape route while attacking.","全队带不可净化的跟身毒圈，治疗覆盖内分散，切忌重叠。尾段边缘分身重复长条攻击，提前观察缺口，安全走位后继续输出。")
})
set("bs",2,{"Red rune = Seeking Flame pursues you; kite along empty edge; avoid Lava Pillar circles.","红符文=追踪火焰，风筝到空地；躲岩浆柱。"},nil,{
m("Seeking Flame / Lava Pillars","追踪火焰 / 岩浆柱","Optional Urvel Drath. Red floating rune marks the player chased by slow fire; avoid using an ally as a path, because contact detonates the flame. Move away from expanding pillars. The captive Beexilko gradually breaks loose and briefly stuns the boss; use that opening.","可选 Urvel Drath。头顶红符文对应慢速追踪火焰，火焰碰到玩家会炸，沿空边风筝，别绕到队友身上。离开向外展开的岩浆柱。被困 Beexilko 会逐渐恢复，挣脱后短暂晕住首领，利用窗口输出。")
})
set("bs",3,{"Interrupt Darklight Orbs on player tethers; 70/40% stay in safe light, bait puddles at boss light then move. Heal tank beam.","断暗光球玩家连线；70/40% 先在首领亮区放圈再换光；抬坦克射线。"},{"HM: three sustained tank beams instead of one; reserve strong mitigation and heals.","HM：坦克三条射线替代一条，提前保留减伤与高强度治疗。"},{
m("Darklight Orbs / Darklight Ray","暗光球 / 暗光射线","Orbs appear at the edge and tether to players (not to boss). Immediately interrupt each orb's channel, which destroys it; if you cannot interrupt, kill it before its tether kills the victim. Bring a ranged interrupt.","场边暗光球会连到玩家，不是连首领。立即断球引导，打断即自毁；无法打断时在连线杀人前击毁。推荐带远程打断。"),
m("Darkness phase","黑暗阶段","Near 70 and 40%, darkness outside a few illuminated circles is lethal. First gather in the light beside boss, wait for lasting hazards to be dropped, then leave together for the NPC's light as boss moves away. Tank controls adds; nobody chases outside illumination.","约70%/40%全场变黑，亮区外危险。先在首领旁亮区诱导地池生成，然后随首领离开迅速转到友方 NPC 光区。坦克控增援，任何人别追进黑暗。"),
m("Tank beam","坦克持续射线","After each blackout, Roksa channels a sustained beam at tank which cannot be interrupted. Block/mitigate, keep the healer's strongest single-target coverage and wait for it to finish before repositioning.","黑暗结束后首领不可打断地持续照射坦克。坦克格挡减伤，奶妈优先单抬，射线结束再换位。")
},{
m("Three beams","三条射线","Three beams hit tank simultaneously rather than one. Organize healer cooldowns and tank defensive skills in advance, keep visibility and distance workable. Other players interrupt remaining orbs instead of entering the beam.","HM坦克同时承受三条而非一条射线。提前排奶妈技能与坦克减伤，保持治疗视线；其他人看好暗光球而非靠近射线。")
})
set("bs",4,{"70/35% Poison Storm: heal until time-stop synergy, burst stunned adds; taunt Peryite's Glory.","70/35%毒风先团疗，时间停止协同后清怪；接 Peryite's Glory 绿泥。"},{"HM: adds immune until time stops; red rune Skeever chases player, kite and kill it (not tauntable).","HM：小怪停时外无敌；红符文老鼠追人，风筝尽快杀，嘲讽无效。"},{
m("Poison Storm / time-stop synergy","毒风 / 时间停止","At around 70 and 35%, damage covers the arena. Stay within heals and activate time-stop when offered. Poison clears and adds are stunned; commit burst here, not while their resistance is active.","约70%和35%巨大毒风覆盖全场，先集合团疗抢救。时间停止协同出现立即使用；毒风解除且增援被控，预留大招集中清掉。"),
m("Peryite's Glory","佩伊特之荣增援","Tank taunts green blobs and collects them where they can be cleaved safely. Spare enough damage to remove them before pushing thresholds; keep marked poison circles away from allies.","坦克把绿色泥怪聚好顺带清除。伤害不足时先清怪再压阶段，个人毒伤圈不要带进队友。")
},{
m("Invulnerable adds / Skeever","免疫增援 / 追踪鼠","Adds now cannot be injured outside the stop window. A red-rune player may be chased by a rat; lead it away and call DDs to kill it before it reaches you. Taunt does not retarget it; crowd control can help.","增援在时间停止窗口外无敌。红符文鼠追人的玩家沿空地风筝，其他人转火，在老鼠接触前杀掉；嘲讽无效，减速/控制有帮助。")
})
-- Scrivener's Hall; the game activity achievement identifies Riftmaster Naqri (Ritemaster is a guide alternate spelling).
set("sh",1,{"Hidden Codex: follow rune shot to shelf, destroy two books; interrupt red ghost, block white heavy; soak green Literature.","彩符找书架毁两本书；红灵打断、白灵重击格挡；绿文学圈进人分担。"},{"HM: two Unstable Literature circles; tank and healer each block one.","HM：双不稳定文献圈，坦克和治疗各站一圈格挡。"},{
m("Freezing Code","冻结法典","Spinning books throw ice along the ground. Tank pulls Naqri away from the storm; other players watch the intermittent projectiles and keep safe lanes to bookshelves.","旋转书群会向外发冰弹。坦克将首领移出书风暴，其他人留意间歇落点并保持找书架通道畅通。"),
m("Hidden Codex / colored spirits","隐藏法典 / 彩色书灵","Around 80, 55, 35%, floating rune book points a colored bolt at shelves. Follow the path and destroy two hidden books before repeated attacks ramp. Red ghost channel: bash. Green personal effect: mitigate/roll at burst. Pale spirit heavy: block, it ignores dodge.","约80/55/35%浮书会向书架发彩色轨迹；找书者循轨迹毁掉两本隐藏书，阻止持续攻击加伤。红书灵引导打断，绿跟身圈爆炸时减伤/翻滚，浅色书灵的重击必须格挡。"),
m("Unstable Literature","不稳定文献","A growing green pool requires a player inside before it bursts. Tank or a sturdy designated player enters and blocks; do not leave it empty while readers are searching.","绿色扩张分摊圈需要一人在爆炸前进去。坦克或事先指定承伤者进圈格挡；其他人在找书时也不能漏圈。")
},{
m("Double Unstable Literature","双不稳定文献","Two simultaneous circles replace one; tank and healer (or agreed durable player) each claim one and block. Keep the other members available to follow hidden-book bolts.","HM 一圈变两圈。坦克和治疗（或约定承伤者）各进一圈格挡，输出仍留人去追隐藏法典。")
})
set("sh",2,{"Tank moves boss along edge, avoid lasting lava; two lasers separate; inhale run straight to wall.","坦克沿边放岩浆，双射线分路；吸气时朝外墙跑。"},{"HM: four laser targets; 40/20% Iron Atronachs; stomp green bugs before they hatch.","HM：四人射线；40/20%铁元素先接先杀；绿虫未孵化就踩。"},{
m("Lava Pools / Poison Cone","永久岩浆池 / 毒锥","After burrowing, old boss location becomes permanent lava. Keep Ozezan at outer edge and overlap successive pools near wall when safe. Tank points poison cone away from group so players can occupy the clean side.","首领钻地后旧位置留长时间岩浆，坦克沿墙固定首领，尽可能重叠旧火区边缘，保护中间。毒锥朝外，队友站干净侧。"),
m("Lasers / Suction","射线 / 吸气","Two random players kite beams in separate directions. When inhaling pulls everyone inward, run directly away toward the outer wall using clear ground; do not let the pull drag you across lava.","两名射线点名者分别走各自方向，勿交叉。吸气将全员拉向中间时，马上通过干净路线背离首领跑向外墙，别被拉进岩浆。"),
m("Evolved Broodlings","孵化的小虫","Prioritize caster adds with ranged fire, interrupt their casts. Walking over small green bugs prevents later pressure; leave dangerous pools as they form.","远程火焰虫读条优先打断；踩过绿色小虫可以防止后续压力，持续注意新岩浆落点。")
},{
m("Four lasers / Iron Atronachs / Green Bugs","四射线 / 铁元素 / 孵化绿虫","All four are chased by lasers: agree four lanes before pull. At 40 and 20% an Iron Atronach appears; tank taunts and turns it away, DDs clear it before another is triggered. Green bugs hatch into additional threats, so stomp them promptly.","四人同时被追踪射线点名，开打前分好四路。约40%/20%铁元素进场，坦克接住朝外、输出先杀，别叠第二只。绿虫在HM会孵化增援，看到马上踩。")
})
set("sh",3,{"Enraged Lamikhai into frost; two tripwire targets stay inside circles, nobody crosses line; kill meteors fast.","狂暴 Lamikhai 引进冰；绊线双人别离圈、所有人不得穿线；陨石先打。"},{"HM: fire rain persists in final room; place tightly at unused edge, preserve meteor routes.","HM：最后房间永久火雨，靠边紧放，留陨石路线。"},{
m("Lamikhai / Fire Rain","巨蛛 Lamikhai / 火雨","Tank faces spider outward. Red curse players drop lingering fire at unused edge. When spider becomes red and furious, lead it into a frost trap. On chamber change move promptly together through door; don't linger clearing corridor spiders.","坦克把巨蛛面朝外；红色标记者去场边放持久火雨。巨蛛变红狂暴时引进冰陷阱。转场全队尽快穿门，不为清走廊小蜘蛛停留。"),
m("Trip Wire","绊线双圈","Two growing circles settle onto floor; each linked player must remain in their own circle until the link expires. Leaving a circle kills linked players; anyone crossing the line also triggers lethal damage. Drop circles along same edge, close but not overlapping, without cutting room in half.","两名玩家出现扩张圈，固定后必须各留在自己的圈直到绊线消失。任一人离圈会杀死连线双方；任何队员穿过线也会触发致命伤害。提前把双圈放在同一边缘、靠近但不重叠，不横切全场。"),
m("Returning spider and captives","蜘蛛回场与抓人","Lamikhai returns when Valinna leaves around 55%; keep old tripwire paths clear while dragging her to frost. Kill spawned spiders immediately because they web and drag party members; free the captive before pushing.","约55% Valinna 离开，Lamikhai 回来，带进冰面时看绊线。大蜘蛛会束缚拖走队友，出现第一时间转火救人。"),
m("Final meteor / knockback","终场陨石 / 击退","Final platform has an edge drop; fight facing inward and immediately switch to the meteor. Failure causes strong knockback even if damage is survivable. Healer keeps all players stable during cone and fire overlaps.","最后平台可坠落，站位别背向悬崖。陨石出现马上集火，否则即便格挡活着也可能被击飞坠落；火焰、锥形重叠时团疗。")
},{
m("Permanent Fire Rain","永久火雨","In final room fire rain persists. Pre-plan tightly spaced edge placements and a clean path to kill meteors. Do not move tripwire placement through fire or another player.","尾房火雨不消失。先约定边缘紧凑落点与通往陨石的干净路线，带绊线不能穿越已放火区和队友。")
})
set("sh",4,{"20 treasure chests summon Cartoqueen; kill totems and break protective pillars; dodge three fire waves.","20箱召藏宝女王；杀图腾破护柱，躲三道火浪。"},nil,{
m("Treasure chamber / Cartoqueen","藏宝房 / Cartoqueen","Optional treasure-room encounter after opening 20 chests. Tank faces claws away and retakes after teleports. Move between the three flame-wave lanes; avoid fireball DoT pools and portal rocks.","藏宝房开满20箱召出隐藏首领。坦克把爪击朝外，传送后回嘲。连续三道火浪从空档躲，避开火球残留地面及传送门落石。"),
m("Fireball totems and protective barrier","火球图腾与保护墙","Destroy the fireball totems to suppress ranged pressure. When barrier blocks boss damage, switch to the supporting pillars; resume on the boss only after the barrier disappears.","火球图腾出现先拆以减轻远程压力；保护墙出现首领不可攻击，转火支撑柱，墙消后再打本体。")
})
-- Oathsworn Pit
set("op",1,{"Field of Blades = ice spikes; clear Blood adds, avoid standing in pools.","Field of Blades 冰刺离开，清 Blood 血液增援。"},nil,{
m("Field of Blades / Blood","刀刃之地 / 血液怪","Optional encounter started through Totem of Blood. Leave ice spikes; DDs cleave the small Blood adds without requiring tank to turn boss. The optional reward improves survival.","激活血图腾召隐藏首领。离开地面冰刺；小血怪由输出范围清，不需要坦克转动首领。完成获得生存增益。")
})
set("op",2,{"Keep Rethelros apart from Malthil; Protective Totem first; three Cinder Shots spread and block.","驯兽师与 Malthil 狼分开；先破保护图腾；三火线分散格挡。"},{"HM: Cinder Shot targets every player; keep four lanes, spread then move fires away.","HM：四人全点燃烬线；各留线路，挡后移出火地。"},{
m("Separate pair / Protective Totem","双目标隔离 / 保护图腾","Malthil and Rethelros enrage near each other; since Rethelros is ranged, tank pulls wolf far enough away. Totem makes both immune: everyone switches to break it. When wolf fixates randomly, target kites away from Rethelros until normal aggro returns.","双首领靠近会狂暴，驯兽师是远程，坦克把狼拉远。保护图腾使双怪免疫，全队先破图腾。狼随机追人时点名者风筝，勿把狼带向驯兽师。"),
m("Directed Volley / Bear Trap","定向箭雨 / 捕兽夹","Leave successive volley circles; keep routes clear of small traps, because being rooted can prevent escape. Three Cinder Shot lines target individuals: spread and block at impact, then move off the Bon Fire left under feet.","离开连续落点箭雨；注意小夹子，踩后被定住可能来不及撤。燃烬射击点三人形成火线，分散后格挡命中，再移离脚下火堆。")
},{
m("Four Cinder Shot targets","四条燃烬射击","Everyone is targeted, not just three. Reserve a distinct direction for tank without joining the pair. Higher-health totems must be removed immediately before pushing.","由三人变为四人全点，坦克也要有独立路线并维持双首领隔离；图腾血更高，出现后仍优先拆。")
})
set("op",3,{"Kill Spirit of Conquest before healing boss or light matching brazier; chain archers.","征服之灵到火盆前杀掉，或点亮对应火盆；拉聚幽灵弓手。"},nil,{
m("Spirit of Conquest / Barbed Rain","征服之灵 / 倒钩箭雨","Optional Totem of Conquest encounter. In Veteran, four ghosts head toward braziers. If they arrive unchecked they heal boss; kill them en route or light the indicated brazier to remove one. Avoid Barbed Rain circles; chain spectral archers for cleave.","隐藏征服图腾战。老兵四个幽灵会跑向火盆，未处理到达会给首领回血。途中击杀或点燃标红火盆可消灭对应幽灵。躲倒钩箭雨，拉聚幽灵弓手范围清。")
})
set("op",4,{"Watch Retrieve/Hurl Axe both directions; kill Cindermoths, break Heat Blast shield.","飞斧取回和投掷双向都躲；杀燃烬蛾，破 Heat Blast 盾。"},{"HM: same attack pattern, tougher moths and doubled shield pressure; reserve burst for them.","HM：机制相同但蛾和盾明显更厚，保留爆发清蛾破盾。"},{
m("Retrieve Axe / Hurl Axe","取斧 / 掷斧","Tank positions center, no player between boss and corner axe. Red line and face toward a player signal throw; sidestep or roll perpendicular. Fire cone may swing with axe targeting; don't follow it into the group.","坦克守中央，其他人不站首领与角落斧头之间。红线朝向某人时侧移或翻滚，飞斧来回都伤。火焰锥可能随取斧掷斧转向，勿贴着正面追。"),
m("Cindermoth / Explosive Barrels","燃烬蛾 / 炸药桶","Kill tracking moth before contact. Its explosion near barrels triggers persistent ground fire, making space progressively scarce. Avoid positioning around a barrel at marked times.","追踪蛾撞到人自爆，靠桶爆炸会点燃永久火地。蛾出现马上集火，远离桶再处理点名，注意保留中央。"),
m("Heat Blast / merge","热浪护盾 / 合体","Until ~70%, Anthelmir teleports and shields himself while firing shards. Switch to break the Heat Blast shield and block or dodge remaining projectiles. They merge when Construct reaches 70%; then continue axe and moth handling.","约70%前施法者 Anthelmir 传送起盾并射碎片。输出切过去破 Heat Blast 护盾，格挡/躲碎片；构装体到七成两者合体，再继续处理斧与蛾。")
},{
m("Durable moths and shields","更耐打的蛾与护盾","Adds and shield are much tougher on HM. Do not push boss through wave before clearing moths, and preserve damage for shield. No verified extra unique phase.","HM蛾和护盾更厚，切勿压血到多波小怪叠加，留爆发破盾；未核实其他专属阶段。")
})
set("op",5,{"Block personal Meteor on impact; clear fire adds, activate forge to summon ally if desired.","脚下陨石落地时挡；清火元素，可用炉火召友方元素。"},nil,{
m("Meteor / forge atronachs","陨石 / 熔炉元素","Optional Totem of War fight. Block personal meteors rather than standing stunned. Tank blocks heavy, team removes hostile fire atronachs. Interactive fires can create helpful allies; don't neglect spacing.","隐藏战争图腾战。每人脚下陨石落地时格挡，别被晕住；坦克挡重击，其他人清敌对火元素。炉火可召友方元素，仍须分散落点。")
})
set("op",6,{"Wildfire players ignite separate tile routes; remember red-cross meteor tiles; at half health leave floor, kill two side bosses.","野火分路逐格放；记红十字流星地砖；半血撤侧室杀两名小首领。"},{"HM: three non-tank Wildfire carriers; three simultaneous side bosses; each player has Molten Pillar tether.","HM：除坦克外三人野火，半血三个侧首领，每人熔岩柱连线。"},{
m("Emblazoned Strike / Wildfire","炽焰重砸 / 野火","Start near outer corner with tank directing Twin Fires away. Ground strike ignites tiles and follows with two Wildfire targets; they step through their own tile routes, not across group or used floor.","开场坦克靠外角，双火锥朝外。炽焰重砸点燃地砖后两人被野火跟身，各沿独立路线逐格点亮，勿穿人群或走进已燃烧砖。"),
m("Meteor Call / Furnace","流星召唤 / 熔炉","Red plus signs preview future eruption locations; memorize safe tiles because explosion may lack another warning. At 50% furnace ignites entire arena; move to opened side room. Two side bosses in Veteran; return only when clear. Use fires at furnaces to form a friendly Iron Atronach if desired.","红加号预告后续爆炸砖，记住安全砖，因为爆炸时可能没有第二次红圈。半血熔炉点燃全场，马上撤到打开的侧室。老兵同时两名小首领，清掉才能返回；可搬炉火打造友方铁元素。"),
m("Faenalir / Nilborwen / Maerolor","三名侧室首领","Faenalir: block both shield passes, stay near your own Molten Pillar tether. Nilborwen: stand in gap of Elemental Cross. Maerolor: bash Fire Slice channel and avoid frontal Fire Wave and Incineration field. Keep moving from stalactite impacts.","Faenalir：盾投掷和返回都挡，别远离自家熔岩柱连线。Nilborwen：元素十字找安全缺口。Maerolor：断 Fire Slice 火焰引导，躲正面火浪与焚烧圈。脚下落石持续移动。")
},{
m("Three routes / three side bosses","三路野火 / 三首领","Every non-tank gets Wildfire; plan three directions and wider persistent strike/meteor areas. At 50% all three minibosses overlap; each player gets own molten pillar tether, keep distance within it and don't drag one through others. Assign interrupts and focus one target.","除坦克外全员野火，预先安排三路；重砸与流星范围更大。半血三名小首领同时出现，每个人都被熔岩柱连线，勿超距离导致爆炸，也勿拖线穿队友；分配打断并集火一只。")
})
-- Bedlam Veil
set("bv",1,{"Spread Sharp Glass to rim; pull Blind Path Glazier to stop Reinforcement (ordinary bash fails); heal Hindered absorb.","Sharp Glass 玻璃放边；拉拽玻璃匠断强化（普通打断无效）；抬 Hindered 吸收。"},{"HM: same mechanics deal greater damage; manage bleed and heal absorb, keep center clean.","HM：同机制伤害大幅增加，持续抬流血与治疗吸收，中央留空。"},{
m("Sharp Glass / Gaping Wound","尖玻璃 / 裂伤","DDs and healer travel outward for large personal Sharp Glass circles and leave the residue at edge. Return to center once safe. Many attacks apply damaging Gaping Wound; use heals over time, dodge the dropping glass when possible.","个人大圈出现将尖玻璃带到边缘落地，安全后回中央。多种攻击附加裂伤持续伤害，提前持续治疗，能躲玻璃落地就翻滚。"),
m("Hindered / Reinforcement","治疗吸收 / 强化","Tank may receive Hindered, a healing absorption. Focus healing until cleared. Blind Path Glazier channels Reinforcement to make target immune; use pull/chain to break it (normal interrupt does not work) then kill it. Glass Fragment's Blinding Salvo can also be interrupted by pull.","坦克遭 Hindered 治疗吸收需集中抬掉。Blind Path Glazier 玻璃匠引导强化使目标无敌，需拉拽技能断引导（普通打断无效），优先击杀；碎片的致盲齐射也可拉拽打断。")
},{
m("Higher boss and bleed pressure","增强压力","No verified unique extra mechanic. Protect tank from Hindered and ensure DDs never stack persistent glass on the center. Preserve throughput by keeping everyone in healing range.","暂无证实专属新机制。优先抬坦克吸收，确保玻璃落点不铺中央，其余人分散但保持治疗覆盖。")
})
set("bv",2,{"Break purple Grasping Scream stun and run out; all block shade Terrorizing Strike; 80/60/40% side phases.","紫色 Grasping Scream 解控出圈；全员挡分身 Terrorizing Strike；80/60/40%分阶段。"},{"HM: same phases, higher pressure; surviving adds accumulate, kill them before pushing.","HM：阶段相同，压力更大；增援持续刷新，及时清怪再推进。"},{
m("Shade / Grasping Scream / Terrorizing Strike","幻影 / 抓握尖啸 / 恐怖打击","Purple bolts stun each player before boss-centered explosion; break free then immediately exit. Darkshard's untargetable shade copies abilities at random targets, including delayed Terrorizing Strike, so even healer/DD may need to block heavy.","紫弹眩晕全员随后脚下大爆炸，挣脱立即出圈。不可选中的幻影随机复制施法包括延迟重击，因此治疗和输出也要准备格挡。"),
m("80/60/40% side encounters","三轮副首领","Darkshard disappears when health crosses these thresholds; first Maxus, then Champion of Atrocity, finally Argonian Behemoth. They use the listed encounter mechanics, and their adds continue appearing later. Tank holds below the hanging figures, DDs focus side boss before pushing more damage.","约八成、六成、四成血首领退场依次释放 Maxus、Champion of Atrocity、Argonian Behemoth。分别按下列策略应对；其召唤物之后还会出现。坦克在悬挂目标下接怪，输出先杀阶段副首领。")
},{
m("Escalating overlap","增援叠压","Reviewed guide reports same mechanics at higher damage. Keep stamina for the purple stun and copied heavy on return; clear persistent adds rather than racing into next phase.","核验资料未显示专属新增招式。回场一定留解控和挡重击耐力，清理持续出现的增援，避免急压阶段。")
})
set("bv",3,{"80% phase: Necrotic Orb kite; Maxus copies self-explode, kill at range.","80%阶段：坏死球追人沿边走；Maxus 两种分身自爆，尽早杀。"},nil,{
m("Multiply / Necrotic Orb","分裂 / 坏死球","This is a Darkshard subphase, not separate HM. Orb chases and slows marked player; move continuously until gone. Maxus the Militant uses flame and may self-explode; Elementalist teleports and leaves electric Thunder Thrall area. Both must be removed away from teammates.","Darkshard 阶段分身，不具备独立HM。坏死球追踪并减速，点名持续移动。近战 Maxus the Militant 用火攻且自爆；Maxus the Elementalist 传送并留 Thunder Thrall 电区，也会自爆。分别清掉，别在爆炸附近站。")
})
set("bv",4,{"60% phase: kill Hoarvor at obelisk or toss poison; glowing golden pillar repels spiders; kill webspinners.","60%阶段：虫死在蛛网柱旁或丢毒囊；金光柱避小蜘蛛；先杀织网者。"},nil,{
m("Obelisks / Enrage","石柱 / 狂暴","Darkshard's second sub-boss. Five obelisks begin webbed. Kill hoarvors close or throw the dropped poison-grenade synergy at a webbed pillar; all five cleared stuns Champion and strips red Enrage. Keep at least two clear to provide spare safe pillars.","第二阶段副首领。初始五柱被蛛网覆盖；引虫到柱旁杀或用其尸体毒囊协同扔向封柱。五柱全开会击晕首领并取消红色狂暴。至少留两根已解锁柱备选。"),
m("Spiderlings / Webspinner / Void Lurcher","小蜘蛛 / 织网者 / 虚空树怪","Run into golden pillar glow to dispel spiderlings. Kill webspinners before they re-cover obelisks. X-shaped portal's Lurcher targets nearest player; roll its incoming heavy even if tank has just taunted. Move from personal lightning circles.","小蜘蛛追人时进金光柱范围驱散；织网者出现立即杀避免重新封柱。X形传送门出现的树怪会重击最近队员，即便后来坦克嘲了也要准备躲。离开脚下电圈。")
})
set("bv",5,{"40% phase: kill venomcaller; cleanse poison pool; kill ONE minder and stay under surviving shield for scream.","40%阶段：先杀毒法，踩净化池；只杀一护卫，留另一护盾躲吼。"},nil,{
m("Venomcaller / Poison flowers","毒法 / 毒花","Darkshard's third sub-boss. Move away from poison flowers; prioritize the caster that detonates them. Affected players rush to a cleansing pool, staying clear of blooming areas.","第三阶段副首领。毒花预警立即撤离，优先击杀会引爆毒花的施法者。中毒者到净化池解除，途中避开新毒花。"),
m("Minders and scream","护卫与尖叫","Kill exactly one minder when two spawn; surviving minder forms shelter. Whole party stands beneath it until the scream ends. Do not interrupt the scream or cleave the shelter, then resume boss.","两护卫出现只杀一名，余下一名撑盾。全队进护盾等吼叫结束，不要打断吼或误杀提供护盾者，结束才回打。")
})
set("bv",6,{"Gleaming Deluge roll through or use gap; avoid Piercing Beam; kill both Glass Remnants when split.","Gleaming Deluge 滚浪或找缝；躲穿刺光束；分场杀双玻璃残影。"},{"HM: same mechanisms, higher damage; conserve stamina and empty routes for dense waves.","HM：同机制增伤，尾段频密波浪，预留翻滚耐力与安全路线。"},{
m("Blind Shard / Gleaming Deluge / Piercing Beam","盲目碎片 / 光潮 / 穿刺光束","Look toward the glass shards to see waves early, find a gap or time a roll through. Piercing Beam closes a lane. Tank holds frontal Smack away; if puzzle charms were obtained, Ocular Disperser helps waves and Zephyrys Obscuris helps barrier lanes.","观察碎片发波方向，提前走缺口或翻滚穿过光潮。穿刺射线封住一条路。坦克让正面 Smack 朝外；若解过谜题，可用 Ocular Disperser 抗浪、Zephyrys Obscuris 开通道。"),
m("Glass Remnants / Mirrorplasm","玻璃残影 / 镜浆","Both Remnants must die before boss returns; block their Blinding Salvo. Kite Mirrorplasm target circles away, kill adds not piling hazards. Waves increase as health falls; keep central route for each successive crossing.","双残影必须全杀本体才回场，致盲齐射格挡；镜浆点名落圈带离，及时清增援。随血量下降波浪越来越多，给下一轮穿越留通道。")
},{
m("No separate phase rule verified","无已核实额外阶段规则","Reviewed source reports same mechanics with greater damage. Maintain mobility, shield/heal before crossing repeated waves, and avoid attempting revives within beam lanes.","资料提示机制不变、伤害提高。连续波浪前先盾/抬血，保留移动资源，不在射线路线上复活队友。")
})
-- Exiled Redoubt (Hyperioxes Update 51)
set("er",1,{"Stay close to Paratius; avoid outgoing/return shield; kill Skeletal Protectors 50/30%.","全队近战站位限制冲锋；躲去返双盾；50/30%先杀骷髅护卫。"},nil,{
m("Shield and charge","盾击与冲锋","Optional miniboss. Tank holds frontal facing; block or roll both passes of shield, stay within close range to prevent long charges. Reposition each time he moves.","可选首领。坦克将正面朝外，投盾出去和回来均格挡或翻滚，保持近距离避免冲锋，位移后重新找安全面。"),
m("Skeletal Protectors","骷髅护卫","At 50 and 30%, skeleton protectors appear. Tank secures them, DDs remove them immediately and resume boss. Defeating this miniboss grants group benefit.","半血与三成血出现骷髅护卫，坦克接住，输出优先杀，再回打本体。击杀可选首领取得团队增益。")
})
set("er",2,{"Purge Death Knell, avoid Spike Traps; after add phase yellow Execute needs two players stacked.","净化 Death Knell 丧钟、避尖刺；增援死后黄处决两人分摊。"},{"HM: Execute requires ALL FOUR alive and stacked on marked yellow circle, not two.","HM：黄色 Execute 必须四人全进圈，不能只两人分摊。"},{
m("Laceration / Death Knell","割裂 / 丧钟","Tank handles sequence of hits then frontal heavy and healing absorb; block/roll appropriately and healer clears absorb. Death Knell victim needs purge or persistent dedicated heals. Keep spikes clear of stack.","坦克处理连续打击后锥形重击/治疗吸收，格挡或翻滚，奶妈抬掉吸收。丧钟点名及时净化或集中持续治疗，别让尖刺封集合点。"),
m("Shadow Ward / Swirling Darkblade","暗影屏障 / 旋转暗刃","Around 80, 50, 30%, lasting spike traps narrow the room, boss dashes away immune and enemies spawn. Avoid blade field and kill adds first; tank directs Albus Torturer Blood Frenzy away. Prepare for Execute immediately after last add dies.","约八成、半血、三成，尖刺占地、首领冲走无敌并召怪。避暗刃范围，先杀小怪；坦克把 Albus Torturer 的血怒锥朝外。最后只怪死掉马上准备处决。"),
m("Execute","处决（黄圈）","After adds, a yellow circle selects one member. Non-HM: at least the victim and one ally must stand together to survive Oblivion damage. Below 30% this repeats even without add transition. Leave persistent damage pools before stacking.","小怪死后随机一人黄圈。非HM被点名者与另一人一起站圈分担湮灭伤害。三成以下没有转场也会反复处决；集合地点必须干净。")
},{
m("Four-player Execute","全员处决分摊","HM Execute needs all four group members stacked on the yellow target, not two. Alert on add deaths and low-health repeat casts; if somebody dies, prioritize legal safe revive before next Execute as it cannot be tanked by two teammates.","HM 处决必须四人全部集合在黄圈，不是普通老兵两个人。小怪死亡与低血反复点名时马上报集合。有人倒地要在下一次处决前择安全机会复活，否则人数不足极易灭团。")
})
set("er",3,{"Avoid flying furniture and Reanimating Shards; break stun before heavy, tank re-taunts.","避飞家具与复生碎片；眩晕先解再挡重击。"},nil,{
m("Furniture / Reanimating Shards","家具投掷 / 复生碎片","Optional docent. Watch floating objects for landing zones; icy circle targets a non-tank, move clear. If hit and stunned, break immediately before follow-up heavy. Maintain stamina for block and break-free.","隐藏首领。观察升起的家具落点，非坦克脚下出现冰区就撤。被晕先解控防后续重击无防御，留耐力格挡和解控。")
})
set("er",4,{"Storm Bolt farthest bait outside; Iron Charge mounted 90/66/45% everyone into Icy Dome, chain spiders; heal Blackspine Curse.","远端引 Storm Bolt；90/66/45%骑马全员进冰罩拉蜘蛛；抬黑刺诅咒。"},{"HM: below 40% kill three Inferno Simulacrums; two chasing Coruscating Orbs kite away.","HM：40%以下杀三幻象；双追踪雷球由远程拉走。"},{
m("Storm Bolt / Lightning Rod Slam","风暴雷击 / 雷杖重砸","Designated ranged player stays furthest to bait the large lightning pool away from team. Anyone inside causes party damage; step out immediately. Tank blocks heavy and allies move from spawned Lightning Strikes.","指定远程保持最远位引雷池远离队伍，只要有人站池里全队就挨电，所有人马上移开。坦克格挡重砸，其他人躲脚下落雷。"),
m("Blackspine Curse / Racing Flames","黑刺诅咒 / 奔腾火焰","Curse lasts with renewed healing absorption, transfers if its victim dies. Healer keeps victim high and does not let them run out of range. Leave fiery ground waves from the tank's frontal channel.","诅咒持续反复施加治疗吸收，目标死亡会转给另一人。奶妈优先抬目标，点名者别脱离视线。坦克正面持续火攻朝外，其他人躲辐射火线。"),
m("Iron Charge / Icy Dome","骑马冲锋 / 冰霜护罩","At about 90, 66 and 45%, horse-mounted boss becomes immune and summons Iron Atronach Spiders. Find Lucilla's Icy Dome immediately; tank chains spiders inside where they cannot combust and take extra damage. Do not cross horse paths.","约90%、66%、45% 骑马免疫并出铁元素蜘蛛，全员快速找 Lucilla 冰罩；坦克拉蜘蛛进罩，此时才不会自爆且受更多伤害，输出集中清。别横穿骑马路径。")
},{
m("Simulacrums / Coruscating Orbs","幻象 / 追踪雷球","Below 40% the three vulnerable Simulacrums channel Inferno projectiles: remove them promptly. Two pursuing orbs select nearest players and ramp damage; ranged player can acquire and kite outside while others keep path clear.","40%以下会额外出现三只低血幻象，引导地狱火，优先打掉。另有两追踪雷球追最近人且伤害上升，让远程主动靠近引外圈，其他人留足走位通道。")
})
set("er",5,{"Kill teleport clone; avoid snaring volleys; heal or block Overwhelming Sorrow.","杀传送分身；避减速投射物；全员格挡或团抬无尽悲伤。"},nil,{
m("Overwhelming Sorrow / clone","无尽悲伤 / 分身","Optional mini. Eliana leaves a clone when moving; switch damage briefly and recover boss taunt. Her consecutive group projectiles during Overwhelming Sorrow require block/heals; stay away from sorrow pools and avoid snaring casts.","可选小首领。瞬移留分身立刻转火，坦克重新接本体。Overwhelming Sorrow 连续全队投射物需要格挡或团疗，远离悲伤池与减速扇形。")
})
set("er",6,{"Stop boss damage until each Atronach orb is picked up for 15s; Icy Flash block; Thunderstrike spread+block.","元素死球协同持15秒；一球未消勿拾第二；冰闪全挡，雷击全分散格挡。"},{"HM: same orb schedule at higher pressure; assign one holder per orb and stop boss push between spawns.","HM：按出怪血线控输出，单人单球，上一球未处理勿推进。"},{
m("Elemental Infusion / Summon Atronachs","元素灌注 / 元素召唤","Boss gains fire at 95%, frost at 65%, lightning at 32%. Fire adds: 95/88/80/70; frost: 65/55/50/45; storm: 32/22/16/5 percent. Tank gathers one add at a time; DDs stop boss when it approaches next threshold and clear the add.","95%灌火，65%灌冰，32%灌雷；火元素95/88/80/70%，冰65/55/50/45%，雷32/22/16/5%出怪。坦克接元素，输出控住本体血线、逐次清。"),
m("Elemental orb synergy","元素死球（地上全团递增伤害）","Killing each elemental leaves a damaging orb. A designated member picks up via synergy and holds it until it dissipates after ~15s. Only one orb per player: picking another drops the old one. If carrier dies the orb drops again; collect promptly before revive. Fire carrier damages nearby players; frost slows; lightning hurts more.","元素死亡掉球，若无人拾取全队持续加伤。指定玩家按协同拾球持续约15秒等消失。一人只能持一球，拾第二球会把旧球丢回地上。持球者倒地先迅速补捡再复活。火球近身伤害要远离队友；冰减速、雷高伤要抬。"),
m("Icy Flash / Thunderstrike / Fire Storm","冰闪 / 雷击 / 火风暴","Fire tornadoes remain on floor, give them room. At frost infusion, heavy indicators on every player mean Icy Flash; block. After shock infusion, Thunderstrike hits all players repeatedly with splash: separate and block, then regroup when clear. Don't overlap tank spinning chase or returning sword paths.","火龙卷持续不消，空出通道。冰灌注后全员出重击标记即 Icy Flash，全部格挡；雷阶段 Thunderstrike 周期性点全员且有范围溅射，彼此分散格挡，结束再集合。坦克旋风追击与回旋剑线路也要避开。")
},{
m("HM execution discipline","HM 高压拾球","No extra unique attack name verified; increased health and damage make orb waves dangerous. Assign one holder and backup per spawn. Pause damage at thresholds until previous orb is handled; use defensive cooldowns through overlap rather than attempting an uncontrolled burn.","未证实独有招式；血量、伤害提高使元素球压力放大。每轮指定一名接球和备选。上一球未处理先停压血，重叠阶段优先减伤而非硬斩。")
})
-- Lep Seclusa
set("ls",1,{"Avoid Lewin Frey's lightning form burst; block knockback; resume on safe floor.","雷形态爆发格挡防击退；地面雷躲开再输出。"},nil,{
m("Lightning Form","雷电形态","Optional Lewin Frey. When boss explodes into Lightning Form, block knockback, move away from sweeping lightning and resume damage as defenses fall. Tank faces aim away and healer covers scattered players.","可选 Lewin Frey。首领雷电形态转换时格挡爆发防击退，避开持续雷电与横扫，等减伤降低再爆发；坦克面向朝外，治疗覆盖散开的人。")
})
set("ls",2,{"Noxious Boulder tank aims at unpulled Duneripper; break sight behind rock; bash corner traps.","坦克毒石撞未开战沙兽；岩石挡毒爆和连线；传送到角落马上打断陷阱。"},{"HM: Dunerippers 80/50/40%; clear by aiming boulders before 30% enrage; more add overlap.","HM：80/50/40%出沙兽，毒石先杀，30%狂暴前别压过。"},{
m("Noxious Boulder / Monstrous Duneripper","毒性巨石 / 巨型沙兽","Tank aims projectile toward idle Dunerippers, which the boulder can instantly kill before they are engaged. Stay off its line. Veteran Dunerippers at about 70 and 40%; do not pull them manually. If accidentally engaged, taunt, avoid cone and heal heavy bleed.","坦克把 Noxious Boulder 毒石射向未被开战的沙兽，成功可直接杀掉；其他人不站轨迹。非HM约70、40%出怪，别主动打沙兽。误开则接仇恨、躲正面并抬重击流血。"),
m("Hunter's Trap / Whirlwind / Piercing Dervish","猎人陷阱 / 旋风 / 穿刺回旋","When Garvin vanishes, look to the corners and interrupt setup. Block or roll Whirlwind and heal veteran Trauma absorb. Side-step front and rear Piercing Dervish lanes, keep boss facing stable.","猎人消失立即看四角，找到就打断布陷阱。旋风重击格挡或翻滚，中 Trauma 治疗吸收需抬掉。Piercing Dervish 前后扫击从侧面躲，坦克不乱转朝向。"),
m("Venom link / Venom Eruption","毒连线 / 毒爆","Linked players use a rock to break sight between each other. Boss-wide eruption instead requires stone between you and Garvin. Kill/interrupt add casters before boss pushes more thresholds.","毒线连接两玩家时让岩石隔两人；毒爆则让岩石隔自己和 Garvin。增援法师打断并先清，别连续压入多个阶段。")
},{
m("Three Dunerippers / enrage","三沙兽 / 狂暴","HM Dunerippers at about 80, 50 and 40%. Slow DPS after 40 and wait for Noxious Boulder to remove last, before Garvin's 30% scream enrages surviving beasts. Keep Storm Mages and Infusers interrupted in overlap.","HM约80%、50%、40%依次沙兽。40%后控制输出等毒石撞死最后一只，30% Garvin 尖叫会使存活沙兽狂暴。重叠期雷法与灌注者不断打断。")
})
set("ls",3,{"Repair ballistae, destroy four siege engines; block charged arrow and avoid bomb paths.","修弩炮拆四敌炮；格挡蓄力箭，避炸弹。"},nil,{
m("Ballista encounter / landing","弩炮阶段 / 下地","Shooting the enemy weapons with repaired ballistae brings Malthoras down. Coordinate one operator while others clear threats. After he destroys the ballistae, fight on ground; block charged arrow and avoid volleys and bombs; spreading prevents damage overlap.","修复弩炮摧毁四敌炮迫使首领下地；指定操作人员，其余清威胁。弩炮被毁后正常地面战，重蓄力箭格挡，自行离开箭雨炸弹落点。")
})
set("ls",4,{"Follow Charge Away to prevent Chain Pull; block Brand and Alcunar; gryphon bombers dodge, kill adds.","跟冲锋防锁链；挡 Brand 与 Alcunar 狮鹫扑击；躲轰炸先清增援。"},{"HM: Wing Gust lightning leaves splash DoT; spread affected player; block Brand amid overlaps.","HM：翼风雷击持续伤害会溅射，点名分开；重叠期仍挡 Brand。"},{
m("Charge Away / Chain Pull / Brand","冲锋离场 / 锁链 / 烙印","Tank follows each charge so Noriwen stays in melee range; if pulled, heal or cleanse the severe fire DoT. Brand is a block-only heavy, not a roll mechanic. Keep non-tanks outside frontal.","坦克紧跟每次冲锋保持近战，锁链拉回后及时净化或抬剧烈火伤。Brand 烙印必须格挡，不能翻滚替代；其他人不站正面。"),
m("Alcunar and Gryphon Bombers","狮鹫 Alcunar / 轰炸狮鹫","Near 70 and 20%, Noriwen rushes to Alcunar; block pecks and strikes and stay off platform edges. After half health Gryphon Bombers can drop fire rather than dive. Give the diving line space and avoid burning areas.","约70%和20%首领冲向狮鹫 Alcunar，格挡啄击横扫且勿背靠平台边。半血后轰炸狮鹫不只俯冲还会落火弹，躲路径和落点。")
},{
m("Wing Gust splash","翼风雷伤溅射","Wing Gust swipes create moving lightning. In HM the attached DoT spreads damage around the struck player: do not overlap others if hit. Keep tank mitigation and group healing ready for Brand and bird strikes.","翼风扇出移动雷击，HM被雷击中者持续伤害会溅射周围，立即与别人分开。重叠首领重击和狮鹫时保持坦克减伤、团疗。")
})
set("ls",5,{"Dodge flame waves; untargetable Heat Wave clone faces player, steer away; kill Shalk.","躲火浪；免疫 Heat Wave 分身点人锥形朝外；杀甲虫。"},nil,{
m("Heat Wave / clones","热浪 / 分身","Optional encounter. An untargetable clone casts Heat Wave toward a random player and summons a Shalk. Keep the cone away from teammates; avoid successive flame waves, kill the Shalk and resume on actual target when vulnerable.","隐藏首领。不可选中分身对随机玩家引导 Heat Wave 并召甲虫。锥形朝空处，连续火浪找空档，甲虫出现优先杀，等正确目标可打再输出。")
})
set("ls",6,{"Arcane Planemeld shifts R-L-R at 80/50/30%; keep boss inside safe lane; Forbidden Knowledge roll not block.","奥术界墙80/50/30%右左右；首领留在安全道；禁忌知识翻滚不可格挡。"},{"HM: narrower safe lane, Quick Strike drains 5% resources per tick, Wing Gust splashes; continuous lane below 20%.","HM：安全道更窄，Quick Strike 每跳抽5%双资源，翼风会溅射；20%以下不停换边。"},{
m("Reality Fracture / Quick Strike","现实断裂 / 快速打击","Tank only: block unavoidable heavy Reality Fracture (cannot dodge) and keep its nearby damage away from others. Veteran unblocked Quick Strike frontal drains resources, so block and avoid tank front.","坦克挡 Reality Fracture 不可翻滚的重击，附近范围勿碰队友。老兵 Quick Strike 正面未格挡会抽双资源，坦克格挡，队员远离正面。"),
m("Arcane Planemeld / Forbidden Knowledge","奥术界墙 / 禁忌知识","Only central lane safely traversable. At 80% it shifts right; 50% left; 30% right. Tank drags boss while following lane, since boss in Planemeld becomes untargetable and casts a volley that cannot be blocked. Time roll if casts, then get boss into lane. Below 20% lane keeps shifting.","只有两界墙中间通道可站。80%向右，50%向左，30%向右；坦克把首领跟通道拖动，首领在界墙内会免疫且释放不可格挡的符文刀，发生时翻滚并把首领拉回通道。20%以下持续往返。"),
m("Arcane Hulk / Wraith and Alcunar","奥术巨怪/幽灵 / Alcunar","After each wall finishes, boss teleports and one large plus three small adds spawn. Tank takes dangerous heavy and chains small adds, DDs focus big one. Block Alcunar during add and execute phases; avoid Wing Gust waves and tentacle area impacts.","界墙移到边后首领离场，出现一大三小增援；坦克接巨怪/幽灵重击并拉小怪，输出先杀大怪。增援和尾段挡狮鹫扑击，避翼风雷浪和触手击退。")
},{
m("Smaller lane / Wing Gust / drain","窄通道 / 翼风 / 资源消耗","Safe lane narrows further. Unblocked Quick Strike drains 5% each tick rather than Veteran's 3%; tank block, conserve sustain. Wing Gust debuff now hurts neighbors, so spread after hits. Continuous 20% movement takes precedence over casting and revives.","安全走道比老兵进一步收窄，Quick Strike 未挡每跳抽双资源从3%增到5%；坦克保持格挡和续航。翼风点中会溅射，中了勿靠队友。20%不停换道，先走位再输出和复活。")
})
-- Naj-Caldeesh
set("nc",1,{"Bone Armor = tank guide into active saw blade; kill Bone Effigy totems before Soul Storm; break ghost pull.","骨甲无敌拉过移动锯刃破；Soul Storm 前先拆骨像图腾；鬼拉人立刻解控。"},{"HM: saw blades are lethal; activate pads without crossing saw path; never miss totem.","HM：锯刃碰撞可秒杀，踩机关后沿侧面走；图腾绝不能漏。"},{
m("Arena traps / Bone Armor","机关 / 骨甲无敌","Pressure plates activate saw blades or ranged fire hazards. When Bone Armor shields boss, tank places him in an active saw's track while standing aside, removing immunity. Other players preserve a safe path rather than following boss across blades.","压板触发锯刃或远程火机关。首领起骨甲无敌时坦克把他带入正在移动的锯刃路线，自己在侧面，锯中破甲。队友不要穿锯路线追本体。"),
m("Bone Effigy / Soul Storm","骨像图腾 / 灵魂风暴","Always kill Bone Effigy totems before the skull-centered Soul Storm grows to cover arena; surviving totems can cause a wipe. Clear Haunting Specters and break control that pulls you onto traps. Tank taunts Skeletal Berserkers and points their Blood Frenzy out, DDs kill archers.","骨像图腾出现优先击杀，Soul Storm 中央骷髅大圈扩及全场时留图腾可能团灭。清 Haunting Specter，鬼魂把人拉向机关时马上解控。坦克接骷髅狂战士血怒锥朝外，输出清弓手。")
},{
m("Deadly saw blades","致命锯刃","HM blades are lethal to players, so plan trap activation and a clear flank before baiting the boss. Do not revive a teammate in blade route. The source does not establish other new HM-only attacks; higher pressure makes totem priority essential.","HM锯刃可直接秒玩家，开机关前确认安全侧翼，把首领带过去而非自己踩锯。锯路上不要复活；其它专属招式未证实，图腾必须及时击杀。")
})
set("nc",2,{"Separate possessed statues: lethal Fatal Pools make enemies immune; block expanding Spreading Corruption rings; never touch skull tethers.","石像分开死，致命池会让敌人无敌；扩散腐化环格挡；勿踩中心骷髅连线。"},{"HM: tighter pool management; exact extra HM-only timing not verified; prioritize separating statues and blocking.","HM：池区管理更严格，新增时间点未核实；分开石像、格挡扩散环。"},{
m("Possession / Fatal Pool","附身 / 致命池","When boss disappears and possesses statues, kill them away from each other; each death makes a Fatal Pool that grants nearby enemies immunity. Tank keeps boss or other statues outside those circles and rotates around perimeter. All active statues cleared returns boss.","首领退场附身石像，分别拉开击杀；每只死亡留致命池让其他敌人无敌。坦克把本体/存活石像拉离池沿场边移动，全部清理才回场。"),
m("Death Essence / Sentinel Tether / Pulsating Ring","中央死亡精华 / 守卫连线 / 脉动环","At around 75, 50, 30% the skull moves to the center and links active statues with damaging lines. Never walk through line; block expanding Pulsating Rings rather than assume roll immunity. Around 30% all effects overlap and boss remains; avoid killing statues beside boss, which would make him immune.","约75%、50%、30%骷髅移到中央，用连线连接活石像，不能横穿。扩散脉动伤害逐渐增高，格挡应对，不依赖翻滚。约30%本体和所有机制重叠，不要把石像杀在本体身边让其无敌。")
},{
m("Hard mode: tighter control","HM 控场","Only increased pressure is confirmed, not additional exact numbers or new triggers. Keep each death pool apart, block ring damage, use healer cooldowns for overlaps and slow execute if available safe ground is scarce.","资料可确认压力上升，暂未核验独有新招式/触发数值。每个死池分开放，格挡腐化波，机制重叠时安排团疗减伤，安全地不足就停压本体。")
})
set("nc",3,{"Avoid Bar-Sakka's rim spin; block/purge Vile Maw, heal Trauma from Focused Smash; kite Seeping Viscera and follow moving Vortex.","躲 Bar-Sakka 外圈旋转；巨口格挡净流血，重砸抬 Trauma；内脏池放边，漩涡跟身后。"},{"HM: higher pressure from both forms; keep absorb cleared and preserve clean route; unique added mechanics unverified.","HM：双形态高压，及时抬吸收、留躲漩涡路径；专属新增未核验。"},{
m("Talen-Lah / Bar-Sakka phases","Talen-Lah / Bar-Sakka 双形态","During Talen-Lah, stay inside safe ground avoiding rolling beast at arena rim. Bar-Sakka takes over at about 80 and 50%; from roughly 25% it remains invulnerable alongside Talen-Lah, so finish Talen-Lah. In active Bar-Sakka phase tank blocks Vile Maw then purges bleed; heal through Focused Smash Trauma absorption.","Talen-Lah 阶段避开外圈旋转巨兽，约80%、50% Bar-Sakka 接替，约25%起双方同场且巨兽免疫，应集火 Talen-Lah。Bar-Sakka 活跃形态坦克格挡 Vile Maw 巨口后净化流血，Focused Smash 重砸导致 Trauma 吸收需奶妈集中抬。"),
m("Seeping Viscera / Boulder Roll","渗出内脏 / 滚石","After Focused Smash all players drop lingering Seeping Viscera pools; move to assigned outer positions, then leave. Boulders rebound from walls and split when striking player; avoid by watching their actual direction, not only frontal boss.","Focused Smash 重砸后全员放持久内脏池，分别移向已分配的边缘再离开。滚石碰墙反弹，碰人会分裂；观察整体移动方向，不只看首领正面。"),
m("Vortex","漩涡","Beast selects a player and moves with a vortex, ignoring tank. Move behind its path while avoiding small outward-moving ground effects, tank retakes aggro once it ends.","漩涡选随机人移动时会无视坦克，队员跟在首领背后，同时避开向外移动的小漩涡池；结束后坦克再接嘲讽。")
},{
m("HM healing and area discipline","HM 治疗与落池","Both bosses' health and damage increase. Exact unique HM-only mechanic additions were not independently confirmed. Save tank mitigation and heals to clear absorb before next heavy; never fill the route needed for Vortex.","两者血量与伤害提升；暂未独立核实新增专属机制。坦克/治疗留技能在下一次重击前抬掉吸收，火地和内脏池不要堵死漩涡走位。")
})
-- Black Gem Foundry
set("bgf",1,{"Grappling Web pull: move away before Daedric Explosion; taunt/kill Acid Archer Tyrants with Essence Drain.","蛛网拉人后马上出爆炸圈；接酸箭暴君，杀叠 Essence Drain 抽取的弓手。"},nil,{
m("Grappling Web / Daedric Explosion","蛛网拉拽 / 魔族爆炸","Optional Lyrakta. Web pulls in and slows players; get out of the boss-centered blast area or block if necessary. Spiderlings appear, cleave them without losing sight of archer.","可选 Lyrakta。蛛网拉人且减速，拉到首领旁马上跑出爆炸区，来不及则格挡。清小蜘蛛同时注意弓手。"),
m("Soulbinder Acid Archer Tyrant / Essence Drain","酸箭缚魂暴君 / 精华抽取","Adds around 75, 59, 25%. Archers' stacking Essence Drain quickly overwhelms DDs/healer; tank taunt or DDs switch to remove them. Do not let several archer waves accumulate.","约75/59/25%召增援。弓手持续精华抽取可叠层压死非坦克，坦克嘲讽或输出集火解决。勿一次压进数波弓手。")
})
set("bgf",2,{"Kill Galvanizing Imps and block Charged Lightning; use Galvanizing Blow to clear gems and cleanse Splinters.","电化小鬼先杀，Charged Lightning 连锁重击挡；用电化猛击清宝石和背部碎晶。"},{"HM: 65/30% Rupture yellow safe ring, launch path must be fully clear of crystals/obstacles.","HM：65/30% Rupture 黄内/外环，被抛之前清空途经的宝石与障碍。"},{
m("Galvanizing Imps / Charged Lightning","电化小鬼 / 充能闪电","Imps launch chaining heavy attacks; kill them before next wave. Everyone blocks the hit or avoids standing beside the target. Tank handles Savage Strike healing absorb; healer removes it before subsequent hits.","小鬼重击会连锁波及目标附近队友，优先击杀；所有人格挡或离远点名者。Savage Strike 重击附 Trauma 治疗吸收，奶妈及时抬掉。"),
m("Seismic Splinters / Galvanizing Blow","震裂飞晶 / 电化猛击","Red personal circles drop gems, and the attached Black Gem Splinters DoT ramps (visible crystals on backs). Galvanizing Blow clears both the floor gems and affected players' debuff. Tank deliberately aims cone along planned clear path and through afflicted players when coordinated; Galvanic Charge also cleanses. Healer pre-heals before intentional hit.","全员红圈落晶，背部可见黑晶碎片持续伤害递增。Galvanizing Blow 电化猛击既能清地面晶体，也能清玩家身上碎晶。坦克有计划地把锥形对准通道与需要净化的人，治疗先铺血；Galvanic Charge 冲锋亦可清效果。")
},{
m("Rupture at 65/30%","65/30%破裂","Look for yellow inner or outer ring and move into it. Rupture throws players across arena, collision with a crystal or other obstacle can kill. Before crossing thresholds, aim Galvanizing Blow to remove objects between center and edge and pause DPS if necessary. Rupture also clears Splinters.","看黄色标记安全内环或外环，立即进圈；随后会抛向对侧，途中碰障碍或晶体会死。压过65%、30%前坦克引猛击提前清中心到边的路径，必要时停输出。破裂也会清除碎片DOT。")
})
set("bgf",3,{"Block Staff Smash; heal Essence Drain/Leech; leave Firestorm, clear stone and storm Atronachs.","格挡法杖重砸，抬精华抽取；离开火风暴，清石/雷元素。"},nil,{
m("Staff Smash / summoned elementals","法杖重砸 / 召唤元素","Optional Hynax. Staff Smash applies two Essence drain effects; tank blocks and sustains incoming damage, healer tops up. Leave Firestorm area, collect lesser stone/storm atronachs for cleave before they stack.","隐藏 Hynax。Staff Smash 附带精华抽取效果，坦克格挡并自疗，治疗维持血量。远离火风暴，次级石/雷元素聚好顺劈，别堆积。")
})
set("bgf",4,{"Tank aligns T gems along rim; 80/50/35% kill Pyromancer; stack to group shards, farthest bait Soul Focus through shards.","T形晶池靠边；80/50/35%优先火法；集合出碎晶，最远位引灵魂聚焦射线穿碎晶。"},{"HM: preserve a dedicated beam bait, stagger casts and tank shares line; extra HM-only differences unverified.","HM：固定远端引线，坦克协助分摊；新增专属次数尚未独立证实。"},{
m("Lapidating Bash","晶化重击","Heavy attack leaves T-shaped hazardous lines in boss front and sides. Tank places boss near an edge so T extends into used floor/wall instead of dividing clean center. Others keep off tank-facing area and block sudden impacts.","重击在首领前方和左右留下T形危险晶体。坦克靠场边控制朝向，使T形落在旧地/墙边而不是隔断中央；其他人避开坦克正面与落点。"),
m("Lava Phase / Soulbinder Pyromancer","岩浆阶段 / 缚魂火法","At 80/50/35% lava appears and boss disappears. Switch to the ranged Soulbinder Pyromancer at edge; avoid Flame Walls, tank clusters small adds around caster. Killing it brings boss back; keep out of the large reappearance circle.","80/50/35%岩浆出现，首领离场，马上转火边缘缚魂火法师，躲火墙，坦克把小怪拉去法师旁顺带清理。火法师死本体才回场，躲大落点。"),
m("Black Gem Shards / Soul Focus","黑晶碎片元素 / 灵魂聚焦","Once Pyromancer dies, whole group gathers briefly until the small shard summon circles form, then step out/block. Farthest player baits Soul Focus beam and aims through clustered Shards (they resist player damage). Tank shares beam damage; others continue boss or finish leftovers. Block or avoid Shard Explosion.","火法师死后全员短暂集合引出碎晶召唤圈，落圈出现再离开/格挡。最远玩家引 Soul Focus 射线穿聚集碎晶，它们抗玩家普通伤害；坦克进射线协助分摊，输出打本体或补剩怪。碎晶死亡爆炸要挡或离开。"),
m("Black Gem Barrage / execute","黑晶齐射 / 斩杀","Blue marker means Barrage targets you; walk along unused edge and avoid exploding small circles. Around 35%, either center or outer floor is heated, reposition to remaining cool area. Transference reappearance can knock back, block or leave circle.","头顶蓝标记为连续黑晶齐射，沿未使用的边缘持续移动，别踩爆晶圈。35%左右斩杀中间或外缘二选一变热，转到剩余冷区。Transference 回场爆炸可击退，及时格挡或离圈。")
},{
m("HM beam coordination","HM 射线协调","Trifecta positioning: assign healer farthest and tank beam share, melee DDs remain close through the focused-beam targeting so the healer alone baits it. During side lava phase use safe high stair ground; when Pyromancer dies, gather at the preassigned base of stairs. After shards spawn, step out as they cluster and healer aims beam through them. Unique additional HM-only counts not verified.","三合一推荐治疗保持最远位接线，坦克分担，输出留近战直到治疗被射线选中，勿乱跑抢点。侧边岩浆阶段站干净的高阶台阶，火法死后到指定的台阶底集合出碎晶。碎晶生成后离红圈，由治疗把射线对准它们。额外专属次数未证实。")
})
set("bgf",5,{"Shadow's Gift explosion: move or block; expect teleport to farthest player and re-taunt.","Shadow's Gift 爆炸躲开或格挡；传最远位后回嘲。"},nil,{
m("Shadow's Gift / Teleport Strike","影之赐予 / 瞬移打击","Optional Misura. Its dangerous expanding blast can one-shot DDs, so move to clear ground or block before it bursts. Teleport Strike selects farthest player: tank reacquires facing, DDs clear summoned subordinate enemies.","隐藏 Misura。大爆炸可直接击倒输出，预警出现移出或格挡。Teleport Strike 传最远玩家，坦克重新嘲讽并调整朝向，输出清召唤下属。")
})
set("bgf",6,{"Slam circles move; red Soul Essence block, yellow dodge, green dodge; reveal Refractions and choose missing color; vision holder calls safe tile.","重砸圈马上走；魂红挡黄躲绿滚；穿紫折射，双色找第三色；幻象对应者报安全格。"},{"HM: Acute Enervation must kill the green shade identified by cursed player and heal victim to full; vision caller identifies safe tile.","HM：衰弱点名者报唯一绿影方向，输出杀正确影，奶抬点名满血；幻象报安全格。"},{
m("Soulbinding Slam / Soul Essences","缚魂重砸 / 灵魂精华","Step out of small circles immediately to prevent Essences. Red essence tethers then fires line: victim stands and blocks, others off line. Yellow charges at victim: sidestep or roll. Green charges bombardment: roll it; prevent too many simultaneous green essences.","重砸在全员脚下出圈，立即走出，慢了就新增灵魂。红魂连线后打直线，点名者停住格挡，队友离线；黄魂冲人横移/翻滚；绿魂蓄力轰击需要翻滚，别让多个绿魂叠加。"),
m("Acute Enervation","急性衰弱","A selected player is surrounded by small adds and an expanding red circle. Burst adds before the circle fills; mechanic immediately passes to a second player. Call first/second target, keep healer and DDs close enough to react; don't push boss instead.","点名玩家周围出小怪以及扩张红圈，圈填满前必须杀怪；马上跳到另一名队友，还要再杀一次。喊报点名一、二，治疗输出保持可支援，不能继续贪本体。"),
m("Refraction color puzzle","折射颜色谜题","Run through all purple translucent entities to reveal red/yellow/green. Boss displays two colors; EVERYONE moves to the one color not shown. Do not assume favorite color or follow a player who guesses.","穿过所有透明紫色折射体揭示红黄绿。首领身边显示两种颜色时，所有人必须进没显示的第三种颜色处，别盲猜或跟错人。"),
m("Ominous Vision / Annihilation","不祥幻象 / 湮灭","At about 60% and later, everyone receives individual vision showing animation and safe tile. Agree four tile names before pull; each memorizes own animation/tile. During Annihilation all see animation only; original vision holder calls the correct tile and group moves there promptly.","约60%起不祥幻象给每人一个独立动作和安全地砖。开打前统一四个地砖叫法，各记自己的动作+安全点。湮灭时全员只看到动作，收到对应幻象的人必须报正确砖，全队马上移动。"),
m("Add management","大小增援分工","Kill major adds first; tank handles mage healing absorb, healer restores it. Small add deaths produce Essences unless killed inside matching crystal, so drag the correct color there before cleaving.","大怪优先，法师会给坦克治疗吸收，奶妈抬掉。小怪死亡如果不在同色晶体内会额外生成魂，尽量拉到对应颜色再杀。")
},{
m("Acute Enervation HM call","HM 衰弱报正确分身","Trifecta role guide describes four shades per curse, only the victim sees the green correct shade. First curse at diagonal corners, second cardinal sides. Victim calls exact direction, DDs kill that shade, healer fills victim to full HP before Enervating Deathstroke. Two consecutive targets; repeat. Other version-specific differences unverified.","三合一攻略指出每次衰弱出现四分身，只有被诅咒者看到其中正确的绿色分身。第一轮对角四角、第二轮正四方向。点名者喊方向，输出杀正确绿影，治疗在 Enervating Deathstroke 处决前将目标抬满。连续两位重复。其他版本差异未证实。"),
m("Annihilation recall","湮灭动作与八格回忆","Agree eight directions and recognize four staff animations. Memorize both pose and safe tile in first individual vision; on common recall animation matching yours, immediately call the safe position. Execute purple miniboss before quadrant run where possible.","统一八方位并区分四种持杖动作。个人幻象阶段记动作和安全格，公共回忆阶段看到自己的动作马上报准确方位。分区跑机制前尽可能击杀紫色大型增援。")
})
-- Night Market: event Gilded encounters, no independently selectable HM.
set("nmw",1,{"Mind Blast beam face away; kill Malicious Spheres/Wyrm; 44% Nocturnal's Favor block not roll, two Grave Darkness kite apart.","Mind Blast 朝外；杀恶意球和骨龙；44% Nocturnal's Favor 挡别滚；双暗圈拉开。"},nil,{
m("Mind Blast / Malicious Spheres","心灵冲击 / 恶意法球","Tank aims beam away; kill roaming spheres before they reach the team because detonation stuns. Other players stay on clean flank; do not drag marked attacks through tank.","坦克把 Mind Blast 射线朝外，游荡恶意球移动前优先杀，碰撞爆炸会眩晕。其余人站安全侧，不把点名拖到坦克。"),
m("Bone Wyrm / Cold Snap","骨龙 / 冻结打击","Near 84, 69 and 54%, focus newly spawned Bone Wyrm; interrupt supporting archers. Stand in gaps between Wyrm's frost cones rather than inside their telegraphs.","约84/69/54%出骨龙后马上集火，弓手持续打断。寒霜扇形 Cold Snap 站安全缝隙，不踩红区。"),
m("Shadow Form / Grave Darkness","暗影形态 / 墓地黑暗","At 44%, two closest non-tanks get ramping dark areas: kite them apart left-to-right on assigned lane. Nocturnal's Favor is a projectile heavy that must be blocked, not dodged. Baneful Mark reduces health and healing; immediately focus healing on marked player.","约44%暗影形态，两名最近非坦克被持续增伤黑圈追，沿分开的路线从左到右风筝。Nocturnal's Favor 重击投射物格挡，不能翻滚；Baneful Mark 减生命/受疗，马上集中抬点名。")
})
set("nmg",1,{"Grappling Web pull: exit Daedric Explosion; interrupt Spiderkith Horde heal; kill ensnaring spider, throw Hoarvor sacs on enrage.","蛛网拉人立即出爆炸；打断 Spiderkith Horde 治疗；杀束缚蛛救人；狂暴投虫囊。"},nil,{
m("Grappling Web / Daedric Explosion / Call Lightning","蛛网拉拽 / 魔族爆炸 / 唤雷","All players pulled toward boss; immediately exit growing explosion circle. Lightning circles spawn on players and random floor: stay mobile without blocking others' path. Tank keeps facing away.","拉到首领旁后全员立即跑出扩张爆炸圈。唤雷会出脚下和随机地面，持续移动且不挡队友路线。"),
m("Spiderkith Horde / Ensnaring Spider","蛛族召唤 / 束缚蛛","Interrupt Horde healing channel. Around 75/50/30%, Ensnaring Spider grabs and webs furthest player; DDs immediately kill it to free them. Assign a safe furthest player near teammate coverage.","看到蛛族治疗引导立即打断。约75、50、30%束缚蛛抓最远队员并缠茧拉走，输出马上转火杀蛛救人。远端位保持可支援距离。"),
m("Enraged / Hoarvor sacs","狂暴 / 霍沃虫囊","When red enraged, kill Hoarvors, collect dropped sacs and throw them at boss to end enrage; prioritize over boss damage.","首领变红狂暴时杀霍沃虫，拾取掉落毒囊并扔向首领消狂暴，机制优先于压血。")
})
set("nmm",1,{"Sunburst yellow meteor pair share; red portal 66%, blue 33% one runner; outsiders kill adds and put circles away.","黄色 Sunburst 双人接，66%红门/33%蓝门各一人入，外场清怪、带扩张圈。"},nil,{
m("Calamity / Sunburst / Wrathstorm","灾厄重击 / 日爆 / 怒刃风暴","Tank keeps Calamity cone outward and blocks. Sunburst yellow meteor targets furthest player; another joins or fire remains. Daggers around boss announce Wrathstorm: stand beyond radius or roll through explosion safely.","坦克 Calamity 扇形朝外格挡；Sunburst 黄色陨石点最远玩家，至少再一人进圈，否则留火。首领周围匕首小红圈环绕预告 Wrathstorm，出爆炸范围或准确翻滚。"),
m("Aspect of Rage / Aspect of Sorrow","愤怒化身 / 悲伤化身","Boss flees at 66 and 33%, red portal for Rage then blue portal for Sorrow. One self-sustaining DD enters and defeats the aspect; other three clear outside adds, drop growing circles at edge. If runner dies the portal may reopen after delay; send another when available instead of assuming forced wipe.","66%首领离场红门愤怒化身，33%蓝门悲伤化身。每次一名可自保输出进门击杀对应化身；其余三人外场清怪，扩张点名圈带外边。入门者死亡时传送门可能延时再次出现，有机会再派人，不要贸然重置。")
})
