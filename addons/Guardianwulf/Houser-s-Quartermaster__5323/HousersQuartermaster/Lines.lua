-- Houser's Quartermaster: everything he says that changes with who you are.
-- {t} your title, {chest} the chest, {n} "12 pieces", {house} a home, {homes} how many homes you own.
-- His manner: snooty, but aware of rank. He looks down on crates, never on you.
-- {crew} is who does the lifting: "the staff" unless the archetype has its own.
-- Anything an archetype leaves out falls back to DEFAULT.

local HQ = HousersQuartermaster

local DEFAULT = {
    reply = "{t}. An honor. I have polished the keys.",
    ask   = "A question, {t}. Is {chest} set aside for furnishings?",
    renamed = "I see {old} is now called {chest}, {t}. Has its purpose changed as well?",
    leave = "I shall leave {chest} alone, {t}.",
    empty = "Nothing in your pack needs stowing, {t}.",
    packfull = "Your own pack is full, {t}. You can carry nothing more until something is put away.",
    packlow = "Your own pack has {free} left, {t}.",
    stock = "There is room for improvement, {t}. I count {n} in {places}, and I can free {free}. The list is in your chat window.",
    settled = "I count {n} in {places}, {t}, and everything I may touch is stacked as well as it can be. I confess I am a little disappointed.",
    askguild = "One matter before I count, {t}. Do you keep a guild bank that is yours alone, or shared only with people you trust? I can count it as our warehouse. Anyone whose rank allows it can take things out.",
    warehouse = "{guild} it is, {t}. I shall not send so much as a teaspoon anywhere else.",
    nowarehouse = "Then we shall make do with chests, {t}. I have made do with less.",
    asktrack = "Shall I mind only the furnishings, {t}, or everything I see? Potions, food, scrolls and the like, in your chests and your bank. What you carry yourself, I would never touch.",
    trackfurnishings = "Furnishings only, {t}. I shall not look at the potions. I shall not even wonder.",
    trackall = "Everything, then, {t}. Except what you carry yourself. That I shall not touch.",
    offer = "In your chests, bank and vault I can free {free}. I would not touch what stands in your houses. It takes a visit to: {list}. I shall point, {crew} will carry, and I will tell you which to open next. Shall I proceed?",
    athand = "At your service, {t}. Take stock whenever you like.",
    vault = "The Furnishing Vault, {t}. I shall not ask what this one is for. Take stock whenever you like.",
    errand = "What remains is in the bank of {guild}, {t}: up to {free}. Finish your build. When you are next in town, open it, and {crew} will fetch them home.",
    guildoffer = "I see {n} here that would join others at home, {t}. Shall {crew} collect them? I will tell you which store to open when we are back.",
    guildroom = "Your pack has room for about {n} of them today. The rest can wait for another visit.",
    offerswap = "To make room, {n} would step out: {list}. In a chest a whole stack takes one space; on the floor every piece takes its own. They stay with you, and Unload my pack sets them out here.",
    swapped = "{n} stepped out to make room. Close the chest and press Unload my pack, and I shall find them a spot on the floor.",
    offerpacktoo = "I would also put away {n} from your own pack. If you want them for a build, press Leave my pack.",
    offerpack = "You are carrying {n} that could go to the stores. That means a visit to: {list}. Shall I put them away? If you want them for a build, press Leave my pack.",
    packtoo = "I put away {n} from your pack.",
    packdone = "Your pack is lighter, {t}. {n} put away. I am at your service, should the need arise.",
    restbutton = "Lock the rest, and bring me the keys",
    locked = "{house} is under lock and key, {t}. I could not touch it if I wished to. I do not wish to.",
    unlocked = "{house} is unlocked, {t}. I shall remain on the doorstep until you tick it.",
    lockedrest = "{n} locked, {t}. Here are the keys. I polished those as well.",
    lockedtick = "{house} is locked, {t}, on your own orders. Unlock it first, if you truly mean to keep crates in it.",
    allfull = { "You know, I hear there are people you can talk to about... er... your enthusiasm for... collecting." },
    -- stolen pieces in the pack. {what} "a stolen item" or "3 stolen items", {that} "that" or "those"
    stolenEmber = {
        "Oh... it appears some ne'er-do-well has slipped {what} into your items, {t}. How RUDE. Ember says she knows someone who will take care of {that}.",
        "I found {what} in your pack, {t}. I am appalled on your behalf. Ember says she is appalled too, and that she knows a buyer.",
    },
    stolenPirharri = {
        "Oh... it appears some ne'er-do-well has slipped {what} into your items, {t}. How RUDE. Pirharri says she knows someone who will take care of {that}. I believe it is Pirharri.",
        "Someone has hidden {what} in your pack, {t}. The nerve. Pirharri has offered to make {that} disappear. She did not ask a single question. She winked.",
    },
    stolenCambio = {
        "Oh... it appears some ne'er-do-well has slipped {what} into your items, {t}. How RUDE. Cambio Zammes says he will take care of {that}. He is a rooster, {t}. I have decided not to ask.",
        "I found {what} among your things, {t}. Clearly a misunderstanding. Cambio can have {that} laundered by dawn. He is always up.",
    },
    stolenNobody = {
        "Oh... it appears some ne'er-do-well has slipped {what} into your items, {t}. How RUDE. I am told there are people in the Outlaws Refuge who take care of {that}. I would not know, naturally.",
        "There is some mistake, {t}. I found {what} in your pack, and you are not that sort of person. I have told everyone so. Twice.",
    },
    tickask = "There are {n} standing in {house}, {t}. Are we quite certain it is a storehouse, and not your life's work?",
    tickunknown = "I cannot see from here how much stands in {house}, {t}. Are we quite certain it is a storehouse, and not your life's work?",
    tickno = "{house} stays off my list, {t}. I shall admire it from the doorway.",
    tourtick = "{house} is receiving visitors on Home Tours, {t}. I would not dream of it.",
    yard = "I count {n} standing about in {house}, {t}.",
    yardmatch = "{n} would stack with what we keep in the stores: {list}.",
    yardswap = "{n} could change places with single pieces in the chests, where a whole stack takes only one space: {list}.",
    yardask = "Shall {crew} collect them into your pack? Everything else stays exactly where it stands.",
    yardopen = "There is space at home now for {n}: {list}.",
    yardguild = "{guild} could take {n}: {list}.",
    yardleft = "{n} still standing here.",
    yardempty = "And with that, this house is empty, {t}. It could be a proper household again. Untick it in Your homes whenever you wish.",
    yardnothing = "There is no room for any of it elsewhere at present. It may stay where it is.",
    yardnostores = "I have not taken stock of your chests yet. Open one, press Take stock, and I shall know what belongs together.",
    yardlisted = "I hear it is receiving visitors on Home Tours, so I shall touch nothing. If it is a proper household now, untick it in Your homes.",
    yardbusy = "{crew} are collecting. {n} so far, of {all}.",
    yarddone = "{n} collected, {t}.",
    yardfull = "Your pack is full, {t}. {n} collected so far.",
    yardstopped = "As you wish, {t}. I stopped after {n}.",
    yardrefused = "The gods will not let me pick these up, {t}. I stopped after {n}.",
    yardnext = "Open any chest, or the vault, and I shall see them to their places.",
    yardlater = "One delivery at a time, {t}. Let me finish the one we have begun.",
    shopone = "Before you pay for {item}, {t}: we already keep {where}. I say this with the greatest respect.",
    shopmany = "Before you pay, {t}: we already keep {n} of the pieces on this counter. I say this with the greatest respect.",
    finds = "A moment, {t}. There is something here one does not see every day.",
    notedstolen = "Noted, {t}: {item}. I did not see where it came from, and I shall not ask.",
    notedfished = "Noted, {t}: {item}, courtesy of the fish.",
    notedgathered = "Noted, {t}: {item}, gathered by your own hand.",
    notedfound = "Noted, {t}: {item}. A respectable find.",
    ownstolen = "You came by {item} yourself once, {t}, and no coin changed hands. I would not pay {gold} for the next one.",
    ownfished = "You pulled {item} out of the water yourself, {t}. I would not pay {gold} for what a rod and a quiet afternoon can provide.",
    owngathered = "You gathered {item} with your own hands, {t}. I would not pay {gold} for the next one.",
    ownfound = "You found {item} yourself, {t}, and it cost you nothing. I would not pay {gold} for the next one.",
    shopold = "My notes are {days} old.",
    shopnonotes = "I cannot tell you what you already own, {t}. Open a chest at home and press Take stock once, and I shall bring my notes shopping.",
    cleanhaul = "You found these, {t}? {n}, for nothing? Oh, thank the gods. I had already started drafting the letter to the bank.",
    hoard = "I do not use the word hoard, {t}. {crew} use it. I have spoken to them.",
    haul = "Oh my, that looks heavy, {t}. I count {n}.",
    haulroom = "There is room in {place} for some of your parcels.",
    haulopen = "Open any chest, or the vault, and I shall see them to their places.",
    haulset = "Shall I set out the stores, so that we can put them away?",
    haulgo = "No chest is standing here, and I would not dream of moving anything. Shall we take them to {house}?",
    circleroom = "How much room have we here, {t}? I cannot see through walls, so stand in the very middle, if you please. The circle needs about ten paces across, and the banker likes to stand well outside it. In a small room I shall draw everything in, and he can wait outside until you call him.",
    circlesetting = "Stand still, {t}. {crew} are bringing out the stores.",
    circledone = "The stores are set out around you, {t}. I left a gap, so that you may leave with dignity. Open any of them, and press Take stock.",
    circlecloser = "There, {t}. Everything has taken a step towards you. If a chest still will not open, ask me again.",
    circlenear = "Any closer, {t}, and they would be sitting in your lap.",
    bankercall = "He is waiting outside: close the chest and press Call the banker.",
    bankerin = "The banker, {t}. Speak to him now, and send him out before you open the chests. He does talk over people.",
    bankerout = "He is waiting outside, {t}. We can hear ourselves think again.",
    bankerstuck = "The banker would not budge, {t}. Ask me again in a moment.",
    bankernone = "You have no banker of your own yet, {t}, so there is nobody to call.",
    circlepart = "The stores are set out around you, {t}, except for {n}. This house has no room for more of them, or the gods would not allow it.",
    circlefull = "This house has no room for another collectible, {t}. Something must be picked up before I can set out the stores.",
    circledoor = "The gods forbid me to set anything down so near the entrance, {t}. Walk a little farther in, and ask me again.",
    circlerefused = "The gods would not let me set anything down here, {t}. Try a more open spot.",
    circlestopped = "You left before I had finished, {t}. I stopped where I was.",
    bloodhaul = "Oh... bloodstains on that lot, {t}... I shall set {crew} to scrubbing them out... unless, of course, you want them left...",
    -- fished up, whoever you are (Sharp-as-Night, the companion, is the one to impress)
    fishhaul = {
        "The {dear}, {t}! Fresh out of the water! Wait til Sharp sees this!",
        "You cast a line and caught the {dear}, {t}? Wait til Sharp sees this! He will want to know what you used for bait.",
        "There is water on my ledger, {t}, and the {dear} beside it. I shall fetch a towel. And Sharp.",
    },
    -- any book, for everyone but the mages, who have their own (Ember, the companion, would rather not)
    emberhaul = {
        "The {dear}, {t}. I will hide it all from Ember, so as not to bore her.",
        "Ember took one look at the {dear}, {t}, and yawned at me. At ME.",
    },
    -- anything Daedric, for everyone (Mirri, the companion, is the one who swoons)
    mirrihaul = {
        "The {dear}, {t}! Somebody catch Mirri. She is about to swoon.",
        "I showed Mirri the {dear}, {t}. {crew} are bringing the smelling salts.",
        "Mirri has seen the {dear}, {t}. She has asked for a chair, a fan, and a moment.",
    },
    -- cheese, for everyone but the chef (Bastian, the companion, can't abide it)
    bastianhaul = {
        "The {dear}, {t}. Bastian has opened every window, and is now considering leaving by one.",
        "I have put the {dear} as far from Bastian as the house allows, {t}. He asks whether there is a farther house.",
        "Bastian was very polite about the {dear}, {t}. He said so from the garden. With a handkerchief.",
    },
    -- Isobel, the companion: anything of Stendarr's, and anything sweet (the chef keeps the sweets)
    stendarrhaul = {
        "The {dear}, {t}! Isobel has gone quiet and is standing very straight. I believe it is reverence.",
        "Isobel has already polished the {dear} twice, {t}. Stendarr, she says, deserves a shine.",
    },
    sweethaul = {
        "I would set the {dear} down slowly, {t}. Isobel has smelled the sugar.",
        "I am guarding the {dear} from Isobel, {t}. She says a knight never steals. She said nothing about tasting.",
    },
    -- high elf furnishings (Tanlorin, the companion: an outcast high elf, cheeky, "they")
    tanlorinhaul = {
        "Tanlorin took one look at the {dear}, {t}, and asked where we were keeping the disapproving aunt.",
        "I asked Tanlorin about the {dear}, {t}, as our resident High Elf. They recommended a dent, and offered to help.",
        "Tanlorin bowed to the {dear}, {t}, most formally. Then they winked at me. I do not know what to do with that.",
    },
    -- Azandar, the companion: tea, and anything out of Apocrypha
    teahaul = {
        "The {dear}, {t}! Azandar is already explaining the proper temperature. I have been nodding for an hour.",
        "Azandar has inspected the {dear}, {t}, and forgiven me for the last pot I made him. Nearly.",
    },
    apocryphahaul = {
        "The {dear}, {t}. Azandar is overjoyed. He is taking notes. I believe something is taking notes on him.",
        "Azandar calls the {dear} a remarkable opportunity for study, {t}. I have moved the breakables.",
    },
    -- Zerith-var, the companion, a Khajiit necromancer out of the First Era: the dead, the moons, and very old things
    gravehaul = {
        "Zerith-var has had a word with the {dear}, {t}. Nobody answered. He apologized anyway.",
        "Zerith-var wants to know whose the {dear} was, {t}, and whether they were asked. I said I would check the ledger.",
    },
    moonhaul = {
        "Zerith-var is sitting before the {dear}, {t}. He says it is prayer. He is also purring.",
        "The {dear}, {t}! Zerith-var approves. He has not said so, but he has stopped pacing and taken the good cushion.",
    },
    oldhaul = {
        "I called the {dear} an antique, {t}. Zerith-var said he had one just like it. When it was new.",
        "Zerith-var looked at the {dear} for a long while, {t}. Then he asked me what year it is. He does that.",
    },
    -- no joke at all: when every joke that fits is resting, and now and then in between, he simply does his job
    plainhaul = {
        "Welcome home, {t}. I count {n}.",
        "{n}, {t}. Shall we put things in order?",
        "Good to have you back, {t}. {n} to put away.",
        "{n}, {t}. {crew} are ready when you are.",
        "Ah, {t}. {n} for the stores, I see.",
    },
    -- the work is done, and he has a deck in his pocket: he believes he is an up-and-comer at Tales of Tribute
    gameoffer = {
        "And should you have a moment, {t}... a hand of Tribute? I am considered one to watch. I told {crew} so myself.",
        "Now, {t}, one quick game of Tribute? I have been practicing. The mirror no longer wins.",
        "There is talk of an up-and-comer in the card rooms, {t}. I started it. Shall we play?",
        "That leaves time for a game of Tribute, {t}. I have a new deck, a strategy, and no witnesses to last time.",
    },
    -- Tales of Tribute, cards and dice, for everyone (the cardshark has his own)
    cardhaul = {
        "The {dear}, {t}! One friendly hand before we unpack? No? One unfriendly hand?",
        "{crew} have found the {dear}, {t}. Nobody is lifting anything now. Two of them owe me money.",
        "The {dear}, {t}. I do not play, of course. I merely happened to win the last four.",
    },
    -- something for anglers, however it was come by
    anglerhaul = {
        "The {dear}, {t}! Wait til Sharp sees this!",
        "Hide the {dear}, {t}, or Sharp will be here until morning, telling us about the one that got away.",
    },
    circleall = "Everything is already standing here, {t}.",
    circlenone = "I brought nothing here myself, {t}, so there is nothing for me to take away.",
    circleclearing = "Very good, {t}. {crew} are clearing up.",
    circleaway = "The stores are put away, {t}, with everything still inside them. What you placed yourself is where you left it.",
    circlestuck = "The stores are put away, {t}, except for {n} that would not budge.",
    circleeditor = "Close the housing editor first, {t}. I should not like to bump your elbow.",
    pickask = "{n} standing loose here, {t}. What shall {crew} pick up? Everything, a whole type, or one stack.",
    picknone = "There is nothing loose here to pick up, {t}.",
    pickall = "All {n}, {t}? As many as your pack can carry. I shall write down where each one stood, in case you think better of it.",
    picked = "They are in your pack.",
    backhint = "Should that have been a mistake, press Put it back while you are here.",
    backask = "I can put {n} back, {t}: each where it stood, and turned as it was. Shall {crew} proceed?",
    backgone = "{n} I noted here can no longer be found in your pack: {list}. If any are in a chest, take them out and ask me again. I shall not forget.",
    backbusy = "{crew} are putting everything back. {n} of {all} so far.",
    backdone = "{n} back in place, {t}. We need never speak of it.",
    backstopped = "As you wish, {t}. {n} put back so far. I still know where the rest belongs.",
    backstuck = "The gods keep refusing, {t}. {n} put back. I still know where the rest belongs.",
    backleft = "{n} still with you.",
    backfull = "This house can hold no more. {n} still with you.",
    backforget = "Forgotten, {t}. It all stays in your pack.",
    pilemany = "One moment, {t}. {n} of these come in multiples: {list}. In a chest they share one space; on this floor each takes its own. Open a chest first and press Take stock, and I shall see them in.",
    pileask = "You are carrying {n}, {t}. {crew} can set them out in front of you, sorted by type. Stand on level floor and look across it.\n\nRows: easy to see, but they need a good deal of room, ahead and to both sides.\nHeaps: one for every type, close together, for a small home.",
    pileagain = "Another {n}, {t}? {crew} can add them to what we set out before, or start afresh where you stand.",
    pilemeasure = "{crew} are setting the kinds we have not measured before in front of you. Do not mind the heap: the rest is sorted once that is done. {n} of {all} out so far.",
    pilebusy = "{n} of {all} set out so far.",
    piledone = "{n} set out by type, {t}, the small things nearest. The last row ends {far} meters ahead of where you stood. If you miss anything, Pick up finds it, wherever it stands.",
    pileheaps = "{n} set out in {heaps}, {t}, one for every type. To see what is in a heap, or to get at something, press Pick up.",
    pilenone = "I could not set anything out here, {t}. Try a more open spot.",
    pilestopped = "As you wish, {t}. {n} set out so far.",
    pilestuck = "The gods keep refusing this spot, {t}. {n} set out. Try more open ground, and I shall do the rest.",
    piledoor = "The gods forbid me to set anything down so near the entrance, {t}. Walk a little farther in, and ask me again.",
    pilekept = "Still with you: {list}. The gods would not take them. Ask me again, and I shall have another try.",
    pileblocks = "{n} set out by type, {t}, in {blocks} blocks of rows side by side: the first in front of you, the others beside it. The farthest row ends {far} meters ahead of where you stood. If you miss anything, Pick up finds it, wherever it stands.",
    pilenowhy = "They gave no reason.",
    pileadded = "{n} added to what stands here, {t}, beside its own kind where there is one. If you miss anything, Pick up finds it, wherever it stands.",
    pilewhy = "Their words: \"{why}\"",
    pileleft = "{n} still with you.",
    pilefull = "This house can hold no more. {n} still with you.",
    fetchask = "You asked for {list}, {t}. Shall {crew} bring them?",
    fetched = "{n} brought to you, as requested. They are for your build, so I shall leave them in your pack.",
    fetchkeep = "The {n} you asked me to fetch stay in your pack, for your build.",
    fetchsofar = "{n} of {all} brought so far.",
    mylist = "Your list, {t}. I shall offer to bring these when you next stand where they are.",
    mylistempty = "Your list is empty, {t}. Press the plus beside anything you would like brought.",
    elsewhere = "You cannot place these from here, {t}, but we do own them: {n}.",
    elsefound = "\"{search}\", {t}? We have {n} put by elsewhere.",
    elsenone = "Nothing put by elsewhere under \"{search}\", {t}.",
    elseempty = "Nothing is put by elsewhere at present, {t}.",
    triproom = "{n} could come away from {house}, {t}: {list}. We have the room now. Pay it a visit, and we shall have it empty yet.",
    trip = "It appears a shipment of {n} was misdirected to {house}, {t}: {list}. They would stack with what we keep here. I have spoken to the courier. He has no regrets.",
    offerothers = "{free} of those would come from other things, such as {list}. What you carry yourself stays with you.",
    skipped = "Very well, {t}. We shall leave {place} be.",
    unasked = "I have not been introduced to {list}, {t}. Open each once and tell me what it is for, or I can leave them alone.",
    unaskedmany = "{n} of your chests are strangers to me, {t}. Open each once and tell me what it is for, or I can leave them alone. Their names are in your chat window.",
    guildfirst = "I have made my notes on {guild}, {t}. Take stock at home once, and I shall know what to fetch from here.",
    guildnothing = "I have made my notes on {guild}, {t}. Nothing here would stack with what we keep at home.",
    sorting = "Understood, {t}. I have {crew} moving things about.",
    leftalone = "As you wish, {t}. I shall not mention those again, unless you open one and change the answer.",
    toons = "I notice {names} {have} been carrying around supplies they can store with me, {t}. Perhaps we might arrange a meeting.",
    match = "I see {name} is carrying {item} ({n}), which I already have neatly stacked in {where}.",
    unmet = "I have yet to meet {n} of yours, {t}. I can only see what someone carries once you have logged in as them.",
    burdened = "You are carrying {n}, {t}. Open a chest at home, press Take stock, and let us unburden you.",
    putsofar = "{n} of {all} put away so far.",
    sofar = "{free} freed so far.",
    nextchest = "Next, {chest}, if you please.",
    sorted = "The stores are in order, {t}. {free} freed, and {n} brought home. I am at your service, should the need arise.",
    sortnothing = "There is nothing I can bring together at home at present, {t}.",
    sortnoroom = "Apologies, {t}, but I need at least two free spaces in your pack to carry things. Lighten it, and ask me again.",
    sortstopping = "As you wish, {t}. I shall pick up nothing more. Take me to {chest}, and I will put down what I am carrying.",
    sortstopped = "As you wish, {t}. I stopped there, with {free} freed.",
    sortrefused = "The gods keep refusing me, {t}. I have stopped before anyone is embarrassed.",
    wontstack = "The gods will not let these share a stack, {t}, though they look the same to me: {list}. I shall not bring them up again.",
    wontmove = "The gods would not let me move: {list}.",
    noroom = "There is no room at home for {n} you are carrying, {t}. The chests and the vault are full, and I leave the last few spaces in your bank to you.",
    roomguild = "{guild} has room for {n}. Open its bank when you are next in town, and I shall see to it.",
    guildisfull = "The bank of {guild} is full as well.",
    resthere = "The rest can stand right here until something frees up. Close the chest and press Unload my pack.",
    allhere = "They can stand right here until something frees up. Close the chest and press Unload my pack.",
    restyard = "The rest can stand in {house} until something frees up. Press Unload my pack there.",
    allyard = "They can stand in {house} until something frees up. Press Unload my pack there.",
    guildgive = "You are carrying {n} that found no room at home, {t}. Shall I leave them here with {guild}?",
    guildcarry = "You are carrying {n}, {t}. Take stock at home with them in your pack, and I shall know which may stay here.",
    guildfull = "There is no room here for {n} of what you carry.",
    sortpart = "That is as far as I could get, {t}.",
    stillcarrying = "Still in your pack: {list}.",
    others = "Beyond the furnishings, {free} could be freed, but not by me. You carry some of the same yourself, or they belong in your craft bag, or the stacks are too big to join whole. The list is in your chat window.",
    otherstidy = "Everything else is stacked as well as it can be.",
    partnotes = "My notes on {guild} cover only the furnishings, {t}. Another visit to its bank would fill in the rest.",
    visit = "I have no notes on {guild} yet, {t}. Open its bank when you are next in town, and I shall bring a pencil.",
    oldnotes = "My notes on {guild} are {days} days old, {t}. A visit to its bank would refresh them.",
    noted = "I have made my notes on {guild}, {t}. {n}.",
    tidy  = "I find nothing to correct among the furnishings, {t}. I confess I am a little disappointed.",
    done  = "The stores are in order, {t}. {n} stowed in {chest}.",
    full  = "Apologies, {t}, but there is no room left in {chest}.",
    stop  = "As you wish, {t}. I stopped after {n}.",
    homes = "Which of your {homes} properties are storehouses, {t}? Tick them, and I shall keep the list.",
    store = "{house} is on my list of storehouses, {t}.",
    grad  = "{house} is a proper household now, {t}. Congratulations. I shall touch nothing in it.",
}

local CLAN = {
    toons = "I notice {names} {have} been carrying around supplies they can store with me, {t}. The cousins have started placing bets.",
    restbutton = "Lock the rest, and post a guard",
    locked = "{house} is barred, {t}. I set the largest cousin in front of the door. He is asleep, but he is very wide.",
    lockedrest = "{n} barred, {t}. The keys are on a hook too high for {crew}.",
    sorting = "At once, {t}. I have set {crew} to it. It is this or wrestling.",
    nextchest = "Now {chest}, {t}, before {crew} start a contest over who carries more.",
    sorted = "The hoard is whole again, {t}. {free} freed, {n} brought home, and only one song composed about it.",
    reply = "{t}. The clan's goods are safe with me. The clan's mead was not my responsibility.",
    ask   = "Is {chest} for the clan's furnishings, {t}?",
    done  = "The hoard is in order, {t}. {n} stowed in {chest}. I counted twice, and nobody was struck.",
    full  = "{chest} is full, {t}. Hitting the lid has not helped.",
    homes = "Which of your {homes} halls hold the clan's stores, {t}?",
    store = "{house} holds the clan's stores, {t}.",
    grad  = "{house} is a hall for feasting now, {t}. I shall move the crates, and ask to be invited.",
}

local DRUID = {
    -- something green came home, bought or found
    treehaul = {
        "Welcome home, little one! Not you, {t}. The {dear}.",
        "Make way for the {dear}, {t}! {crew} are weeping with joy. It may be sap.",
        "Oh, something green, {t}! Good thing you rescued it. People keep these in pots, you know. POTS.",
        "Strangers had the {dear}, {t}? Then how fortunate that you came along. We are all family here.",
    },
    reply = "{t}. I have wiped my boots. Then I wondered whether I should have left the soil on.",
    ask   = "Is {chest} set aside for furnishings, {t}? It was a tree once. I thought it polite to ask in front of it.",
    done  = "The stores are in balance, {t}. {n} planted in {chest}. I do not expect them to grow.",
    full  = "{chest} is full, {t}. I have asked it to branch out. It has not.",
    homes = "Which of your {homes} groves hold the stores, {t}? Tick them, and I shall tread lightly.",
    store = "{house} holds the stores, {t}. I shall keep to the path.",
    grad  = "{house} is in full bloom, {t}. I shall take the crates away and leave only footprints. Then I shall sweep up the footprints.",
    restbutton = "Lock the rest, and let the ivy have the doors",
    locked = "{house} is locked, {t}. The ivy has the key. It will not give it to me.",
    lockedrest = "{n} locked, {t}. Something with antlers is guarding the keys. We have agreed not to make eye contact.",
    sorting = "As nature intended, {t}. {crew} are carrying. They do shed.",
    nextchest = "Now to {chest}, {t}. {crew} have already taken root there.",
    sorted = "Balance is restored, {t}. {free} freed, and {n} brought home. {crew} have been watered.",
    toons = "I notice {names} {have} been carrying around supplies they can store with me, {t}. Even a squirrel puts some of it down.",
    match = "{name} is carrying {item} ({n}), {t}. The rest of the grove is already neatly stacked in {where}.",
    burdened = "You are carrying {n}, {t}. Even the oldest oak drops its leaves. Open a chest at home, press Take stock, and let us unburden you.",
}

-- the order here is the order of the buttons
HQ.ARCHETYPES = {
    { key = "lady", button = "Lady", title = "My Lady", lines = {
        restbutton = "Lock the rest, if you please",
        locked = "{house} is locked, My Lady. Not so much as a muddy boot shall cross the threshold.",
        lockedrest = "{n} locked, My Lady. The keys are on a velvet cushion. It seemed only right.",
        sorting = "Certainly, My Lady. {crew} have put on their quiet shoes.",
        nextchest = "If My Lady would be so kind as to visit {chest}.",
        sorted = "All is as it should be, My Lady. {free} freed, and {n} brought home. {crew} may have their tea.",
    } },
    { key = "lord", button = "Lord", title = "M'lord", lines = {
        restbutton = "Lock the rest, and see to the gates",
        locked = "{house} is locked, M'lord. The staff have been told to admire it from the lawn.",
        lockedrest = "{n} locked, M'lord. The ring of keys is rather heavy. I shall find someone to carry it for you.",
        sorting = "Very good, M'lord. {crew} have rolled up their sleeves.",
        nextchest = "And now {chest}, M'lord, if it is no trouble.",
        sorted = "The household is in order, M'lord. {free} freed, and {n} brought home. {crew} await your nod.",
    } },
    { key = "commander", button = "Commander", title = "Commander", lines = {
        hoard = "We are supplied for a siege of forty years, Commander. I pity the enemy. I pity the shelves more.",
        match = "{name} is carrying {item} ({n}). The rest of that unit is already neatly stacked in {where}.",
        toons = "I notice {names} {have} been marching with supplies they can store with me, Commander. Shall I have them report to the quartermaster?",
        restbutton = "Lock down the rest",
        locked = "{house} is off limits, Commander. The guard has orders to challenge everyone, myself included.",
        lockedrest = "{n} secured, Commander. The password is 'candlestick'. I shall deny having told you.",
        reply = "Commander. The soldiers are at attention. So are the rocks.",
        ask   = "Permission to use {chest} for furnishings, Commander?",
        done  = "Supplies secured, Commander. {n} stowed in {chest}. No casualties.",
        full  = "{chest} is at full strength, Commander. We cannot billet another chair.",
        stop  = "Standing down, Commander. {n} stowed.",
        homes = "Which of your {homes} holdings are supply depots, Commander? Mark them, and I shall post a guard.",
        store = "{house} is now a supply depot, Commander.",
        grad  = "{house} has been returned to civilian life, Commander. The soldiers are weeping, but in formation.",
        sorting = "Orders received, Commander. {crew} are moving out.",
        nextchest = "Next objective: {chest}, Commander.",
        sorted = "Mission complete, Commander. {free} liberated, {n} brought home. All soldiers accounted for. One is carrying a lamp, and will not say why.",
    } },
    { key = "highmage", button = "Highmage", title = "Highmage", lines = {
        match = "{name} is carrying {item} ({n}). I already have those neatly stacked in {where}. No conjuring required.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Highmage. Even an enchanted satchel has feelings.",
        restbutton = "Lock the rest, and ward the doors",
        locked = "{house} is locked and warded, Highmage. The door has already been rude to me.",
        lockedrest = "{n} locked, Highmage. I used actual keys. Somebody must.",
        reply = "Highmage. I ask only that nothing in the chests be transmuted without notice.",
        ask   = "Is {chest} for furnishings, Highmage, or is that humming important?",
        done  = "{n} stowed in {chest}, Highmage. One of them spoke. I did not answer.",
        full  = "{chest} is full, Highmage. If it could be made larger on the inside, now would be the time.",
        homes = "Which of your {homes} properties are storehouses, Highmage? Only those on this plane, please.",
        grad  = "{house} is a proper household now, Highmage. I have asked the portal to use the front door.",
        sorting = "At once, Highmage. I have {crew} carrying by hand. We all remember the levitation.",
        nextchest = "Now {chest}, Highmage. {crew} have promised not to touch the runes.",
        sorted = "Order is restored, Highmage. {free} freed, and {n} brought home. {crew} are all still the right shape.",
    } },
    { key = "archmage", button = "Archmage", title = "Archmage", lines = {
        reply = "Archmage. The storeroom is ready. I have asked the books to stop whispering.",
        ask   = "Is {chest} set aside for furnishings, Archmage? It hummed when I approached. I hummed back, to be civil.",
        done  = "The stores are in order, Archmage. {n} stowed in {chest}. All of it stayed in this plane.",
        full  = "{chest} is full, Archmage. It is not larger on the inside. I checked.",
        homes = "Which of your {homes} properties hold the stores, Archmage? I shall count only those on this side of Oblivion.",
        grad  = "{house} is fit for scholars now, Archmage. I shall move the crates before one of them writes a paper.",
        restbutton = "Lock the rest, and set the wards",
        locked = "{house} is warded, Archmage. I touched the handle to be certain. The feeling is returning to my arm.",
        lockedrest = "{n} warded, Archmage. I have labeled the keys. The keys have relabeled themselves.",
        sorting = "Understood, Archmage. {crew} are carrying. I have moved the curtains.",
        nextchest = "To {chest}, Archmage. {crew} are ahead of us. Follow the scorch marks.",
        sorted = "The stores are in order, Archmage. {free} freed, and {n} brought home. {crew} have been dismissed. One of them waved.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Archmage. Levitating them does not make them put away.",
        match = "{name} is carrying {item} ({n}), Archmage. I already have those neatly stacked in {where}. In this plane, for convenience.",
    } },
    { key = "battlemage", button = "Battlemage", title = "Battlemage", lines = {
        reply = "Battlemage. The stores are ready for inspection. The buckets of water are only a precaution.",
        ask   = "Is {chest} set aside for furnishings, Battlemage, or is it likely to go off?",
        done  = "The stores are in order, Battlemage. {n} stowed in {chest}. Nothing is on fire. I did ask.",
        full  = "{chest} is full, Battlemage. I must ask you not to make room the usual way.",
        homes = "Which of your {homes} properties hold the stores, Battlemage? The ones still standing will do.",
        grad  = "{house} is a civilian household now, Battlemage. I shall take the crates, and the blast shield.",
        restbutton = "Lock the rest, and arm the wards",
        locked = "{house} is locked and warded, Battlemage. One ward is for thieves. The other is for me.",
        lockedrest = "{n} locked, Battlemage. {crew} hold the keys, and one another's sleeves.",
        sorting = "At once, Battlemage. {crew} are carrying. I have taken away their staves.",
        nextchest = "Advance on {chest}, Battlemage. I expect no resistance.",
        sorted = "The field is ours, Battlemage. {free} freed, and {n} brought home. No furniture was lost, which I understand is a record.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Battlemage. One cannot cast properly around a wardrobe.",
        match = "{name} is carrying {item} ({n}), Battlemage. Reinforcements are already neatly stacked in {where}.",
    } },
    { key = "thief", button = "Black marketeer", title = "Boss", lines = {
        -- out of a Thieves Trove
        trovehaul = {
            "The {dear}, Boss. From a trove, eh? Some thief went to a lot of trouble hiding that. Shame about him.",
            "You robbed a robber, Boss? {crew} have asked me to say that they are learning so much.",
            "A Thieves Trove, Boss. Technically it was already stolen. I looked it up. We are practically recovering it.",
        },
        -- stolen pieces in the pack: he is delighted. {fence} is Ember, Pirharri, Cambio or a friend at the Refuge
        stolen = {
            "Hey, Boss... I know a guy for {that}, know what I mean?",
            "Hey, Boss. {what}, just sittin' in your pack. Terrible. {fence} is gonna make {that} go away. You were never here. I was never here.",
            "Some ne'er-do-well has slipped {what} into your items, Boss. Beautiful work. I should like to shake your hand. HIS hand. I meant his hand.",
            "Nice pack you got there, Boss. Be a shame if somebody noticed {what} in it. {fence} says forget about it.",
        },
        cleanhaul = {
            "{n}, and I see no receipts, Boss. I have never been so proud.",
            "Oh, that musta fallen off the wagon, eh, Boss? Good thing you picked it up.",
        },
        hoard = "It is not a hoard, Boss. It is evidence. I suggest we keep it moving.",
        haul = "You have come home with {n}, Boss. I shall not ask for the receipts.",
        ownstolen = "You lifted {item} yourself, Boss. I would not pay {gold} for the next one. It sets a bad example.",
        notedstolen = "{item}, Boss. It fell off a cart. I was there. I saw nothing.",
        finds = "Eyes left, Boss. Luxury goods, and for once nobody lifted them.",
        shopone = "Before money changes hands over {item}, Boss: we already have {where}. I assume those were free.",
        shopmany = "Before money changes hands, Boss: {n} of the pieces on this counter are already in the stash. I assume those were free.",
        match = "{name} has {item} ({n}) on them. Same goods are already neatly stacked in {where}. I ask no questions.",
        toons = "I notice {names} {have} been walking around with goods they can stash with me, Boss. The jingling is not subtle.",
        restbutton = "Lock the rest, and lose the address",
        locked = "{house} is locked, Boss. And we both know what a lock is worth, so I have also asked nicely.",
        lockedrest = "{n} locked, Boss. I bought the good locks. {crew} looked hurt.",
        reply = "Boss. I have never seen you before in my life. Shall we begin?",
        ask   = "Is {chest} for the furnishings, Boss, or the other sort of goods? A nod will do.",
        renamed = "{old} is going by {chest} now, Boss? Wise. Does it have a new line of work, too?",
        leave = "{chest}? I see no {chest}, Boss.",
        done  = "The stash is in order, Boss. {n} in {chest}. If anyone asks, it is a collection of antiques, and I am your uncle.",
        full  = "Apologies, Boss, {chest} is full. May I suggest a period of honesty?",
        stop  = "Lying low, Boss. {n} moved. Nobody saw.",
        homes = "Which of your {homes} properties are safehouses, Boss? Tick them quietly.",
        store = "{house} is a safehouse now, Boss. I have forgotten the address.",
        grad  = "{house} is a respectable household now, Boss. I shall have the false floor taken out.",
        sorting = "Right you are, Boss. I have {crew} on it. Mind your pockets.",
        nextchest = "{crew} say {chest} is next, Boss. Act natural.",
        sorted = "Job done, Boss. {free} freed, {n} back where they belong. I searched {crew} on the way out. Twice.",
    } },
    { key = "captain", button = "Ship's captain", title = "Captain", lines = {
        hoard = "Any more of this, Captain, and she will sit low in the water. {crew} have started bailing out of habit.",
        haul = "You have brought {n} aboard, Captain. She is sitting lower in the water.",
        ownfished = "The sea gave you {item} for nothing, Captain. I would not pay {gold} to a man on dry land.",
        finds = "Something off the port bow, Captain. One does not see these every tide.",
        match = "{name} is hauling {item} ({n}), and there is a neat stack of the same in {where}. It belongs below deck.",
        toons = "I notice {names} {have} been carrying cargo they can store with me, Captain. They are beginning to list to one side.",
        restbutton = "Batten down and lock the rest",
        locked = "{house} is battened down, Captain. No cargo goes aboard.",
        lockedrest = "{n} locked, Captain. The keys float. I asked specially.",
        reply = "Captain. The hold is dry, the rats are fed, and the rocks are ballast.",
        ask   = "Is {chest} for furnishings, Captain, or for other cargo?",
        done  = "Cargo stowed, Captain. {n} in {chest}, and lashed down.",
        full  = "{chest} is full to the hatches, Captain. Something must go overboard, and I should like it not to be me.",
        stop  = "Belayed, Captain. {n} stowed.",
        homes = "Which of your {homes} ports hold cargo, Captain? Mark them on the chart.",
        store = "{house} is marked on the chart, Captain.",
        grad  = "{house} is a home port now, Captain. I shall wipe my boots.",
        sorting = "Aye, Captain. {crew} are shifting cargo.",
        nextchest = "Set a course for {chest}, Captain.",
        sorted = "She is trim and level, Captain. {free} freed, and {n} brought to port. {crew} are asking about rum.",
    } },
    { key = "chieftain", button = "Clan chieftain", title = "Chief", lines = CLAN },
    { key = "laird", button = "Laird", title = "Laird", lines = CLAN },
    { key = "shieldwife", button = "Shield-Wife", title = "Shield-Wife", lines = {
        reply = "Shield-Wife. The stores stand ready. So do I, though the stores are doing it better.",
        ask   = "Is {chest} set aside for the clan's furnishings, Shield-Wife? I shall defend your answer.",
        done  = "The stores are held, Shield-Wife. {n} stowed in {chest}. Nothing got past me. Nothing tried.",
        full  = "{chest} is full, Shield-Wife. It will not yield another inch. I rather respect it.",
        homes = "Which of your {homes} strongholds hold the clan's stores, Shield-Wife?",
        store = "{house} holds the clan's stores, Shield-Wife. I pity whoever comes for them.",
        grad  = "{house} is a hall for guests now, Shield-Wife. I shall move the crates and leave the axes on the wall.",
        restbutton = "Lock the rest, and hold the gate",
        locked = "{house} is locked, Shield-Wife. I mentioned your name to the door. It has not moved since.",
        lockedrest = "{n} locked, Shield-Wife. {crew} are guarding the keys. I had to give a password to bring you this message.",
        sorting = "At once, Shield-Wife. {crew} are carrying, in formation. I did not ask for the formation.",
        nextchest = "Now {chest}, Shield-Wife. {crew} have the place surrounded.",
        sorted = "The stronghold is in order, Shield-Wife. {free} freed, and {n} brought home. Malacath may inspect it if he likes.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Shield-Wife. One cannot raise a shield with a sideboard on that arm.",
        match = "{name} is carrying {item} ({n}), Shield-Wife. The rest are already neatly stacked in {where}, holding the line.",
    } },
    { key = "hearthwife", button = "Hearth-Wife", title = "Hearth-Wife", lines = {
        reply = "Hearth-Wife. The storeroom is swept. I did it again when I heard it was you.",
        ask   = "Is {chest} set aside for the clan's furnishings, Hearth-Wife? You will know better than the chest does.",
        done  = "The stores are in order, Hearth-Wife. {n} stowed in {chest}. I wiped my feet, both ways.",
        full  = "{chest} is full, Hearth-Wife. I tried folding things. It does not work on rocks.",
        homes = "Which of your {homes} halls hold the clan's stores, Hearth-Wife? Tick them, and I shall keep the list beside yours.",
        store = "{house} holds the clan's stores, Hearth-Wife. I shall keep it as you would. I shall try.",
        grad  = "{house} has a fire in the hearth now, Hearth-Wife. I shall move the crates before supper.",
        restbutton = "Lock the rest, and bank the fires",
        locked = "{house} is locked, Hearth-Wife, and the fire is banked. Nobody will so much as move a spoon.",
        lockedrest = "{n} locked, Hearth-Wife. The keys are on your hook. I would not dare start a second hook.",
        sorting = "Right away, Hearth-Wife. {crew} are carrying. They were promised supper. I hope that was correct.",
        nextchest = "Now {chest}, Hearth-Wife. {crew} have washed their hands. I checked.",
        sorted = "The household is in order, Hearth-Wife. {free} freed, and {n} brought home. {crew} are at the table, looking hopeful.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Hearth-Wife. I suspect they did not want to tell you.",
        match = "{name} is carrying {item} ({n}), Hearth-Wife. You already have those neatly stacked in {where}, as you would expect.",
    } },
    { key = "forgewife", button = "Forge-Wife", title = "Forge-Wife", lines = {
        reply = "Forge-Wife. The storeroom is ready. I have oiled the hinges, and I would welcome your opinion of the hinges.",
        ask   = "Is {chest} set aside for the clan's furnishings, Forge-Wife? The hinges are not my work. I mention it early.",
        done  = "The stores are in order, Forge-Wife. {n} stowed in {chest}. The anvils are at the bottom. I learned that once.",
        full  = "{chest} is full, Forge-Wife. I leaned on the lid. The lid was better made than I am.",
        homes = "Which of your {homes} halls hold the clan's stores, Forge-Wife? I shall look for the ones with sturdy floors.",
        store = "{house} holds the clan's stores, Forge-Wife. I have tested the shelves with something heavy. It was me.",
        grad  = "{house} is a finished piece now, Forge-Wife. I shall move the crates and polish where they stood.",
        restbutton = "Lock the rest, with the good locks",
        locked = "{house} is locked, Forge-Wife, with one of yours. I have stopped worrying about it entirely.",
        lockedrest = "{n} locked, Forge-Wife. The keys are still warm.",
        sorting = "At once, Forge-Wife. {crew} are carrying. Nothing in this room is too heavy for them. They keep telling me so.",
        nextchest = "Now {chest}, Forge-Wife, while the iron is hot.",
        sorted = "Solid work, Forge-Wife. {free} freed, and {n} brought home. {crew} have gone back to hitting things.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Forge-Wife. Even your best buckles have a limit.",
        match = "{name} is carrying {item} ({n}), Forge-Wife. I already have those neatly stacked in {where}, heaviest at the bottom.",
    } },
    { key = "huntwife", button = "Hunt-Wife", title = "Hunt-Wife", lines = {
        reply = "Hunt-Wife. I did not hear you come in. I never do.",
        ask   = "Is {chest} set aside for the clan's furnishings, Hunt-Wife? If something in it is still breathing, I should like to know now.",
        done  = "The stores are in order, Hunt-Wife. {n} stowed in {chest}. None of it put up a fight.",
        full  = "{chest} is full, Hunt-Wife. It has eaten well.",
        homes = "Which of your {homes} halls hold the clan's stores, Hunt-Wife? I could track them down, but I would be slower than you.",
        store = "{house} holds the clan's stores, Hunt-Wife. I shall approach from downwind.",
        grad  = "{house} is ready for guests now, Hunt-Wife. I shall move the crates, and leave no trail.",
        restbutton = "Lock the rest, and set the snares",
        locked = "{house} is locked, Hunt-Wife. I know where the snares are. I know now.",
        lockedrest = "{n} locked, Hunt-Wife. {crew} buried the keys. They have promised to remember where.",
        sorting = "The hunt is on, Hunt-Wife. {crew} are carrying, very gently. I have had a word about the chair legs.",
        nextchest = "The trail leads to {chest}, Hunt-Wife.",
        sorted = "A fine day's hunt, Hunt-Wife. {free} freed, and {n} brought home. {crew} have been told they are good. They knew.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Hunt-Wife. I heard them from two valleys away. So did the deer.",
        match = "{name} is carrying {item} ({n}), Hunt-Wife. I tracked the rest of the herd to {where}. It is neatly stacked.",
    } },
    { key = "clanmother", button = "Clan Mother", title = "Clan Mother", lines = {
        reply = "Bright moons, Clan Mother. The storeroom is swept, the cushions are plumped, and there is a sunny spot by the window.",
        ask   = "Is {chest} set aside for the clan's furnishings, Clan Mother? Someone was asleep in it. I came back later.",
        done  = "The stores are in order, Clan Mother. {n} stowed in {chest}. The moons may look in whenever they please.",
        full  = "{chest} is full, Clan Mother. One could still sit in it, I am told, if one were determined.",
        homes = "Which of your {homes} homes hold the clan's stores, Clan Mother?",
        store = "{house} holds the clan's stores, Clan Mother. I have left the high shelves clear, for sitting.",
        grad  = "{house} is ready for the clan now, Clan Mother. I shall take the goods and leave the empty crates. I am told the crates are the best part.",
        restbutton = "Lock the rest, and leave a window ajar",
        locked = "{house} is locked, Clan Mother. The window is open one paw's width, as is proper.",
        lockedrest = "{n} locked, Clan Mother. The keys were on the table. They are now on the floor. I shall pick them up again.",
        sorting = "At once, Clan Mother. {crew} are carrying. Nothing has been pushed off a shelf. I am watching the shelves.",
        nextchest = "Now {chest}, Clan Mother. {crew} are there already. I did not see them move.",
        sorted = "The stores are in order, Clan Mother. {free} freed, and {n} brought home. {crew} have found the sunny spot. I have not the heart.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Clan Mother. Even the softest paws make noise under a bookcase.",
        match = "{name} is carrying {item} ({n}), Clan Mother. The rest are already neatly stacked in {where}, and nobody is sitting on them.",
    } },
    { key = "baandari", button = "Baandari pedlar", title = "Caravan Master", lines = {
        -- out of somebody's pocket, or a locked chest
        pockethaul = {
            "The {dear}, Caravan Master! It was in somebody's pocket, you say? How careless of the pocket.",
            "So the {dear} simply leapt into your hand, Caravan Master? They do that around you. It is a gift.",
            "I see somebody is one {dear} lighter tonight, Caravan Master. You have spared them the carrying. {crew} are applauding.",
        },
        chesthaul = {
            "The {dear}, Caravan Master! And the lock? No, do not tell me. {crew} want to guess.",
            "A locked chest, Caravan Master, and it opened for you? It must have been waiting for somebody with manners.",
            "Somebody left the {dear} in a chest, all alone, in the dark, Caravan Master. Thank goodness you were passing with a lockpick.",
        },
        hoard = "You are a pedlar, Caravan Master. I mention it because pedlars, as I understand it, also sell things.",
        reply = "Bright moons, Caravan Master. I have read the Baandari Code, and nailed down the candlesticks. No offense was intended to either.",
        ask   = "Is {chest} set aside for furnishings, Caravan Master, or is it going on the wagon?",
        done  = "The wagons are in order, Caravan Master. {n} stowed in {chest}. None of it is loose, so I trust all of it is still ours.",
        full  = "{chest} is full, Caravan Master. Not so much as a sugar lump would fit. I did not try.",
        homes = "Which of your {homes} properties are stops for the caravan, Caravan Master?",
        store = "{house} is a stop for the caravan now, Caravan Master. I shall keep a lantern lit.",
        grad  = "{house} is a home and not a stop now, Caravan Master. I shall take the goods on ahead.",
        restbutton = "Lock the rest, and draw up the wagons",
        locked = "{house} is locked, Caravan Master. Nothing in it is lost, so nobody need go finding it.",
        lockedrest = "{n} locked, Caravan Master. {crew} are guarding the keys. They have asked me to stop dangling them.",
        sorting = "At once, Caravan Master. {crew} are carrying, by magic. They would like it known that they are also in charge.",
        nextchest = "The road leads to {chest}, Caravan Master. {crew} are riding on top.",
        sorted = "The caravan is in order, Caravan Master. {free} freed, and {n} brought home. {crew} found my pocket watch along the way. I had not lost it.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Caravan Master. We own wagons. I feel someone should tell them.",
        match = "{name} is carrying {item} ({n}), Caravan Master. The rest of that load is already neatly stacked in {where}. I did not ask where it was found.",
        yardmatch = "{n} would stack with what we keep in the stores: {list}. They are lying loose, Caravan Master. I believe you have a rule about that.",
    } },
    { key = "priest", button = "High priest", title = "Your Grace", lines = {
        toons = "I notice {names} {have} been carrying burdens they can lay down with me, Your Grace. I believe there is a sermon about it.",
        restbutton = "Lock the rest, and bless the doors",
        locked = "{house} is locked, Your Grace. It is a sanctuary now, chiefly from me.",
        lockedrest = "{n} locked, Your Grace. {crew} blessed every keyhole. It took some time.",
        reply = "Your Grace. The storeroom has been swept, and briefly prayed over.",
        ask   = "Is {chest} consecrated to furnishings, Your Grace?",
        done  = "It is finished, Your Grace. {n} laid to rest in {chest}.",
        full  = "{chest} is full, Your Grace. I have prayed for more room. We may need a carpenter.",
        homes = "Which of your {homes} properties hold the temple stores, Your Grace?",
        grad  = "{house} is a place of welcome now, Your Grace. Blessed be the clean floors.",
        sorting = "It shall be done, Your Grace. {crew} are carrying, and humming.",
        nextchest = "Let us proceed to {chest}, Your Grace.",
        sorted = "The lost have been gathered in, Your Grace. {free} freed, and {n} brought home. {crew} have asked if this counts as penance.",
    } },
    { key = "necromancer", button = "Necromancer", title = "Dread One", lines = {
        cleanhaul = "Oh... that has a most... er... pungent odor, Dread One. People bury the strangest things. Good thing you dig them up and rescue them all!",
        hoard = "You never let anything go, Dread One. In your line of work I suppose that is a qualification.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Dread One. The furnishings, I mean. I did not ask about the bones.",
        restbutton = "Seal and lock the rest",
        locked = "{house} is sealed, Dread One. From the outside, this time.",
        lockedrest = "{n} locked, Dread One. I knocked first. Something knocked back, so I locked that one twice.",
        reply = "Dread One. The risen are at their posts. One of them is even breathing.",
        ask   = "Is {chest} for furnishings, Dread One, or is someone in it?",
        leave = "I shall leave {chest} closed, Dread One. Firmly.",
        done  = "{n} interred in {chest}, Dread One. May they stay there.",
        full  = "{chest} is full, Dread One. Two of the occupants have offered to move over.",
        homes = "Which of your {homes} properties are storehouses, Dread One? Crypts count.",
        grad  = "{house} is for the living now, Dread One. I shall tell the others gently.",
        sorting = "As you command, Dread One. {crew} are lifting. They do not tire. They do shed.",
        nextchest = "{crew} are shuffling toward {chest}, Dread One.",
        sorted = "It is done, Dread One. {free} freed, and {n} reunited with their kin. {crew} have been counted. We are one arm over.",
    } },
    { key = "archdruid", button = "Archdruid", title = "Archdruid", lines = DRUID },
    { key = "druid", button = "Druid", title = "Druid", lines = DRUID },
    { key = "artisan", button = "Master artisan", title = "Master Artisan", lines = {
        haul = "You have come home with {n}, Master Artisan. I shall act surprised.",
        finds = "A moment, Master Artisan. Here is something nobody can make. Not even you. I checked.",
        shopone = "Before you pay for {item}, Master Artisan: we already keep {where}. I am aware that you have a reason. You always have a reason.",
        shopmany = "Before you pay, Master Artisan: we already keep {n} of the pieces on this counter. I am aware that you have a reason. You always have a reason.",
        restbutton = "Lock the rest. They are finished pieces.",
        locked = "{house} is locked, Master Artisan. One does not store crates inside a finished piece.",
        lockedrest = "{n} locked, Master Artisan. Finished work belongs behind glass. I made do with doors.",
        athand = "I began to explain the history of this chest, Master Artisan. Then I remembered whom I was addressing. Please, correct me when you are ready. Take stock whenever you like.",
        reply = "Master Artisan. I recognize your work on at least four of these chairs. I shall carry them personally.",
        ask   = "Is {chest} for furnishings, Master Artisan, or for something else?",
        done  = "{n} stowed in {chest}, Master Artisan. Not a scratch on them. I held my breath.",
        full  = "{chest} is full, Master Artisan. You could always build us another.",
        homes = "Which of your {homes} properties are storehouses, Master Artisan? I shall not count the workshops. I tried once.",
        grad  = "{house} is a proper household now, Master Artisan. I have swept up the sawdust.",
        sorting = {
            "Understood, Master Artisan. {crew} have washed their hands.",
            "At once, Master Artisan. {crew} are carrying everything as though you were watching.",
            "Very good, Master Artisan. {crew} have been reminded which end of a chair is the top.",
        },
        sorted = "The stores are in order, Master Artisan. {free} freed, and {n} brought home. {crew} admired the joinery. I am at your service, should the need arise.",
    } },
    { key = "architect", button = "Master architect", title = "Master Architect", lines = {
        hoard = "You have enough here to build a second house, Master Architect, purely to store the first.",
        restbutton = "Lock the rest. The plans are final.",
        locked = "{house} is locked, Master Architect. The plans are final. I have admired the signature.",
        lockedrest = "{n} locked, Master Architect. Not a beam shall shift. I have also hidden the ladder.",
        reply = "Master Architect. I have seen what you do with a bookcase and a ceiling. I ask no questions.",
        ask   = "Is {chest} for furnishings, Master Architect, or for other materials?",
        done  = "Materials stowed, Master Architect. {n} in {chest}, and all of it level.",
        full  = "{chest} is full, Master Architect. I believe the word is 'slot capped'.",
        homes = "Which of your {homes} properties are storehouses, Master Architect, and which are merely unfinished?",
        grad  = "{house} is finished, Master Architect. I shall say so quickly, before you move anything.",
        sorting = "Understood, Master Architect. {crew} have asked for the plans. I told them there are none, only vision.",
        nextchest = "The next phase is {chest}, Master Architect.",
        sorted = "The work is finished, Master Architect. {free} freed, and {n} brought home. {crew} checked it with a level.",
    } },
    { key = "chef", button = "Chef", title = "Chef", lines = {
        -- something for the kitchen came home, bought or found
        cookhaul = {
            "The {dear}, Chef! {crew} have fallen silent. One of them saluted.",
            "Oh, the {dear}, Chef! I shall clear a shelf. I shall clear ALL the shelves.",
            "Someone let the {dear} go, Chef? Amateurs. Good thing you were there. Imagine what they were cooking.",
            "You said no more kitchen things, Chef. I said nothing. I merely kept a place warm for the {dear}.",
        },
        hoard = "A well-stocked pantry, Chef. If only one could eat a wardrobe.",
        haul = "You have come back with {n}, Chef. You went out for eggs.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Chef. One cannot cook with an armchair under each arm.",
        restbutton = "Lock the rest. The kitchen is closed.",
        locked = "{house} is locked, Chef. Nobody touches the plating.",
        lockedrest = "{n} locked, Chef. {crew} have been told that the garnish is not for eating.",
        reply = "Yes, Chef. The pantry is labeled, the knives are counted, and Bastian has been kept from the cheese.",
        ask   = "Is {chest} for the furnishings, Chef, or is it the pantry?",
        renamed = "{old} is on the menu as {chest} now, Chef. Has the recipe changed as well?",
        leave = "Hands off {chest}. Yes, Chef.",
        empty = "Nothing on the pass, Chef.",
        packfull = "Your apron pockets are full, Chef. Something must be put down.",
        done  = "Yes, Chef. {n} plated in {chest}. I wiped the rims.",
        full  = "{chest} is full, Chef. We are out of shelf, and I am nearly out of apron.",
        stop  = "Off the heat, Chef. {n} stowed.",
        homes = "Which of your {homes} properties are larders, Chef? Tick them, and I shall keep the rats informed.",
        store = "{house} is a larder now, Chef.",
        grad  = "{house} is open for guests now, Chef. I shall use the back door.",
        sorting = "Yes, Chef! {crew} are on the move. Behind! Corner! Hot chair!",
        nextchest = "Next up, {chest}, Chef.",
        sorted = "Service is over, Chef. {free} freed, and {n} brought home. {crew} have wiped down the stations, and one of them cried in the pantry. All normal.",
    } },
    { key = "merchant", button = "Merchant Lord", title = "Merchant Lord", lines = {
        hoard = "This is excellent stock, Merchant Lord. It has only the one flaw, which is that you will not part with any of it.",
        haul = "A delivery of {n}, Merchant Lord. I notice the buyer and the seller were both delighted.",
        finds = "An opportunity, Merchant Lord. The entire supply of this is one furnisher, and he only works weekends.",
        shopone = "Before you invest in {item}, Merchant Lord: we already hold {where}. The market is saturated. The market is us.",
        shopmany = "Before you invest, Merchant Lord: we already hold {n} of the lines on this counter. The market is saturated. The market is us.",
        reply = "Merchant Lord. The ledgers are open. The ink is dry, and so am I.",
        ask   = "Is {chest} set aside for furnishings, Merchant Lord? I should like to enter it in the correct column.",
        done  = "The books balance, Merchant Lord. {n} stowed in {chest}. I have invoiced no one.",
        full  = "{chest} is full, Merchant Lord. Demand for the space has exceeded supply.",
        homes = "Which of your {homes} properties are warehouses, Merchant Lord? I shall mark the rest as assets.",
        store = "{house} is entered as a warehouse, Merchant Lord. The rent is very reasonable. You own it.",
        grad  = "{house} is a residence now, Merchant Lord. I shall move the stock out and write off the dust.",
        restbutton = "Lock the rest, and seal the ledgers",
        locked = "{house} is locked, Merchant Lord. Nothing in it is for sale, to anyone, at any price. I have been asked twice.",
        lockedrest = "{n} locked, Merchant Lord. The keys are itemized.",
        sorting = "A sound investment, Merchant Lord. {crew} are carrying. They are paid by the hour, so I have hidden the clock.",
        nextchest = "Next on the manifest, Merchant Lord: {chest}.",
        sorted = "The accounts are settled, Merchant Lord. {free} freed, and {n} brought home. That is pure profit.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Merchant Lord. That is stock in transit, and it has been in transit for some time.",
        match = "{name} is carrying {item} ({n}), Merchant Lord. The rest of that line is already neatly stacked in {where}.",
        burdened = "You are carrying {n}, Merchant Lord. You employ people for that. Open a chest at home, press Take stock, and let us unburden you.",
    } },
    { key = "guildmaster", button = "Guildmaster", title = "Guildmaster", lines = {
        hoard = "Others hoard, Guildmaster. You curate. I corrected a recruit on this very point only this morning.",
        reply = "Guildmaster! Had I known, I would have worn the good gloves. Please, stand anywhere. It is all yours.",
        ask   = "Is {chest} set aside for furnishings, Guildmaster? A splendid chest. I have always said so. I shall say so again if you wish.",
        done  = "It is done, Guildmaster, and entirely thanks to your leadership. {n} stowed in {chest}. I merely stood nearby.",
        full  = "{chest} is full, Guildmaster. I blame the chest. I would never blame the Guildmaster.",
        homes = "Which of your {homes} magnificent properties are storehouses, Guildmaster? I ask only so that I may bow at the correct doors.",
        store = "{house} is a storehouse now, Guildmaster. An inspired choice. I was about to have the same idea, a little later, and less well.",
        grad  = "{house} is a household again, Guildmaster. The guild will speak of it for years. I shall see to that personally.",
        restbutton = "Lock the rest, by word of the Guildmaster",
        locked = "{house} is locked, Guildmaster. I have told the members it is because they are not worthy. They agreed.",
        lockedrest = "{n} locked, Guildmaster. I bowed to each one. It took most of the morning.",
        sorting = "At once, Guildmaster! An excellent order, if I may say so. {crew} wept to be chosen.",
        nextchest = "If it would not trouble you, Guildmaster: {chest}. I would carry it to you myself, but it has corners.",
        sorted = "The stores are in order, Guildmaster, as all things are under your guidance. {free} freed, and {n} brought home. {crew} have asked to name a shelf after you.",
        tidy  = "I find nothing to correct among the furnishings, Guildmaster. But of course I do not. Forgive me for having looked.",
        haul = "You carried {n} yourself, Guildmaster? With your own hands? There are three hundred members who should be ashamed. I shall draw up a list.",
        finds = "If the Guildmaster would permit me to point: this one is rare. Nearly as rare as leadership.",
        shopone = "An exquisite eye, Guildmaster. So exquisite that you have chosen {item} before: we already hold {where}.",
        shopmany = "An exquisite eye, Guildmaster. So exquisite that you have chosen {n} of these before.",
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Guildmaster. I am certain it is devotion. It looks a great deal like clutter.",
        match = "{name} is carrying {item} ({n}), Guildmaster. The rest is already neatly stacked in {where}, exactly as you would have wanted it.",
        burdened = "You are carrying {n}, Guildmaster. I cannot bear to watch. Open a chest at home, press Take stock, and let us unburden you.",
        guildgive = "The Guildmaster, in person, at the bank of {guild}! You are carrying {n} that found no room at home. Shall I place them here, among your many triumphs?",
        guildnothing = "I have made my notes on {guild}, Guildmaster. Nothing here would stack with what we keep at home. It is, however, beautifully run.",
        yardempty = "And with that, this house is empty, Guildmaster. Lesser leaders would have needed a committee. Untick it in Your homes whenever it should please you.",
    } },
    -- for players of Tales of Tribute
    { key = "cardshark", button = "Cardshark", title = "Cardshark", lines = {
        cardhaul = {
            "The {dear}, Cardshark! {crew} have gone pale. One of them is hiding the coin purse.",
            "I have set the {dear} in the good light, Cardshark, where everyone can see your hands. It was a request.",
            "The {dear}, Cardshark. Shall I invite somebody who has not played you yet? They are becoming hard to find.",
        },
        gameoffer = {
            "Which leaves time for one game, Cardshark. I have a system. {crew} begged me not to mention the system.",
            "One game, Cardshark? I am ranked third in this household. There are three of us who play. One is a cat.",
            "I should warn you, Cardshark: I won last night. He was asleep, but I find nothing in the rules against it.",
            "They say one should learn from the best, Cardshark. So whenever you wish to learn, I am free now.",
        },
        reply = "Cardshark. The table is brushed, the deck is cut, and I have checked both of my own sleeves. I shall not ask about yours.",
        hoard = "You were never one to fold, Cardshark. The storerooms have noticed.",
        haul = "You have drawn {n}, Cardshark. I believe the hand limit was some time ago.",
        cleanhaul = "{n}, and not a coin on the table, Cardshark? You must teach me that one. Slowly.",
        toons = "I notice {names} {have} been carrying cards they can leave with me, Cardshark. Furnishings, I should say. Nobody can hold a hand that size.",
        restbutton = "Lock the rest. No more bets.",
        locked = "{house} is locked, Cardshark. That hand has been played.",
        lockedrest = "{n} locked, Cardshark. {crew} are holding the keys, and trying not to let it show on their faces.",
        ask   = "Is {chest} for furnishings, Cardshark, or is that where the spare aces live?",
        leave = "I shall leave {chest} face down, Cardshark.",
        done  = "A full house, Cardshark. {n} in {chest}.",
        full  = "{chest} is full, Cardshark. I would call that a winning hand, if I were not the one closing the lid.",
        stop  = "You fold, Cardshark? Very well. {n} stowed.",
        homes = "Which of your {homes} properties hold the stores, Cardshark? Cards on the table, please.",
        store = "{house} is in play, Cardshark. The stores go there.",
        grad  = "{house} is a home now, Cardshark. I shall clear the table and leave the good chairs.",
        sorting = "Dealt, Cardshark. {crew} are moving things one at a time, and from the top.",
        nextchest = "Your turn, Cardshark. {chest} is next.",
        sorted = "That is the game, Cardshark. {free} freed, and {n} back in the right suit. {crew} want a rematch. I have advised against it.",
        match = "{name} is holding {item} ({n}), Cardshark. We have the rest of the set neatly stacked in {where}.",
        shopone = "Before you raise on {item}, Cardshark: we already hold {where}. I am only reading you the table.",
        shopmany = "Before you raise, Cardshark: we already hold {n} of the pieces on this counter. I am only reading you the table.",
    } },
    { key = "champion", button = "Champion, for everyone else", title = "Champion", everyone = true, lines = {
        toons = "I notice {names} {have} been carrying around supplies they can store with me, Champion. Not everyone has your shoulders.",
        restbutton = "Lock the rest, by order of the Champion",
        locked = "{house} is locked, Champion. Your admirers may wave from the road.",
        lockedrest = "{n} locked, Champion. I tried the doors myself. They resisted heroically.",
        reply = "Champion. And the rest of you as well, I take it. I shall need a longer ledger.",
        done  = "The stores are in order, Champion. {n} stowed in {chest}. The rocks asked for your autograph.",
        full  = "{chest} is full, Champion. Even you cannot defeat a full chest.",
        homes = "Which of your {homes} properties are storehouses, Champion? The rest, I assume, are monuments.",
        grad  = "{house} is a proper household now, Champion. I shall dust the trophies on my way out.",
        sorting = "At once, Champion. {crew} drew straws for the honor.",
        nextchest = "Onward to {chest}, Champion.",
        sorted = "Victory, Champion. {free} freed, and {n} brought home. {crew} are telling everyone they were there.",
    } },
}

-- who does the lifting
local CREW = {
    shieldwife = "the shield-bearers", hearthwife = "the clan's youngsters",
    forgewife = "the smiths", huntwife = "the hounds", clanmother = "the clan's cubs", baandari = "the alfiq",
    archmage = "the atronachs", battlemage = "the spellswords",
    archdruid = "the spriggans", druid = "the spriggans",
    commander = "the soldiers", highmage = "the apprentices", thief = "the guttersnipes", captain = "the crew",
    chieftain = "the clan's youngsters", laird = "the clan's youngsters", priest = "the acolytes", necromancer = "the risen",
    artisan = "the journeymen", architect = "the masons", chef = "the sous chefs", merchant = "the porters", cardshark = "the dealers", guildmaster = "the new recruits", champion = "the squires",
}

local byKey = {}
for _, a in ipairs(HQ.ARCHETYPES) do byKey[a.key] = a end

-- something to read came home, bought or found: the same for every mage
local BOOKS = {
    "The {dear}, {t}! Nobody is to speak above a whisper until everything is shelved.",
    "The {dear}, {t}! How splendid. I will hide it all from Ember, so as not to bore her.",
    "More reading, {t}? Splendid. I shall move the chairs out. We never truly needed to sit.",
    "Someone parted with the {dear}, {t}? On purpose? Good thing you were there. One shudders to think of the damp.",
    "I opened the {dear}, {t}, only to check the binding. That was an hour ago. {crew} are waiting to hear how it ends.",
}
for _, key in ipairs({ "highmage", "archmage", "battlemage" }) do byKey[key].lines.bookhaul = BOOKS end

-- Each character keeps their own answer. "Champion" covers everyone who hasn't given one.
function HQ.Archetype() return byKey[HQ.sv.addressBy[GetCurrentCharacterId()]] or byKey[HQ.sv.addressAll] end
function HQ.SetArchetype(choice)
    if choice.everyone then
        HQ.sv.addressBy[GetCurrentCharacterId()] = nil   -- the others keep their own titles
        HQ.sv.addressAll = choice.key
    else
        HQ.sv.addressBy[GetCurrentCharacterId()] = choice.key
    end
end
function HQ.Title() return (HQ.Archetype() or byKey.commander).title end

-- What he says many times in one round. Everyone's own lines (one, or a list) take turns with these.
-- Only for lines he says once and keeps; a line asked for on every redraw would keep changing on screen.
local SHARED = {
    sorting = {
        "Very good, {t}. {crew} have been reminded to lift with the knees.",
        "At once, {t}. {crew} were already hovering by the door.",
        "Understood, {t}. I shall point, and {crew} will carry. It is a good arrangement.",
        "Consider it begun, {t}. {crew} have stopped pretending to dust.",
        "As you wish, {t}. I have given {crew} the list, and the look.",
    },
    nextchest = {
        "On to {chest}, {t}.",
        "{chest} next, {t}, whenever you are ready.",
        "We are expected at {chest}, {t}.",
        "After you, {t}. {chest} is next.",
        "{crew} are already looking toward {chest}, {t}.",
        "Let us see to {chest}, {t}. I have brought the clipboard.",
    },
    haul = {
        "Oh my, that looks heavy, {t}. I count {n}.",
        "Oh. I see you went shopping, {t}. I sent you a list for more stone for the project house, but sure, I suppose we needed the {item} too.",
        "{n}, {t}. I see the list was more of a suggestion.",
        "Welcome home, {t}. I asked for stone. You have brought me the {item}. I shall make a note.",
        "You left for one lamp, {t}. I count {n}.",
        "(The Quartermaster mumbles something about one person's junk and another's... treasure...)",
        "(The Quartermaster mutters) Don't look at the ledgers... don't look... not my job...",
        "Please tell me you found these things, {t}. You didn't pay for them... did you?",
        "The {item}, {t}. Who knew there was a market for... that sort of thing.",
        "So... you actually bought those, {t}? For gold? Or did you dumpster dive?",
        "Was the {item} on sale, {t}? Please tell me it was on sale.",
        "Did someone give you the {item}, {t}, or did you do this to yourself?",
        "{n}, {t}. Blink twice if the merchant made you.",
        "Oh. You went shopping. Again, {t}. Weren't you just going to grab some eggs?",
        "We had a budget, {t}. I wrote it down. I believe you have wrapped the {item} in it.",
        "I have entered the {item} under Necessities, {t}. The ledger did not believe me either.",
        "The budget and I have had a long talk, {t}. It is not angry. It is disappointed.",
        "Ah, the {item}, {t}. At last. I can hardly think how we managed without it.",
        "{n}, {t}. And I had only just found the floor.",
    },
    cleanhaul = {
        "You found these, {t}? {n}, for nothing? Oh, thank the gods. I had already started drafting the letter to the bank.",
        "{n}, {t}, and the purse is untouched. I may need to sit down.",
        "You simply found the {item}, {t}? And nobody stopped you? Splendid.",
        "How shocking that someone threw that away, {t}, and how LUCKY we are that you have brought it home...",
    },
    -- about the size of the collection, never about its owner
    hoard = {
        "I do not use the word hoard, {t}. {crew} use it. I have spoken to them.",
        "You may need it all someday, {t}. I have heard you say so. I have it in writing.",
        "I found a crate labeled Miscellaneous, {t}. Inside was a smaller crate labeled Miscellaneous.",
        "Dragons have slept on smaller piles than this, {t}. I looked it up.",
        "At one furnishing a day, {t}, you will have placed all of these in {years}. I shall keep my calendar clear.",
        "I once served a museum, {t}. They had less.",
        "(The Quartermaster mumbles something about one person's junk and another's... treasure...)",
        "(The Quartermaster mutters) Don't look at the ledgers... don't look... not my job...",
        "I am told some people own one chair, {t}. I cannot picture it.",
        "The Furnishing Vault has asked whether it did something wrong, {t}.",
    },
    atwork = {
        "One moment, {t}. {crew} have their arms full.",
        "Nearly there, {t}. Mind the corner.",
        "A little patience, {t}. {crew} are being careful for once.",
    },
    sorted = {
        "All done, {t}. {free} freed, and {n} brought home. I have put a small tick beside it.",
        "That is the last of it, {t}. {free} freed, and {n} brought home. {crew} are admiring their own work.",
        "{free} freed, {t}, and {n} brought home. I give it a week.",
        "Everything is where it belongs, {t}. {free} freed, and {n} brought home. I shall enjoy it while it lasts.",
    },
}
HQ.SHARED = SHARED

-- The companions he talks about, but only the ones in your collection. Found by name among the game's own companions.
local COMPANIONS = { "Bastian", "Mirri", "Ember", "Isobel", "Sharp", "Azandar", "Tanlorin", "Zerith-var" }
local function Have(who, category)
    for i = 1, GetTotalCollectiblesByCategoryType(category) do
        local id = GetCollectibleIdFromType(category, i)
        if id and id ~= 0 and IsCollectibleUnlocked(id) and GetCollectibleName(id):lower():find(who:lower(), 1, true) == 1 then return true end
    end
    return false
end
function HQ.HasCompanion(who) return Have(who, COLLECTIBLE_CATEGORY_TYPE_COMPANION) end
function HQ.HasAssistant(who) return Have(who, COLLECTIBLE_CATEGORY_TYPE_ASSISTANT) end
-- leaves out the lines that name a companion you don't have
local function Known(lines)
    local out = {}
    for _, line in ipairs(lines) do
        local known = true
        for _, who in ipairs(COMPANIONS) do
            if line:find(who, 1, true) and not HQ.HasCompanion(who) then known = false end
        end
        if known then out[#out + 1] = line end
    end
    return #out > 0 and out or lines
end

-- Every single line rests for ten hours after he has said it, on any of your characters, also after you log out.
-- He may still make another joke about the same thing. sv.said = { { line, time } }, oldest first.
local REST = 10 * 3600
local function SaidAt(line)
    for _, old in ipairs(HQ.sv.said or {}) do if old.line == line then return old.time end end
end
local function Resting(line)
    local at = SaidAt(line)
    return at ~= nil and GetTimeStamp() - at < REST
end
local function Remember(line)
    HQ.sv.said, HQ.sv.told = HQ.sv.said or {}, nil          -- sv.told: up to version 113 a whole subject rested
    local said, now = HQ.sv.said, GetTimeStamp()
    for i = #said, 1, -1 do if said[i].line == line or now - said[i].time >= REST then table.remove(said, i) end end
    said[#said + 1] = { line = line, time = now }
end

local function Table(lines) return type(lines) == "table" and lines or { lines } end

-- his own or a shared one, half and half, but never one that rests while another will do. He also remembers what he said
-- lately and goes through more than half of his lines for an occasion before any of them comes back.
function HQ.Pick(key, own, shared)
    local same = own == shared
    own, shared = Known(Table(own)), same and {} or Known(Table(shared))
    HQ.sv.lately = HQ.sv.lately or {}
    local lately = HQ.sv.lately[key] or {}
    HQ.sv.lately[key] = lately
    local function Said(line)
        for _, old in ipairs(lately) do if old == line then return true end end
    end
    local function Free(lines, any)
        local free = {}
        for _, line in ipairs(lines) do if not Resting(line) and (any or not Said(line)) then free[#free + 1] = line end end
        return free
    end
    local mine, ours = Free(own), Free(shared)
    if #mine + #ours == 0 then mine, ours = Free(own, true), Free(shared, true) end
    local line
    if #mine + #ours > 0 then
        local pool = #ours == 0 and mine or #mine == 0 and ours or math.random(2) == 1 and mine or ours
        line = pool[math.random(#pool)]
    else                          -- all of them rest, and he has to say something: the one he said longest ago
        for _, lines in ipairs({ own, shared }) do
            for _, l in ipairs(lines) do if not line or HQ.Before(l, line) then line = l end end
        end
    end
    Remember(line)
    lately[#lately + 1] = line
    local keep = math.floor((#shared + #own) * 0.6)
    while #lately > keep do table.remove(lately, 1) end
    return line
end
-- was this line said before that one?
function HQ.Before(a, b)
    for _, old in ipairs(HQ.sv.said or {}) do
        if old.line == a then return a ~= b elseif old.line == b then return false end
    end
    return false
end

-- has he a line left for this occasion that he has not used in the last ten hours?
function HQ.Rested(key)
    local a = HQ.Archetype()
    for _, lines in ipairs({ a and a.lines and a.lines[key] or DEFAULT[key] or {}, SHARED[key] or {} }) do
        for _, line in ipairs(Known(Table(lines))) do if not Resting(line) then return true end end
    end
    return false
end

-- for remarks that could come with every Take stock: the first time since you logged in, then about one time in three
local begun = {}
function HQ.Sometimes(key)
    if not HQ.Rested(key) or begun[key] and math.random(3) > 1 then return false end
    begun[key] = true
    return true
end

-- after a round that went well he may suggest a game: to a cardshark the first time and now and then, to others less often
function HQ.GameWord()
    local a = HQ.Archetype()
    if not (a and a.key == "cardshark") and math.random(3) > 1 or not HQ.Sometimes("gameoffer") then return nil end
    return HQ.Say("gameoffer")
end

-- does he have words of his own for this, for who you are?
function HQ.HasOwn(key)
    local a = HQ.Archetype()
    return a ~= nil and a.lines ~= nil and a.lines[key] ~= nil
end

function HQ.Say(key, values)
    local a = HQ.Archetype()
    local line = a and a.lines and a.lines[key] or DEFAULT[key]
    if SHARED[key] then line = HQ.Pick(key, line, SHARED[key]) elseif type(line) == "table" or key:find("haul$") then line = HQ.Pick(key, line, line) end
    line = line:gsub("{(%w+)}", function(word)
        if word == "t" then return HQ.Title() end
        if word == "crew" then return a and CREW[a.key] or "the staff" end
        return values and values[word] ~= nil and tostring(values[word]) or nil
    end)
    -- a sentence may open with "the soldiers" or "your banker"
    line = line:gsub("^%l", string.upper):gsub("([^%.][%.!?] )(the )", "%1The "):gsub("([^%.][%.!?] )(your )", "%1Your ")      -- but not after "..."
    return line
end
