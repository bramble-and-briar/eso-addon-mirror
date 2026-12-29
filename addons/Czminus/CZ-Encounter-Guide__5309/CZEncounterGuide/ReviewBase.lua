-- 1.2.0 base-game guide revision. Existing encounter IDs remain unchanged.
-- English ability names are guide-attested labels where available; Chinese labels
-- are descriptive translations, not guaranteed to match the localized combat log.
local A=CZEncounterGuide
local function M(en,zh,bodyEN,bodyZH)
    return {{en,zh},{bodyEN,bodyZH}}
end
local function R(key,index,en,zh,mechanics,hm,hmEN,hmZH)
    local b=assert(assert(A.byKey[key]).bosses[index])
    b.base=mechanics
    b.brief={en,zh}
    if hm then b.hm=hm;b.hbrief={hmEN,hmZH} end
end
local function scroll(detailEN,detailZH)
    return {M("Scroll of Glorious Battle","荣耀战斗卷轴",detailEN,detailZH)}
end
-- Fungal Grotto I.
R("fg1",1,"Interrupt Agony; stack durzogs; avoid frontal blows.","打断 Agony 眩晕；聚猎犬；避正面连击",{
 M("Agony","痛苦","Interrupt the channel before the target is stunned. A stunned player can break free.","读条时打断，否则目标眩晕；被控者解控。"),
 M("Frenzy of Blows / adds","正面连击与随从","Tank collects goblins and durzogs, chains ranged enemies if possible and turns the frontal flurry away. Damage dealers stay behind and cleave the pack. If an add targets the healer, bring it to tank rather than scatter.","坦克聚地精、猎犬并拉弓手，固定面向使连击远离队伍；输出绕背范围清怪。治疗被小怪追时带回坦克身边。")})
R("fg1",2,"Red beam circle out; kill guards; block Haymaker.","红束扩张圈带离；先杀守卫；格挡重击",{
 M("Shock Assault / guards","入场跳砸与守卫","Let tank catch the boss landing from the ledge. Kill the two goblin guards early; leave their fire standard and keep charge paths clear.","坦克准备接石台跳下来的首领；优先清两名地精守卫，离开其火旗及冲锋路径。"),
 M("Daedric Blast","魔族爆发","A red beam marks a player and an area grows around them. The marked player steps away from every ally until it resolves, then returns to heals.","红色射线点名，脚下圆圈不断扩大。被点名者立即带离所有队友，爆炸结束再回治疗范围。"),
 M("Haymaker / Staggering Roar","重拳与震慑咆哮","Tank blocks the heavy to avoid knockdown. At low boss health, back out of the roar circle rather than trying to finish in it.","坦克格挡蓄力重拳防击倒。低血量时咆哮大圈扩张，先撤出再斩杀。")})
R("fg1",3,"Kill two dreugh; pull target repositions; flank Shocking Rake.","先清双德鲁格；被拉后绕回背面；避电爪横扫",{
 M("Pull / Shocking Rake","拉拽与电击横扫","If dragged beside the boss, immediately return to a flank. The tank fixes its facing; the cone hits in front. Clear the two accompanying dreugh before settling into boss damage.","随机拉人后立即绕回侧后方；坦克固定朝向，横扫为正面锥形。先清随行两只德鲁格，稳定后输出本体。")})
R("fg1",4,"Bring Mudcrab Swarm onto boss and AoE.","泥蟹群带回巨蟹脚下集中范围清理",{
 M("Mudcrab Swarm","泥蟹群","The giant crab repeatedly produces smaller crabs. Stand close enough that the tank can pick them up and damage dealers can cleave; the healer avoids running off with the swarm. No separate special phase is documented.","巨型泥蟹持续召唤小泥蟹；被追者靠近坦克，输出在本体脚下群杀，治疗不要带怪绕场。未查到独立阶段。")})
R("fg1",5,"Leave Lightning Field; block Lunge/flurry; group crabs.","大电圈立即撤；格挡突袭与连击；聚清泥蟹",{
 M("Lightning Field","闪电场","The large circular telegraph under Kra'gh signals an imminent lightning discharge. On veteran, even a healthy DPS can die; move completely beyond its edge and return only after it ends.","本体脚下迅速扩大的圆圈预告电击爆发。老兵足以秒杀输出或治疗；必须出圈边，结束再回。"),
 M("Lunge / Storm Flurry","突袭与风暴连击","Tank maintains facing, blocks both heavy/rapid attacks and avoids a knockdown. Keep small crabs with the boss for cleave.","坦克固定面向，格挡突袭和连续攻击防击倒；泥蟹带到首领旁被范围技能清除。")},scroll("Read the scroll in veteran before the pull. Same documented mechanic pattern, increased pressure and health; plan stamina to exit Lightning Field every time rather than relying on shields.","老兵开战前读挑战卷轴。公开攻略未记录独立新招式，血量及伤害更高；不要依赖盾硬吃大电圈，预留耐力撤离。"),"HM: scroll; never tank Lightning Field as DPS.","HM：开战前读卷；输出治疗绝不硬吃大电圈")

-- Fungal Grotto II.
R("fg2",1,"Kill both healers; poison pools at edge; interrupt Spray.","先杀两治疗怪；毒池带边；打断正面喷吐",{
 M("Healers / Bite","治疗随从与重咬","Two healers support the spider; tank groups them if possible and blocks heavy bite. Interrupt healing until they die.","两名治疗随从为蜘蛛回血；坦克尽量集中并格挡重咬。持续打断治疗直到杂兵死亡。"),
 M("Spit Poison / Spray","毒液点名与喷吐","The poison target places the damaging ground effect away from allies, then leaves it. Tank turns the interruptible cone away; bash to stop the spray.","毒液点名者把毒池留在队伍外侧，立即移出。坦克把可打断的正面喷吐朝外，近战打断。")})
R("fg2",2,"Pinned ally: all kill ONE shade; tether partners separate; kill four aspects.","队友被钉：集火同一暗影；黑链两端拉开；清四分身",{
 M("Shadow Execution","暗影处决","Four shades pin one player while a blade descends. All unpinned players immediately focus the SAME shade; killing one releases the victim. Do not split damage among four or continue on boss.","四暗影束缚一人，刀刃缓缓落下，落到底会致死。其余三人立即转同一暗影，杀一个即可救人，不要分打四个或贪本体。"),
 M("Shadow Chains","暗影锁链","A dark tether links two players; run in opposite directions until it snaps. If one is tank, the other creates distance while tank keeps boss controlled. Do not stay tethered in the group.","黑色连线连接两人；向反方向拉开直到断开。若连接坦克和队友，队友主动跑远，坦克继续控本体。不要连着线抱团。"),
 M("Obsidian Aspects / Ripper","黑曜分身与重击","When she splits into four attackable aspects, clear them to restore the boss phase. Tank blocks Ripper and avoids moving out of healer range.","本体分成四个可攻击幻影时全部击杀使本体回归；坦克挡 Ripper 重击，不要跑出治疗范围。")})
R("fg2",3,"Black beam target kites three spiders alive; focus Ciirenas.","黑束点名者带三蜘蛛远离，勿杀蜘蛛；全队打本体",{
 M("Spiders / pheromone target","三只蜘蛛与信息素点名","Do not kill the three spiders: their deaths give Ciirenas high resistance. The black-beam target guides them to the side without AoE, attacks the boss at range and stays in healer reach. Tank can initially hold them apart from cleave.","切勿击杀三只蜘蛛，会使首领获得高抗性。被黑束点名者把蜘蛛带到一边、不用范围技能，远程打本体并保持治疗距离；坦克开局可将蜘蛛拉离输出。"),
 M("Dark Bolt","暗影弹","The caster retreats to attack from range. Keep her safely away from the cliff/reset boundary; tank uses ranged taunt as needed.","法师可能后撤施法；避免追到悬崖边使遭遇重置，坦克需要时远程嘲讽。")})
R("fg2",4,"Assign portal runner; kite chase beam; leave boss explosion.","指定进门清蜘蛛；追踪光束带离；躲本体爆炸圈",{
 M("Portal","洞穴传送门","Assign a player with damage and self-healing nearest the cave mound. When pulled inside, clear the spiders to escape; remaining players stay away from the doorway and maintain tank/healer coverage outside.","预分配有自疗和输出的一人站洞口最近处；被吸入后清蜘蛛脱离。其余人不要抢入口，外场保留坦克治疗。"),
 M("Beam / Explosion","追踪光束与爆炸","A tracking beam chases a player and can burst on impact. Guide it clear of the party, never across the portal runner. When the boss charges a wide circle, leave before detonation.","追踪光束接触可引爆；被追者带离队友，别穿过传送门位。首领蓄力扩张大圈时立刻移出。"),
 M("Shadow Bolt","暗影投射物","A purple bolt can knock its target away; roll when the projectile is coming instead of remaining in a hazard.","紫色投射物会击退目标，看到来袭可翻滚躲避，勿被推入危险区。")})
R("fg2",5,"Let Orb drain finish before potion; step out of Frenzy.","法力抽取结束再喝药；离开旋转连斩",{
 M("Orb of Enervation","法力抽取宝珠","The party loses magicka during the drain. Healer prepares heals and sustain in advance; magicka players save their potion until the effect ends. Do not spend the emergency potion as it starts.","全队持续被抽取法力，治疗预先铺持续治疗并准备回蓝；法系保留药剂直到抽取结束，勿在刚开始就喝。"),
 M("Frenzy / heavy","旋转连斩与重击","Move beyond his melee spin and re-enter once the swing ends; tank blocks the heavy hit. Bring any accompanying adds to the boss.","旋转连斩时退到近战范围外，结束再进；坦克挡重击，随从集中清。")})
R("fg2",6,"Bait three dark pools as a group; move together; protect against beam.","抱团集中三黑池；一起换边；光束阶段治疗或保护罩",{
 M("Growing Corruption","蔓延腐化","Vila teleports to three players in succession, dropping expanding dark pools. Stack at one planned spot to concentrate the drops; after the sequence relocate to a clean patch together. Do not spread pools across the room.","首领连续传送至三名玩家并留下扩张黑池。预先抱团使三池重叠，序列结束再整体转移到干净位置，勿四散铺满房间。"),
 M("Channeled Shadow / Obsidian Husk","引导暗影与黑曜外壳","Laser phase damages the party heavily. Non-HM can shelter within the protection of the Obsidian Husk; alternatively stack for coordinated shields and healing. A healer prepares burst healing before the phase begins.","引导光束阶段全队高伤。非 HM 可进黑曜外壳保护区，也可抱团靠盾和团疗存活；治疗提前准备抬血。"),
 M("Shadow Bolt","暗影弹","Tank maintains taunt on stationary caster and can move out of casting range to make her relocate if the floor becomes unsafe.","坦克保持嘲讽；法师站定施法若地面不安全，可利用超出射程让首领挪位。")},{M("Fearless Assaulter","无畏挑战（Fearless Assaulter）","No party member may use the Obsidian Husk protection during the entire fight. No scroll is needed for this achievement. Stack OUTSIDE the bubble for burst healing and shields; move as one after the three teleports. One entry invalidates the condition.","整个老兵尾王战任何队员都不得使用黑曜外壳保护区；此成就不是读卷。全队必须在罩外抱团吃盾、爆发治疗，三次传送落池后同步换边。误入保护区会失去挑战条件。")},"HM: NEVER enter Obsidian Husk; stack outside and heal beams.","HM：任何人都别进黑曜保护罩；罩外抱团抬光束伤害")

-- Spindleclutch I.
R("sp1",1,"Cleave summoned spiders; interrupt feeding heal.","群杀小蜘蛛；首领吞尸回血时打断",{
 M("Spider Swarm / Spit","蜘蛛群与喷毒","Bring newly spawned spiders to Spindlekin rather than kiting them away; their webs/poison threaten the healer. Keep tank in front and the party together behind.","新蜘蛛带回本体，不要带着绕场；蛛网和喷毒会压治疗，坦克在前、队友后方集中范围清。"),
 M("Feeding","吞尸治疗","When the boss feeds on a corpse, interrupt to stop restoration, especially with weak damage.","首领吞食尸体回血时立即打断，输出偏低时尤重要。")})
