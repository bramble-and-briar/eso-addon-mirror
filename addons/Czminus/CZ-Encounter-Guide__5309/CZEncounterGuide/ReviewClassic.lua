-- Classic and early DLC dungeon mechanics audit, original bilingual summaries.
-- Titles are observed mechanic descriptions unless source identifies a specific ability.
local A=CZEncounterGuide
local function put(key,i,be,bz,...)
  local b=assert(A.byKey[key].bosses[i]);b.brief={be,bz};b.base={}
  local args={...}
  assert(#args%4==0)
  for j=1,#args,4 do b.base[#b.base+1]={{args[j],args[j+1]},{args[j+2],args[j+3]}} end
end
local function hm(key,i,be,bz,...)
  local b=assert(A.byKey[key].bosses[i]);b.hbrief={be,bz};b.hm={}
  local args={...};assert(#args%4==0)
  for j=1,#args,4 do b.hm[#b.hm+1]={{args[j],args[j+1]},{args[j+2],args[j+3]}} end
end
local function scroll(key,i,achievement,be,bz,detailEn,detailZh)
  hm(key,i,be,bz,"Scroll of Glorious Battle","荣耀之战卷轴", "Activate the scroll before the pull on Veteran for "..achievement..". "..detailEn,"老兵开战前阅读荣耀之战卷轴，完成 "..achievement.." 成就。"..detailZh)
end

put("arx",1,"Snake coils: everyone leaves green poison; interrupt lamia cries.","盘蛇绿毒：全员撤出，否则首领回血；断拉米亚尖叫。",
"Poison Coil","盘绕毒液","When Fanged Menace coils and the ground turns green, every player, including the tank, steps clear. Damage to players inside heals the snake; keep attacking from range only until the pool fades.","首领盘绕身体、地面变绿时，包括坦克在内全队撤出；在毒液中挨伤会让蛇回血，毒池结束前可在外侧远程输出。",
"Whip / Lamia adds","甩尾及拉米亚","Tank faces the tail strike away and blocks. Pull and interrupt the Lamia cries, kill adds together, but keep them off the central poison circle.","坦克将甩尾朝外并格挡；集中拉米亚，打断尖叫，在毒圈外聚怪击杀。")
put("arx",2,"Tank faces lightning breath away; free pinned ally with synergy.","坦克电吐息朝外；队友被电刺钉住，用协同解救。",
"Lightning Breath","闪电吐息","Hold Ganakton still; the directional lightning channel tracks the aggro holder initially. Tank blocks or steps aside, group stays rear and out of the cone.","坦克固定首领，电吐息起手对仇恨目标，格挡或侧移；其余人在背后，不要横穿锥形范围。",
"Shock Pulse / lightning pin","震电脉冲与电刺钉住","Room-wide pulse can stun; refresh healing beforehand. If lightning pins a player, another member approaches and activates the rescue synergy; the pinned player cannot move.","全场电脉冲可致眩晕，提前治疗；若电刺钉住队友，另一人立即靠近使用解救协同，被控者无法自主移动。")
put("arx",3,"DO NOT kill pet snake; during scream stand inside snake shield.","绝不能杀宠物蛇；尖叫时全员进蛇的保护罩。",
"Pet snake / Scream","宠物蛇与尖叫","Sliklenia runs away and screams, damaging the room. The living snake coils elsewhere and produces a dome. All four players enter its shield until the scream ends; do not use cleave that kills the snake.","首领移动到另一处开始全场尖叫，仍存活的宠物蛇会在另一处盘绕产生保护罩；全员立刻进入直至尖叫结束。避免范围输出误杀蛇。",
"Heavy Attack","重击","Tank taunts only Sliklenia, blocks heavy and faces her away. Resume boss damage after moving back from the shelter.","坦克仅嘲讽首领，格挡重击，正面朝外；保护阶段结束再返回稳定位置。")
put("arx",4,"Separate for double lightning splash; block heavy strikes.","双重闪电圈出现立即分散离开内圈；坦克格挡重击。",
"Double Lightning Splash","双重闪电溅射","A selected player receives overlapping inner and outer circles; leave both promptly. Do not stack on the marked player, especially the inner high-damage circle.","随机人脚下出现内外双环，立刻离开两者；不与被点名者重叠，内圈尤其危险。",
"Heavy Attack / Lamia","重击与拉米亚","Tank blocks the hard frontal melee strike and gathers nearby Lamia. DPS clear adds while spreading with enough room to leave circles.","坦克格挡强力近战并集中拉米亚；输出先清小怪且保持间距，给双圈留出撤离空间。")
put("arx",5,"Interrupt ground shake; shield or heal green beam target; lower-health AoE hurts.","打断摇震；绿光束点名者护盾或抬血；低血量范围攻击更强。",
"Shake / Slam","摇震与重砸","Lurcher shakes and begins casting multiple ground hazards; interrupt when possible. Tank blocks its knockback heavy and keeps face away from party; group first deals with Lamias.","树人晃动蓄力、全地生成危险范围时打断；坦克格挡击退重击并朝外，队伍先处理拉米亚。",
"Primal Fire / Enrage","绿光束与狂暴","A green channel drains a chosen player's health; shield and focus heals, not repeated interrupts. Below roughly half health its charged AoE becomes stronger, so retreat promptly from ground danger.","随机绿光束持续抽血；护盾并集中治疗，不要盲目反复打断。约半血后带电狂暴增强范围伤害，及时撤出地面危险。")
put("arx",6,"Tank queen on island; leave debris on island for water, but leave electrified water.","坦克岛上定王；落石时下水，水被电化时立即上岸。",
"Water / lightning","水域与电击","Water becomes electrified when Sellistrix stands in it. Keep her on an island to preserve the water as a safe route; if she enters water, move to dry ground until water is safe.","女王站在水里会让水域带电，坦克将其固定岛上保留安全水路；若她下水则全员上岸等电击结束。",
"Bolt Discharge / falling debris","闪电释放与落石","When ceiling debris begins falling over islands, move the non-tanks into safe water, then return after the discharge; she can shield when positioned on dry ground. Do not remain in a hazardous island or water regardless of current rotation.","天顶落石覆盖岛屿时，非坦克移到安全水域，落石结束后返回；首领在干地时可能有盾。不要机械地留在岛上或水中，先看实际危险颜色。")
scroll("arx",6,"Snake Skinner","HM: read scroll; switch island/water on visual cues.","HM：读卷；看水电与落石切换岛屿、水域。","Water and debris positioning remains the key. Published guide reports higher health but no additional move; current HP not verified.","继续按水域电击与岛屿落石切换；资料指出 HM 仅提高血量，不增加技能；当前精确血量未验证。")

put("blackheart",1,"Fight inside room with wall behind you; spin kick can knock off ledge.","全员进房间背墙作战；旋踢可能直接踢下悬崖。",
"Spin Kick","旋踢击退","Pull Iron-Heel and nearby pirates into the room. No one stands with their back to the door or open ledge; his random leaping kick can knock players off even when blocking.","把首领和附近海盗拉进屋内。全员背靠实墙，绝不背对门口或悬崖；随机跳踢即使格挡也可能造成长距离击飞。",
"Whirlwind / Heavy Attack","旋风斩与重击","Tank blocks heavy, DPS and healer step just outside the spinning weapon circle then return. Kill pulled adds by cleave.","坦克格挡重击，输出与治疗退出旋转武器圈后返回，范围击杀聚集的小怪。")
put("blackheart",2,"Leave vomit cone and long charge line; Atarus grows/heals at low health.","避吐酸扇形与长冲锋线；低血量时首领变大并回血。",
"Acid Puke / Charge","酸液呕吐与冲锋","Tank positions him centrally facing clear space. Non-tanks leave the poison cone; when a long strip appears side-step it, regroup where the ogrim stops. Tank blocks at safe position.","坦克尽量在中间朝向空地。非坦克避酸液锥形；地面长条冲锋预警立即侧移，首领停下后重整站位。",
"Stomp / Enrage","踩踏与狂暴","Large stomp circle causes knockdown: step outside then back. When the ogrim enlarges and recovers health at low HP, continue mechanics rather than assuming the fight has reset.","大脚踩地范围会击倒，退出后返回；低血量时巨怪变大并恢复部分血量，继续原机制，不是战斗重置。")
put("blackheart",3,"Purple glowing hands = Shadow Volley, interrupt immediately; clear harpies.","双手紫光即暗影齐射，立即打断；清鹰身人。",
"Shadow Volley","暗影齐射","When the captain channels with purple hands, bash or ranged-interrupt immediately. Missing it sends a powerful projectile at every player, often causing a wipe.","首领双手发紫光引导时立即近身或远程打断；漏断会向全队分别发出高伤投射物，极易团灭。",
"Whirlwind / harpies","旋风和鹰身人","Tank keeps boss steady and blocks heavy; chain harpies in, kill them in AoE. Non-tanks step out of his spin and return once it ends.","坦克固定首领格挡重击，拉入鹰身人范围击杀。非坦克退出旋转圈，结束再返回。")
put("blackheart",4,"When raising head to launch fireballs, hold position then step out of landing markers.","抬头朝天喷火时别乱跑；地面落点出现再躲，吐息朝外。",
"Flame Breath / Fire Tornado","火焰吐息与火龙卷","Tank maintains taunt and faces the hagraven away; DPS and healer stay sides or rear. Re-establish formation each time she teleports.","坦克维持嘲讽，使鹰婆女巫的喷火和火龙卷朝外，输出与治疗在侧后方；每次瞬移后重新站位。",
"Raining Fire","火雨","Fireballs are placed based on player positions while she screams upward. Avoid scattering markers all over the bridge: hold a clear spot during targeting, then step away when the landing telegraphs appear.","首领抬头尖叫时根据玩家站位选定火球落点，不要到处跑把火区铺满桥面；落点圈显现后再离开。")
put("blackheart",5,"Face ghost ice projectiles away; leave lingering frost patches.","坦克将冰弹朝外，全员避开残留冰霜地面。",
"Ice Attack","冰霜攻击","Hollow Heart directs ice at its aggro target and leaves damaging frost patches. Tank turns it toward the door; everyone else stands rear and leaves any ice patch underfoot.","幽灵对仇恨目标射冰弹并留下冰区。坦克朝向门口，其余在背后，脚下有冰立即侧移。")
put("blackheart",6,"Skeleton curse can disable any role; cover tank/healer during transformation; kill skeleton adds.","骷髅诅咒随机限制任一职业；变形时顶替职责；拉清骷髅。",
"Skeleton Curse","骷髅诅咒","Captain randomly slams and turns a player into a skeleton for about half a minute; they lose normal abilities. If tank transforms, others block boss attacks and stay together until taunt is restored; if healer transforms use self-heals and shields.","首领随机压倒一人并变成骷髅约半分钟，正常技能被锁。坦克中诅咒时，其他人格挡首领攻击，不要四散，等待恢复嘲讽；治疗中诅咒则自疗并开盾。",
"Skeletons / Spin","骷髅群与旋转","Gather ranged skeletons from the shore quickly and cleave; small adds accumulate if ignored. Step out of melee spin; keep transformed ally in healing range.","迅速拉入岸边远程骷髅并范围清理，放任小怪会堆积；退离近战旋转并保证变形队友在治疗范围。")
scroll("blackheart",6,"Thoroughly Plundered","HM: curse disables skills; backup healing and block; clear adds.","HM：变骷髅丢技能，备用自疗/格挡并清小怪。","The curse is not new to HM. Prepare role fallback and clear waves quickly; no verified extra HM-only move in the consulted sources.","骷髅诅咒非 HM 独有，提前准备角色替补与清怪；未确认其他 HM 独立招式。")

put("blessed",1,"Break Free from fear roar; leave frontal swing.","恐惧吼立刻解控；躲正面大横扫。",
"Fear shout","恐惧吼","Grunt fears players around him; keep enough stamina to Break Free immediately, then recover position before the next hit.","首领吼叫会恐惧周围玩家；保留体力，立即解控后恢复站位，以免紧接攻击。",
"Frontal strike","正面横扫","Tank holds cleave away from group; non-tanks move outside the large frontal telegraph. Tank blocks the heavy swing.","坦克将横扫朝外并格挡重击，其余人移出大扇形。")
put("blessed",2,"Kill healer first, then rogue; werewolf transformations at low HP.","先杀治疗、再盗贼；低血量逐个变狼人。",
"The Pack waves","群狼竞技场波次","Control the entrance waves; once four champions arrive have tank gather melee targets. DPS focus healer and then the rapid rogue so their healing and pressure do not prolong the fight.","处理入口波次；四名冠军到场后坦克集中近战目标，输出先杀治疗再杀快速盗贼，避免回血与持续压力。",
"Werewolf change","狼人变形","Each champion can transform near low health. Keep them controlled and one focus target; do not deliberately drive all to transformation simultaneously if your group struggles.","每名冠军低血量可变形为狼人。控制目标、逐个集火，不要在团队伤害不足时同时把四王压入变形。")
put("blessed",3,"Kill two Enraged Durzogs; intercept exploding Frigid Banekins; block heavy.","先杀两只狂暴杜佐格和自爆小魔；躲环形近战。",
"Enraged Durzogs / Frigid Banekins","狂暴杜佐格与自爆寒魔","Tank collects both dogs and keeps Teranya steady; kill the dogs before pressure mounts. Cold banekins rushing from the original boss location can explode; stay clear and kill before they reach the group.","坦克聚两只狂暴犬与首领，先杀犬，避免叠加伤害。首领初始位置可能出现寒魔奔向玩家自爆，离开爆炸区并迅速处理。",
"Heavy / circular melee","重击与环形近战","Block the windup and back out when a circle expands around Teranya; resume damage from behind.","坦克格挡蓄力重击，首领近身圆圈出现时非坦克后退，结束后背后输出。")
put("blessed",4,"Beast Master: cleave beetles, dodge Stinger poison, stay close to Troll King after slam.","驯兽三轮：聚火甲虫，躲毒蝎点名；巨魔砸地后迅速贴近。",
"Incineration Beetles / Stinger","焚烧甲虫与蝎刺","First wave: gather four flaming beetles and cleave evenly. Stinger: tank faces it away and blocks; when the tail stabs the ground, its chosen player's feet erupt with poison. Marked player sidesteps without running across others.","第一轮坦克集中四只火焰甲虫范围击杀。Stinger 蝎刺阶段坦克朝外；尾巴刺地后被点名者脚下喷毒，侧移避开，不要穿过队友。",
"The Troll King","巨魔之王","Keep close to avoid long-distance jumps. When he slams or sends frontal tremor waves, step outside the telegraph and quickly regroup close once it ends. Tank blocks heavy and healer maintains close formation.","与巨魔保持近距离避免远距离跳击；砸地和正面震波出现时避开范围，结束立即贴回。坦克挡重击、治疗保持队伍近身阵型。")
A.byKey["blessed"].bosses[4].aliases=A.byKey["blessed"].bosses[4].aliases or {}
table.insert(A.byKey["blessed"].bosses[4].aliases,"The Troll King")
table.insert(A.byKey["blessed"].bosses[4].aliases,"Stinger")
put("blessed",5,"Purple clouds away; kill Lava Atronach when Thoran gains shield.","离开紫云；托兰带盾时先杀熔岩元素。",
"Purple clouds","紫色云雾","Clear surrounding enemies; watch the floor for damaging purple clouds that spread around Captain Thoran. Leave them without dragging the boss around the arena.","先清周围小怪；托兰周围随机出现伤害紫云，移出范围，不要无意义拉王绕圈。",
"Lava Atronach shield","熔岩元素护盾","When the Captain gains a shield at low health, switch immediately to the spawned Lava Atronach; its death exposes the boss for finish.","首领低血量获得护盾时立即转火出现的熔岩元素；元素死后本体重新可伤害。")
put("blessed",6,"Kill linked atronachs to remove immunity; sword plunged = lava spokes, stand in gaps.","杀连线元素解除免疫；剑插地后岩浆呈辐条喷出，找缝躲。",
"Immunity beams","免疫连线","Lava Atronachs tether the queen and make her immune until killed. Stop boss damage, focus linked adds; there are more as health falls. Tank holds melee facing away and blocks heavy early.","熔岩元素连线女王，使其完全免疫；停打本体，转火连线怪；血量越低数量可能越多。坦克将正面朝外，重击蓄力时提前格挡。",
"Lava spokes / eruptions","岩浆辐条与喷发","When she kneels and thrusts the sword into the floor, step to range and move between outward fire lanes until she stands up. Avoid small lava eruption circles; regroup only after the fire stops.","女王跪下插剑时退到有反应空间的位置，沿向外喷射火线间隙移动，直至站起。躲小岩浆圈，喷发结束才返回。")
scroll("blessed",6,"Coronation by Fire","HM: kill tethered atronachs, dodge lava lanes until sword rises.","HM：连线元素优先；剑插地躲岩浆火线直至结束。","Shield and floor mechanics are dangerous with overlap; exact new HM thresholds not confirmed.","护盾阶段可能重叠岩浆技能；未核实 HM 专属阈值。")

put("direfrost",1,"Block charge; ranged DPS outside continuous icy wind; move only for danger.","格挡冲锋；持续冰风范围外输出，仅遇危险移位。",
"Charge / Ice Wind","冲锋与冰风","Tank holds the frost troll steady and blocks aimed charge. A continuous icy aura slows and damages nearby players. DPS/healer stand at its edge or range if the ticks are unsafe; avoid aimlessly kiting a slow group.","坦克固定冰巨魔并格挡定向冲锋；持续冰风光环会减速、掉血。输出与治疗在光环边缘或远程位置，伤害超承受范围就退出，不要无意义风筝。")
put("direfrost",2,"Guardian charge and cone away; spread out from lightning patches.","火焰守卫冲锋及扇形朝外；分散躲闪电地面。",
"Charge / cone","冲锋与扇形","The Guardian charges and swings at the aggro target; block heavy hits and face it away, other players spread to avoid shared damage.","守卫对仇恨目标冲锋与横扫，坦克格挡并朝外；其余人分散防止范围重叠。",
"Floor hazards","地面电区","Watch the lightning patches and move out. Exact combat log name and patch timing not confirmed in available sources.","注意地面电区并移动避开；现有资料无法确认精确战斗日志技能名和间隔。")
put("direfrost",3,"Pull away from Banekin spawns, kill them before explosion; block heavy.","拉首领远离寒魔出生点，击杀自爆寒魔；格挡重击。",
"Frigid Banekins","寒霜小魔","Move Drodda's Dreadlord away from its initial spawn so charging Frigid Banekins can be killed before reaching party; do not let them explode in the group.","将首领拉离初始位置，为冲向队伍的自爆寒魔留出击杀时间，别让它们在人群爆炸。",
"Heavy / flame patch","重击与火区","Tank blocks the melee windup. If ground fire makes melee unsafe, reposition the boss onto clear floor; avoid pulling unneeded enemies.","坦克格挡近战蓄力；近战脚下有火时移王至干净地面，不额外拉怪。")
put("direfrost",4,"Interrupt visible spell channels; watch feet, assist allies if controlled.","施法读条出现就打断；躲脚下法术，队友受控时救援。",
"Apprentice casting","见习女巫施法","Tank controls caster, DPS watches for interruptible spell windups, healer keeps stable healing. Channeled spell names and any fixed HP thresholds are not reliably confirmed for this minor encounter.","坦克控制施法者，输出留意可打断读条，治疗维持血量。此小首领精确施法名称及阶段阈值未可靠确认。")
put("direfrost",5,"Exit expanding ice blast; kill Draugr emerging from frost spikes.","离开首领脚下扩张冰爆，清玩家脚下冰刺生成的尸鬼。",
"Ice Blast / cone","冰爆与扇形","Tank blocks the frontal cone, other roles stand rear. When the circle beneath Iceheart expands, step out before detonation and then return.","坦克格挡正面锥形，其他人背侧输出；首领脚下大冰圈扩张时爆炸前撤离，完成后回位。",
"Slam / Draugr","砸地与尸鬼","Fist strikes ground causing marked circles beneath players; after impact ice spikes spawn Draugr. Move off marks then cluster enemies for AoE instead of fleeing.","首领拳击地面，每人脚下出现标记圆圈；爆炸冰刺生成尸鬼，先移出标记再集合小怪范围击杀，不四散。")
put("direfrost",6,"Life Drain: Break Free at once or Drodda heals; teleport = evade frost burst.","吸血抬人立即解控，否则首领回血；瞬移时避冰爆。",
"Life Drain","吸血束缚","When she lifts and drains an individual, immediately Break Free. Delaying restores Drodda's health and prolongs the fight. All roles, including magicka players, reserve stamina rather than exhausting it on dodge rolls.","被女巫抬起吸血时立刻使用解控；拖延会为首领恢复血量、延长战斗。包括法系的全员保留体力，不滥用翻滚。",
"Frost burst / Ice Wraiths","冰霜爆炸与冰幽魂","After teleport, move outside the expanding frost attack. At mid-health watch for Ice Wraiths and cleave them near her. Tank refreshes taunt between stuns, healer responds to drain damage.","瞬移后走出扩张冰霜范围；中血量注意冰幽魂出现、聚在首领处范围清；坦克眩晕结束补嘲讽，治疗关注吸血受害者。")
scroll("direfrost",6,"A Dish Served Cold","HM: Break Free instantly, save stamina; do not roll blindly.","HM：吸血立刻解控，留耐力；勿乱滚。","The drain is a regular Veteran mechanic; being slow allows healing. Exact HM-specific numbers are not confirmed.","吸血不是 HM 独有机制，慢解控会导致回血；未确定 HM 的专属数值。")

put("selene",1,"Pulled by webs into ravens: leave center when control ends; group adds.","蛛网拉中间、乌鸦群出现：解控后离开中心；集中清小怪。",
"Forest enemies / Cleave","林地敌人与横扫","Gather enemies with tank and kill. Tree-thane faces a directional cleave at tank while non-tanks spread behind him.","坦克集中森林敌人，范围清怪；树长的定向横扫由坦克承受，其余人在背后分散。",
"Ravens / web pull","乌鸦群与蛛网拉拽","Raised arms signal pulling all players into center and stunning them. Resume heals and step apart from the swarm as soon as movement returns.","举双手将全队拉到中央并短暂眩晕；恢复行动后离开乌鸦群，治疗立即恢复覆盖。")
put("selene",2,"Tank holds green panther spirits, do not kill recurring cats; dodge arrow volley/poison.","坦克控绿豹灵，不反复杀会重生的豹；躲箭雨、毒云。",
"Panther Spirits","豹灵","Green spirit cats respawn if killed. Tank groups/holds them away and maintains taunt on Longclaw; DPS concentrate on the archer rather than repeatedly killing cats.","绿色豹灵被击杀会不断重生。坦克控在一侧并维持首领嘲讽，输出集火弓箭手而非反复打豹。",
"Volley / Poison","箭雨与毒云","Move off small high-damage arrow circles and larger poison clouds. Longclaw moves repeatedly; reposition safely without pulling the cats into teammates.","小箭雨圈伤害高，大毒云亦须移出。首领频繁换位，安全跟随，别把豹灵带给队友。")
put("selene",3,"Avoid the aura attached to tank; cleave Hoarvors and block heavy.","不要靠近坦克身上的伤害环；集中清霍沃虫，挡重击。",
"Attached AoE","附身伤害环","Queen Aklayah applies a dangerous circle around the target with aggro. Tank stands apart; DPS and healer avoid overlap and keep her in range.","女王给仇恨目标附带伤害圈；坦克单独站位，输出治疗避免与圈重叠又保持射程。",
"Hoarvors","霍沃虫","Small insects spawn repeatedly near boss. Tank roots or gathers them; DPS cleave; block physical heavy attacks and remain on stable ground.","小虫重复在首领附近出现，坦克聚集或定身，输出范围击杀；坦克挡物理重击，保持稳定站位。")
put("selene",4,"Sidestep charge, leave frontal stomp, Break Free from fear; ignore idle vines.","侧躲冲锋、正面踩踏；恐惧解控，别打未激活藤蔓。",
"Charge / Stomp","冲锋与踩踏","Foulhide runs along a huge rectangular lane; move sideways, then regroup after he stops. Tank face frontal stomp away; others need not stand in it.","Foulhide 沿巨大长条冲锋，侧移让路，停下再集合。坦克正面踩踏朝外，其他人勿站其中。",
"Roar / stranglers","恐惧吼与绞藤","Fear makes players run uncontrollably, Break Free quickly and rebuild formation. Stomps spawn stranglers; avoid attacking idle ones unnecessarily.","吼叫造成失控奔跑，迅速解控重整阵型。踩踏召出藤蔓，未激活者别无意义攻击。")
put("selene",5,"Interrupt Mennir's shock/curse casts; kill spiders in ground DoTs.","打断闪电和诅咒读条；蜘蛛拉入持续范围技能。",
"Shock / Curse","闪电与诅咒","Mennir casts a shock circle and a targeted curse damage-over-time. Interrupt both when windups appear; targeted player can dodge the curse if necessary.","Mennir 会读闪电范围和点名持续诅咒，读条可见就打断；必要时被点名者可翻滚躲诅咒。",
"Spider spawn","召蜘蛛","Keep spiders clustered and cleave passively while focusing boss, interrupt each cast rather than letting group take repeated damage.","蜘蛛集中在持续范围内顺带击杀，主打首领；每次引导打断而不是治疗不断承受爆发。")
put("selene",6,"Human bear summon: tank never turns toward allies; web pull then exit swarm; bash healers.","人形召熊灵，坦克绝不转向队伍；蛛网拉拽后出虫圈，打断治疗。",
"Spider phase / fall","蜘蛛形态与坠落","Attack behind spider form while tank blocks its heavy. As health falls everyone is pulled through web to lower arena. Finish spider health there, then prepare for human form.","蜘蛛形态坦克挡重击，队伍在背后；血量下降时全队被蛛网拉下层。下层打完蜘蛛，准备人形阶段。",
"Foulhide spirit / Panther Spirit","熊灵与豹灵","Human Selene summons a spirit bear in a frontal area; tank must not rotate this across allies, block or sidestep while it passes. Distant players may be struck by spirit panther, so keep close and block if marked.","人形在正面召熊灵重击范围，坦克不可旋转带给队友；自己格挡或侧移躲过。距离太远的玩家可能被豹灵攻击，因此贴近、被点名就格挡。",
"Webs / adds","蛛网和随从","When webs pull group into central swarm, leave the high-damage circle as soon as movement returns. Tank chains melee and archers; interrupt enemy healers first, do not chase away from party.","蛛网把全员拉入中央群虫，能动立即撤出高伤圈；坦克拉双手剑、弓手，优先打断敌治疗，不离队追怪。")
scroll("selene",6,"All Wrapped Up","HM: face bear away, do not turn, exit web swarm quickly.","HM：熊灵绝不转向队友；拉拽后立刻出虫圈。","No independently confirmed new HM move; bear and swarm are lethal if positioning fails.","未独立确认 HM 独立招式；熊灵与虫圈均会因站位失误致死。")
-- Official achievement spelling; keep old aliases to preserve name matching.
local function rename(key,i,name)
  local b=A.byKey[key].bosses[i];local old=b.name[1];b.aliases=b.aliases or {}
  b.aliases[#b.aliases+1]=old;b.name[1]=name;if b.name[2]==old then b.name[2]=name end
end
rename("selene",1,"Treethane Kerninn")
put("tempest",1,"Block heavy; tank faces disorienting scream away; clear Lamia first.","重击格挡；坦克将失向尖叫朝外，先清拉米亚。",
"Scream","尖叫扇形","Sonolia screams toward aggro target in a cone. Tank blocks and aims away, DPS/healer move to sides or behind. Break Free from disorientation if caught.","朝仇恨目标发出失向尖叫锥形。坦克格挡且朝外，输出治疗站侧后方；中失向控制后立即解控。",
"Lamia adds / Heavy","拉米亚随从与重击","Tank gathers adds and blocks knockdown heavy; DPS can clear the entrance adds before pulling boss if needed.","坦克聚小怪并格挡击倒重击；队伍压力大可先清入口怪再打首领。")
put("tempest",2,"Sidestep moving lightning field; kill lightning avatar; Break Free from stun.","侧移移动电场，清闪电分身；被晕立刻解控。",
"Lightning Field / Lightning Strike","移动电场与闪电击","Large lightning ground area patrols back and forth: move sideways as it approaches. Fork lightning can hit nearby allies and briefly increase boss defense; leave space, heal the struck members.","大型电场往返移动，靠近时侧移让开；分叉落雷会伤及附近玩家且暂时提高首领防御，适度分开并及时抬血。",
"Lightning Avatar / Stun","闪电化身与眩晕","Tank grabs the lightning reflection, DPS cleave it onto boss. Random targeted stun is Break Free-able; do not flee while targeted by an add.","坦克拉住闪电分身和本体，输出范围清分身；随机眩晕可以解控，被分身追不要逃离坦克。")
put("tempest",3,"Dodge spin and lightning splash, block heavy knocks.","躲旋风与脚下闪电，重击格挡避免击飞。",
"Whirlwind / Lightning Splash","旋风斩和闪电溅射","Yalorasse spins dual weapons in a small high-damage circle; step just outside, then back. Random lightning patches persist briefly; shift out instead of staying in them.","首领双持旋转近身高伤圆圈，退到边缘，结束再回；随机闪电地面出现后立即侧移。",
"Heavy strike","重击","The tank holds and blocks the heavy knockback; any accidental target should block rather than flee.","坦克嘲讽并格挡击退重击；若其他玩家被点名也及时格挡。")
put("tempest",4,"Leave grasping fist and expanding stomp; at low HP stack heals and finish.","离开地面巨拳和扩张踩踏；低血量全场电击时集中治疗斩杀。",
"Fist / Stomp","巨拳与踩踏","Ground fist grips players; step out of its small marker. When Stormfist raises a foot and the circle expands, leave before blast to avoid damage and launch-stun.","地面巨拳会抓住玩家，马上离开小圈；首领抬脚、圆圈扩大时在爆发前出圈，避免被击飞眩晕。",
"Minions / Enrage","小元素与狂暴","Tank grabs smaller elementals, DPS cleave together. Near last quarter he raises hands and repeatedly shocks the group; healer commits burst heals, DPS finish him instead of running away.","坦克聚小元素，输出顺带击杀。约最后四分之一血量举手不断全场放电，治疗加强群疗，输出集中斩杀而非四散逃跑。")
put("tempest",5,"Suspended player Break Free; teammates interrupt Ohmanil to release; block heavy.","被悬空者解控；队友打断欧曼尼尔救人；挡重击。",
"Levitate","浮空控制","Commodore Ohmanil suspends one player; the victim can Break Free and teammates can interrupt his cast immediately. Do not wait until landing if a rescue is possible.","欧曼尼尔将一名队友悬空；被控者可解控，其余人可立即打断首领释放队友，不应被动等落地。",
"Heavy / Sea Vipers","重击及海毒蛇","Tank groups Sea Vipers, holds boss and blocks knockdown heavy. DPS cleave while staying clear of any frontal attacks.","坦克集中海毒蛇与首领并格挡击倒重击；输出范围清怪、避开正面。")
put("tempest",6,"Stay near Neidir, leave huge burst only to its edge then return; avoid roaming wind.","贴近 Neidir；大爆发圈只撤到边缘并立即回位，躲移动风团。",
"Expanding burst / distance leap","扩张爆发及远距离跳击","A very large circle grows from Neidir. Run just beyond its edge, wait for burst, then immediately close distance; distant players trigger a high-damage dash/leap. Stay near in a loose formation otherwise.","首领脚下大圈迅速扩张，只需撤到圈外最近位置；炸完立即贴回，因为远离会触发对最远玩家的高伤突袭。平时近距离松散站位。",
"Frost bolts / Lightning Strike / wind","冰弹、落雷与风团","Block or shield if she turns to fire frost bolts or raises a hand for Lightning Strike, especially if injured. Mobile wind clouds cause damage and knockback; sidestep rather than sprinting around the arena.","她转向发冰弹或举手点落雷时被点名者格挡或开盾，低血尤须抬满。移动风团会击退掉血，侧移避开，不绕场乱跑。")
scroll("tempest",6,"Burial at Sea","HM: exit lethal burst, immediately close distance; dodge wind.","HM：出致命爆发圈后立刻贴回；避开风团。","The dangerous burst-to-distance sequence remains essential. Additional precise HM-only numbers not confirmed.","爆发后远距离追击仍是核心，未验证 HM 专属精确数值。")

put("vault",1,"Drain Life tether: ALL stop damage on boss, heal linked victim; interrupt Frozen Torrent.","吸血连线：全员停止打王，治疗被连者；断冰霜激流。",
"Drain Life","吸命连线","When The Cursed One links a player, damage dealt to the boss is reflected/transferred onto the linked victim. Stop all direct attacks and avoid applying fresh DoTs until link ends; healer focuses the target.","首领连接玩家后，打首领的伤害会反射/传给该队友。连线期间所有人停止直接攻击、别补持续伤害，治疗重点保护被连者。",
"Frozen Torrent","冰霜激流","Wraith targets a player with an ice channel and immobilizes their feet. Interrupt as soon as possible; tank keeps it oriented away from group.","幽魂冰霜引导会冻住目标，看到读条立刻打断；坦克使正面朝外。")
put("vault",2,"Destroy all four healing orbs to release levitated ally; avoid frontal flame wave.","击碎全部四个治疗球释放悬空队友；避开正面火浪。",
"Levitation / Stifle","悬空窒息","When a teammate is levitated they cannot use skills or Break Free. Four healing energy orbs move toward Ulguna; DPS split to destroy every orb before reaching her, both stopping healing and freeing teammate.","队友悬空时无法用技能或解控；四个治疗球飞向乌格娜，输出分工打掉全部，既阻止回血又释放队友。",
"Wave Attack","火浪","Tank aims the frontal flame wave away and blocks it; others side-step if she turns toward them.","坦克将正面火浪朝外并格挡，若首领转向其他玩家则立即侧移。")
put("vault",3,"Kill three exploding skeletons; sidestep charge/mines, tank faces wall.","杀三只爆炸骷髅；冲锋留雷区，坦克朝墙。",
"Skeletons","爆炸骷髅","Three summoned skeletons can explode if left alive; first gather and kill by cleave rather than letting them surround allies.","首领召三只骷髅，放任会爆炸；集中迅速范围击杀，不让它们围住队友。",
"Charge / Slam","冲锋与重砸","Tank points charge toward wall/pillar, blocks slam. Other players leave charge lane and avoid mine-like ground effects left behind; recover behind boss after it stops.","坦克向墙或柱控制冲锋朝向并格挡砸击；其余让出冲锋线、躲残留地雷圈，结束后回到首领后方。")
put("vault",4,"Follow tail of moving lava trails, not the head; block heavy/overheat.","沿移动岩浆尾部安全移动，别撞头部；坦克挡重砸和过热。",
"Lava Trails","岩浆轨迹","Two snaking moving fire lines persist throughout fight; step off them and move behind their tails if forced to reposition, never cross the advancing tip.","两条蛇形移动岩浆线持续存在；避开范围，换位可跟随尾部走安全地面，勿穿越正在前行的头部。",
"Overheat / Slam","过热与砸击","Tank faces charged frontal Overheat away and blocks loud melee slam. DPS/healer remain behind while leaving the lava lanes.","坦克将蓄力正面过热朝外，并格挡有响声的重砸；其他人绕背并躲岩浆。")
put("vault",5,"Tank breath away, block spit; exit fire patches and cleave nearby Daedra.","吐息朝外，格挡火弹；离开火池，清附近魔族。",
"Flame Breath / Fireball Spit","火焰吐息及火球","Achaeraizur breathes in a cone toward tank and spits fireballs leaving ground pools. Tank blocks or side-steps; if knocked down Break Free and leave the fire, non-tanks never stand frontal.","首领向坦克喷扇形火焰，吐火球留下火池；坦克格挡或侧移，被击倒后解控出火池；非坦克不站正面。",
"Daedra adds","魔族随从","Tank gathers adjacent adds for cleave. Avoid dragging extra distant packs if not necessary; healer covers players changing positions.","坦克聚附近随从集中击杀，不必主动引远处额外怪群；治疗覆盖换位玩家。")
put("vault",6,"Avoid triple green beam; step out of spin; low-health AoE escalates.","躲三束绿光收束、后退躲旋转；末段伤害更强。",
"Beam","三重光束","Watcher projects three green beams that converge in front, causing damage and disabling those struck. Tank keeps it away from group and blocks/recovers; DPS/healer stay rear or side.","观察者向前射三束绿光并收束，造成高伤与控制。坦克朝外格挡解控，输出与治疗站侧后。",
"Spin / Enrage","旋转与狂暴","Step out of the nearby spin; at low HP its AoE damage rises. Top health and finish rapidly without standing in the beam.","退离近身旋转范围，低血量时范围伤害增强；及时抬血后安全斩杀。")
put("vault",7,"Stay close but spread; sidestep long breath lane; jump circle out then back.","近身分散，侧躲火线吐息；跳砸出圈后立即回来。",
"Breath","直线吐息","Iskra aims a long flame line at random player; the target moves sideways, everyone avoids the lingering strip. Spread just enough to see who is selected.","随机选人喷出长直线火焰，被点名者向侧面走，全队避残留火线。适度分散方便判断点名。",
"Jump / Leap","跳砸与突跃","Step outside the large landing circle. The next leap selects the farthest player; promptly return close to boss so it doesn't jump across the whole room and split group.","跳砸时撤出落点圈；下一次突跃选择最远玩家，因此落地后立即靠近，让首领不跨整个房间跳散队伍。")
put("vault",8,"Pink floor = run OUT; protective dome = stay IN; keep undead off healer.","粉红地面冒灵魂 = 出圈；保护圆罩 = 进罩；清亡灵。",
"Lethal Spirit","致命灵魂（粉红地面）","If pink ground glows underneath the boss and rising souls fill center, leave the affected inner circle before lethal blast; return only after floor clears.","中央地面亮粉红、灵魂从地面涌出时，爆发前离开内圈；地面恢复后再回。",
"Lethal Telekinesis","致命念动（中央罩）","Opposite cue: a safe dome appears around the boss while room outside shatters. Everyone must enter the central protection zone and stay inside until glass effect ends.","相反信号：首领周围出现安全保护罩，外圈玻璃破碎时，全员进入中间罩并待到结束。",
"Grinning Bolt / Runes / undead","高伤投射物、符文、亡灵","Tank keeps taunt and faces bolt away. Move out of ground runes that snare; gather undead minions near boss and kill before the next shelter transition.","坦克维持嘲讽，投射物朝外；避开减速符文，亡灵近王聚杀，别带到下次进罩/出圈阶段。")
scroll("vault",8,"New Mayor of Crazy Town","HM: pink ground OUT, dome IN; do not mix the cues.","HM：粉红地面出圈，破碎玻璃进罩，绝不能搞反。","No verified additional move; safe-zone distinction is vital.","未确认新增独立招式，正确辨别内外圈尤为关键。")

put("volen",1,"Cleave four lionesses; break fear howl quickly, block heavy.","清四只母狮；吼声恐惧立刻解控，挡重击。",
"Lioness pack / Heavy","狮群与重击","Tank gathers four lionesses beside Desert Lion and blocks heavy bite; group cleaves rather than letting cats chase separated players.","坦克集中四只母狮与本体并格挡重咬，输出范围清群避免自己被猫追。",
"Roar","恐惧吼","Roar fears players into running away; Break Free promptly before lion lunges toward your back, then re-form behind the tank.","吼叫恐惧玩家失控逃跑，应立即解控防止狮子背后扑袭，随后重整站位。")
put("volen",2,"Warrior: block/spin out; mage: leave fire; gargoyle: break stone and dodge slam.","战士挡重击躲旋风，法师躲火池；石像鬼石化解控并躲砸地。",
"Warrior / Mage","战士及法师形态","Quintus starts two-handed heavy and spin; tank blocks, others step out. Once fire staff appears, avoid the large ground fire and Break Free from the fear effect immediately.","双手武器阶段坦克格挡重击、其余躲旋风；换火杖后避开地面大火圈，恐惧立刻解控。",
"Monstrous Gargoyle","巨型石像鬼","When the gargoyle is summoned, tank takes rapid flurry facing away. Players spread to avoid petrifying breath; Break Free when turned to stone. Exit large repeated slam circles, return afterward.","石像鬼出现后坦克接管连续攻击并朝外；队伍分散防石化吐息，被石化立刻解控。连续砸地时撤出圈，结束返回。")
rename("volen",3,"Boilbite")
put("volen",3,"Teleport then Fire Blast: leave expanding fire immediately, damage ticks before explosion.","瞬移后火焰爆发圈扩张：马上撤离，未爆炸也持续掉血。",
"Teleport / Fire Blast","瞬移与烈火爆发","Boilbite appears at its chosen spot and begins growing fire from beneath itself. Block initial teleport hit if targeted; leave the rapidly expanding fire immediately because it ticks before detonation, then return once clear.","首领瞬移到目标点并在脚下产生扩张火圈，被瞬移攻击者先格挡；火圈在最终爆炸前就不断掉血，立即撤离直至结束。",
"Beetle adds","甲虫随从","Tank gathers initial beetles with the boss, keep team behind and kill together.","坦克集中初始小甲虫至首领附近，组员背后聚杀。")
put("volen",4,"Burrow marker: leave marked eruption; tank blocks/sidesteps Tail Whip.","钻地时脚下喷出标记立即离开；坦克挡或躲甩尾。",
"Burrow","钻地","Boss burrows and selects a random victim; a ground marker appears beneath them. Sidestep or roll out before it erupts; bank enough stamina for the next attack.","首领钻地随机选人，目标脚下出现喷出圈；出地前侧移或翻滚走开，留耐力。",
"Tail Whip","甩尾","Roar and turn signal cone-shaped tail whip aimed at aggro holder, causing knockdown. Tank blocks or steps out; others behind.","吼叫并转身提示锥形甩尾，击倒仇恨目标；坦克挡或出范围，其他人在背后。")
put("volen",5,"Large bomb on a player: move away from group, block/shield; leave spin/slam.","大炸弹圈点名者离开队伍格挡/开盾；躲旋转和跳砸。",
"Bomb","点名炸弹","One player receives a large circle; move away from the party before detonation, use block and shield/heals. Do not run the bomb through allies.","随机一人身上大圆圈，爆炸前离开队友、格挡/护盾并抬血；勿把炸弹带进人群。",
"Lightning / Spin / Slam","地面雷弹、旋转与跳砸","Sidestep lightning projectile moving along floor, leave spinning torso radius. When construct curls into a ball and jumps, avoid the impact circle. Tank gathers other constructs.","侧移避开沿地面移动的雷弹，后退躲机械旋转；机械缩成球跳起时躲砸击圈，坦克聚其余构装体。")
put("volen",6,"Red construct chases/spins: kite away; yellow Decapitate away; avoid blue ground lightning.","红守卫旋转追人，风筝远离队友；黄守卫斩首朝外；躲蓝电圈。",
"Shared health / blue construct","共享血量及蓝色守卫","All three contribute to common health. Blue artillery launches lightning ground markers; leave incoming circles, and cleave stacked constructs when safe.","三机械共享生命。蓝守卫炮击地面标记电圈，及时移出；可安全聚合时范围输出。",
"Yellow melee / Decapitate","黄色近战守卫与斩首","Tank taunts yellow and keeps frontal Decapitate aimed away; block or retreat backwards, never turn the attack toward the group. Interrupt healing if cast permits.","坦克嘲讽黄色守卫，将正面斩首朝外，格挡或向后撤，绝不带扇形朝队友；可打断治疗时断。",
"Red pursuit","红色追击","Spinning red construct ignores normal aggro during chase; the marked player kites around open floor away from others until spin ends. Its repeated damage can kill quickly; do not bring it through team.","红守卫旋转追人时无视常规仇恨，点名者沿空地风筝，等旋转结束；接触会连续高伤，别穿人群。")
scroll("volen",6,"They Were Just Rusty","HM: red chase kite out, yellow frontal out; blue lightning sidestep.","HM：红追击单独风筝，黄正面朝外，蓝电圈侧移。","Shared-health construct coordination is essential; no independently confirmed extra HM move.","三守卫共享血量的配合是重点；未确认额外 HM 独立招式。")
put("icp",1,"Block frontal lunge; kill portal Harvester, leave curse circle.","格挡正面突刺；优先击杀传送门收割者，躲诅咒圈。",
"Heavy / Flurry","重击与连斩","Tank face boss away and block lunges; DPS remain behind, leave targeted ground circles.","坦克使首领朝外并格挡突刺；输出从背后打，躲点名地圈。",
"Lord Warden, Aid Me","召唤典狱长援军","When the boss calls for aid, a Harvester emerges through a portal. Taunt it and focus it, interrupt its cast and then resume boss damage. Avoid overlapping repeated ground damage.","首领呼救后传送门出现收割者；坦克嘲讽，全队优先击杀并打断施法，再回头打首领。勿叠踩反复伤害地圈。")
put("icp",2,"Throw flesh grenades at prisoners moving to pool; interrupt Tenderize.","捡肉瘤炸弹投掷奔向血池的囚犯；打断捶打点名。",
"Pool phase","血池阶段","Boss immune at pool. Spread around walkways, use the green flesh pustule synergy and aim throws at incoming prisoners before they reach pool. Too many arrivals create Flesh Atronachs; tank gathers survivors for DPS.","首领免疫并进入血池；组员分守外围，协同拾取绿色肉瘤，瞄准奔向血池的囚犯投掷。太多囚犯到达会生成血肉元素；坦克拉住漏怪，输出清掉。",
"Tenderize","捶打","After pool phases boss may pin a player and repeatedly hit them. Victim cannot move; any free player immediately interrupts once channel begins. Tank blocks uppercut.","血池阶段后可能点名一人压倒反复砸击，受害者不能移动；其余人见持续施法立即打断。坦克格挡上勾重击。")
put("icp",3,"Interrupt necromancers; sidestep triple closing beams, avoid poison and spin.","打断死灵法师；侧躲三道收拢光束，躲毒池和旋风。",
"Necromancers","死灵援军","Focus the necromancers and interrupt their skeleton summon; group enemies in dry open space.","优先杀死灵法师，打断召唤骷髅；在干燥空地聚怪。",
"Spin / beam / poison","旋转、光束及毒弹","Keep boss away from poison and avoid spin knockback. Block or sidestep closing green beams; move out of poison bomb impact, do not spend all stamina rolling.","坦克把首领放在远离毒池处，避免旋转击退进毒；格挡或侧移躲收拢的绿色光束。离开毒弹落点，不要连翻耗光耐力。")
put("icp",4,"Kill Necrotic Hoarvors; spread poison circles; stay INSIDE clean center if trapped by ring.","先杀坏死甲虫；分散毒圈；若陷入持续毒环，留在干净圆心，别碰环边。",
"Necrotic Hoarvors","坏死甲虫","Kill the living bugs before overlapping poison pools overwhelm the group. Tank blocks heavy knockback and holds boss facing away.","迅速杀活甲虫，避免重叠毒池压垮治疗；坦克格挡击退重击，首领朝外。",
"Poison ring","毒环","When boss plants hands, spread so personal poison circles do not overlap. A persistent poison ring may appear: player in the clean middle stays there until it fades; everyone else stays outside and never touches the edge. Clear undead.","首领双手按地时分散，避免个人毒圈重叠。持续毒环若出现，环内在干净中心等待消失，环外人员不要穿越致命环边。清理亡灵。")
put("icp",5,"Kill Necromancer first (+ protection totem); healer last; avoid dead bosses' ghost AoEs.","死灵第一优先（保护图腾立刻杀）；治疗最后；躲死后幽灵招式。",
"Council priority","议会击杀优先级","Tank stacks Knight, Berserker, Necromancer and Templar as possible. Kill Necromancer and any protective totem first, then melee threats; interrupt Templar heal and leave healer for last to avoid permanent ghost heals.","坦克尽量聚齐骑士、狂战、死灵、圣殿治疗。死灵及减伤保护图腾最先击杀，再处理近战；断治疗施法并最后杀治疗者，避免其死后幽灵持续加血。",
"Ghosts","幽灵","Dead council members become invulnerable ghosts; their attacks cannot be reliably controlled with taunt or interrupt. Evade their telegraphs instead of trying to kill them.","议会成员死后变不可攻击幽灵，不要试图嘲讽、打断或击杀，直接躲地面提示。")
put("icp",6,"Blast: assign two per portal, wait for raised orb then jump; use falling synergy. Kill solid shades.","大爆炸：两人一门，等抬球再跳，坠落时协同；分辨并击杀实体分身。",
"Darklight Burst","黑暗之光爆炸","Assign two players to each portal before pull. Do not enter early or use the other pair's portal. When Lord Warden rises holding an orb and charges blast, enter assigned portal; activate synergy while falling before hitting ground.","开打前每两个玩家分配一个传送门，不提前进入或占用另一组门。典狱长升空抬球蓄力全场大爆炸时进指定门，坠落时着地前使用协同。",
"Shades / Dark orbs","分身与黑暗法球","At phase breaks four shades appear; only solid ones attackable. Kill solid shades, then remaining pair. Avoid blue spheres draining resources, block meteors; after teleport stun break free then block. Tank shields targeted player from bolt barrage by standing between them and boss.","转阶段四个分身，只有实体可被攻击；依次清掉实体及后一对。远离吸资源的蓝球，格挡落石。瞬移眩晕解控后格挡；连发魔弹点名时坦克站在首领与目标之间挡弹。")
hm("icp",6,"HM: Warden's Tome; extra meteors and Portal Feedback: never re-enter while feedback persists.","HM：毁典狱长典籍；更多落石，传送反馈未消失禁止再进门。",
"HM activation / Portal Feedback","HM开启与传送反馈","Destroy the Warden's Tome before pull. Meteors continue during the fight; portal use gives a dangerous feedback debuff. Keep assigned portal partners, wait for blast, and do not use another portal while feedback remains. No change to falling-synergy requirement.","开打前毁典狱长典籍。全程落石增多；使用传送门留下危险反馈减益。保持每门固定两人、等全场爆炸蓄力再进；反馈仍在时绝不能二次进门，坠落依旧使用协同。")
put("wgt",1,"Glutton fists ground: leave lethal poison pools immediately.","吞食者插拳地面：脚下毒池立即撤离。",
"Poison Pools","毒池","When Glutton punches the ground it creates poison fields around itself. Move out as soon as they appear, including tank if necessary; bring boss to clean ground, then continue damage.","吞食者拳入地面后周围出现毒池。一出现即撤出，包括必要时坦克也撤，将首领拉回干净地面再继续输出。")
put("wgt",2,"Free locked cage occupant; sidestep hand waves and clear zombies.","解救被锁进牢笼队友；侧躲火焰手浪，清僵尸。",
"Lock cages","牢笼锁定","A random player is teleported into locked cage; pick/force lock or ally unlocks from outside. Resume group positioning as soon as free.","随机队员被传送进锁牢笼；受困者开锁或强开，也可由队友从外边开锁。获救后立刻回位。",
"Echoing Hands / zombies","回响之手及僵尸","Tank positions at stairs facing out. Party spreads behind in loose triangle; sidestep directional fire/hand waves, avoid persistent fire; kill zombies together, heal during waves.","坦克在台阶处首领朝外，其他人在背后松散三角站位；横移躲定向火焰/手浪和持续火圈，聚杀僵尸，治疗提前覆盖。")
rename("wgt",3,"The Elite Guard")
put("wgt",3,"Stack Micella, Cordius, Otho; interrupt Otho heals, avoid banners and spins.","聚三守卫；打断 Otho 治疗，远离军旗及旋转。",
"The three guards","三名守卫","Micella Carlinus (tank), Cordius Pontifio (damager), Otho Numida (healer). Tank taunts all, stacks when possible. Interrupt Otho's heals; focus Micella, then Cordius, then Otho when interrupts reliable. If heals cannot be controlled, prioritize Otho instead.","Micella Carlinus（坦克）、Cordius Pontifio（输出）、Otho Numida（治疗）；坦克三人全拉并聚合。稳定断 Otho 治疗时可先杀 Micella，再 Cordius，最后 Otho；若断疗不稳先杀治疗者。",
"Standards / spin","军旗与旋转","Leave ground banners, fire spokes and melee spin; refresh taunts after teleport, do not let healer cast unchecked.","离开军旗、放射火线和近战旋转；瞬移后及时续嘲讽，不能让治疗自由施法。")
put("wgt",4,"Tank engages first, face away; interrupting triggers Fire Rain, step out of markers.","坦克先开，首领朝外；打断会触发火雨，勿乱打断，躲落点。",
"Fire Rain","火雨","Let tank engage and face Scion away; sources report interrupting the mini-boss triggers dangerous fire rain. Do not interrupt blindly, move out of marked fire impacts and heal through any residual damage.","让坦克先开怪并使首领朝外；攻略指出打断会触发危险火雨。不要盲目打断，出现火雨落点迅速撤离并抬血。")
put("wgt",5,"Pinion controls boss; grey-screen players kill portals. Blue flame chase: trade pinion opposite sides.","中心机关决定仇恨；灰屏玩家关门；蓝焰追击换人触机关，从对侧拉走。",
"Pinion / portals","中心机关与传送门","Pinion holder receives boss aggro, ordinary taunt not enough. Tank takes first and healer covers escalating fire. Players with black-and-white screen can destroy portals; prioritize them. Pinion holder cannot handle portals.","中心机关持有者取得首领仇恨，普通嘲讽不能替代；坦克先拿，治疗覆盖增长火伤。黑白屏的点名玩家才可摧毁传送门并应立即处理；机关持有者不能关门。",
"Blue fire phase","蓝焰阶段","After burrow and emergence bursts, blue fire chases pinion holder, slowing and damaging. Tank kites at far side until boss approaches; teammate takes pinion from opposite side to pull boss away, repeat while portals handled.","钻地出土爆发后蓝焰追击机关持有者，减速并高伤；坦克在远端风筝，快被追上时另一侧队友触机关将首领拉走，循环配合关门。")
put("wgt",6,"Kill 4 shield adds at range; rotate inside lightning walls; kill Storm Atronach before contact.","护盾阶段远程杀四小怪；沿雷墙转动，风暴元素接触前击杀。",
"Shield add phase","护盾阶段","At pull and later health gates Kena shields herself. Kill four lightning adds from distance; they explode on death. When she jumps down, stay inward to avoid knockback into lethal perimeter fire. Step through gaps of sweeping lightning waves, block when needed.","开战及后续血量关口首领开盾；远程杀四只闪电小怪，避免死亡爆炸。首领跳下时靠内站，防击退进外围致命火圈；穿雷浪缺口、必要时格挡。",
"Rotating lightning / Storm Atronach","旋转雷墙与风暴元素","Stay closer to center and advance with rotating lightning wall, later two walls. Dodge zigzag lightning and wind knockback cone. If atronach pursues, target kites away from party and DPS kills it at range before detonation.","靠中心随旋转雷墙移动，后段两道墙；横躲曲折雷线和击退风锥。风暴元素追人，被点名带离团队、输出远程提前击杀防爆炸。")
hm("wgt",6,"HM: faster rotating lightning; prioritize survival and avoid outer fire.","HM：旋转雷墙更快；优先保命，绝不进外圈火。",
"HM rotation","HM雷墙","Hard mode adds much faster wall movement and increased pressure; stay near center to shorten path, call rotation direction. Keep normal shield-add distance and atronach kill priority. Read the Obelisk Tome and complete its ritual before pull.","困难模式雷墙明显加速、压力更高；靠中心缩短移动距离并统一转向。仍要远程杀盾怪及优先风暴元素。开战前阅读方尖碑典籍并按提示完成仪式。")
put("cos",1,"Keep braziers lit; interrupt empowerment and poison; relight ahead at phase changes.","确保火盆点燃；断强化和毒施法；转阶段提前去下一火盆。",
"Braziers / darkness","火盆与黑暗","Fight boss and spiders near lit brazier; damage suffers in darkness. As Sithera moves deeper, one assigned player lights next brazier, tank moves boss into light. Interrupt casts and kill spiders.","让首领和蜘蛛始终在火盆照明区，黑暗中输出受影响；首领深入洞穴时指定人提前点下一个火盆，坦克把首领拉进光区。断施法并清蜘蛛。")
put("cos",2,"Leave huge expanding burst; after teleport relight brazier and interrupt shadow bolts.","撤大扩张爆炸；瞬移后点火盆，打断暗影弹。",
"Shadow teleport","暗影瞬移","Tank holds boss in light and blocks heavy; everyone leaves expanding burst. After teleport extinguishes brazier, relight promptly to remove shadow threats. Interrupt channel when she fires shadow bolts at party.","坦克光照内拉稳并挡重击；全员撤出扩张爆炸。瞬移灭火盆后马上重新点火以驱散暗影；首领向全队发暗影弹时打断。")
put("cos",3,"Do not corner boss; interrupt corpse Feeding, avoid enormous poison eruption.","不要拉墙角；断吞尸回血，离开巨大毒爆。",
"Feeding / poison","吞尸与毒爆","Tank keeps Votary in open central space; kill falling spiders and leave poison circles. Interrupt Feeding on corpse to prevent healing; retreat from huge expanding AoE even as tank.","坦克把首领拉在中央空地；杀落下蜘蛛，躲毒圈。打断吞尸回血；巨大扩张范围出现时包括坦克也撤离。")
rename("cos",4,"Dranos Velador")
put("cos",4,"Two teammates interrupt both shades pinning tank; kill immune-phase shades, collect 3 orbs.","两名队友分别打断按住坦克的两只暗影；免疫阶段杀分身捡3个球。",
"Pin attack","暗影压制与旋斩","Two shades pin tank while Dranos charges lethal spin. Two free teammates immediately interrupt one shade each, then tank blocks spin; other players stay back. Keep taunt active.","两只暗影按住坦克、首领蓄致命旋斩；两名队友各断一只解救坦克，坦克随后格挡，其余人退开。勿断嘲讽。",
"Immune phase / orbs","免疫与红球","Kill three shades around arena and take their red orbs to restore boss vulnerability. Avoid statue red waves, teleport strikes (block then move out of residual circle), and splitting red projectiles.","首领免疫时杀场中三暗影并拾取红球解除免疫；躲雕像红波、瞬移斩（挡后离开残余圈）及分裂红弹。")
put("cos",5,"Dark hunt: stop moving, dodge at drop. Labyrinth: two light bearers, split in pairs.","黑暗狩猎：停止移动，落下瞬间翻滚；迷宫两人持光，两两分组。",
"Hunt from shadows","暗影狩猎","When hunt warning and ceiling climb darken room, stop moving. When light returns and Velidreth begins descending, dodge at impact; early or late rolls fail. Tank faces heavy/flurry away.","狩猎提示后首领上天花板、全场黑暗，立即停止移动；复亮并见首领降落动作时在落地瞬间翻滚，早晚都危险。坦克将重击连斩朝外。",
"Devour / colored orbs","吞噬与彩球","Devour steals ultimate from a player; spend ultimates as needed. Avoid floating green stamina, blue magicka and red health-draining orbs. Kill threatening adds before pushing next phase.","吞噬会夺终极值，合理及时消耗终极。避绿色耐力、蓝色法力、红色生命削减浮球；清威胁援军后再压阶段。",
"Catacombs","地下迷宫","Before maze gates, kill Flesh Atronachs and two separate players take light. At teleport pairs follow their light bearer, crowd-control enemies, avoid red floor traps and find exit rather than fighting every add.","迷宫前杀血肉元素，两名不同玩家取光；被传送后两人一组跟随各自持光者，控制小怪、绕红地板陷阱，赶快找出口而非逐一清怪。")
hm("cos",5,"HM maze: more closed routes; remember path, backtrack safely, keep partners together.","HM迷宫：封闭路线更多；记路、遇死路原路退、组员不走散。",
"HM catacombs","HM地下迷宫","Hard mode maze has more blocked doors. Each pair should follow the light carrier, remember junctions and backtrack together rather than splitting. Do not confuse optional no-light achievement with required HM behavior. Defile Velidreth's statue of Mephala before pull.","困难迷宫关闭更多门。每组跟持光者，记住岔路，遇死路一起退，不要分散。不开光成就不是HM必做。开战前亵渎 Velidreth 的梅法拉雕像。")
put("rom",1,"Block uppercut and falling rock volleys; leave sky-slam splash.","挡上勾拳和落石连发；躲高空砸地溅射。",
"Uppercut / sky slam","上勾重击与飞天砸地","Tank block uppercut and keep group back; after teleport sky slam, leave splash, block traveling rocks. When rocks rise during channel, brace for repeated projectiles.","坦克格挡上勾重击，其他人退背后；瞬移飞天砸地时避溅射，格挡飞石。持续施法岩块浮空时准备挡连发。")
put("rom",2,"Aim Chudan's charge through shielded Argonian; roll at charge; tank faces poison away.","冲锋点名者引 Chudan 撞闪电护罩蜥蜴人，冲出时翻滚；坦克毒喷朝外。",
"Charge / shield","冲锋与护罩","A growing marker targets a player while Argonian caster stands shielded. Target stands in line between Chudan and caster, then dodge at final charge so Chudan breaks shield. Kill caster afterward.","蜥蜴施法者出现闪电护罩时，随机玩家身上扩张圈；点名者站在首领与施法者连线上，首领冲出瞬间翻滚，让其撞破护罩，再杀施法者。",
"Poison spit / adds","毒喷与小怪","Tank holds breath away, blocks successive spit and receives sustained heals. Gather smaller Haj-Mota and archers for cleave, never drop taunt.","坦克吐息朝外，格挡连续毒喷并持续被治疗；聚小甲龙与弓手范围输出，不掉嘲讽。")
put("rom",3,"During immunity carry amber spice to active geyser; interrupt charge after it begins.","免疫时搬琥珀浆至活跃水喷泉；冲锋开始后打断。",
"Charge and adds","冲锋与援军","Block white-spark windup, interrupt charge after boss starts running. Kill archers before Take Aim finishes; tank trolls and avoid stomp rocks, spread targeted circles.","白火花蓄力先挡，首领真正冲跑后打断。弓手瞄准施法结束前杀；坦克拉巨魔、躲跺地飞石和点名圈。",
"Amber plasm","琥珀浆","During immunity identify active water geyser. A non-tank uses synergy on spice glob and carries it to geyser; carrier moves slowly and loses resources, so heal and escort. Deposit ends shield; if dropped another player retrieves.","免疫时找到活跃水喷泉；非坦克拾浆协同搬运至喷泉，搬运者减速且失去资源，治疗护送。交浆破盾，掉落时他人接续。")
put("rom",4,"Kill resource-draining totems immediately; kill spirit bosses; guide cursed player to glowing statue.","吸资源图腾立即击杀；杀灵体首领；指引诅咒队友打发光雕像。",
"Boss spirits / totems","首领灵体及图腾","Resource-draining totems are top priority, not boss burn. On cage immunity, taunt summoned Chudan then Xal-Nur spirits as each appears; kill before main boss returns. Gather stone shapers and interrupt or block flying rocks.","吸资源图腾是最高击杀优先级，不能硬压首领。笼子免疫阶段分别出现 Chudan、Xal-Nur 灵体，坦克立即嘲讽，击杀后主首领恢复。聚石塑者并断或挡飞石。",
"Curse / statue","诅咒与雕像","A cursed player's skills are replaced; others can see correct glowing statue. Call and escort them to the correct target, use reveal synergy where available and let cursed player attack it, while team kills adds and totems. Repeat at later phase.","诅咒点名者技能被替换，未诅咒队友可见正确发光雕像；报位置并护送过去，可用揭示协同时使用，点名者攻击雕像，其他人继续杀小怪和图腾。后续阶段重复。")
hm("rom",4,"HM: prioritize totems, spirits and curse statue; never force boss burn.","HM：图腾、灵体、诅咒雕像优先，勿跳机制硬压血。",
"HM mechanics","HM机制","Destroy her alchemical notes on Amber Plasm before pull. HM adds more enemies and health; totems and statue can overlap, so assign one player to guide the cursed ally while others focus totem. Exact extra timing unconfirmed.","开战前毁掉琥珀浆炼金笔记。HM血量及小怪增加，图腾可与雕像机制同时出现；一人指引诅咒队友，其他人优先图腾。额外精确时序未核实。")
put("brf",1,"Heavy frontal cone away; kill stranglers, gather large adds.","重击扇形朝外；先杀绞杀藤，坦克聚大怪。",
"Frontal attacks / adds","正面攻击及援军","Tank faces Mathgamain away and blocks powerful front attacks. DPS kill stranglers quickly and cleave large adds held by tank; keep healer and ranged players outside cone.","坦克让 Mathgamain 正面朝外并挡强力攻击。输出快速清绞杀藤，范围杀坦克聚合的大怪；治疗和远程远离锥形范围。")
put("brf",2,"Forest eruption: move clear; kill stranglers; shield iced player.","树林破地出现时撤；杀绞杀藤；给被冰冻者盾和治疗。",
"Forest / Icy Aura","森林及冰冻光环","When grove erupts around boss, move away from its initial knockback. Kill stranglers and other forest adds, tank gathers melee. One selected player may be caught by icy aura; heal and shield while they recover, avoid overlapping circles.","树丛从首领附近破地出现时先远离击退；清绞杀藤及林中援军，坦克聚近战。冰冻光环可能困住某人，治疗护盾帮助其恢复，不与点名圈重叠。")
put("brf",3,"Kill stone atronach before empowerment; leave falling rocks; roll out of root before burst.","首领强化石元素前优先杀石元素；躲落石；被定身爆发前翻滚。",
"Stone Atronach / empowerment","石元素与强化","Watch a red mote travel toward stone atronach then boss teleport. Kill the atronach early; empowered boss creates repeated pools beneath party. Spread, sidestep rock impact markers.","红色能量飞向石元素后首领瞬移；提前击杀石元素，防强化后在各人脚下反复放圈。分散避飞石落点。",
"Root / burst","定身和爆发","At low health a root precedes dangerous burst; reserve stamina and dodge out before impact. Tank keeps heavy strike pointing away.","低血阶段定身接危险爆发，留耐力并在爆发前翻滚离开；坦克重击朝外。")
put("brf",4,"Tank plugs fire vent; extinguish shalk fire in lava; island smash: one person per outer rock.","坦克堵火喷口；追击灼烧需碰熔岩消除；中央岛砸碎时一人一外侧石台。",
"Vent / shalk","火喷口与追击甲虫","Heavy produces mini volcano; tank stands on it blocking to prevent projectiles hitting party. Avoid fiery ground lines. If chasing shalk sets you ablaze, step briefly into lava from edge rock to extinguish, return to stone safely.","重击会生小火山，坦克站其上格挡以阻止火弹射向组员；躲火线。追击甲虫使屏幕着火时，从边缘岩台短暂碰熔岩消除灼烧后安全返回石台。",
"Island smash","中央岛砸碎","When Galchobhar prepares massive platform slam, all four jump to separate outer rocks; shared rock breaks faster. Wait until center fire actually fades before jumping back. Prioritize stone atronachs when they appear.","首领蓄力大砸击时，四人各跳不同外侧石台，同台会加速崩塌。中心火焰实际消失后才能跳回；石元素一出现优先杀。")
put("brf",5,"Stack three enemies; interrupt chains on allies and mage heals; move out of freed circle.","拉齐三首领；打断束缚队友和法师治疗；解救后离开残余圈。",
"Chains / trio","三人首领及锁链","Tank taunts trio, stacks on ranged/healer where possible. Interrupt chains pinning players and move freed players out of circles. Interrupt mage healing; block minotaur or melee heavy, leave expanding blast.","坦克嘲讽三人，尽量聚至远程/治疗处。打断控制队友的锁链，获救者移出残余圈。断法师治疗；挡牛头人及近战重击，撤扩张爆炸。")
put("brf",6,"Stonefall: group moves together; bait lava to wall; kill copies. Non-HM use fire/blood braziers.","落石时全队统一短距离移动；熔岩引向墙；杀分身。非HM可用火/血火盆。",
"Stonefall","落石","Boss channels behind shield. Tank maintains taunts separately; healer and DPS coordinate two clear positions to alternate out of falling rocks. In non-HM fire brazier stuns boss, interrupting this channel.","首领开盾施放落石；坦克单独维持仇恨，治疗与输出统一在两块空地交替躲落石。非HM可用火盆眩晕首领中断施法。",
"Lava / braziers","熔岩及火盆","Stand with wall behind group to bait growing lava fields at edge. Slightly reposition from repeated fire projectiles before stun. Blood brazier clears lava fields in non-HM if arena becomes crowded.","队伍背后靠墙引导增长熔岩池落在外沿；反复火弹叠加晕前小幅移位。非HM场地拥挤可用血火盆清熔岩。",
"Copies","分身","Tank holds each spawned copy facing away and maintains resources; DPS prioritise newest lowest-health copy. Keep other attacks separated.","坦克分别嘲讽新生分身朝外并留资源；输出优先杀最后出现、血量最低的分身，避免多首领攻击叠加。")
hm("brf",6,"HM disables BOTH braziers: bait lava edge, alternate Stonefall positions, kill copies.","HM两个火盆均不可用：熔岩必引墙边，统一换位躲落石，及时杀分身。",
"Disabled braziers","火盆失效","Invoke Scroll of Glorious Battle before pull. Hard mode increases health and denies Stonefire Crucible and Flameslake Cauldron assists. No way to cancel Stonefall with fire or cleanse arena lava with blood. Place each lava field deliberately, coordinate two clear positions with healer, tank taunts copies individually.","开战前阅读荣耀之战卷轴。HM血量增加且 Stonefire Crucible 和 Flameslake Cauldron 两火盆不能使用，不能靠火盆断落石或血火盆清场。每次有意识把熔岩引到边缘，治疗输出统一两点移动，坦克分别嘲讽分身。")
put("fh",1,"At siege barrage enter Morrigh's shield, kill minotaur adds first.","攻城弹幕时全员进 Morrigh 护罩，牛头人援军先杀。",
"Siege shield / adds","攻城弹幕及护罩","At health transition siege engines bombard the area and Morrigh takes refuge in a shield. Follow into the shield and continue attacking; outside is high damage. Tank stacks minotaur adds and boss facing away; kill them.","血量转阶段攻城弹幕轰炸场地，Morrigh 进入保护罩；全队跟进罩内继续攻击，外面高伤。坦克拉牛头人及首领朝外，输出优先清援军。")
put("fh",2,"Block headbutt and rearing slam shockwave; tank near gate.","格挡顶撞与抬腿跺地冲击波；坦克靠大门拉稳。",
"Headbutt / shockwave","顶撞及冲击波","Tank blocks headbutt and keeps mammoth facing away. When mammoth rears, everyone prepares block for slam shockwave; sidestep aimed charge and ground impacts.","坦克格挡头顶撞击并朝外固定猛犸；猛犸前腿抬起时全队准备格挡跺地冲击波，横躲冲锋及地面撞击。")
put("fh",3,"Kill three spirit masters, one soul carrier per spirit; deposit green circles at edge.","杀三灵体头目，各捡一魂送场边绿色圈；点名冰陨石分散格挡。",
"Soul ritual","送魂仪式","Kill archer, mage and melee spirit masters. Each leaves glow circle; different players collect soul and carry it to small glowing green deposits near edge. Carrier slows and takes damage, healer escorts. Once all deposited Cernunnon activates, repeat on later phase.","杀弓手、法师及近战灵体；死亡后留发光圈，由不同玩家各拾一魂搬到场边小绿圈。携魂减速并掉血，治疗护送；三魂全部归位激活 Cernunnon，后段重复。",
"Comet / fear","冰陨星及恐惧","Tank blocks colossus heavy. Untouchable ghost fear needs break free. Clear skeleton adds, spread and block player-marked Ice Comets rather than stacking impacts.","坦克挡巨像重击，不可攻击的幽灵恐惧用解控解除，清骷髅。冰陨星跟随个人时分散并格挡，不重叠撞击。")
put("fh",4,"Take cleansing urn from glowing corpse, cleanse all corpse piles before circle explosion.","从发光尸体拿净化骨灰罐，爆圈前净化所有尸堆。",
"Corpse cleansing","尸体净化","Tank breath away and gather undead to kill. A glowing corpse provides urn synergy; then cleanse unpurified corpses promptly before expanding player circles detonate. Unpurified bodies increase explosion pressure. Spread circles.","坦克吐息朝外，聚亡灵击杀。发光尸体可协同取得净化罐，玩家扩张圈爆炸前快速净化未净化的尸体；未净化会提高爆炸压力。点名分散。")
put("fh",5,"Shout: everyone same pillar, then next pillar. Kill 4 elementals during stone phase.","怒吼全队同柱挡、下一次换柱；石化时先杀四元素。",
"Elementals / fire","元素与火焰","Tank blocks ranged heavy fireball; others roll if targeted. When Domihaus is stone, clear four elementals quickly. Vacuum pulls players inward, then each leaves ground circles while backing away; coordinate remaining clear paths, avoid outer flames.","坦克挡远程重火球，其他人被点名翻滚。首领石化时快杀四元素。吸人向内后后退会放个人地圈，统一避圈路线、不踏外环火。",
"Shout / pillars","怒吼及石柱","At successive health triggers and later timed shouts hide behind same intact pillar (line-of-sight) so only one is destroyed. Assign clockwise or counterclockwise next pillar before pull; never split into separate pillars. At execute clear adds while burning.","多次血量及后续时间触发怒吼时，全队躲同一根完整石柱卡视线，只消耗一根。开打前约好顺时针或逆时针；不能分柱站。斩杀期边清小怪边压血。")
hm("fh",5,"HM War Horn removes two pillars: group uses single pillar each shout; minimize delays.","HM战争号角使两根柱子先毁；每次怒吼全队同一柱，减少拖延。",
"War Horn / reduced cover","号角与掩体减少","Use the War Horn before pull to enable HM. Two pillars are removed upfront, so cover is scarce. Assign rotation; call the next intact pillar early, group behind it together each shout, and do not delay elemental or execute damage unnecessarily.","开战前吹战争号角开HM，预先少两根柱子，掩体紧张。约好转向，提前报下一完整柱，吼时全队同柱；迅速杀元素并压斩杀。")
put("fl",1,"Kill waves; tank taunts bone colossi; dodge flying skulls and ghost ice.","清波次怪；坦克嘲讽骨巨像；躲飞行骷髅头弹及幽灵冰圈。",
"Bone Colossi / skull projectiles","骨巨像与骷髅投射物","Lizabet summons waves rather than a conventional boss fight. Tank taunts bone colossi and evades heavy strikes; DPS clear mobs. Flying skulls are actual directional projectiles that knock players down, sidestep their flight lines. Avoid moving ghost ice fields.","Lizabet 召唤多波援军，并非普通直接首领战。坦克嘲讽骨巨像并躲重击，输出清怪。骷髅头是沿方向飞行的投射物，会击倒玩家，横移躲开飞行线；同时躲幽灵移动冰圈。")
put("fl",2,"Interrupt tiger pin; kite explosive wolves; tank bear beside guar.","断虎扑食，单独风筝爆炸狼；坦克把熊拉至瓜尔旁。",
"Menagerie / pursuit","兽群与追踪","Tank taunts bear and positions near ranged guar. Tiger and exploding wolves cannot be controlled by normal taunt; targeted players circle away from other players, don't run into explosive flowers. Guar poison stays clear.","坦克嘲讽熊，放在远程瓜尔附近。虎及爆炸狼无法用普通嘲讽控制，被追者绕圈避开队友，不踩爆炸花，也不踏瓜尔毒圈。",
"Tiger leap","虎扑食","Tiger pins and eats selected player; interrupt immediately or kill it before mechanic. Mini-bosses respawn, so continue monitoring after kill.","虎扑倒随机队友扑食时立即打断；也可在发动前先杀。小首领会复活，杀完仍需留意再次出现。")
put("fl",3,"Destroy activated relic immediately; spread shock fields, avoid poison.","立刻摧毁已激活圣物；电圈分散，躲毒圈。",
"Relics","圣物","Tank stays on lich in center. Watch outer relic light up; focus activated relic to stop poison fields, lightning zones or add summons. If left alive boss becomes immune. Spread out especially during stacking lightning circles; avoid delayed ground explosions.","坦克在中间贴巫妖。外围圣物亮起时立即集火，解除毒地板、雷圈或召小怪；长期不破坏会使首领免疫。尤其不要叠加电圈，躲延迟爆炸。")
put("fl",4,"Chains of Death: kill Sabina ghost immediately before Ulfnor reaches victim.","死亡锁链：Ulfnor 到达前集火击杀 Sabina 幽灵，救被拉住的人。",
"Chains of Death","死亡锁链","Sabina vanishes and reappears near edge, chains one player. Victim cannot act; other players focus ghost to zero health before Ulfnor arrives and impales victim. Call trapped player's position.","Sabina 消失后在外围出现，用锁链困一人，受害者不能动作；其他人立刻集火幽灵至零血，在 Ulfnor 走到并刺穿受害者前救人。点名者报方位。",
"Fire sword","火焰剑","Tank blocks heavy; others stay clear. Dodge straight traveling fire and three bouncing fire projectiles; cleanse DoT if needed, break fear. Keep boss near center for movement room.","坦克挡重击，其余人远离。躲直线火地板和三道会反弹火弹，必要时净化持续火伤并解恐惧。首领靠中心留移动空间。")
put("fl",5,"Crystals at 85/75/65/55%; kill fast. Ghost wave: yellow NPC barrier; poison bomb: each gets own yellow cleanse.","85/75/65/55%晶体立即杀；幽灵墙躲黄光NPC屏障；毒弹每人独取黄圈净化。",
"Poison / skulls","毒池与骷髅弹","Tank moves dragon just enough to keep clear of growing poison pools, group stays off poison and snaring Shalks (root and kill). Orryn enters arena casting skulls at players; interrupt channel, do not chase invulnerable caster.","坦克适度挪龙，远离增长毒池；组员离毒和减速甲虫（定身并杀）。Orryn 入场持续发骷髅弹时立即打断，不追无敌死灵法师。",
"Animus Crystals / roots","晶体及定身","At 85/75/65/55% crystals activate at edge; destroy before repeated reinforcements. Save stamina for root escape especially near poison.","85/75/65/55%外围晶体激活，立刻摧毁防援军无限刷新。留耐力解定身，尤其邻毒池时。",
"Ghost waves / shelter","幽灵墙及屏障","When ghost line appears, look for friendly yellow-glowing NPC and stand behind protective barrier until line passes; touching ghost kills. Do not assume empty gap in normal pre-execute.","幽灵成排出现时寻找友方黄光NPC，在其护障后等幽灵通过；触碰幽灵致死，普通前段不要假设有安全缺口。",
"Poison Bomb","毒弹","Dragon climbs wall after fear roar; break free and find one yellow cleansing circle per player before dragon spits poison. Each needs their own circle; untreated target dies.","龙恐惧吼叫后爬墙，立即解控，在喷毒前每人分别取得一个黄色净化圈。不要抢别人的圈，未净化会死。")
hm("fl",5,"HM: each crystal spawns Colossus; execute refills ~50%, find ghost gaps (NO barrier), colossi 40/30/20/10%.","HM晶体即时出骨巨像；斩杀回血约一半后无屏障，找幽灵墙缺口；40/30/20/10%再出巨像。",
"HM crystals / colossi","HM晶体与骨巨像","Two snaring Shalks instead of one. Each crystal immediately spawns Colossus and more if left up. Tank taunts and blocks charges or dodges; non-tanks cannot survive charge. Kill crystal and colossus promptly.","减速甲虫由一只变两只。每个激活晶体立即出骨巨像，不快杀还会增加；坦克拉并挡冲锋或翻滚，非坦克不能硬吃。优先晶体及巨像。",
"HM execute","HM斩杀阶段","After Orryn restores dragon to roughly half health, ghost rows have gaps but no yellow NPC barrier. Call incoming row and cross its safe gap early, never touch ghost. Colossi arrive at 40/30/20/10%; tank grabs and DPS kill while all continue cleansing poison bomb and avoiding pools.","Orryn 将龙恢复至约半血后，幽灵墙有缺口但不再有NPC屏障。报墙方向、及早穿过空隙，不能碰幽灵。40/30/20/10%出骨巨像，坦克抓住、输出杀，同时还需毒弹净化及避毒池。")
put("scp",1,"Separate ogres; freeze in small spikes for Snow Tremor, hide behind tall pillar for huge ice ball.","双食人魔分开；雪震前踩小冰刺保持冻结，大冰球蓄力躲高冰柱后。",
"Snowstorm / Snow Tremor","暴风雪与雪震","Tank taunts both: Orzun at edge, Rinaerus remains center. Rinaerus snowstorm produces small ice spikes; near storm end everyone deliberately freezes in a spike to survive Orzun's Snow Tremor. Stay frozen until explosion releases you.","坦克两只都嘲讽，Orzun 拉场边、Rinaerus 固定中央。Rinaerus 暴风雪产生小冰刺；雪结束前全员各踩冰刺保持冻结，挡住 Orzun 的雪震，直至爆炸自动解冻。",
"Huge Ice Ball / summons","巨大冰球及召唤","When Rinaerus channels huge ice ball and tall single pillars appear, hide behind pillar from caster. Interrupt skeever summon and kill both bosses close together; if ranged dies long before melee, no spikes remain for next Snow Tremor.","Rinaerus 蓄力巨大冰球且场中出单个高冰柱，躲柱背卡其视线。打断召唤鼠；两只尽量同步击杀，远程提前死太久会失去下一次雪震保护。")
put("scp",2,"Every 10% laser orb petrifies close players; ally synergy releases; interrupt Laser Eye.","每10%出激光球，靠近会石化；队友协同解救，打断首领激光眼。",
"Laser orbs / Laser Eye","激光球与激光眼","Each 10% health gate produces untauntable orbs; avoid their beams/proximity. If ally petrified, approach and use rescue synergy immediately. Gargoyle channels lethal Laser Eye at petrified player if not freed; interrupt channel.","每10%血量触发不能嘲讽的激光球；远离光束及球。队友石化立刻靠近协同解救，拖太久首领蓄致命激光眼，其他人须打断。",
"Bleed / burn pacing","出血及压阶段节奏","Tank receives severe bleed; heal continuously, block heavy. Do not trigger multiple orb waves before rescuing team; save execute ultimates until stable.","坦克高额出血，需要持续治疗并挡重击。别在尚未解救队友时连压多波球；局势稳定后集中终极斩杀。")
put("scp",3,"Tank plugs erupting ice hole; kill leimenids every 10%; avoid icy water.","坦克站冰喷口堵住，10%出莱曼尼德立即杀；勿下冰水。",
"Ice hole / stomp","冰喷口与跺地","When Aldis channels and ice hole appears, tank stands on it blocking to stop spikes hitting party. Step out of stomp or block. Avoid icy water around platforms.","Aldis 蓄力出现冰喷口时，坦克站孔上格挡防冰刺打全队。躲开跺地或格挡；别踩平台周边冰水。",
"Corrupt Leimenids","腐化莱曼尼德","Spawn at 10% health intervals; kill before they trap players in disease geysers. More adds plus ice hole can overwhelm healing; pause damage if needed. Break free of fear roar.","每10%血量新增，优先击杀防疾病喷泉困人。多小怪加冰喷口会压垮治疗，必要时停压阶段；恐惧吼叫需解控。")
put("scp",4,"Kill reagent adds; walk over NPC's potion in center to cleanse. Tank plugs active green vents.","杀药剂材料小怪；踩NPC扔中央的解毒药，坦克堵绿喷口。",
"Poison / antidote","中毒及解毒药","Screen color change shows poisoned phase. Kill needed ingredient adds, listen to Jorvuld; when he throws potion in center, walk over it to remove poison and gain positive buff. Don't ignore spawn while debuffed.","画面变色表示中毒阶段。清需要的材料小怪，注意 Jorvuld 提示；解药扔到中央时全员踩过以解除毒效果并得到增益。减益期间也要处理援军。",
"Poison vents","毒喷口","Tank watches green floor grates and stands over active vent to absorb poison instead of letting waves hit party; use ranged taunt on archer Mortieu. Avoid conal poison and clear adds.","坦克观察地板绿色格栅，站活动喷口吸收毒浪，否则打到组员致命；Mortieu 为远程弓手，使用远程嘲讽。躲正面毒锥并清援军。")
put("scp",5,"Fire beam: swap interceptors every 1–2 hits. 80/60/40/20% kill 2 ice adds; EVERYONE enter dropped shield.","火线每1–2击换人挡；80/60/40/20%杀两冰怪，全员进落地盾。",
"Fire Cage / beam","火牢与火线","A player is knocked and caged; cannot break free. Other players stand between Zaan and victim while blocking, rotate after one or two hits, never stay in beam for many ticks. Tank faces cone away; non-tanks avoid small lethal shieldbash circle even if blocking.","点名者倒地被火牢控制，不能自行解控。其他人站 Zaan 与受害者之间格挡挡线，一两击就换人，不连续硬吃。坦克扇形朝外；非坦克避开小范围致命盾击圈，格挡也不保险。",
"Ice adds / Poison Wave","冰怪与毒浪","At 80/60/40/20% two ice adds must die quickly or party freezes. Zaan drops shield: all enter its indicated safe area until full-room poison passes. Leave before she picks shield up again.","80/60/40/20%出现两冰怪，慢杀全队冻死。Zaan 落盾时，全员进入盾保护圈等全场毒浪结束，再在她捡盾前撤离。",
"Pestilent Breath / fire waves","雕像毒浪与火浪","One-third of arena may be covered by lethal statue breath; position near boundary and sidestep to clean section. Targeted small marker before fire waves means move left/right repeatedly; never overlap others.","随机一个三分之一区域会被雕像致命喷毒覆盖；靠近区域交界，看到提示立即侧移干净区。火浪前个人小标记出现，左右移动躲连发，不与队友重叠。")
hm("scp",5,"HM 3 ice adds at every 20%; four distinct shelters: shield, ice spike, disease geyser, petrification laser.","HM每20%出三冰怪；全场毒时一人一种保护：盾、冰刺、疾病喷泉、石化激光。",
"HM adds / reserve shelters","HM援军与预留保护","Read Zaan's Ritual Scroll before pull. Extra frost atronach leaves freezing spike on death; corrupt Leimenid leaves disease geyser only if not stunned when killed (avoid burning/fire near death). Laser orb creates petrifying beam; accidentally petrified players can be rescued with synergy during normal phase.","开战前阅读 Zaan 仪式卷轴。额外冰元素死后留下冻结冰刺；腐化莱曼尼德死亡时未眩晕才会留疾病喷泉（濒死避免火伤燃烧触发眩晕）。激光球产生石化光束，常规阶段误石化可协同解救。",
"Four-person poison assignment","四人毒浪分配","At 80/60/40/20% kill three ice adds (not two), then one player each uses shield, freezes in ice spike, lifts in geyser, and petrifies in laser. Assign roles pre-pull (healer shield recommended). Do not consume spike/geyser early; use at poison cue and repeat every phase. Ordinary fire beam interception still required.","80/60/40/20%需杀三冰怪而非两只，全场毒浪时四人分别进盾、冰刺冻结、喷泉浮空、激光石化。开战前分配（治疗建议进盾），不要提前消耗冰刺或喷泉，毒浪蓄力才使用，每阶段重复；常规火线仍需轮换挡。")

-- Alternate encounter unit names from named guards; preserve stable saved indices.
do
 local b=A.byKey.wgt.bosses[3]
 for _,n in ipairs({"Empress Regent's Guard","Micella Carlinus","Cordius Pontifio","Otho Numida"}) do b.aliases[#b.aliases+1]=n end
end
