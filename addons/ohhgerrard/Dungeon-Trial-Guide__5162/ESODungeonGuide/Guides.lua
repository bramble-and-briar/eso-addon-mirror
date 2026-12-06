-- Original concise summaries. Source URLs document evidence, not permission to copy prose.
local G = ESODungeonGuide
local function instance(id)
    for _, value in ipairs(G.catalog) do if value.id == id then return value end end
end
local function mechanic(name, tell, affects, response, failure, aoe, difficulty)
    return { name=name, tell=tell, affects=affects, response=response, failure=failure, aoe=aoe, difficulty=difficulty }
end
local function add(inst, id, name, aliases, overview, roles, mechanics, phases, variants, summary, sources, options)
    options = options or {}
    local e = { id=id, name=name, aliases=aliases, overview=overview, roles=roles, mechanics=mechanics,
        phases=phases, variants=variants, summary=summary, sources=sources, verified="2026-11-30",
        hardMode=options.hardMode == true, optional=options.optional, diagram=options.diagram,
        uncertainty=options.uncertainty or "Source-reviewed; not play-tested in the current client. Role allocation is a suggested strategy, not an assigned player.",
        coverage={ mechanics=true, roles=true, aoe=true, normal=options.normal ~= false,
            veteran=true, hardMode=options.hardMode and "reviewed" or "not applicable", liveTest=false } }
    -- Replace a catalog roster entry without duplicating it.
    for n, old in ipairs(inst.encounters) do if old.id == id or old.name == name then inst.encounters[n] = e; return e end end
    inst.encounters[#inst.encounters+1] = e
    return e
end
local function summary(text, hm)
    return { Normal=text, Veteran=text, ["Hard Mode"]=hm }
end
local function variants(normal, veteran, hm)
    return { Normal=normal, Veteran=veteran, ["Hard Mode"]=hm }
end
local fg = instance("fungal-grotto-i")
fg.status = "reviewed"
fg.overview = "Stonefalls cavern: goblins, dreugh, then Kra'gh. Five encounters in the full route."
fg.prerequisites = "Keep the full route for quest and achievement groups; agree before using waterfall shortcuts. Kra'gh alone has a separate Hard Mode, activated through the arena's scroll on Veteran. The guide selector never activates it."
local fgbase = "https://xynodegaming.com/eso-guides/allaboutmechanics/dungeons/base-game-dungeons/fungal-grotto-i/"
local fgAlcast = "https://alcasthq.com/eso-fungal-grotto-1-dungeon-guide/"
local basic = variants("Use the mechanics below on Normal.", "Follow the same responses; incoming damage is less forgiving. No separate Hard Mode for this encounter.")

add(fg, "fg1-tazkad", "Tazkad the Packmaster", {}, "Opening goblin and durzog pack.",
    {Everyone="Interrupt Agony; stay out of the boss's front.",Tank="Gather durzogs and hold the cone away from allies.",Healer="Watch the tank during Agony.",DPS="Bring loose adds into cleave; interrupt the cast."},
    {mechanic("Agony", "Channeled cast on the aggro target.", "Tank / current target.", "Bash to interrupt; break free if stunned.", "Stun and magic damage."),
     mechanic("Frenzy of Blows", "Repeated forward strikes.", "Players in front.", "Tank faces away; others attack from behind.", "Repeated hits.", "Cone originates at Tazkad, aligned with his facing; do not rotate it through allies.")},
    "Single fight with the starting pack; no researched phase transition.", basic,
    summary({"Interrupt Agony; keep the frontal cone off the group.","Cleave durzogs and archers."}), {fgbase .. "tazkad-the-packmaster/",fgAlcast})

add(fg, "fg1-ozozai", "War Chief Ozozai", {"Warchief Ozozai","Warchief Ozazai"}, "Guards first; separate the blast target.",
    {Everyone="Move the red-beam blast away from allies.",Tank="Block Haymaker; keep guards controlled.",Healer="Cover the isolated blast target and tank.",DPS="Kill the guards before focusing Ozozai."},
    {mechanic("Daedric Blast", "Red beam and growing circle on a player.", "Marked player and nearby allies.", "Separate until the blast resolves.", "Overlapping allies take the explosion.", "Player-centered circle follows the target; spread away from it."),
     mechanic("Guards, heavies and roar", "Guards at the pull; heavy wind-up; late roar.", "Tank and nearby players.", "Kill guards; leave fire standards, block heavies, exit the roar area.", "Burst damage and knockdown.")},
    "Clear guards, then boss. Watch the roar late in the fight.", basic,
    summary({"Blast target: separate from allies.","Kill guards, leave banners, block heavies."}), {fgbase .. "war-chief-ozozai/",fgAlcast},
    {diagram="[Group]          [Marked player + danger circle]\nKeep the marked circle clear of the group."})

add(fg, "fg1-broodbirther", "Broodbirther", {}, "Dreugh with two supporting enemies.",
    {Everyone="Return behind the boss after being pulled.",Tank="Hold Shocking Rake away from allies.",Healer="Watch players pulled toward the front.",DPS="Clear the two adds from behind."},
    {mechanic("Pull and Shocking Rake", "A player is pulled in; the boss attacks forward.", "Pulled player and anyone in front.", "Move behind again; tank keeps facing stable.", "Frontal shock damage.", "Boss-origin cone follows facing, not a safe place to stack.")},
    "No separate phase documented in the reviewed guide.", basic,
    summary({"Stay behind Shocking Rake; reposition after the pull.","Clear both adds."}), {fgAlcast})

add(fg, "fg1-clatterclaw", "Clatterclaw", {}, "Mudcrab swarm encounter.",
    {Everyone="Bring pursuing crabs to the group's damage.",Tank="Hold the boss with its swarm.",Healer="Keep heals on the grouped players.",DPS="Cleave the small crabs with the boss."},
    {mechanic("Mudcrab Swarm", "Small crabs join the fight.", "Players they pursue.", "Group the swarm for area damage.", "Scattered enemies prolong pressure." )},
    "Repeated swarms; no distinct transition documented.", basic,
    summary({"Bring the crab swarm into group AoE; do not kite it away."}), {fgAlcast,fgbase})

add(fg, "fg1-kragh", "Kra'gh the Dreugh King", {"Kra'gh"}, "Final dreugh: leave the lightning field.",
    {Everyone="Exit the expanding lightning circle.",Tank="Block Lunge and Storm Flurry.",Healer="Recover players after lightning; avoid the field yourself.",DPS="Cleave mudcrabs; stop attacking to leave lightning."},
    {mechanic("Lightning Field", "Electrical circle expands around Kra'gh.", "Anyone inside.", "Move outside before it discharges; return after it ends.", "Potentially lethal shock damage on Veteran.", "Stationary boss-centered expanding circle; move away, not around inside it."),
     mechanic("Lunge and Storm Flurry", "Heavy wind-up or repeated strikes.", "Aggro target.", "Block; gather mudcrabs without turning attacks onto allies.", "Burst damage and displacement.")},
    "Repeating lightning and melee sequence. Hard Mode increases health and damage without an additional researched mechanic.",
    variants("Practice leaving the field even if it is survivable.","Lightning Field can kill non-tanks; leave promptly.","Same responses, increased damage and health. Select only if your group activated the scroll."),
    summary({"Leave the expanding lightning field before it bursts.","Block heavies; cleave mudcrabs."}, {"Leave the lightning field; block heavies.","Hard Mode increases health and damage; cleave crabs."}),
    {fgbase .. "kragh-the-dreugh-king/",fgAlcast}, {hardMode=true,diagram="[Kra'gh + expanding danger circle]  -->  [Group outside]\nReturn only after the electrical discharge ends."})

local aa = instance("aetherian-archive")
aa.status = "partial"
aa.overview = "Craglorn trial with four bosses, teleport splits, and a multi-phase final encounter. Veteran mechanics are researched; current Normal differences need validation."
aa.prerequisites = "Bring twelve players for the teleport pads. Assign three groups of four, with support on the side routes. Kill side enemies before regrouping. Agree on safe-circle callouts. The final boss's Veteran Hard Mode is activated by destroying the three orbs before the final teleport; the selector does not activate it."
local aaSources = {"https://alcasthq.com/eso-aetherian-archive-guide/", "https://xynodegaming.com/aetherian-archive/",
    "https://eso-mechanics.github.io/trials/aetherian-archive/", "https://eso.justlootit.com/trials-eso/aetherian-archive-trial-eso/"}
local aaVariants = variants("Normal-specific differences remain unverified; below are Veteran reference mechanics. Sharing is disabled on Normal.","Veteran reference. Follow the responses below; no separate Hard Mode on this boss.")
local function vetSummary(parts,hm) return {Veteran=parts,["Hard Mode"]=hm} end
local aaOptions={normal=false,uncertainty="Normal differences and current client behavior are unverified. Veteran source review only; no Normal chat summary."}
add(aa,"aa-lightning","Lightning Storm Atronach",{},"Alternate the boss pulse and safe-circle movement.",
    {Everyone="Move to the glowing yellow safe circle for lightning.",Tank="Return the boss to center afterward.",Healer="Heal and shield during movement.",DPS="Block the pulse; follow the safe-circle call."},
    {mechanic("Lightning Storm","Boss raises its hand; a yellow circle lights up.","Entire group.","Run into the lit safe area.","Lightning kills players outside.","Fixed arena safe circle; the group moves to it."),
     mechanic("Impending Storm","Boss arches back; circle spreads beneath it.","Players near boss.","Block the pulse with healing support, or leave its area.","Large burst.","Boss-centered expanding danger circle.")},
    "Repeat pulse and storm. Afterwards, use the assigned teleport split.",aaVariants,
    vetSummary({"Run to the glowing yellow circle for lightning.","Block the boss pulse; return to center afterward."}),aaSources,aaOptions)

add(aa,"aa-stone","Foundation Stone Atronach",{},"Stack for quake, spread for boulders.",
    {Everyone="Spread and block boulders; regroup for quake.",Tank="Main tank holds boss; off-tank gathers adds.",Healer="Coordinate mitigation and stacked quake healing.",DPS="Kill Nullifiers and Chainspinners; interrupt healing."},
    {mechanic("Quake / boulders","Pounding ground / curling down.","Raid / randomly targeted players.","Stack in healing for quake; separate and block boulders.","Unhealed pulses or overlapping splash damage.","Boulders splash around target players; avoid overlap."),
     mechanic("Support adds","Nullifiers and Chainspinners arrive.","Raid.","Interrupt healing; kill adds. Move together out of spinning ground effects.","Healing and persistent area pressure.")},
    "Alternate stacking and spreading as adds join. Regroup before the next teleport split.",aaVariants,
    vetSummary({"Stack for quake; spread and block boulders.","Interrupt Nullifiers and kill adds."}),aaSources,aaOptions)

add(aa,"aa-varlariel","Varlariel",{},"Assign clone targets before pulling.",
    {Everyone="Stay clear of breath and growing ground circles.",Tank="Face breath away; off-tank helps with clones.",Healer="Cover split players and the explosion.",DPS="Kill assigned clones, then help unfinished targets."},
    {mechanic("Clones","Copies move toward pillars.","Raid.","Switch to assigned clones immediately.","Survivors strengthen the group explosion."),
     mechanic("Breath / Rain of Wisps","Frontal attack and growing floor circles.","Players in marked areas.","Stay behind, away from her feet; step out of circles.","Heavy overlapping damage.","Breath originates at boss; rain circles expand where dropped.")},
    "Clone waves become larger. A one-clone-left strategy requires an explicit raid-leader call; default to killing every clone.",aaVariants,
    vetSummary({"Kill assigned clones immediately; help other targets next.","Avoid breath and growing floor circles."}),aaSources,aaOptions)

add(aa,"aa-mage","The Mage",{"The Celestial Mage","Celestial Mage"},"Manage axes and reflections before the final healing race.",
    {Everyone="Respect lightning spacing; avoid mines and black holes.",Tank="Agree who holds axes; block their heavies away from allies.",Healer="Support axe-tank resources; rotate mitigation in execute.",DPS="Prioritize reflections; finish dangerous storm atronachs on Hard Mode."},
    {mechanic("Lightning / arena hazards","Lightning jumps; purple mines and dark ground areas appear.","Nearby players.","Keep spacing; avoid mines and growing black holes.","Chained damage or explosions.","Black holes expand at the arena edge; mines stay where placed."),
     mechanic("Axes and reflections","Purple axes / copies of the Mage appear.","Tank / raid.","Tank axes separately; kill reflections quickly.","Heavy knockdowns and raid damage."),
     mechanic("Hard Mode additions","Meteors and storm atronachs.","Raid.","Block meteors; kill atronachs, especially when they pulse at low health.","Stuns and escalating area damage.",nil,"Hard Mode")},
    "Late repeated knockdowns announce execute. Do not assume adds vanish on the first knockdown. Regroup in healing when axes disappear; commit damage and defensive ultimates.",
    variants(aaVariants.Normal,"Agree spacing and axe responsibilities before the pull.","Veteran mechanics plus meteors and storm atronachs; final phase needs sustained healing."),
    vetSummary({"Keep lightning spacing; tank axes away; kill reflections.","Regroup for execute healing after axes disappear."},
        {"Block meteors; kill storm atronachs and reflections.","Tank axes apart; regroup for execute healing when they vanish."}),aaSources,
    {hardMode=true,normal=false,uncertainty="Sources differ on knockdown count and reflection despawn reliability. No exact count is asserted. Normal differences remain unverified.",
     diagram="[Axe tank + axes]       [Mage]\n                          [Spaced raid]\nExecute: regroup in healing once axes disappear."})

local bc = instance("the-banished-cells-i")
bc.status = "partial"
bc.overview = "Auridon prison with five encounters. Boss responses are researched; current Normal/Veteran differences and Rilis Hard Mode need further validation."
bc.prerequisites = "Follow the keepers through the prison. Before Rilis, agree who watches for healing orbs."
local bcbase = "https://xynodegaming.com/eso-guides/allaboutmechanics/dungeons/base-game-dungeons/the-banished-cells-i/"
local bcVariants = variants("Use these shared mechanics; Normal-specific tuning is not independently verified.","Veteran reference mechanics. Difficulty-specific tuning remains unverified.")
local function bcAdd(id,name,overview,roles,mechanics,parts,slug,hm)
    local e=add(bc,id,name,{},overview,roles,mechanics,"Repeat the listed mechanics; no additional transition confirmed in this source.",bcVariants,summary(parts),{bcbase..slug.."/"},
        {hardMode=hm,uncertainty="Mechanics source-reviewed. Difficulty differences are incomplete; Hard Mode summary is unavailable."})
    e.coverage.normal=false; e.coverage.veteran=false
    if hm then e.coverage.hardMode="pending" end
    return e
end
bcAdd("bc1-haunter","Cell Haunter","Ice attacks and a targeted health drain.",
    {Everyone="Interrupt Winter's Reach; protect the drain victim.",Tank="Face the ghost away; gather both skeletons.",Healer="Focus healing on the drain beam target.",DPS="Interrupt the ice cast and cleave skeletons."},
    {mechanic("Winter's Reach","Ice cast after missile attacks.","Target and players in its path.","Interrupt; keep the boss facing away.","Ice damage and immobilization.","Directed ice tornado from boss toward target."),
     mechanic("Health drain","Energy beam links a player to the ghost.","Beam target.","Shield and heal through it; it is not interruptible.","Target loses health while boss heals.")},
    {"Interrupt Winter's Reach; heal and shield the drain target.","Keep the ghost facing away."},"cell-haunter")
bcAdd("bc1-shadowrend","Shadowrend","Stay close enough to control the fight.",
    {Everyone="Interrupt devour if someone is pinned.",Tank="Hold Shadowrend steady near the group.",Healer="Watch the pinned victim; stay near allies.",DPS="Kill the shadow copy promptly."},
    {mechanic("Devour and clone","Boss leaps onto a player; a shadow copy can appear.","Pinned target / group.","Interrupt devour; kill the copy. Avoid unnecessary distance.","Victim takes sustained damage."),
     mechanic("Tail swipe","Circular attack around Shadowrend.","Players close to boss.","Block or step just beyond the circle.","Damage and knockdown.","Boss-centered circular sweep, not only a frontal attack.")},
    {"Kill the shadow copy; interrupt devour.","Stay nearby and block the tail sweep."},"shadowrend")
bcAdd("bc1-angata","Angata the Clannfear Handler","Control the room and interrupt summons.",
    {Everyone="Interrupt summons and step out of fire.",Tank="Gather enemies at Angata.",Healer="Cover initial loose-add damage.",DPS="Cleave clannfear close to their summoner."},
    {mechanic("Clannfear summon","Angata channels a summon.","Group.","Interrupt; kill any summoned clannfear with the boss.","Extra jump and swipe attacks."),
     mechanic("Ground fire","Staff rises and a small fire circle appears.","Players standing on it.","Move off the marked ground; interrupt when possible.","Fire damage.","Stationary ground circle; step out rather than dragging adds away.")},
    {"Interrupt summons and fire casts; cleave clannfear at Angata."},"angata-the-clannfear-handler")
bcAdd("bc1-destroyer","Skeletal Destroyer","Kill summoned skeletons before they explode.",
    {Everyone="Keep behind the colossus and out of stomp.",Tank="Block cleave; gather scamps.",Healer="Cover add pressure while the group clears them.",DPS="Prioritize summoned skeletons; interrupt scamps."},
    {mechanic("Exploding skeletons","New skeletons appear.","Nearby group.","Kill them promptly with area damage.","Survivors explode."),
     mechanic("Stomp and cleave","Circle at feet / forward swing.","Melee players / tank.","Step out of stomp; tank blocks the frontal hit.","Heavy damage.","Circle centered on boss plus a cone toward its target.")},
    {"Kill summoned skeletons before they explode.","Avoid stomp; tank blocks cleave."},"skeletal-destroyer")
bcAdd("bc1-rilis","High Kinlord Rilis","Stop healing orbs and anticipate ranged bursts.",
    {Everyone="Block or dodge Magic Bolt; leave ground fire.",Tank="Block Heavy Blow; keep boss away from orb origin.",Healer="Prepare burst healing while avoiding Ghost Fire.",DPS="Destroy incoming Feast orbs before they reach Rilis."},
    {mechanic("Feasts","Healing orbs travel from the starting position toward Rilis.","Boss health.","Destroy orbs before contact.","Boss recovers substantial health."),
     mechanic("Ghost Fire and Magic Bolt","Raised sword, floor flames, then a projectile.","Ground targets / a random player.","Leave fire while ready to block or dodge the bolt.","Potentially lethal burst.","Several stationary ground pools; move between clear spaces.")},
    {"Kill healing orbs before they reach Rilis.","Leave fire; block or dodge Magic Bolt."},"high-kinlord-rilis-1",true)

local fg2=instance("fungal-grotto-ii")
fg2.status="partial"
fg2.overview="Return to Stonefalls for six Spider Cult encounters. Core mechanics researched; full difficulty comparison remains incomplete."
fg2.prerequisites="Agree on shadow focus targets and a portal damage dealer. Vila's Veteran Hard Mode requires avoiding the protective bubble, not reading a scroll."
local fg2base="https://xynodegaming.com/eso-guides/allaboutmechanics/dungeons/base-game-dungeons/fungal-grotto-II/"
local function fg2Add(id,name,roles,mechanics,phases,parts,slug,options)
    local e=add(fg2,id,name,{},phases,roles,mechanics,phases,bcVariants,summary(parts),{fg2base..slug.."/"},options)
    e.coverage.normal=false; e.coverage.veteran=false
    e.uncertainty="Core mechanics reviewed; complete Normal/Veteran comparison and live testing remain outstanding."
    return e
end
fg2Add("fg2-fang","Mephala's Fang",
    {Everyone="Move together when poison lands.",Tank="Block the heavy and keep the spider stable.",Healer="Cover poison damage while moving.",DPS="Cleave small spiders before they accumulate."},
    {mechanic("Poison pools","Poison lands beneath the group.","Players in the pools.","Shift together into clear ground.","Persistent poison damage.","Ground circles remain where deposited; grouped placement preserves space.")},
    "Repeated poison placements and spider waves.",{"Place poison together, then move to clear ground.","Block heavies; clear small spiders."},"mephalas-fang")
fg2Add("fg2-gamyne","Gamyne Bandu",
    {Everyone="Linked pair separates; free the pinned player.",Tank="Block the heavy after her shadow phase.",Healer="Help the rescue target; watch returning boss damage.",DPS="Focus ONE pinning shadow together."},
    {mechanic("Shadow pin","Four shadows restrain a player.","Pinned player.","Concentrate damage on one shadow to release them.","Pinned player dies if rescue is too slow."),
     mechanic("Tether","Beam links two players.","Linked pair.","Move apart until the link breaks.","Lethal blast if unresolved.","Player-to-player tether; separation is required, not stacking.")},
    "During the separate disappearance phase, kill all shadow copies to bring Gamyne back.",{"Kill ONE pinning shadow to free the victim.","Linked players run apart; clear all copies when the boss splits."},"gamyne-bandu")
fg2Add("fg2-ciirenas","Ciirenas the Shepherd",
    {Everyone="Keep the spiders alive.",Tank="Taunt boss; use crowd control on spiders rather than relying on taunt.",Healer="Support the marked player away from boss cleave.",DPS="Use single-target damage on Ciirenas."},
    {mechanic("Spider resistance","Spiders chase the marked player.","Marked player / boss defenses.","Draw spiders away; avoid killing them.","Spider deaths make the boss harder to damage.")},
    "Maintain spider separation throughout; do not turn this into an add-clearing fight.",{"Do not kill spiders; use single-target damage on Ciirenas.","Marked player draws spiders away."},"ciirenas-the-shepherd")
fg2Add("fg2-spawn","Spawn of Mephala",
    {Everyone="Keep the designated DPS nearest the portal.",Tank="Hold boss away from portal; block heavy attacks.",Healer="Keep tank covered while a player is downstairs.",DPS="Portal player kills spiders to return."},
    {mechanic("Portal","Portal opens behind the boss.","Closest player.","Assigned DPS stands nearest; kill spiders inside.","An unintended support player may be removed."),
     mechanic("Burst and beam","Large boss circle or a tethered player.","Nearby group / marked player.","Leave the burst; move the tether away from allies.","Overlapping damage can kill.","Boss-centered burst plus a player-following threat; keep paths separate.")},
    "Portal excursions repeat while the surface group maintains the fight.",{"Designated DPS takes the portal and kills spiders.","Leave boss burst; keep the tether away from allies."},"spawn-of-mephala")
local reggr=fg2Add("fg2-reggr","Reggr Dark-Dawn",
    {Everyone="Stay central; step out of the spin.",Tank="Block heavies to avoid knockback into adds.",Healer="Keep resources available for the drain.",DPS="Recover resources between drain casts."},
    {mechanic("Whirlwind and drain","Weapon spins / raised weapon channels.","Nearby players / group resources.","Exit the spin; sustain through the drain.","Damage, resource loss, or accidental extra pulls.","Whirlwind is centered on the boss; a small retreat is enough.")},
    "Keep the fight away from surrounding enemies.",{"Step out of whirlwind; block heavies.","Stay central and preserve resources for the drain."},"reggr-dark-dawn")
reggr.aliases={"Regg'r Dark-Dawn"}
local vila=fg2Add("fg2-vila","Vila Theran",
    {Everyone="Place black holes together, then shift as a group.",Tank="Maintain taunt through teleports.",Healer="Prepare group healing for the beam phase.",DPS="Move with the group instead of scattering holes."},
    {mechanic("Beams / black holes","Staff beams, followed by teleports to players.","Group.","Heal through beams or use the bubble when not attempting HM; move together off holes.","Health drain and lethal ground damage.","Holes remain at teleport destinations; avoid spreading them across the arena.")},
    "Alternate beam healing and coordinated movement. Veteran Hard Mode: nobody enters the protective bubble.",{"Place black holes together and move as a group.","Stay in healing during beams."},"vila-theran",{hardMode=true})
vila.variants=variants(bcVariants.Normal,bcVariants.Veteran,"Do not enter the protective bubble; heal through the beams outside it.")
vila.summary["Hard Mode"]={"Nobody enters the protective bubble.","Heal through beams; place black holes together and move as a group."}

local asylum=instance("asylum-sanctorium")
asylum.status="partial"
asylum.overview="Clockwork City trial: two side saints and Olms. Defeated side saints cannot join Olms; surviving saints form alternate +1/+2 configurations."
asylum.prerequisites="Choose the configuration before opening Olms's gate. Assign interrupt coverage, a tank for each job, and ranged kiters. Veteran +2 is the Hard Mode configuration. Normal differences remain unverified in this build."
local asSources={"https://xynodegaming.com/asylum-sanctorium/","https://eso-mechanics.github.io/trials/asylum-sanctorium/","https://alcasthq.com/eso-asylum-sanctorium-guide/"}
add(asylum,"as-llothis","Saint Llothis the Pious",{"Saint Llothis"},"Hold the cone steady; interrupt the channel.",
    {Everyone="Green target blocks in place; others leave the cone.",Tank="Main tank faces Llothis away; off-tank controls attendants.",Healer="Cover cone target and tank.",DPS="Interrupt Oppressive Bolts; suppress attendants."},
    {mechanic("Defiled Blast","Green player and tracking cone.","Target and anyone crossed by the cone.","Target stops and blocks; everyone else steps aside.","Sweeping the cone can kill allies.","Cone from boss follows targeted player."),
     mechanic("Oppressive Bolts / teleport","Raised hand and channel; poison left after teleport.","Raid.","Interrupt channel; leave the poison.","Raid poison damage.")},
    "Attendants reactivate; kill or control them away from allies.",aaVariants,vetSummary({"Green cone target: stand still and block; others move out.","Interrupt Llothis; avoid teleport poison."}),asSources,aaOptions)
add(asylum,"as-felms","Saint Felms the Bold",{"Saint Felms"},"Bait jumps away from the main group.",
    {Everyone="Respect kiter positions and leave impact circles.",Tank="Hold boss; gather projections when fought separately.",Healer="Heal and cleanse bleeding targets.",DPS="Kill projections; keep the agreed stack."},
    {mechanic("Teleport strikes","Felms jumps to distant players.","Kiters.","Block or dodge, then leave the deposited area.","Damage and maim in the group.","Ground circles persist at jump destinations."),
     mechanic("Manifest Wrath","Energy projectiles mark an impact area.","Players in impact circles.","Move out together, then return.","Overlapping impacts kill.")},
    "More jumps appear as the fight progresses; keep bait positions consistent.",aaVariants,vetSummary({"Kiters bait jumps away; leave impact circles together.","Kill projections when fighting Felms separately."}),asSources,aaOptions)
local olms=add(asylum,"as-olms","Saint Olms the Just",{"Saint Olms"},"Protectors first; make space for storm movement.",
    {Everyone="Move along separate paths during storms.",Tank="Main tank faces Olms away; off-tank controls any side saints.",Healer="Assigned kiters place lightning outside; heal and cleanse fire damage.",DPS="Kill protectors, then active side saints, then Olms."},
    {mechanic("Storm / jumps","Olms lifts off; circles appear under players, or he leaps across the room.","Raid.","Keep moving without crossing paths; use agreed end positions and block for jumps.","Overlapping circles or landing damage.","Player-targeted circles stay where dropped; leap landings occupy the sides."),
     mechanic("Protectors / late fire","Shielding spheres arrive; large fire areas appear late.","Raid.","Kill spheres; move into clear ground and cleanse fire damage.","Boss immunity or burning deaths.")},
    "+0: defeat both side saints first. +1: the surviving saint adds its mechanics. +2: both join; interrupt Llothis, bait Felms, suppress them repeatedly. Protectors always take priority.",
    variants(aaVariants.Normal,"Select the +0/+1 strategy described under phases.","Veteran +2: both side saints join. Keep interrupt and kiter assignments through Olms's phases."),
    vetSummary({"Kill protectors first; avoid overlapping storm circles.","Block jumps; handle any surviving side saint."},
      {"Protectors first; interrupt Llothis and bait Felms outside.","Suppress side saints; separate storm paths and block jumps."}),asSources,{hardMode=true,normal=false})
olms.phaseUnits={"Saint Llothis the Pious","Saint Felms the Bold","Saint Llothis","Saint Felms"}

local ship=instance("shipwright-s-regret")
ship.status="partial"
ship.overview="Rivenspire shipyard. Three main fights and three optional spirit encounters. Nazaray has researched instructions; the other fights remain catalog entries."
ship.prerequisites="Optional spirits provide group buffs. Each main boss has its own Veteran challenge banner; the guide cannot activate it. Follow the full route if the group wants the optional encounters."
local naz=add(ship,"sr-nazaray","Nazaray",{},"Control the lurcher while preserving room for ground hazards and the summoned-beast damage check.",
    {Everyone="Keep clear of the front, rain impacts, blue pools and moving winds.",Tank="Face Nazaray and lurchers away. Mitigate the heavy; collect wasps. Move her out of the purple immunity field.",Healer="Keep the moving group within reach; prepare healing for lurcher pulses.",DPS="Prioritize stranglers and the lurcher. Save burst for summoned beasts."},
    {mechanic("Bludgeon and Kindred Spirit","Heavy wind-up or lurcher frontal tell.","Tank and anyone in front.","Tank blocks or dodges; others stay behind. Taunt the lurcher immediately.","Heavy burst can kill an unprepared target.","Frontal attacks originate at the boss or add and follow their facing."),
     mechanic("Rain, Liquidate and winds","Falling impacts, blue ground pools and moving swirls.","Players caught in the marked areas.","Step onto clear ground; avoid crossing moving swirls.","Damage accumulates alongside other mechanics.","Pools remain on the floor; wind hazards travel across it."),
     mechanic("Summoned beasts","Staff slam sends red roots toward creatures around the arena.","Entire group.","Burst beasts to open safe ground before their areas detonate.","Uncleared danger areas overlap.","Expanding danger areas originate at the creatures; use the openings created by killing them."),
     mechanic("Hard Mode beast check","Four summoned beasts cover the arena.","Entire group.","Kill two opposite beasts, then occupy the cleared spaces. Plan damage assignments before the pull.","Insufficient safe space wipes the group.","Opposite cleared positions create the safe pattern.","Hard Mode"),
     mechanic("Purple immunity field","Nazaray stands in a solid purple area.","Tank and group damage.","Move her out; experienced groups can delay boss damage to finish the lurcher first.","She remains immune and hits harder inside.")},
    "Lurcher and strangler waves overlap the beast checks. Watch the staff slam rather than relying on a timer or exact health threshold.",
    variants("Beast checks provide clear ground when creatures die.","Damage is less forgiving; preserve resources for overlapping mechanics.","Four beasts: destroy an opposite pair. Boss and lurcher durability increase."),
    summary({"Burst summoned beasts to open safe ground.","Kill stranglers and lurcher; avoid pools and frontals."},
        {"Burst two opposite beasts, then use cleared ground.","Prioritize stranglers/lurcher; tank faces both away."}),
    {"https://xynodegaming.com/eso-guides/allaboutmechanics/dungeons/dlc-dungeons/shipwrights-regret/",
     "https://eso-hub.com/en/guides/shipwrights-regret-guide","https://thetankclub.com/eso-shipwrights-regret-guide/"},
    {hardMode=true,diagram="HM schematic: [cleared beast] -- arena -- [cleared opposite beast]\nDanger remains at the other beast positions. Orientation is illustrative.",
     uncertainty="Sources differ on timings and health thresholds, so none are asserted. The observed staff slam is the cue. Hard Mode opposite-beast strategy follows the Xynode and Tank Club walkthroughs. Current-client play-test pending."})