R("sp1",2,"Stay near; bite blocked; poison targets step out.","全队靠近；重咬格挡；脚下毒池撤离",{
 M("Bite / leap","重咬与跳扑","Avoid standing much farther than the rest of the party because the spider leaps toward the farthest target. Tank can brace near a wall and block bites to prevent knockback.","不要单独远离队伍，蛛母会扑向远处目标。坦克可背靠墙格挡重咬防击退。"),
 M("Poisonous Fang / Inject Poison","毒牙与注毒","Step out of the spit-created poison pool; healer maintains healing on the taunted player suffering the poison DoT. Cleave the summoned spiders.","被喷吐后移出脚下毒池；治疗关注持续中毒的仇恨目标，范围清召唤蜘蛛。")})
R("sp1",3,"Interrupt Agony; block Assassinate; group rogue fighters.","打断 Agony；格挡刺杀重击；聚腐化战士",{
 M("Agony","痛苦","Interrupt the stun/DoT channel. Affected players break free when needed; healer stabilizes them.","打断眩晕持续伤害引导；中招者按需解控，治疗补回血量。"),
 M("Assassinate / Blood Craze","刺杀与血狂","Tank blocks charged dagger attack; the twin slashes heal the boss over time, so keep the pressure up. Group nearby rogue fighters and cleave.","坦克格挡匕首蓄力重击；双斩会使首领持续回血，维持输出。把随从拉拢范围杀。")})
R("sp1",4,"Tank blocks charge near wall; clear lane; avoid pull follow-up.","坦克背靠墙挡冲锋；让开路线；被拉后躲后续",{
 M("Charge","冲锋","Tank positions near a wall with the charge path empty of allies; blocking the impact stops the rush. Other players keep to flanks and kill accompanying fighters.","坦克靠墙固定位置，冲锋路径不能有队友；格挡撞击可制止猛冲。其余人侧后站，清随行战士。"),
 M("Chain","拉链","If pulled toward Big Rabbu, block/step out of the following melee damage before resuming output.","被锁链拉到巨魔旁时格挡或移出后续近身伤害，再继续输出。")})
R("sp1",5,"Roll blue fear orb; after mass pull sprint out; kill storm atronach.","蓝球恐惧翻滚；全队被拉即冲出大圈；优先杀风暴元素",{
 M("Arachnophobia","蜘蛛恐惧","Watch the blue projectile fired at a player. Dodge it before impact; it deals damage and fear. Keep enough spacing to see who is targeted, without losing healer range.","观察射向玩家的蓝色投射物，命中前翻滚；命中会伤害并恐惧。适度分散看清点名，不要远离治疗。"),
 M("Web Pull / Explosion","蛛网拉拽与爆炸","If the whole group is pulled to the boss, expect a large expanding circle immediately afterward. Run all the way beyond its boundary; on veteran staying inside is often fatal.","全队被拉到首领脚下后通常紧接扩张大圈，第一时间跑出边缘；老兵留在里面可能直接死亡。"),
 M("Storm Atronach / Impale","风暴元素与刺击","An atronach pursues a target and can burst near them; damage dealers immediately focus it. Tank holds boss facing away and mitigates melee attacks.","元素怪追逐玩家，接近可能爆炸；输出立即转火。坦克保持首领面向并抵御近战刺击。")},scroll("Use the veteran challenge scroll before initiating. The telegraphs remain the same; increased damage makes any missed blue orb or pull explosion dangerous. Do not stack inside the explosion just to maintain DPS.","老兵开战前读挑战卷。现有攻略未显示新增阶段，伤害与血量提高；蓝色恐惧弹和拉拽爆炸务必避开，不为输出留在圈内。"),"HM: scroll; blue orb roll; exit pull explosion promptly.","HM：读卷；翻滚蓝球；被拉迅速跑出爆炸")

-- Spindleclutch II.
R("sp2",1,"Turn Rending Slashes away; block jump Slash; stack bloodfiends.","正面撕裂朝外；挡跳劈；聚清嗜血怪",{
 M("Rending Slashes / Slash","撕裂斩与跳劈","Tank keeps the melee cone off teammates; the vampire jumps into a charged heavy attack, so block the impact to avoid stun. Damage dealers work behind him.","坦克固定面向使近战扇形避开队友；吸血鬼跳跃蓄力重击时格挡防眩晕，输出站后。"),
 M("Adds","嗜血随从","Pull scattered bloodfiends to the boss, kill with cleave rather than leading them around; if healing is stressed, finish the pack first.","把嗜血怪集中到本体脚下范围杀，不要绕场带散；治疗压力高时先清杂兵。")})
R("sp2",2,"Block Cave-In; leave individual Crushing Rocks circles.","全场塌方格挡抬血；脚下独立落石圈必须躲",{
 M("Cave-In / Crushing Rocks","洞穴坍塌与坠落岩石","The room fills with an unavoidable pressure during the ground slams: block and heal. Individual stone impacts show separate ground marks and should be avoided immediately; do not confuse these with the full-room visual.","反复砸地时全场受伤，格挡抬血；另有独立落石预警圈，看到必须马上移出，不要把它误当全场无法躲的圈。"),
 M("Smash","砸击","Tank blocks charged attack against knockback. Keep healer reachable and do not run randomly during collapse.","坦克格挡蓄力砸击防击退，其他人确保治疗可达，坍塌时不要乱跑。")})
R("sp2",3,"Clear ghost waves; NEVER touch red ring edge; roll Drain.","清幽灵波；红环边界内外都不能碰；翻滚资源吸取",{
 M("Ghost waves","幽灵波次","Praxin is initially immune. Spiders, Spindlekin, Big Rabbu/Cerise (with healers), then The Whisperer (with healers) appear in stages. Tank groups adds; interrupt and kill healers first. If previous waves overlap when Praxin becomes vulnerable, bring them under controlled AoE.","开局 Praxin 免疫，依次出蜘蛛、Spindlekin、Rabbu/Cerise 与治疗者、The Whisperer 与治疗者。坦克聚怪，优先打断清治疗；若本体可打时仍有前波小怪，继续控怪群杀。"),
 M("Harrowing Ring","恐怖红环","A red boundary forms around one player. The marked player stays within its center; others remain outside. Crossing the rim in either direction detonates it and can kill players. Wait until the border disappears; do not run the mark through allies.","随机点名红色环形边界。圈内者保持在环内中央，圈外者保持在外，任何人从内或外碰到边缘都可能触发致命爆炸。等红环消失再移动，不要带环穿队。"),
 M("Despair / Drain","绝望与资源吸取","Tank faces stationary boss away from teammates so its three frontal lines miss them. A sigil targeting a player drains resources if it connects; roll to avoid or recover safely afterward.","坦克把站定首领的三道正面直线朝外。资源吸取符文点名命中会大量消耗资源，可翻滚躲避；中招后安全补资源。")})
R("sp2",4,"Keep three atronachs together; lower equally; finish close together.","三血肉元素聚拢；均匀压血；尽量同时击杀",{
 M("Shared Survival Will","共享生存意志","On a death the remaining atronachs gain redistributed health. Do not tunnel one full-health target while the others are high. Lower all three using cleave, then kill in quick succession before the redistribution can undo progress.","任一元素死亡后其余会重新分配血量。不要先单点满血的一只；三只范围均压血，接近斩杀后短时间连续击杀，避免剩余回血拖长战斗。"),
 M("Frontal cones","正面锥形","Tank gathers all three with cones pointing away. DPS and healer remain behind on one side, interrupt nearby dangerous trash if any.","坦克三只全嘲并使锥形背对队友，输出治疗同一侧后方站。")})
R("sp2",5,"Clear four archers; kite moving blood pool; stop attacking block.","先清四弓手；坦克风筝移动血池；首领格挡时停攻",{
 M("Blood Swirl (descriptive)","血液旋涡（机制描述）","The vampire vanishes and trails a moving blood pool toward the tank. Kite it in a controlled arc so no ally stands in the pool and feeds his recovery. Resume direct damage when he reforms.","吸血鬼隐身，血池跟随坦克；有序带池，不要让队友站在池内供其吸血。重新现形再直接输出。"),
 M("Block / heavy counter","格挡反击","He raises a block before the heavy blow. Pause attacks into his defensive posture; tank blocks the ensuing strike. At pull, kill the four ranged Bonemen before their standards accumulate.","首领先进入格挡姿态再重击；避免撞格挡被晕，坦克准备挡后续重击。开怪先清四弓手，避免旗帜叠加。")})
R("sp2",6,"Leave blood pools; block teleport strikes; heal beam target.","离开血池；格挡瞬移逐人攻击；治疗红束点名者",{
 M("Blood Pool / Blood Strike","血池与血击","A pool under a random player drains health: get out instantly and preserve safe ground. During sequential teleports behind each player, block the strike when he reaches you.","随机脚下血池会吸血；立即移出并保留安全地面。首领逐个瞬移到玩家背后攻击时，被攻击者及时格挡。"),
 M("Open Wounds / Sacrifices","开放伤口与祭品","The red beam drains a player; healer supports the target, blocking/rolling is not the solution. Vorenor also feeds on helpless captives; non-HM can kill them to stop his healing.","红束点名吸玩家血，治疗补血，格挡与翻滚非应对重点。BOSS 还从无辜俘虏身上吸取生命；非 HM 可以杀俘虏阻止回血。")},{M("Compassionate Hero","仁慈英雄（Compassionate Hero）","Do not kill any captive innocent victim during the veteran final boss fight. Keep AoE off the captive positions and expect boss healing. Maintain safe boss damage and let all innocent victims live; no trigger scroll.","整个老兵尾王战不得杀任何无辜俘虏。控制范围输出不要波及祭品，首领吸血时稳住输出；所有祭品保活，无需读卷。")},"HM: preserve every innocent captive; avoid cleaving them.","HM：所有无辜祭品必须存活，禁止范围误杀")

-- Banished Cells I.
R("bc1",1,"Heal life-drain target; tank blocks ice tornado; group minions.","吸血点名者抬血；坦克挡冰旋风；聚群怪",{
 M("Life drain / projectiles (descriptive)","吸取生命与投射物（机制描述）","The wraith drains a random player; the healer watches that target and supports immediately. Tank keeps the multi-projectile attack aimed away and blocks it. Do not assume the drain is interruptible.","幽魂会吸取随机玩家生命，治疗立即支援目标。坦克把多重投射物朝外并格挡，不要盲目假定吸血可打断。"),
 M("Ice tornado / adds (descriptive)","冰旋风与随从（机制描述）","Tank faces the cold vortex away and collects the minions so the two DPS can clear them without leaving healing range.","坦克将冰旋风朝外并聚随从，两输出集中群杀，不脱离治疗距离。")})
R("bc1",2,"Block tail swipe; kill Shadow Proxy; interrupt pinned ally.","格挡尾扫；清暗影替身；队友被扑倒立即打断",{
 M("Tail swipe / Shadow Proxy","尾扫与暗影替身","Tank controls the Clannfear and blocks the cone wind-up. DPS kill its shadow copy under group cleave. Face the boss away and avoid standing at the far end of the room.","坦克控恐惧兽并格挡正面尾扫蓄力，输出转火其暗影替身。固定面向，别单独跑到房间远端。"),
 M("Pounce / pin (descriptive)","跳扑压制（机制描述）","If a player is knocked down and pinned by Shadowrend, they should break free if available; another player interrupts the pin immediately. Before the fight, clear initial adds and activate the entrance-opposite switch first, then the second after the Banekin wave.","若队友被扑倒束缚，可解控时自解，其余人立即打断救人。开打前清怪，先用入口对面机关，清召唤巴内金后用第二个。")})
R("bc1",3,"Pull clannfear and adds; move out of charged fire circle.","聚恐惧兽和随从；撤出蓄力火圈",{
 M("Summoned Clannfear / fire ground (descriptive)","召唤恐惧兽与火圈（机制描述）","A summoned Clannfear joins during the fight. Collect it and nearby adds on Angata; kill them together. Her charged fire attack places damage under the aggro target. Tank steps clear without turning the group through the effect.","战中召唤恐惧兽；与随行小怪一起聚到首领脚下。蓄力法术在仇恨目标脚下放火圈，坦克移开不要扫过队友。")})
R("bc1",4,"Kill scamps/skeletons; block stomp and leave its ground circle.","聚杀四魔仆与骷髅；格挡砸地并出圈",{
 M("Stomp / summoned skeletons (descriptive)","跺地与召唤骷髅（机制描述）","Four scamps at pull throw fire effects; tank groups them and boss. Additional skeletons can be cleaved. When the colossus stomps, block the impact then get out of the lingering damage. Healer stays with tank, not a distant stray add.","开场四魔仆投火，坦克聚到骨巨人旁；后续骷髅随本体范围杀。跺地冲击格挡，随后离开残留伤害圈。治疗贴队，勿追散怪。")})
R("bc1",5,"Destroy healing orbs en route; dodge ranged projectile; leave coldfire.","截回血球；翻滚或格挡点名弹；避冷焰",{
 M("Healing orbs (descriptive)","治疗球（机制描述）","Orbs travel toward Rilis and restore him on contact. Tank holds him away from the origin to increase interception time; DPS switch to orbs immediately and resume boss only when clear.","治疗球沿场地飞向首领，接触就回血。坦克把首领拉离球刷新处为拦截争取时间，输出立刻转球，清完再打王。"),
 M("Coldfire / ranged projectile (descriptive)","冷焰与点名弹（机制描述）","When Rilis raises his weapon, leave new fire circles. After his heavy and floor effects he can throw a dangerous magic projectile at a random player; block or dodge the incoming attack. Tank blocks heavy to avoid being displaced.","首领举武器放冷焰，脚下出现火圈移开。重击、地面火焰后可能随机投掷致命魔法弹；点名者格挡或翻滚。坦克格挡重击防击退。")},scroll("Invoke the veteran scroll before engagement. No separate phase verified in the references; manage orb interception and projectile defense under the harder encounter.","老兵开打前读挑战卷。查阅资料未确认额外阶段；严格截治疗球、规避投射物。"),"HM: scroll; kill every incoming healing orb; block projectiles.","HM：读卷；优先截回血球；挡点名弹")

-- Banished Cells II.
R("bc2",1,"Crouching fire channel: move clear; two atronachs first.","蹲伏火雨阶段避地面；先清两个火元素",{
 M("Flame Atronachs / fire channel (descriptive)","火元素与火焰引导（机制描述）","Gather the starting two atronachs for cleave. Her raised staff throws ground fire, and a crouched channel sprays repeated fire circles around her. Leave impacts promptly and get back into a controlled position.","开场两火元素聚拢群杀。举杖投射物落地放火圈，蹲下持续施法会在周围布火圈，及时移出落点再归位。")})
R("bc2",2,"Tank holds Maw still away from group; permanent Bite fire only small steps.","坦克背对团队原地扛；咬击永久火只小幅换位",{
 M("Fire Breath / Swipe","火焰吐息与爪击","The Daedroth faces the tank; all others stand behind or flank the cone. Block heavy frontal hits and maintain taunt.","恐惧魔朝坦克，其他人站侧后避开吐息；坦克格挡正面攻击维持嘲讽。"),
 M("Bite / persistent fire","咬击与永久火池","Bite briefly stuns the taunted player, applies burning and leaves persistent ground fire. Tank should stay at one edge, stacking old fires as long as safe; if forced to move, step a short distance to fresh ground. Healer maintains coverage, never make a long circuit leaving fire everywhere. Press both switches after killing the boss.","咬击眩晕仇恨目标并附燃烧，留下持续不消失的地火。坦克靠边尽量重叠火池，伤害过高时只小幅移到干净地面；治疗跟进，不要带着首领绕场铺火。击败后按两机关开门。")})
R("bc2",3,"Clear two adds; block heavy; leave Whirlwind.","清二随从；挡重击；退出近身旋风",{
 M("Whirlwind / heavy (descriptive)","旋风与重击（机制描述）","Keep the boss with its two starting adds for area damage. When the weapon spin begins, non-tanks step out of melee circle and return when done; block the charged attack to avoid knockback.","将首领和开场两个随从集中清理。旋转武器时非坦克退离近身圆圈，结束回来；蓄力重击格挡防击退。")})
R("bc2",4,"Avoid roaming orbs; clear Banekins/Twilights/Clannfears in order.","绕开游走球；首领隐身时依次清巴内金、翼魔、恐惧兽",{
 M("Orbs / Daedra waves","游走球与魔族波次","Avoid drifting damage orbs, which accumulate over time. When Imiril disappears into an orb, prepare to collect the summoned wave: Banekins, Twilights, then Clannfears. Dead adds are permanently removed; clear each wave before focusing her upon return.","躲不断游走叠加的伤害球。Imiril 消失进入球内后聚即将出现的魔族波次：巴内金、翼魔、恐惧兽。每波尽早杀完，首领现身再转火。"),
 M("Charged ground cast (descriptive)","蓄力范围施法（机制描述）","Move out of the large cast area or block if unavoidable. Do not let tank and healer become isolated while chasing separate ranged adds.","蓄力大范围施法时移出，来不及则格挡。不要因追分散远程怪而让坦克治疗彼此脱节。")})
R("bc2",5,"Hit unshielded sister; kill healing spheres; block frontal waves.","打没盾的姐妹；截治疗球；格挡正面地波",{
 M("Sisters' shields / healing orbs","双姐妹护盾与治疗球","Control both sisters. When a shield appears on one, switch damage to the other instead of wasting attacks. Stop healing spheres before contact. Tank can pull the pair together using line-of-sight around a pillar.","坦克控制姐妹两人；一人起盾就转另一人，勿浪费输出。治疗球到达前击杀；必要时利用柱子卡视角让二者靠拢。"),
 M("Frontal waves (descriptive)","正面波浪（机制描述）","Their charged cast sends ground attacks forward. Tank blocks and keeps allies from standing behind the tank along that path; healer stays available for both enemies' pressure.","蓄力沿正面发地波，坦克格挡，队友避开坦克后方同一路线；治疗兼顾双王伤害。")})
R("bc2",6,"Match red/blue curse rune; intercept orbs; cleave Daedroths (non-HM).","落地按红蓝诅咒踩同色符文；截治疗球；非HM清恐惧魔",{
 M("Bubble curse / colored runes","浮空气泡与双色诅咒","Rilis lifts a player in a bubble. Upon landing, look at the curse color (red or blue) and move to the matching rune on the ground to remove the damaging slow. Healer supports the player until cleansed.","首领将玩家抬到空中，落地立即看自己红或蓝诅咒颜色，跑到地面对应同色符文消除持续伤害和减速；治疗支援直到净化。"),
 M("Orbs / teleport / coldfire","治疗球、瞬移与冷焰","Boss teleports around the room. Reapply taunt and keep group clear of cold-fire pools; DPS intercept incoming healing orbs instead of chasing the boss blindly.","首领频繁瞬移，坦克补嘲，队伍避冷焰地面；输出优先截治疗球，不要只追本体。"),
 M("Daedroths (non-HM)","恐惧魔（非 HM）","Tank taunts the summoned Daedroths so their breath faces away from DPS/heals. Kill them as they appear in ordinary veteran to avoid stacked fire pressure.","坦克接恐惧魔，吐息面向外；普通老兵随刷随清，避免多只火伤叠加。")},{M("Cursed Hero","诅咒英雄（Cursed Hero）","Finish veteran Rilis with at least THREE Daedroths still alive. No scroll. Slow or stop boss damage if three have not spawned. Tank takes them away from boss cleave; healer covers tank and curse runners. Kill incoming healing orbs but keep the Daedroths alive until Rilis dies.","老兵尾王死亡时至少三只恐惧魔仍存活，无需读卷。没刷够三只时控血停手；坦克把魔族拉离本体范围输出，治疗照顾坦克与净化者。保持截治疗球，但尾王死之前不得清掉保留的三只。")},"HM: count 3 living Daedroths before kill; keep them out of cleave.","HM：斩杀前确认三恐惧魔存活；拉离范围输出")

-- Darkshade Caverns I.
R("dc1",1,"Interrupt Heal/Heat Wave; sidestep fire projectiles.","打断回血和火浪；躲举杖施法的火球落点",{
 M("Heal / Heat Wave","治疗与火浪","Interrupt Neloren's healing immediately; control the two healer adds and finish them. A fire trail travels outward and can be sidestepped or interrupted at its cast.","首领自己引导治疗时立刻打断；控制两名辅助治疗并击杀。火浪沿地面射出，可侧移，也可在施法时打断。"),
 M("Charged Fire","蓄力火焰","Raised staff means incoming fireballs. Do not stand on the projected landing areas; tank keeps boss oriented with access for interrupts.","举杖表示火球将落地，离开预警和地火；坦克固定首领面向便于近战打断。")})
R("dc1",2,"Leave poison vial; follow relocated boss; clear Kwama waves.","毒瓶落点撤；跟随首领换位；及时清矿虫波",{
 M("Extracted Poison / Diversion","提取毒液与转移","Move out of the thrown vial's toxic area; a close-range burst then stuns and the foreman runs to a new position. Do not chase through poison; reposition as a group after the burst.","毒瓶投掷后离开毒池；近身爆发可能眩晕，随后工头跑去新位置。不要追过毒池，爆发后队伍一起换位。"),
 M("Kwama Summon","召唤矿虫","Adds appear in waves (guides document around 75/50/25%); pull them to the boss and clear before pushing next wave if damage is low. Healer remains with tank during moves.","矿虫按阶段召唤（资料约75/50/25%）；坦克聚本体旁，输出偏低时清完再压下阶段。治疗跟随坦克转移。")})
R("dc1",3,"Interrupt repeated Ground Pound; avoid scrib pools; stay close to stop leap.","打断连续砸地；躲虫池；不要过远触发跳扑",{
 M("Ground Pound","连续砸地","When Hive Lord repeatedly pounds the floor, group-wide damage continues until stopped. The nearest free player bashes the channel immediately rather than trying to outrun it.","大型矿虫持续砸地造成全体伤害；最近能动的玩家及时打断，勿试图只靠跑出去逃避。"),
 M("Overhead Smash / Leap","头顶砸击与跳扑","Tank blocks frontal smash and stabilizes the boss, everyone else stays near behind to reduce distant-player leaps/stuns.","坦克挡正面砸击并固定面向，其他人近身侧后，避免远位触发跳扑眩晕。"),
 M("Summon Scribs","召唤幼虫","A pool spawns under a player and can stun before three kwama emerge. Step clear, gather the bugs and AoE with the boss.","玩家脚下生成虫池，可先眩晕再出小矿虫；避开后集中群杀。")})
R("dc1",4,"Taunt Slap; drag boss out of expanding Poison Cloud.","格挡拍击；毒雾出现把首领拉出干净地面",{
 M("Slap / Poison Cloud","拍击与毒雾","Tank blocks its heavy slap to avoid immobilization. The large poison cloud often forms under the boss; move it off the cloud so melee can attack from clean ground rather than stand inside the poison.","坦克格挡重拍防被击倒束缚。巨型毒云常出在首领脚下，坦克将它拉出毒区供近战安全输出，不要硬站毒中。")})
R("dc1",5,"Block Steamwall; leave Blade Storm; step out of jump slam.","挡蒸汽重击；旋刃风暴退开；避跳砸圈",{
 M("Steamwall / Energy Blast","蒸汽墙与能量爆发","Tank blocks the heavy steam hit, especially at pull, to avoid immobilizing knockdown; initial ranged energy burst can catch multiple players, so keep the line clear.","坦克格挡蒸汽重击防击倒束缚，开场远程能量冲击可能命中多人，队友避开正面。"),
 M("Groundquake / Blade Storm","地震与旋刃风暴","The construct jumps then slams, followed by occasional frenzied spin. Non-tanks step away from the radius; tank mitigates or moves to the nearest safe edge. Keep other constructs together for cleave.","构装体跳起砸地，并可能高速旋转；非坦克离开范围，坦克格挡或小幅退出。四周机械援兵集中清理。")})
R("dc1",6,"Green pull out of heals; red chase kite; blue lightning move.","绿：拉离治疗蛛；红：追谁谁风筝；蓝：移动躲落雷",{
 M("Green: Summon Spider / Smash / Decapitation","绿：治疗蜘蛛、砸击、斩首","Spiders create healing spheres that restore the Sentinel if it stands inside. Tank moves boss away while keeping cone off group, blocks the heavy knockback; destroy spiders when the floor fills.","蜘蛛制造治疗球区，本体站进去会回血。坦克拉离治疗位、正面朝外并挡蓄力斩首防击退；治疗区太多时优先杀蜘蛛。"),
 M("Red: Cyclone","红：追踪旋风","The machine spins and chases one player regardless of the normal facing. The pursued player keeps moving at range, avoiding healing spiders and allies. Do not turn into the spin for a damage cast.","机械红色高速旋转追随机玩家，不按平时朝向。被追者持续拉开带走，避队友与治疗蜘蛛；别贪输出停下。"),
 M("Blue: Lightning Barrage","蓝：闪电弹幕","Boss anchors itself and repeatedly drops lightning on players. Spread slightly, take short steps out of each strike, keep healer reachable; return to normal positions when color changes.","机械定身向玩家连续投落电圈。全队适度分散，小步离开每次落点并保持治疗范围；颜色变化后归位。")},scroll("Activate the veteran scroll before combat. Existing accounts describe the same red/blue/green cycle with amplified health/damage; stay off healing fields and respect every Cyclone chase.","老兵开战前读卷。现有资料显示颜色循环相同但血量/伤害提高；特别避免首领站治疗区及红旋风追击。"),"HM: scroll; repeat green heal avoidance / red kite / blue dodge.","HM：读卷；绿离治疗区、红风筝、蓝躲电圈")

-- Darkshade Caverns II.
R("dc2",1,"Foreman turns flame clockwise; move with it or out of range.","工头举杖顺时针喷火；跟旋转安全侧或退出射程",{
 M("Flamethrower (descriptive)","旋转喷火（机制描述）","Foreman raises the staff and slowly rotates a damaging fire stream clockwise. Move with the sweep on its safe side or back beyond its reach. Tank shields/blocks as needed but the party avoids the cone.","工头举杖顺时针转动喷火，非坦克跟着安全侧旋转或退到射程外；坦克按需抗伤，队友不能站在火流正面。"),
 M("Skull / nearby enemies (descriptive)","骷髅弹与随从（机制描述）","When he withdraws and launches a skull at the aggro target, block or dodge. Clear initial adds with controlled area damage.","首领后撤投骷髅弹时仇恨者格挡或翻滚，开场随从聚拢范围清。")})
R("dc2",2,"Break shield during slams; interrupt sedating/draining Scribs.","护盾连续砸地时破盾；打断眩晕和抽资源幼虫",{
 M("Sedating and Draining Scrib","麻醉幼虫与抽取幼虫","Two side scribs respawn if killed; tank controls them and free players interrupt charged effects rather than repeatedly tunneling the adds. They can stun or drain resources.","两种幼虫杀后可重生，坦克控住，队友打断其充能技能，防眩晕及资源抽取；勿一直单打复活杂兵。"),
 M("Shield / Ground Pound","护盾与连续砸地","A shield accompanies repeated ground slams. Everyone switches to breaking shield; doing so stops the AoE pressure. Healer uses strong group heals and tank keeps frontal damage away.","首领起盾并反复砸地；全队立即集中破盾，破盾停止此轮全场压血。治疗爆发抬血，坦克仍把正面朝外。")})
R("dc2",3,"Stack three Alit; equalize health; kill within short succession.","三巨蜥聚一起均压血；短时间内同时击杀防复活",{
 M("Revival / leap (descriptive)","互相复活与跳扑（机制描述）","The three Alit resurrect fallen companions if the living ones are left standing. Keep them close, lower health evenly and finish in quick succession. Tank holds three aggro, blocks their jumps and turns frontal bites away.","三巨蜥会复活死去的同伴；聚在一起均衡压血，然后短时间全部斩杀。坦克都嘲住，格挡跳扑、正面撕咬朝外。")})
R("dc2",4,"Reflective shield: kill Netchlings; burst when Grobull falls vulnerable.","反弹盾时杀小水母破盾；本体落地虚弱再爆发",{
 M("Reflective lightning shield","反弹闪电护盾","While shielded, avoid direct projectile damage on Grobull. Tank controls it as practical through teleports; move clear/block the shock burst at its arrival. Damage dealers target newborn netchlings instead.","护盾期间避免对本体打反弹投射物；坦克尽量控制瞬移，躲或格挡落点电爆。输出优先新生小水母。"),
 M("Netchlings / vulnerability","小水母与虚弱窗","Each killed netchling contributes to weakening the boss shield. Stack and AoE them until shield drops, then use burst/ultimates during the short exposed phase. Return to adds when shield comes back; avoid stockpiling a swarm.","每杀一只小水母都会削减本体盾；聚清至盾消失，再用大招爆发短暂虚弱阶段。起盾后切回小怪，不要让水母群堆积。")})
R("dc2",5,"Construct gauntlet: pull controlled packs, block heavies; kill spheres first.","机械构装体波次：分批聚怪挡重击，先处理危险球体",{
 M("Construct gauntlet (encounter, not separate named boss)","机械军团（波次遭遇，非独立命名首领）","The route after Grobull contains an army of constructs before the Engine Guardian. Avoid pulling too many groups simultaneously; tank collects melee and controls ranged spheres, DPS cleaves and kills casters first. No distinct named boss or unique HM mechanic was confirmed.","Grobull 后通往引擎守卫的路上有机械军团。不要一次引过多组；坦克聚近战控远程球体，输出范围清并优先危险施法者。未确认该条有独立正式首领名或 HM。")})
R("dc2",6,"Red avoid flame; blue kill spheres; green group heals (levers allowed non-HM).","红躲喷火；蓝先杀机械球体；绿毒雾抱团抬血（非HM可拉杆）",{
 M("Room entry / color changes","入房与颜色切换","Wait for all four players before crossing the threshold; first entry can awaken the moving construct and close the room. Tank cannot rely on normal aggro to hold it stationary. Save burst for its pauses between modes.","四人到齐再跨门，首人进入可唤醒机械并关门。守卫移动不完全受常规嘲讽固定；模式切换停顿时集中爆发。"),
 M("Red phase","红色喷火","Moving flame stream sweeps around the machine; step into a safe angle or block unavoidable fire, avoid persistent projectile impact circles.","机械移动时喷火扫场，转到安全角度，来不及则格挡；避火球落点留下的火圈。"),
 M("Blue phase","蓝色电击与机械球","Shock beams threaten players and Dwarven Spheres spawn. Prioritize the spheres immediately so their attacks do not stack into poison phase; tank gathers them and group cleaves.","蓝色出现电击并召机械球体，应立即转火球体，防其伤害叠加到毒雾阶段；坦克聚怪输出群杀。"),
 M("Green phase / central levers (non-HM)","绿毒雾与中央拉杆（非 HM）","Poison affects the whole room. Stack in healing range, use self-heals and group mitigation. If not doing HM, four central levers can be operated to neutralize poison; coordinate instead of scattering while the healer is busy.","全场毒雾持续压血，抱团在治疗范围内，自疗和团队减伤一起用。非HM可用中央四拉杆中和毒气，分工沟通勿盲目四散。")},{M("No levers challenge","禁用净化拉杆挑战","Defeat the Engine Guardian on veteran without activating the poison-control levers. In green phase hold group stacking and burst heals/defensive ultimates; eliminate spheres before entering the phase. Do not let any teammate touch the levers.","老兵击杀引擎守卫，全程不能操作中央毒气控制拉杆。绿毒阶段抱团持续抬血、分配防御大招；先清蓝阶段遗留球体，明确禁止队友碰杆。")},"HM: NEVER operate levers; stack healing during green poison.","HM：全程禁用拉杆；绿毒雾抱团团疗")

-- Elden Hollow I.
R("eh1",1,"Stay close to avoid jump; leave spin then return; block follow-up heavy.","保持近身免跳扑；旋风退开后回位；挡后续重击",{
 M("Cleave / Whirlwind","正面横扫与旋风","Tank faces Akash away from teammates and blocks the cone. When she raises/spins the weapon overhead, damage dealers step just beyond the small spin radius; her follow-up uppercut/heavy needs block.","坦克固定面向挡扇形。首领举武器转圈时输出短距离退出旋风范围，随后常有蓄力上挑，坦克准备挡。"),
 M("Jump","远位跳扑","Players who stand far away risk a leap onto them. Return close after the spin instead of kiting to distant corners.","离得过远容易被跳扑；旋风结束回到近位输出，不跑场地角落。")})
R("eh1",2,"Group three spriggans; interrupt raised-hand Heal.","聚三树精；首领举手治疗时立即打断",{
 M("Minions / Heal","树精随从与回血","Three small spriggans accompany the Ancient Spriggan; put them on boss cleave. The boss raises her hands to channel restorative magic to herself or allies: interrupt rather than out-damage it. Healer can help interrupt if no damage dealer is free.","三只小树精聚到首领脚下群杀。首领举双手引导治疗自己或随从时近战打断，别只靠输出压回血；输出腾不出手时治疗也可协助。")})
R("eh1",3,"Head buries: leave Burst circle; kill/interrupt healing plants; return close.","埋头即出扩张爆炸圈；截治疗藤；结束回近位",{
 M("Burst / Vine Pull","扩张爆炸与藤蔓拉拽","Chokethorn buries its head, then a large circle spreads. Exit fully, then return close to avoid being chained in. Standing far away can get you dragged back during the next Burst; tank can block when necessary but others should not soak it.","本体把头埋地下后巨大圆圈扩张，务必完整撤出；爆炸结束回近位，站太远可能被藤蔓拉回并撞上下轮爆炸。坦克来不及可挡，非坦克不要硬吃。"),
 M("Healing Stranglers","治疗绞杀藤","Small plants attach healing beams to boss. Interrupt the visible beam or kill its source. Keep damage focused on boss only when growths are controlled.","小植物出现后会用连线对本体回血。看到治疗连线立刻打断或击杀来源，防治疗叠加拖长战斗。")})
R("eh1",4,"Interrupt enemy healers; group Darkfern Orcs; block heavy.","断兽人治疗；聚近远程暗蕨兽人；挡重击",{
 M("Darkfern Orcs","暗蕨兽人随从","Tank gathers melee orcs and drags ranged attackers in. Interrupt healer channels and kill them first; cleave shared pack afterward.","坦克集近战并拉远程兽人，输出优先打断、击杀治疗者，再范围清其余随从与本体。"),
 M("Heavy / ground AOE","重击与脚下范围","Block the charged blow; relocate from new ground hazards without scattering the pack. No separate phase noted.","格挡蓄力重击；脚下出现伤害区就小幅转位，避免聚怪散开。未见独立阶段。")})
R("eh1",5,"Block heavy; beware rear Tail Swipe; leave Roar radius.","挡近战重击；背后也要提防尾扫；退出咆哮圈",{
 M("Heavy Attack / Tail Swipe / Roar","重击、尾扫与咆哮","Tank holds aggro and blocks heavy hits. The rear tail strike punishes standing directly at the tail; move to flank or block the wind-up. Step outside the close body circle when it roars, then return without moving the boss unnecessarily.","坦克维持仇恨挡重击。尾部挥扫会打身后玩家，输出转侧后或格挡；咆哮时离开本体近身范围，结束再回位，避免频繁带王跑。")})
R("eh1",6,"Roll Poison Bolt when Oraneth turns; leave giant Blast; kill skeletons.","首领转向你蓄毒弹即翻滚；大爆炸出圈；清四骷髅",{
 M("Frost / Poison Bolt","冰霜与毒弹","Frost near melee is a warning that a random aimed Poison Bolt may follow. Spread into known positions so it is clear whom Oraneth faces. That player dodges the bolt as it is fired; veteran hit may be lethal on DPS/heals. Return to formation afterward.","近身冰霜通常提示下一个随机毒弹。队员分配固定站点，观察首领突然转向谁，被瞄准者发射时翻滚。老兵输出/治疗吃弹可能死亡；躲完返回位置。"),
 M("Stun / Skeletons","地手束缚与骷髅","A small circle raises hands that restrain players; leave the area. Similar ground effects can spawn four skeletons. Tank controls them; DPS clear with area attacks instead of individually kiting them.","小圈伸出手束缚玩家，及时移出；类似地面还会召四骷髅。坦克接怪、输出范围清，不要逐只带散。"),
 M("Blast","扩张爆炸","The very large circle grows from Oraneth. Everyone outside tank role should be outside its rim before detonation; walk back toward assigned location when it vanishes.","首领脚下巨大扩张圆圈爆炸；非坦克必须在结算前完全出圈，消失后立即归原位。")},scroll("Invoke the veteran scroll before pull. No additional phase confirmed. Keep assigned spacing to distinguish the Poison Bolt target; never overlap skeletons and the wide Blast with the healer out of reach.","老兵开战前读卷，未确认独立新增阶段。保持分区站位看清毒弹点名，骷髅与大爆炸重叠时避免离开治疗。"),"HM: scroll; roll targeted poison, fully exit large Blast.","HM：读卷；翻滚点名毒弹；爆炸必须出圈")

-- Elden Hollow II.
R("eh2",1,"Face Flame Breath away; interrupt and pull caster adds; break stun.","吐息正面朝外；打断聚远程法师；被晕解控",{
 M("Flame Breath","火焰吐息","Dubroze casts a high-damage cone and can stun its targets. Tank holds facing away and blocks; group leaves the cone. Anyone stunned should immediately break free and return to safe side.","坦克把魔族吐息朝外并格挡，其他人退离锥形。被喷吐眩晕及时解控回安全侧。"),
 M("Caster reinforcements","远程施法随从","Chain ranged adds onto boss, interrupt incoming casts and cleave rather than run after individual casters. Healer stays behind boss near DPS.","远程随从出现后坦克拉到本体，打断其施法并群杀，不逐个追。治疗跟输出站首领后侧。")})
R("eh2",2,"Spread for splash beam; kill adds and use beneficial resource mist.","分散躲溅射光束；击杀随从后利用资源增益雾",{
 M("Light beam / splash (descriptive)","光束落点与溅射（机制描述）","When Dark Root raises her hands, a column of light targets a player and hits nearby allies. Keep space between players while remaining in healing range; move from impact rather than stacking together.","树精举手后光柱点随机玩家并伤其附近队友。各自分开站仍保持治疗距离，离开落点，勿全队叠站。"),
 M("Add clouds / resource recovery (descriptive)","随从与资源恢复雾（机制描述）","Kill spawned enemies and identify the helpful resource-cloud effects after they die; use them to recover resources only while safe from damaging beam areas. Exact combat-log labels not independently confirmed.","优先清召唤随从，死后识别有益的资源恢复雾；仅在没有伤害光束时利用回血回蓝资源区。准确战斗日志技能名尚未独立确认。")})
R("eh2",3,"Kill Shadow Tendril/Tormentor immediately; break fear; flank wing cone.","优先杀暗影控制怪救人；恐惧及时解控；避正面翅击",{
 M("Shadow Tendril / Tormentor","暗影细须／折磨者","A black shadow appears and can immobilize or fear a party member, preventing effective play. Stop boss damage and kill the controlling shadow to free the victim. Preserve stamina to break fear if the effect permits.","黑影出现后可控制队友、制造恐惧或限制行动。立即转火控制怪救人，不贪首领输出；保留耐力，允许解控时及时解。"),
 M("Wing pressure / caster adds","翅击与施法随从","Tank keeps frontal wing blast away; collect summoned ranged Dremora and other Daedra. Interrupt dangerous channels and cleave, then resume boss damage.","坦克把正面翅击朝外，聚召唤魔族远程怪和其他随从，打断危险施法并群杀，再打本体。")})
R("eh2",4,"Dark room: enter bright safe circle; normal light: leave damaging circles.","场地变黑立刻进发亮安全圈；恢复正常后出伤害圈",{
 M("Corruption circles / darkness (descriptive)","腐化圆圈与黑暗阶段（机制描述）","Murklight's stomp creates ground circles. While the room is normally lit they are damaging; when the room becomes dark, look for a bright/white safe circle and step inside before damage ramps. After lighting returns, leave the now-dangerous circles. Do not assume every circle is safe.","首领砸地布置圆圈；场地正常亮度时它们是危险区域。全场变黑后找发亮/白色的安全圆圈，尽快进入避免黑暗持续伤害；场地恢复正常亮度后退出。不要把所有圆圈都当安全区。"),
 M("Source note","资料说明","Descriptions of the dungeon layout differ between guide versions; the darkness/light visual rule is corroborated by recorded veteran gameplay. Follow the actual glowing safe marker rather than a direction or fixed timing.","不同攻略对场地描述有差异；老兵录像支持明暗安全圈反转机制。以实机发亮安全预警为准，不按固定方向或时间猜测。")})
R("eh2",5,"Control caster adds; kill Shadow Tormentor to release pinned teammate.","聚法师随从；优先击杀暗影折磨者救被束缚队友",{
 M("Shadow Tormentor","暗影折磨者","When a Tormentor pins a player, the other players immediately kill it. The trapped person cannot perform abilities normally until released. Keep enough damage and interrupts available for this priority.","折磨者控制一人时其余玩家马上集火击杀；被控者无法正常行动或使用技能，必须尽快救。预留转火与打断能力。"),
 M("Adds / ground effects","远程随从与地面伤害","Tank collects nearby casters and boss; DPS kill the ranged group while staying clear of marked harmful ground. Avoid chasing enemies independently.","坦克控本体和附近法师，输出范围清远程，留意首领脚下地面伤害，不要各自追怪。")})
R("eh2",6,"Black shadows first; fire at outside clean edge; boss jumps: block landing.","黑影优先杀；地火引边缘；首领跳空时在安全地面格挡落地",{
 M("Flames / heavy","投火与重击","Bogdan looks upward before launching fire at players. Move predicted impacts to an outer clean area without stacking multiple fires under one another or falling off the platform; return to stable healing position after landing. Tank blocks the strong punch/slap.","首领抬头预告向玩家投火。把落点放到外缘干净空位，别将多个火落自己/队友脚下或坠崖；结算后回稳定治疗站位。坦克挡蓄力重拳。"),
 M("Black Shadows","黑色暗影","Kill dark spirits promptly: their fear/control can send players into fire or off the cliff. If caught, break free if possible and re-establish safe positioning.","黑色暗影优先杀，它们的恐惧或控制会让玩家跑进火甚至坠崖；中招尽快解控并回安全位置。"),
 M("Jump / landing","跳跃与落地震击","When Bogdan jumps, move out of all fire and BLOCK the arena-wide landing impact. The mechanic clears the accumulating ground fire and creates a fresh damage window. Healer pre-heals and shields before touchdown.","首领跳起后，全队先离所有火池，再格挡全场落地冲击。冲击会清掉累积火焰，重新创造输出区域；治疗预铺治疗和盾。")},{M("Opus of Torment / Closing the Book","苦痛之书（Opus of Torment）／合上书挑战","Activate the Opus before veteran engagement. HM adds white healing spirits in addition to dark control shadows; interrupt their healing or kill the white targets, while still prioritizing black shadows that incapacitate allies. Retain fire placement and block every landing. Public guides disagree on exact jump health thresholds; use the animation instead of a fixed number.","老兵战前阅读苦痛之书激活挑战（Closing the Book）。HM 增加白色治疗暗影，需打断其回血或杀掉，黑影控制仍优先救人。继续把火引边并格挡每次落地。公开资料对跳跃血量点不一致，按实际跳跃动作处理不写死阈值。")},"HM: read Opus, interrupt/kill white healers and black control adds; block jumps.","HM：预读 Opus；断/杀白治疗影、优先黑控影；跳起落地挡")

-- Wayrest Sewers I.
R("ws1",1,"Tank blocks cone Tail Swipe; non-tanks behind.","坦克挡正面尾扫重击；其他人站后侧",{
 M("Bite / Tail Swipe","撕咬与尾扫","The crocodile's charged cone telegraph announces Tail Swipe, which sends an unblocking victim flying and is followed by a bite. Tank holds it still, blocks the wind-up, and controls aggro. DPS/healer attack from the rear or flank, not in the cone.","鳄鱼蓄力锥形为尾扫，未格挡会被撞飞后遭追咬。坦克固定位置、格挡重击保持仇恨；输出治疗站后侧或侧面，别站扇形。")})
R("ws1",2,"Kite chasing mist; interrupt ghosts; block/dodge aimed magic orb.","迷雾点名小范围风筝；打断幽灵；被瞄准魔弹挡/滚",{
 M("Mist","迷雾","Garron's fog follows an individual. Lead it around a small clean area away from allies until it fades. Do not confuse this with the direct projectile.","移动迷雾跟随一人；点名者在干净区域小范围绕开，别穿队，消失再归位。它与单体投射物不同。"),
 M("Restless Souls","不安灵魂","After a chant and teleport, ghosts appear. Tank chains them close; damage dealers interrupt their casts before the spinning ice roots/damages their target. Clear them quickly, break immobilization if necessary.","吟唱瞬移后刷幽灵，坦克尽量拉一处，看到幽灵读条立即打断，否则旋冰会重伤定身目标。及时群杀，定身后解控。"),
 M("Magic shot","瞄准魔弹","When Garron turns and aims directly at a player, block or dodge the orb before it hits; unmitigated knockback and damage can kill non-tanks.","首领转向某人瞄准后发魔弹，目标命中前格挡或翻滚；不处理会被击退并可能死亡。")})
R("ws1",3,"Skeever Swarm to boss; interrupt staff Magic Bomb and Slam.","鼠群带回本体；举杖魔爆/寒冰引导及时打断",{
 M("Skeever Swarm","鼠群","Summons many small rats. Keep them in group damage areas rather than running away from the tank. Kill quickly before they stack up and pressure the healer.","大量小鼠出现后带回范围输出区域；不要离开坦克乱跑。及时群杀防堆积压治疗。"),
 M("Magic Bomb / Slam","魔法炸弹与寒冰打击","A staff channel drops a magic explosion at the aggro player's location; another cast launches a spinning ice attack. Interrupt either wind-up when available; otherwise block/leave the resulting effect.","举杖引导魔球落仇恨者脚下爆炸，另一施法投旋转寒冰。能打断时及时打断，否则格挡或撤出落地效果。")})
R("ws1",4,"Break Fear immediately; block follow-up heavy; step out of spin.","恐惧立即解控；挡后续重击；小步离旋风",{
 M("Fear / Heavy Attack","恐惧与重击","Uulgarg's shout frightens allies outward. Preserve stamina, break free immediately and regain position. The boss can follow this with a high-damage charged blow; block if targeted regardless of role.","首领吼叫使队员恐惧乱跑。保留耐力立即解控归位；恐惧后可能紧接高伤重击，任何职业被点都要格挡。"),
 M("Whirlwind","旋风","During weapon spin move just outside its melee circle, then return. Use a central tank position so fear does not scatter players too far from heals.","转武器时退到近身伤害圈外，结束回位。坦克尽量居中，使恐惧后队员仍能回治疗范围。")})
R("ws1",5,"Side-step Shockwave; get outside expanding circle; block heavy.","侧移躲高速冲击波；扩张圈出边缘；挡重击",{
 M("Shockwave / Ground AOE","冲击波与扩张圈","Varaine smashes his weapon into the floor, sending a fast-moving wave forward. Move sideways out of its route. When a circular attack expands around him, step beyond the edge and return after impact.","首领砸武器发快速地波，走侧面避路线；本体脚下扩张圆圈出现，退出边缘结算后回位。"),
 M("Heavy Attack","重击","Tank keeps facing stable, blocks the heavy; anyone targeted unexpectedly blocks instead of running away through the party.","坦克固定面向挡重击，其他人意外被点也格挡，不带重击方向穿队。")})
R("ws1",6,"Vanish: brace for Ambush; leave Spin; AoE bats; save defenses for low health.","隐身准备挡伏击；退旋风；群杀蝙蝠；末段留减伤",{
 M("Ambush / heavy","瞬移伏击与重击","When Allene vanishes, watch for her sudden attack on a teammate, react with block and maintain formation. Tank re-establishes taunt as soon as she returns.","Allene 消失时全队准备格挡突袭；不四散。现身坦克及时补嘲。"),
 M("Spin Attack / Vampire Bats","旋转攻击与吸血蝙蝠","Leave the close spin radius, gather bats and AoE them without chasing. During final low-health pressure use mitigation/heals and continue to obey the cues instead of ignoring them to finish.","近身旋转时退出范围；蝙蝠聚起来群杀，别逐只追。低血量压力提高，留减伤抬血，不为斩杀忽略机制。")},scroll("Activate the challenge scroll before pulling. Additional HM-only ability labels not verified; be strict about charged attacks and low-health burst, keep healing coverage.","开战前读挑战卷。未确认 HM 独有新招式；末段高伤时严格挡重击、避转圈，不脱离治疗。"),"HM: scroll; block Ambush, clear bats, heal final-phase pressure.","HM：读卷；挡伏击、群杀蝙蝠、末段留团疗")

-- Wayrest Sewers II.
R("ws2",1,"Suspended player: TWO free players activate both altars; keep circles off them.","队友浮空被吸：两人各开左右祭坛；红圈别铺祭坛",{
 M("Daedric Altars / life drain","魔族祭坛与吸血救援","Assign two helpers to the left/right altar before pull. If Malubeth levitates and beams a trapped ally, the two untrapped helpers activate BOTH altars to release them. If a helper is trapped, a free DPS/tank/healer replaces their assignment. The victim cannot rescue themselves; healer supports until released.","战前分配左右祭坛救援位。Malubeth 抬起队友吸血时，两名自由玩家分别激活两边祭坛才可解救；原分配者被抓就由其他可行动者补位。被抓者不能自己开祭坛，治疗尽量支援至解放。"),
 M("Red ground circles / blue bolt","红色持续圈与蓝魔弹","Avoid persistent expanding circles; do not bait them onto altars, or rescuers must cross hazards. Tank blocks the directed blue projectile and holds boss facing away from altar paths.","躲持续扩大红圈，勿把圈铺到祭坛附近，否则救援者要穿伤害区。坦克挡蓝色投射物，固定首领朝向不要堵祭坛路线。")})
R("ws2",2,"Break Fear; keep fire trail clear of team; block heavy.","恐惧立即解控；各自火路不重叠；格挡重击",{
 M("Fear / fire trail","恐惧与火焰路径","The close fear drives players away and associated fires make uncontrolled running dangerous. Preserve stamina, break free as soon as affected, remain separated from others' tracks; interrupt a marked interruptible channel if available, not as a substitute for break free.","近身恐惧逼退玩家并留下危险火焰，乱跑会叠火。保留耐力，受恐惧立即解控，避开他人火路；只有出现可打断读条才打断，不能代替及时解控。"),
 M("Heavy / whirlwind","重击与旋转","Tank blocks follow-up strike; other players exit close spin and flare trails, regroup once safe.","坦克挡后续重击；非坦克离开近身旋转和火路，安全后重新归位。")})
R("ws2",3,"Kill four healing skeletons first; tank blocks frontal wave.","先杀四治疗骷髅；坦克挡正面重击波",{
 M("Healing skeletons / frontal attack","治疗骷髅与正面波浪","Repeated healer adds restore Skull Reaper. Interrupt heal casts, control and AoE the skeletons before attacking boss. Tank holds the bone colossus facing away and blocks its strong frontal strike.","反复出现的治疗骷髅会给首领回血；及时打断治疗并聚拢群杀，再本体输出。坦克把骨巨人正面朝外，挡强力正面攻击。")})
R("ws2",4,"Clear four rooting ghosts; dodge circles; center beam: heal hard.","先清四定身幽灵；躲圈；首领回中引导射线集中抬血",{
 M("Ghost adds (descriptive)","召唤幽灵（机制描述）","Garron summons four ghosts. Their casts can root and damage players; interrupt/control them, kill swiftly and break immobilization when required. Keep floor space clear for escape from circles.","Garron 召四幽灵，施法可定身和伤害；打断/控制并快速击杀，需要时解定身，保留可撤地面。"),
 M("Central beam / floor casts","中央光束与地面法术","On teleport to center prepare the high-damage beam phase; healer precasts healing and saves strong defensive skill, everyone stays in healing range without overlapping ground circles. Do not chase ghosts outside group support.","首领瞬移中央提示高伤引导阶段，治疗预铺治疗并留减伤；全队进治疗范围同时躲地面圈。别追鬼魂到治疗外。")})
R("ws2",5,"Front wave faces away; clear spawned enemies; save stamina.","正面冲击朝外并格挡；清周围随从；预留解控耐力",{
 M("Wave / adds (descriptive)","冲击波与随从（机制描述）","Tank faces the Forgotten One away and blocks the frontal wave. Group surrounding enemies for cleave and avoid lingering hazards. Exact additional attack names are not verified, so use actual interrupts and crowd-control cues.","坦克将遗忘者朝外格挡正面冲击；周围随从集中清并避伤害区。其他技能专名未核实，读条和控制以实机为准。")})
R("ws2",6,"Balance twins to avoid shield; clear bat wave when both vanish.","双王尽量均血防止免疫盾；消失后群杀蝙蝠",{
 M("Varaine / Allene: split damage","Varaine 与 Allene：平衡压血","Tank maintains aggro on both when practical. Block melee heavies and avoid circles/cones; if one becomes shielded due to uneven health, switch to the other to bring their health closer. Do not tunnel an immune target.","坦克尽量双嘲，格挡重击、躲圈及锥形。血量差过大导致一只护盾时换打另一只追平，不要一直打免疫目标。"),
 M("Bat swarms","蝙蝠群","When the twins disappear, swarms fill the room; stay together and use area damage, heal through the wave, prepare to reacquire both after they return.","双王消失时房间刷蝙蝠群，保持集中范围清、团疗，重新现身后坦克及时补双嘲。")},{M("Pellingare Ghoul Slayer","佩林加尔食尸鬼杀手挑战","Before killing the twins in veteran, kill at least 15 Zombies DURING the final boss encounter. Pull existing zombies from the nearby room into the active fight; the tank gathers them while damage dealers stop or slow boss damage. Confirm quota reached, then kill twins. Killing corridor zombies beforehand or bats does not satisfy the required encounter kills.","老兵尾王双王战内先杀至少15只僵尸，再击杀双王。把旁边房间僵尸引进已经开战的场地；坦克聚怪，输出暂停或控制双王血量。确认15只都在本次双王遭遇中死亡才斩杀；提前清路上僵尸或杀蝙蝠不算。")},"HM: DURING twins kill 15 Zombies, then finish both; bats don't count.","HM：双王开战后引进僵尸杀够15只才杀王；蝙蝠不算")

-- Crypt of Hearts I.
R("ch1",1,"Leave Negate silence bubble; group mages; block heavy.","出沉默领域；聚法师随从；挡蓄力重击",{
 M("Negate / Elemental Ring","沉默结界与元素环","The Mage Master casts an area that suppresses spell use; step outside instead of trying to heal while unable to cast. Stay clear of other elemental ground hazards and move the boss out if needed.","首领施放压制法术的沉默领域，施法受限时先移出再治疗/输出。避其他元素地面范围，必要时坦克把王移出危险区。"),
 M("Mages / heavy","法师随从与重击","Gather ranged mages to boss, interrupt dangerous casts and kill them before returning to main target. Tank blocks heavy attacks.","拉法师集中本体，打断危险施法并击杀，再转本体。坦克格挡重击。")})
R("ch1",2,"Kill zombie waves; break damage shield; interrupt fear if flagged.","清僵尸波；集中破护盾；有打断标记的恐惧及时断",{
 M("Zombie summons / Damage Shield","召唤僵尸与伤害护盾","Control and kill the undead adds; when Siniel shields himself concentrate damage until it breaks. Do not let zombies stack on healer while continuing to hit the shield.","坦克控召唤亡灵，输出及时群杀；首领起盾时转集火破盾。不要放任僵尸堆治疗身上。"),
 M("Fear / ground effects","恐惧与地面效果","Avoid marked ground hazards and interrupt the fear cast when interruptible; break free immediately if feared. Tank stays close enough to recover group positioning.","躲地面预警，可打断恐惧施法及时断；中恐惧按需解控。坦克保持可让全队归位的位置。")})
R("ch1",3,"Leave Charge path and Burst; keep tank stable during enrage.","让开冲锋线与爆发圈；狂暴阶段坦克备减伤",{
 M("Charge / Burst","冲锋与爆发","The large creature charges through space. Track its facing, sidestep the lane and do not run ahead of it. Exit its nearby fire/burst circles, then resume DPS after repositioning.","巨型首领沿路线冲锋，观察面向并侧移避开，不要往前跑在冲锋线上。近身火焰及爆发圈出现立刻移出，换位后恢复输出。"),
 M("Enrage","狂暴","Low-health pressure can intensify; tank blocks strong hits and uses mitigation if needed. Healer maintains steady support rather than running after scattered players.","低血量压力加剧，坦克加强格挡减伤；治疗维持站位，不追散开的队友。")})
R("ch1",4,"Leave Whirlwind proximity; identify heavy wind-up and block.","旋风退到近身圈外；看蓄力起手挡重击",{
 M("Whirlwind / Heavy Attack","旋风与重击","Bonehand spins his weapon, dealing repeated nearby damage; move out until the spin stops. Block the heavy attack when it winds up, not after impact, and keep the boss facing away from others.","Bonehand 转武器持续伤近身，走出旋风范围直到结束。重击起手就格挡，别等结算；坦克面向外。")})
R("ch1",5,"Control adds; break Soul Tether stun yourself; block heavy.","聚随从；灵魂束缚眩晕自行解控；格挡重击",{
 M("Soul Tether / heavy","灵魂束缚与重击","Dogas can stun players with a tether-like soul attack. Break free promptly and heal while tank blocks the heavy. Pull supporting enemies into shared cleave; do not confuse this with another boss's ally-release mechanic.","Dogas 灵魂束缚可使玩家眩晕，中招及时自行解控和自疗，坦克挡重击。聚随从清理；不要误认为其他 Boss 那类需要队友互动的救援。")})
R("ch1",6,"Zaven fire cross/Athor lightning; balance twins; survivor enrages.","Zaven 火焰十字、Athor 闪电；双王均血，先死一只另一只狂暴",{
 M("Ilambris-Zaven: fire","Ilambris-Zaven：火焰","The caster anchors near the room center and sends fire lines out in crossing patterns plus central fire areas. Stand in the gaps or move beyond the active circle; tank positions the mobile brother for cleave only while safe.","火法 Zaven 站中央，火焰沿十字方向扩散并覆盖中央区域。站火线缝隙或退离大火圈；安全时坦克把近战兄弟带来群打。"),
 M("Ilambris-Athor: lightning","Ilambris-Athor：闪电","Tank blocks Athor's heavy melee attack; all players leave lightning impact areas and keep distance from the tank-facing front. Watch the fire pattern while moving.","坦克挡 Athor 近战重击，其他人移出闪电范围，别站正面，移动同时避 Zaven 火线。"),
 M("Survivor enrage","剩余兄弟狂暴","When one dies, the survivor gains a more dangerous elemental phase. Bring both health pools down together to reduce the time spent in this phase. If Zaven dies first, prepare for Athor's widespread lightning.","先死一只后幸存兄弟进入更危险的元素狂暴。双王尽量均匀压血缩短此阶段；先杀 Zaven 时准备应对 Athor 大范围落雷。")},scroll("Read the veteran scroll. Both brothers' combined elemental danger and remaining boss pressure must be respected; no distinct added attack label verified.","老兵开战前读卷。双王元素地面叠加与单王狂暴都更危险；尚未确认 HM 独有施法名。"),"HM: scroll; equalize both; do not overlap fire/lightning in enrage.","HM：读卷；双王均血；狂暴勿踩火雷重叠")

-- Crypt of Hearts II.
R("ch2",1,"Interrupt/kill two Cauterizers; leave Negate; block uppercut.","先断/杀两治疗者；出沉默结界；挡上挑",{
 M("Ibelgast's Cauterizers","Ibelgast 的治疗随从","Two nearby healers support the encounter. Tank groups as many enemies as practical; interrupt heals and kill them before committing to the boss. New reinforcements should be pulled into cleave.","两治疗随从维持本体；坦克尽量聚怪，先打断击杀治疗者再本体输出，后续增援拉到范围技能内。"),
 M("Negate / uppercut / ring","沉默、上挑与环形地面","When the boss casts the dark suppression dome, leave its spell-restricting area before using magicka skills. Step out of ring-shaped damage markers, and block charged uppercut.","释放黑暗沉默领域时离开法术受限区域再施法，避开环形伤害地面，挡蓄力上挑防击飞。")})
R("ch2",2,"Cocoon player: ally uses synergy to release; chasing shock circle out.","被网茧束缚：队友靠近按协同救；追踪电圈带离",{
 M("Web Cocoon","蛛网茧","A random player is immobilized in a cocoon and cannot self-release. A free teammate without the chasing lightning must run to the captive and activate the rescue synergy (default X on PC). Do not waste time damaging the cocoon; perform the interaction and leave.","随机队友被蛛丝茧束缚，自己不能解。没有追踪电圈的自由玩家马上靠近茧按解救协同（PC 默认 X），不是输出打茧；互动后离开。"),
 M("Chasing shock AOE / spiders","追踪雷圈与蜘蛛","A moving lightning circle follows one player: kite it away from allies and trapped target. Kill summoned spiders so movement stays clear; tank points frontal lightning away.","追踪雷圈跟随一人，被追者带离队友与被束缚目标，不能把电圈带到救援处。清召唤蜘蛛保持通路；坦克把正面电击朝外。")})
R("ch2",3,"Interrupt Fear when possible; break free; AoE ranged skeletons.","能打断恐惧及时断；中招解控；聚清远程骷髅",{
 M("Specter fear / skeleton adds","幽灵恐惧与骷髅援兵","The guardian sends a specter that fears a player. Interrupt visible channel if available or break free after it lands. Gather ranged skeletons for AoE, priority to those attacking healer. Keep the area clear so frightened players do not run into hazards.","骷髅守卫会召幽影恐惧玩家；可打断时断，否则中招立即解控。远程骷髅聚一起清，优先救被攻击的治疗。尽量保留安全地面防恐惧乱跑。")})
R("ch2",4,"Kill one twin to merge; block frontal slam; avoid firestorm/lightning; clear adds.","先杀一兄弟触发融合；挡正面；躲火雨电区；清骷髅",{
 M("Ilambris Brothers / merge","伊兰布里斯兄弟与融合","Initially the two brothers appear as in Crypt I. Kill either one to trigger their fusion into Ilambris Amalgam. Keep tank control and clear existing elemental patches before it reforms; this is not the Crypt I equal-kill challenge.","开局两兄弟与一代类似；击杀任一即融合成骨巨人 Ilambris Amalgam。坦克控住，注意提前避剩余元素区；这里并非一代双王均血斩杀打法。"),
 M("Stomp / lightning cone / charge","跺地、电击锥形与冲锋","After fusion watch an expanding circle under the giant and move out, plus a sudden lightning frontal slam. Block where appropriate but don't stand in stomp stun and fire overlap. Tank keeps frontal facing away.","融合后骨巨人脚下扩张砸地圈及时撤，电击正面砸击也需躲或挡；即使能格挡也别停在眩晕跺地与火焰重叠处。坦克正面朝外。"),
 M("Firestorm / summoned skeletons","火雨与骷髅援军","Kill burning skeletons and other dangerous adds before they flood the room. Dodge scattered lightning and larger persistent fire patches; save moving/instant attacks for the low-health firestorm.","及时群杀火骷髅和其他危险援兵，躲分散电圈与更大的火雨落地。低血量持续火雨时用移动和即时技能维持输出。")})
R("ch2",5,"Assign four escape quadrants; after pull roll to own clean lane, no overlap.","战前分四方位；集体拉拽结束朝自己干净方向翻滚，不重叠",{
 M("Pull / personal dark explosion","集体拉拽与个人暗圈爆炸","Mezeluth pulls everyone to center and locks movement briefly. Each player gains a personal expanding damage aura. Preassign one of four directions per player; while locked look for a clean route, and when released immediately roll/move along your own quadrant. Overlapping another player's circle can kill both; do not follow someone else's route.","Mezeluth 把全队拉到中央并短暂控住，每人身上出现个人扩张爆炸圈。开场预分四个撤离方向；被控时看好干净路线，解控瞬间向自己方位翻滚/移动，不能跟随他人方向导致圆圈重叠双死。"),
 M("Ambient black circles / fire","场地暗圈与火焰","Outside the pull keep spacing and leave damaging ground. During escape avoid random ground circles and other personal auras. Once personal explosion ends, regroup into original spacing rather than clumping at boss.","平时分散躲地火；拉拽后同时避场地随机暗圈和他人个人爆炸圈。个人圈结算后恢复四方站位，不直接抱团。")})
R("ch2",6,"Block/dodge skull; leave lich crystals; sword phase: break shield immediately.","挡/翻滚骷髅弹；出巫妖水晶圈；拔剑后束缚队友马上破盾",{
 M("Skull projectile / lich crystals","骷髅投射物与巫妖水晶","The green skull targets a random player and knocks back on hit: block or roll when it is incoming. Repeated lich-crystal ground markers explode; small coordinated movement keeps them out of neighbors' space. Teleport to player may lead to a large immediate AOE, so move away from his new position.","绿色骷髅弹随机点名击退，命中前挡或翻滚；反复刷巫妖水晶圈，按统一方向小幅移动避爆炸，别带到队友脚下。瞬移到玩家处后可能接大范围爆发，及时退开。"),
 M("Nerien'eth's Students / grate teleport","Nerien'eth 学徒与地栅传送","When he teleports onto a grate/platform, two ghostly Students can appear. Tank picks them up; non-HM kill them promptly to reduce healer pressure. In HM see separate count and stop-damage condition before sword pickup.","首领瞬移到地栅/平台时可召两只幽灵学徒。坦克接怪；非 HM 尽快群杀减治疗压力。HM 拔剑前按下方数量控血要求处理。"),
 M("Ebony Blade / sacrifice shield","乌木之刃与献祭护盾","Around 35% health he takes the Ebony Blade, temporarily stuns the party and locks one victim while acquiring an absorption shield. The free players immediately switch to breaking it, using saved burst/ultimates to prevent execution; victim uses available resistance synergy. In melee stage block heavies, and be ready for shield sacrifice again if the fight lasts.","约35%进入乌木之刃阶段，全队短晕，一人被束缚，本体获得吸收盾。其余人立即集火破盾，用预留爆发/大招防处决；被抓者可用出现的抗伤协同。后续近战阶段挡重击，战斗拖长还会再次束缚起盾。")},{M("The Blade's Edge","刀锋挑战（The Blade's Edge）","Keep four of Nerien'eth's Students ALIVE until he takes the Ebony Blade. No scroll. Stop boss damage above the transition if fewer than four are present; tank holds them separately out of cleave, healer covers both tank and boss pressure. After all four survive the actual pickup, kill them, then complete the shield rescue and finish the boss.","老兵要求四只 Nerien'eth 学徒在首领真正拿起乌木之刃时都存活，之后还须击杀全部学徒。无需读卷。未刷够四只时提前在转阶段阈值上方停打；坦克把学徒拉离本体范围伤害，治疗兼顾。确认拔剑时四只保活后清怪，并立即破束缚盾救人完成击杀。")},"HM: stop above sword phase; preserve 4 Students through pickup; then kill adds.","HM：拔剑前控血等四学徒保活；确认拿剑后再杀四只")

-- City of Ash I.
R("coa1",1,"Block Double Slam; exit Ground Slam/fire; dodge distant roots.","挡双砸；出大砸地和火圈；勿远站触发地下根刺",{
 M("Double Slam / Thorny Backhand","双砸与荆棘反手","Tank holds the guardian facing away, mitigates melee hits and receives healing through the bleeding inflicted by the backhand. Other players stand at a flank.","坦克将守卫朝外，格挡近战并注意反手伤害附流血，治疗维持其血线；队友侧后面输出。"),
 M("Ground Slam / Fiery Explosion","地面重砸与火焰爆发","Large circle under the guardian warns of a staggering slam. Leave the circle and subsequent fire effects; fire spit often goes forward, so avoid the tank's direction.","首领脚下大圈表示致眩砸地，退出并避后续地火；喷火常朝正面，不站坦克一侧。"),
 M("Tunneling Roots","地下根刺","A distant target can trigger roots erupting beneath them; sidestep or roll from the ground cue. Do not unnecessarily stay far from the encounter.","远位玩家会引发根刺从地下冲出，看到预警侧移或翻滚；不必单独站太远。")})
R("coa1",2,"Block Crushing Blow; step out Cleave; AoE summoned Daedra.","挡粉碎重击；退全周横扫；群杀召唤魔族",{
 M("Crushing Blow / Cleave","粉碎重击与全周横扫","Charged melee blow can knock the tank away if not defended. Block or dodge it; melee players step beyond the circle during the all-around cleave and then return.","坦克不格挡蓄力重击会被推出，需挡或翻滚。全周横扫圆圈出现时近战撤出再回归。"),
 M("Summon Daedra","召唤魔族","Banekin/scamps are resummoned as you fight. Tank collects them and DPS cleave near Golor; lower-damage teams finish the pack between boss attacks.","战斗不断补召巴内金与魔仆，坦克聚本体，输出范围清理；伤害较低队伍先处理随从再打王。")})
R("coa1",3,"Block Uppercut away from edge; move off fire wheel; stay close.","远离悬边挡上挑；火轮出地火；别站太远防瞬移",{
 M("Measured Uppercut","蓄力上挑","Boss emerges upon approaching the circle; tank positions slightly inland from the platform edge. Block charged uppercut to avoid a knockback off the ledge.","靠近召唤圈首领出现；坦克选择离平台悬边有些距离的站点，挡蓄力上挑避免被打下平台。"),
 M("Blazing Fire / Teleport Strike","燃烧火轮与瞬移击","Spin leaves a ring of persistent fire pools; tank shifts boss to open ground if the ring blocks melee access. Nearby group avoids long-range teleport/stun, leaves flames and returns close.","旋转留下火池圆环，挡住近战输出时坦克将本体小幅拉离。全队保持相对近身降低远位瞬移眩晕，避火后回位。")})
R("coa1",4,"Leave Lava Geysers under players; retreat from death Combustion.","脚下熔岩喷泉及时撤；首领死亡退开防自爆",{
 M("Lava Geyser","熔岩喷泉","Fire columns appear beneath party members. Move as soon as each new mark forms and avoid bringing overlapping flames to the healer.","玩家脚下出现火柱预警，尽快走出；不要把多个火焰落点叠到治疗身上。"),
 M("Combustion","死亡自爆","Death leaves an expanding explosion circle at Dark Ember. Step away until it resolves before looting or gathering again.","首领死亡后出现自爆扩张圈，先退到安全边缘等结算再拾取/集合。")})
R("coa1",5,"Avoid fire and 360° Frenzy; kill 3 clones; stay on platform.","躲地火与全周狂斩；清三分身；不要撤下楼梯重置",{
 M("Crushing Blow / Berserker Frenzy","粉碎重击与狂战旋斩","Tank blocks charged heavy. When a wide circle surrounds Rothariel, retreat a short distance during the spin. Keep everyone on the starting platform so the encounter does not reset down the steps.","坦克挡蓄力重击；首领脚下大圆圈警示全周连击，退到范围外。全队留在原平台，不退下楼梯导致重置。"),
 M("Burning Field / Summon Clones","地火与召唤分身","Fire pools appear followed by three copies of the boss. Kill copies in controlled area damage, leave burning ground and resume main target once adds are gone.","先布地火再召三分身；避开火池，将分身集中群杀，清完恢复本体。")})
R("coa1",6,"Burning arrow DoT: enter stream to purge; dodge 4 fire lines; clear atronachs.","燃烧箭持续掉血进水流净化；躲四向火线；清火元素",{
 M("Blazing Arrow","燃烧箭","A flaming arrow applies sustained burning. The affected player moves into/swims through one of the small streams to remove this debuff, then returns to the group; healer supports on the way. Do not rely only on healing the fire DoT.","火箭命中附长时间燃烧，点名者进入或游过场地小水流净化，再返回队伍；治疗沿途照顾，不应只靠抬血硬扛燃烧。"),
 M("Lava Pitch","投掷熔岩","Ground impact sends fire along four directions: stand between lines and move off the marked area. Tank controls boss after each teleport to another platform.","熔岩落点向四方伸展火线，站线间并避开落点；首领瞬移换平台后坦克及时补控。"),
 M("Summon Flame Atronach / Teleport","召火元素与瞬移","Stack elemental adds for cleave and give priority if their count grows; near execute several can spawn together. Use ground-based burst just after teleport to avoid leaving it on an empty platform.","火元素聚拢群杀，数量多时优先清，低血量可同时出现多只。持续范围大招等首领刚瞬移落地后再用，别空放旧平台。")},scroll("Activate veteran Scroll beforehand. Public accounts show a health increase without a separate attack; maintain stream cleansing, four-way fire avoidance and add control.","老兵预读挑战卷。公开攻略显示增血量无独立新增招式；继续执行水流净化、躲四向火线与控元素。"),"HM: scroll; Blazing Arrow go into water; clear elemental adds.","HM：读卷；中燃烧箭进水净化；清火元素")

-- City of Ash II.
R("coa2",1,"Rukhan's chain → Pyrocasm get out; interrupt Akezel heal; leave Marruz trap.","Rukhan 拉链后出大爆炸；打断 Akezel 治疗；离 Marruz 火陷阱",{
 M("Xivilai Rukhan: Fire Chain / Pyrocasm","Xivilai Rukhan：锁链与火焰大爆发","Tank controls melee Rukhan and blocks Uppercut. A chain may pull a player in before a large Pyrocasm; leave its boundary promptly. The blast is not a routine interrupt that can be stopped or a safe block-only mechanic.","坦克控制近战 Rukhan 并挡 Uppercut 上挑；锁链可将人拉近，紧接大范围 Pyrocasm 爆发。立即跑出边缘，别尝试只打断或只格挡。"),
 M("Akezel / Marruz / flame atronachs","Akezel 与 Marruz／火元素","Akezel teleports and heals companions; interrupt his cast or prioritize him if healing stalls progress. Marruz uses fire traps beneath players; step off them. Collect low-health elemental adds and cleave. Focus Rukhan first when heals are under control.","Akezel 瞬移治疗同伴，看到回血读条就断，卡回血时优先杀他。Marruz 在玩家脚下放火陷阱，及时撤。火元素集中清；治疗可控时优先 Rukhan。")})
R("coa2",2,"Kill 2 summoned helpers before recall heals; move from player fire circles.","召唤两分身援兵立即杀，防回收回血；脚下火圈撤",{
 M("Summoning Aid","召唤援助","Urata periodically produces two Dremora-like companions, then can recall them to heal herself. Tank gathers them and both DPS switch immediately before her recovery triggers. Return to boss when they die.","Urata 定期召两魔族式随从，再吸回它们补血。坦克聚到本体，所有输出及时转火，防首领回血；清完再打本体。"),
 M("Flame Circles","点名火圈","Fire areas form under several players; move out in different safe directions and regroup. Initial reinforcements must also be controlled before committing to boss.","多人脚下出现火圈，分别走到安全位置再回组。开场先处理援兵稳住仇恨。")})
R("coa2",3,"Turn Fire Breath/Tremor away; dodge Ground Quake impacts; group Dremora.","吐息地震波朝外；砸地圈就近躲；聚清魔族援军",{
 M("Fire Breath / Tremor","火焰吐息与震波","The Daedroth's cone and traveling shockwave go toward its facing. Tank holds it toward the arena edge, blocks/minimizes incoming damage; all others work safely on the opposite flank.","恐惧魔吐息与震波沿面向射出。坦克朝空边挡伤害，其余在侧后方打。"),
 M("Ground Quake / Dremora waves","连续砸地与魔族波次","When he repeatedly pounds the floor, marked damage circles appear beneath players: short sidesteps rather than panicked running. Reinforcement waves enter arena; tank collects them near boss and damage dealers prioritize ranged/caster threats.","首领反复砸地时脚下刷落点圈，小幅侧移避免铺乱。魔族分波进场，坦克拉本体旁，输出优先危险远程施法者。")})
R("coa2",4,"Tank kite burning Air Atronachs off team; keep Titan taunt; dodge fire walls.","坦克把燃烧气元素风筝离队并远程续嘲泰坦；避扩散火墙",{
 M("Burning Air Atronachs","燃烧气元素","Red-glowing atronachs leave fire trails. Tank must control them without losing the Titan: use ranged taunt on boss, lead atronachs along outside paths, and keep their trail away from healer/DPS. If group plans to kill them, do so on clean ground.","红光气元素走过会留火路。坦克远程续嘲泰坦，将元素风筝到外围，与治疗输出分离；若队伍要转火元素，先在安全地控住。"),
 M("Flame Wall / Lava Bolt","火墙与熔岩弹","Boss slams and sends small outward fire waves; move to the gaps. Lava projectiles leave burning puddles near party members; place them away from clean center. Healer and DPS avoid routes the tank uses to kite.","首领砸地后向外扩散火浪，走缝隙躲；熔岩弹落地留火池，尽量留在安全中央外。治疗输出别站坦克风筝路线。"),
 M("Monstrous Cleave","巨兽横扫","Only tank takes close heavy cleave as practical. Keep non-tanks clear of its radius. If targeted, do not drag the cleave into others.","近战范围横扫原则由坦克承受，非坦克远离；点名者勿将横扫带向其他队友。")})
R("coa2",5,"Interrupt Lightning Onslaught/Shock Aura; kill storm atronachs; both bridge spires.","打断正面雷击与震雷光环；清风暴元素；两侧桥守卫均杀",{
 M("Bridge guardians","桥梁双守卫","Fulminator and Boltaic guard separate branches. Deal with the Dremora feeding each spire and successive reinforcement waves before its Xivilai appears; both sides need completion to enable the bridge.","Fulminator 与 Boltaic 分守两支路，先清给塔供能的魔族及随后增援才出现对应守卫；两边都做完开桥。"),
 M("Lightning Onslaught / Shock Aura","雷电突袭与震雷光环","Interrupt the frontal channel and the crouched lightning burst when possible; otherwise sidestep or exit the marked circle. Tank blocks the heavy and collects storm atronachs, DPS eliminates them before count builds.","正面雷电读条、蹲伏蓄雷爆发及时打断；来不及则侧移或撤出圆圈。坦克挡重击并聚风暴元素，输出优先消灭防堆积。")})
R("coa2",6,"Platform explodes: follow to next intact one; break Magma Prison shield; block bolts.","平台爆炸前统一移下块；破岩浆囚牢盾；挡火弹、躲岩浆",{
 M("Platform Detonation","平台引爆","Ordinary veteran starts with five usable platforms. Skoria destroys them over time, teleporting to another. Do not stay on bridges/intersections or in lava; move together to the next intact platform, tank renews control and healer moves with team. Treat the remaining platforms as a limited timer.","非 HM 老兵开场五个可用平台，首领陆续炸毁并传送下一块。不要站连接点或岩浆内；全队同步转下一完整平台，坦克补嘲、治疗跟进。剩余平台相当于输出时限。"),
 M("Magma Prison / Flame Atronachs","岩浆囚牢与火元素","After a platform change he raises his sword, gains an absorbing shield and throws fireballs. Burst the shield to stop the attack. Tank gathers summoned flame atronachs on usable ground; DPS cleave when doing so won't prolong the shield.","平台转换后他举剑起吸收盾并连投火球，立即集火破盾结束攻击。坦克把新召火元素聚到有效平台；不拖延破盾的前提下范围清。"),
 M("Fire Stab / Flame Bolt / Fossilize","火刺、火弹与石化","Block the charged Fire Stab/Flame Bolt; their knockbacks can throw you into lava. Break free from stone imprisonment if Fossilize catches you. Avoid erupting Flame Strike lines, keep a safe margin from platform edges.","蓄力火刺和点名火弹及时挡或规避，击退可能进岩浆。被石化囚牢困住应立即解控；躲 Flame Strike 扩散火焰并离平台边缘留安全余量。")},{M("Frigid Tome / A World On Fire","寒冷之书（Frigid Tome）／火焰世界挑战","Before the veteran final pull, activate the Frigid Tome at the altar. Two of the five platforms are gone at start, leaving only three. Plan route and ready burst before initiating; never waste an intact platform on prolonged shield handling. Move together at each destruction, use shields/ultimates intelligently and kill Skoria before safe footing runs out.","老兵尾王开战前到祭坛激活 Frigid Tome（A World On Fire）。初始五平台提前毁两块，只剩三块。开怪前商定转台路线并准备爆发；破盾务求迅速，不浪费平台。每轮引爆全队同步移动，合理分配盾和大招，安全平台耗尽前击杀。")},"HM: Frigid Tome; only 3 platforms from pull; shield burst & fast rotation.","HM：读 Frigid Tome 仅剩三台；迅速破盾、同步换台")

-- Preserve old index and old-name aliases while fixing corroborated display names.
local function rename(key,index,en,zh)
    local b=A.byKey[key].bosses[index]
    if b.name[1]~=en then
        b.aliases=b.aliases or {}
        b.aliases[#b.aliases+1]=b.name[1]
        b.name[1]=en
    end
    if zh then b.name[2]=zh end
end
rename("fg1",2,"War Chief Ozozai","酋长 Ozozai")
rename("dc2",5,"Engine Garrison","Engine Garrison（引擎驻军）")
rename("coa2",1,"Xivilai Rukhan, Akezel & Marruz","Xivilai Rukhan、Akezel 与 Marruz")
local triple=A.byKey["coa2"].bosses[1]
triple.aliases[#triple.aliases+1]="Akezel"
triple.aliases[#triple.aliases+1]="Marruz"
-- Engine Garrison is a named wave encounter recorded by the in-game achievements, not a single new NPC.
local g=A.byKey["dc2"].bosses[5]
g.base[1][1]={"Engine Garrison (wave encounter)","引擎驻军（波次遭遇）"}
g.base[1][2]={"The named Engine Garrison is a construct gauntlet on the way from Grobull to the final guardian, rather than a separate unique NPC. Pull manageable packs; tank controls melee and ranged spheres, DPS cleaves and kills threatening casters first. No unique HM mechanic was verified.","正式成就称引擎驻军，是 Grobull 后通往尾王的机械军团波次，并非单一首领 NPC。分批拉怪，坦克聚近战控机械球体，输出群杀优先危险施法者。未确认独立 HM。"}
-- Alternate official achievement spellings; leave client-facing localized names alone.
local function alias(key,index,text)
    local b=A.byKey[key].bosses[index]
    b.aliases=b.aliases or {}
    for _,s in ipairs(b.aliases) do if s==text then return end end
    b.aliases[#b.aliases+1]=text
end
alias("dc1",1,"Head Shepard Neloren")
alias("fg2",3,"Ciirenas the Sheperd")
alias("sp2",1,"Mad Martine")
alias("sp2",4,"Flesh Atronach Trio")
alias("eh2",1,"Dubroze the Infest")
alias("dc2",2,"The Hive Lord and its Scribs")
alias("dc2",6,"The Engine Guardian")
alias("ws1",5,"Varain Pellingare")
alias("ch2",4,"Ilambris-Athor")
alias("ch2",4,"Ilambris-Zaven")
alias("ch2",4,"Brothers Ilambris")
