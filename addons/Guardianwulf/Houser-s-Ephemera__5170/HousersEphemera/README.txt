Houser's Ephemera  1.3.1
by Guardianwulf & Claude

Leave stories in your home. Visitors find them, read them, and collect them.

Mark any book, letter, scroll, note or poster in your house as a "paper". Write
what it says, pick the parchment, handwriting and ink, add a seal or a stain,
and give it a glow so visitors know there's something to read. Anyone with the
addon who visits sees the glow, walks up, presses E, and reads your page.
With walk-in papers on, there are no codes and no extra apps: the words
travel with your house (see WALK-IN PAPERS). Every paper they read goes into
their collection.

No library or other addon needed. Costs no furnishing slots.

------------------------------------------------------------
GETTING STARTED
------------------------------------------------------------
In any home you can decorate, a small parchment button appears on screen.
Click it for the menu:

  Your collection        every paper you've read, in every home
  Papers in this home    what's here, and which you've found
  Write a paper          opens the page editor
  Share                  makes a code with this home's papers
  Import a code          paste a code someone shared with you
  Glows on / off         hide the glows if you want to take screenshots
  Hide this button       bring it back with /ephemera button

Drag the button to move it. Hover over it to see how many papers you've
found in this home.

------------------------------------------------------------
WRITING A PAPER
------------------------------------------------------------
1. Click Write a paper (or type /ephemera write).
2. Give it a title and the text (up to 4,000 characters).
   Tip: a line with just --- on it starts a new page.
   On a paper with several pages, stamps and other spot overlays (a
   splatter, thumbprints, a kiss) show on the first page only; whole-page
   ones (burns, grime, mold, water stains) show on every page.
3. Choose the paper (91 to pick from: parchment, letters, wanted posters, a
   bounty notice, scouting reports, a stretched hide, illuminated manuscript
   pages, Dibella's page, Vows of Mara, Hircine's hunt, playbills, a brass
   plate, a Summerset gryphon paper, a Dragonguard banner, festival cards
   for Hanukkah, Diwali, Kwanzaa and Lunar New Year, the Witches Festival
   and Jester's Festival, a treasure map, a home tour invitation, a deed, a
   notice of debt, a composer's draft, a shopping list, a healer's case
   notes, an apothecary's prescription, library cards (one from Eyevea,
   mostly borrowed by Ulfsild), a "from the desk of" memo, thank-you cards
   (dainty or rugged), a commendation, a condolence card, and "we regret to
   inform you" letters signed by each alliance's Grand Warlord, and some
   very official junk mail...), the voice (handwriting), text size and ink,
   plus up to two overlays (burns, blood, mold, water stains, margin notes,
   a lipstick kiss, a tea-cup ring, kitchen stains, muddy paw prints,
   stamps...) and a seal.
   Seals include all three alliances, the Mages and Fighters Guilds, the
   Undaunted, the Dragonguard and a Summerset gryphon.
   Long text shrinks to fit the page; if you want it bigger, split it into
   pages with ---.
4. Pick a glow (see below).
5. Optional, at the bottom of the editor:
   - Apply to join: pick one of your guilds. The paper's last page ends with
     "Apply to join <your guild>", which opens your guild's Guild Finder
     listing so visitors can apply. Guild members don't see it.
   - Story rating + Full story: paste the address of your story on Archive of
     Our Own (see LONGER STORIES).
6. Press Preview to see it exactly as visitors will.
7. Press Save, then open the housing editor, aim at the book, letter or poster
   you want and press Mark book. The piece gets a tiny invisible tilt that
   stores the paper number.

If you rotate a marked piece later, the addon puts the mark back the next
time you enter the home. A piece picked up into your inventory and placed
again is a new piece: mark it again.

------------------------------------------------------------
WALK-IN PAPERS (no codes needed; you choose)
------------------------------------------------------------
The game can't store text in a house, so the addon can hide your papers'
words in your own decor instead: a tiny tilt on each of many pieces. Every
visitor's game can read the tilts back, so visitors with the addon just walk
in and read. No codes.

It's your choice. The first time you save a paper, the addon asks whether to
hide your papers in your decor. Say no and nothing in your home is ever
touched; visitors read your papers with your share code instead (see
SHARING). Change your mind any time with /ephemera walkin on or off.

WHAT IT TOUCHES (full disclosure)
- It only ever changes a piece's angle, never its position. It never picks
  up, moves, hides or deletes anything.
- Each tilt moves the far edge of a piece by a few millimetres at most
  (half a centimetre where the papers fit that way, up to 2 cm if your
  papers are long). Up close, a small piece on a table may sit a hair off
  level, and a big piece used in a tight cobble may show a hairline gap at a
  seam. EHT may show a rotation like 90.03 instead of 90.
- Never touched: structures (walls, floors, platforms), flat pieces (rugs,
  carpets, paintings, plates, papers), linked pieces (anything joined with
  the game's furniture linking or EHT's Link Group, and the piece they're
  linked to), pieces on paths, mounts, pets, assistants, and the marked
  papers themselves.
- Why linked pieces are left alone (1.2.1): when a script turns a piece that
  others are linked to, the game drops the linked pieces onto that piece's
  base point. 1.2.0 could do this. See "If pieces dropped" below.
- Don't want a particular piece used? Aim at it in the housing editor and
  type /ephemera walkin leave. (/ephemera walkin use puts it back in play.)
- /ephemera walkin off puts every piece back exactly how it was.
- After you save a paper, stay home for a minute while the words go into your
  decor. If you leave early nothing is lost: it starts again next visit (1.3.1).
- Safety check (1.2.4): every piece the addon turns is watched. If one is
  ever found moved (not just turned) while the housing editor is closed,
  walk-in papers pause in that home and you're told in chat. If you moved
  it yourself (for example with EHT), /ephemera walkin on carries on.
  Pieces that move by themselves (on a path, pets, mounts, assistants) are
  never turned or watched, and can't be marked as papers. Don't want the
  check at all? /ephemera safety off (and /ephemera safety on to restart).
- Which homes? (1.2.4) /ephemera homes lists every home where Ephemera has
  ever turned a piece, with dates and how many pieces, and whether any are
  still turned. A home that isn't on the list has never been touched. The
  list is never cleared, even if you remove your papers or turn walk-in off.
  Homes used before 1.2.4 are listed from what's still on file, without a
  date; a home whose papers were all removed before 1.2.4 can't be listed.
  /ephemera homes log shows any safety-check reports.

If pieces dropped (1.2.0 only): small pieces may be sitting inside the
furniture they were linked to, at its base. Tab-target them or use
/ephemera find <name>, and set them back in the housing editor. EHT users can
restore positions from EHT's automatic backups. 1.2.1 never does this.

While it's on, you don't have to do anything. Whenever you're in your home
(outside the housing editor), the addon checks that your decor carries your
current papers, and updates it within a few seconds when you write, change
or mark a paper, add or remove furniture, or turn a piece by hand. If you
turn a piece by hand, your new angle becomes its true angle.

HOW MUCH ROOM? New in 1.2, pieces of every size can carry words, so homes
built from big pieces have far more room than in 1.1 (often 5 to 9 times as
much). The editor shows "Room for about N more characters here". If your
papers are too long for a home, it says so and visitors will need your code.

Visitors: walk in and read. If a home's papers aren't readable yet (the owner
hasn't been home since updating, has walk-in papers off, or their papers are
too long), the addon tells you in chat and suggests asking for their code.

------------------------------------------------------------
GLOWS
------------------------------------------------------------
Gold, ghost, sinister, ooze, Mora (tentacles), frost (glistening flake),
snowfall, arcane, fire (embers), festive (confetti, sparklers, fireworks),
green (vines and fireflies, or a heartwood knot), water (drop and ripples),
sea (a tiny galleon on the waves), bloom (flower garden or water lily),
watcher (glaring eyes that follow you), the mimic,
webs (Mephala's spiders, a green spider that leaps at you, a dusty cobweb),
Molag Bal's Dark Anchor, the Aedra (an orrery of 8 or 9 planets),
Sheogorath's butterflies, Mara's rings, flies (or flies and maggots),
a centipede, Worm Cult grave worms, and a heart, still beating.
New in 1.2, for the holidays: a Hanukkah menorah, a Kwanzaa kinara, Diwali
diyas and Lunar New Year lanterns, each with real little flames.
New in 1.3, cozy glows for every season: fall leaves drifting down, a
cornucopia, ghost kitty paw prints padding across the book, a little sun
warming the cover, candlelight, the twin moons Masser and Secunda, and a
fat, happy honeybee buzzing round the book trailing pollen, and steam
curling up "fresh from the oven" (lovely on a recipe with kitchen stains),
a gold coin slowly revolving over the book, glinting as it turns, and a
floating hollowjack for the Witches Festival, lit from inside, and a warty
toad that snaps up a buzzing fly with its tongue (for swamps and witches),
a paintbrush resting in a swirling pool of paint (for artists' studios),
a spilled test tube oozing glowing goo (for alchemists), and golden
notes dancing up off the book (for bards), and a pipe resting on a
teacup saucer, its smoke wafting lazily up, and a slowly revolving
alliance shield for each alliance (lovely with the condolence letters),
a rainbow trout leaping out of the book with a splash (for lodges), and
a lightning bug slowly circling the paper, blinking, and a gryphon
feather drifting and turning on a light breeze.

------------------------------------------------------------
READING AND COLLECTING
------------------------------------------------------------
Walk up to a glowing paper. Books open with the game's normal E. For
letters and posters the addon puts up its own "E Read" prompt (you can
rebind it under Controls > Keybindings).

Every paper you read is kept in your collection, so you can read it again
anywhere. As your collection grows you rise through the ranks:

  Snoop > Gleaner > Collector > Ephemerist > Antiquarian > Archivist

------------------------------------------------------------
SHARING
------------------------------------------------------------
Codes are now optional: a backup, and a way to share papers that are too
long to hide in a home's decor. Share gives you a code starting with EPH1. Paste it in Discord, a forum or
a whisper. Long papers are split into several EPH1P parts, so paste all of
them. Visitors import the code once (button > Import a code), and next time
they visit, your papers are there. Codes are scrambled, so nobody can read
your story before visiting.

------------------------------------------------------------
LONGER STORIES (Archive of Our Own)
------------------------------------------------------------
For a tale too long for a paper, post it on Archive of Our Own (AO3) and
paste its address into Full story. The last page then ends with
"Continue the story on AO3" and the story's rating.

Why only AO3? To keep visitors safe:
- The link can only ever go to AO3. The paper stores just the story's number
  and the addon builds the address itself; links to other sites are refused.
- The game asks before opening your browser, showing the full address.
- AO3 is run by a non-profit (the Organization for Transformative Works), has
  a Terms of Service and a Policy & Abuse team that acts on reports, and every
  story carries a rating and content warnings.
- Mature and unrated stories need a second click. Explicit story links stay
  hidden unless you choose to see them (/ephemera explicit); the paper tells
  you when one is hidden.

For writers: reading AO3 needs no account; posting does. AO3 accounts are free
but come by invitation from a waiting list, so join it early. Set an honest
rating, and keep the story visible to everyone (stories limited to logged-in
users will ask visitors to sign in).
Houser's Ephemera isn't affiliated with AO3.

------------------------------------------------------------
THE COLLECTION (version 1.3.1)
Everything you can choose in the paper editor. ★ = new in 1.3.0 or 1.3.1.
------------------------------------------------------------
Papers (95): Bound book · Old journal · Scrap of paper · Elven page ·
  Darkened book · Folded letter · Pocket note · Letter, wax sealed · Letter,
  black seal · Letter, Black Hand · Rolled parchment · Rolled parchment,
  worn · Scroll · Scroll, ribboned · Crumbling fragment · Stretched hide ·
  Ship's logbook, torn-out page ★ · Ledger (title = whose account) ★ ·
  Ship's log (captain's logbook) ★ · Brass plate · Scouting report · Guild
  communiqué · Bounty notice · Wanted, Black Hand (a few words) · Apocrypha
  page · Apocrypha page, inked · Doodled notes · School note · School note,
  reply · Frosted page · Festival of Lights (Hanukkah) · Diwali card ·
  Kwanzaa card · Lunar New Year card · Dragonguard banner · Summerset
  gryphon paper · Holly card · Wish list, blank · Wish list · Gift tag ·
  Recipe card · Candy-stripe card · Last will · Warning notice · Lost notice
  · Found notice · Help wanted · For sale · Menu · Menu, fine dining · Menu,
  tavern · Chalkboard · Price list · Thieves' job board · Thieves' ledger ·
  Illuminated page, blue · Illuminated page, red · Illuminated page, green ·
  Illuminated page, purple · Illuminated page, black · Illuminated page,
  banded, blue · Illuminated page, banded, red · Illuminated page, floral,
  blue · Illuminated page, floral, red · Dibella's page · Vows of Mara ·
  Mara's blessing · Hircine's hunt · Playbill · Playbill, final performance
  · Treasure map ★ · Witches Festival card ★ · Jester's Festival card ★ ·
  Home tour invitation ★ · Composer's draft ★ · Thank-you card ★ · Thank-you
  card, rugged ★ · Commendation ★ · Our deepest condolences ★ · We regret to
  inform you, Aldmeri Dominion ★ · We regret to inform you, Daggerfall
  Covenant ★ · We regret to inform you, Ebonheart Pact ★ · Junk mail:
  extended warranty ★ · Junk mail: you've won! ★ · Junk mail: pre-approved
  loan ★ · Shopping list ★ · From the desk of (title = the name) ★ · Library
  card (title = the book) ★ · Library card, Eyevea (Ulfsild's) ★ · Healer's
  case notes (title = the patient) ★ · Apothecary prescription (title = the
  patient) ★ · Ayleid tablet ★ · Altmer marble ★ · Notice of debt ★ · Deed
  of ownership ★

Glows (64): Gold · Ghost · Sinister · Ooze · Mora's tentacles · Frost,
  glistening · Frost, glowing · Frost, glow + glisten · Snowfall · Arcane ·
  Fire · Festive, confetti · Festive, sparkler · Festive, fireworks · The
  Green, vines · The Green, heartwood knot · Water drop · Sea, galleon ·
  Bloom, garden · Bloom, lily pond · Watcher's eyes · Mimic · Web, Mephala's
  spiders · Web, warning spider · Web, dusty cobweb · Molag Bal's Dark
  Anchor · The Aedra, eight planets · The Aedra, nine (with Talos) ·
  Sheogorath's butterflies · Mara's rings · Flies · Flies, rot · Centipede ·
  Worm Cult grave worms · A heart, still beating · Hanukkah menorah ·
  Kwanzaa kinara · Diwali diyas · Lunar New Year lanterns · Fall leaves ★ ·
  Cornucopia ★ · Ghost kitty paw prints ★ · Little sun ★ · Candlelight ★ ·
  Twin moons ★ · Honeybee ★ · Fresh from the oven ★ · Gold coin ★ ·
  Hollowjack ★ · Toad and fly ★ · Paintbrush ★ · Spilled test tube ★ ·
  Dancing notes ★ · Pipe and saucer ★ · Alliance shield, Aldmeri Dominion ★
  · Alliance shield, Daggerfall Covenant ★ · Alliance shield, Ebonheart Pact
  ★ · Leaping trout ★ · Lightning bug ★ · Drifting feather ★ · Welkynd stone
  ★ · Varla stone ★ · Starlight of the Ayleids ★ · Ring of Ayleid glyphs ★

Overlays and stamps (53): Claw marks, bloody · Claw marks · Blood splatter ·
  Blood splatter, no drips · Blood, drips from the top · Black handprint ·
  Bloody handprint · Faded handprint · Thumbprints · Ink spatter · Ink blots
  · Green ichor · Water stain · Grime · Soot · Burned edges · Crumpled ·
  Crumpled, badly · Mold · Margin sketches · Margin diagrams · Grade: A+ ·
  Grade: D- · Grade: F · Editor's rejection · Stamp: DANGER · Stamp: HERESY
  · Stamp: PENDING · Stamp: REJECTED · Stamp: WARRANT · Stamp: NO CHEESE ·
  Stamp: MORE CHEESE · Stamp: RETURN TO SENDER ★ · Stamp: EYES ONLY ★ ·
  Stamp: EYES ONLY, Aldmeri Dominion ★ · Stamp: EYES ONLY, Daggerfall
  Covenant ★ · Stamp: EYES ONLY, Ebonheart Pact ★ · Stamp: OVERDUE ★ ·
  Stamp: PAID ★ · Lipstick kiss ★ · Tea-cup ring ★ · Muddy paw prints ★ ·
  Stamp: FROM THE DESK OF ★ · Stamp: URGENT ★ · Stamp: CONFIDENTIAL ★ ·
  Stamp: RECEIVED ★ · Stamp: VOID ★ · Stamp: COPY ★ · Stamp: QUARANTINE ★ ·
  Stamp: FIT FOR DUTY ★ · Stamp: UNFIT FOR DUTY ★ · Stamp: PROPERTY OF THE
  MAGES GUILD LIBRARY ★ · Kitchen stains ★

Seals (17): Red wax, half · Red wax, broken · Black wax · Black wax, half ·
  Black wax, broken · Black Hand · Black Hand, half · Black Hand, broken ·
  Approved · Aldmeri Dominion · Daggerfall Covenant · Ebonheart Pact · Mages
  Guild · Fighters Guild · Dragonguard · Summerset gryphon · Undaunted

Voices (handwriting) (23): The game's own · Old print · Celtic scribe ·
  Church · Hasty scrawl · Sea-worn hand · Elegant script · Grandmother's
  hand · Carved stone · Ornate capitals · Blackletter · Gothic · Storybook ·
  Whimsical · Dripping horror · Scratched · Flourished · Machine stamp ·
  Brush strokes · Thin capitals · Ayleid script title ★ · Ayleid script, all
  of it ★ · Nord runes title

Inks (14): Paper's own · Black · Sepia · Dried blood · Crimson · Apocrypha
  green · Ice blue · Slate grey · Chalk white · Glowing ichor · Gold leaf ·
  Royal purple · Welkynd light ★ · Meteoric silver ★

------------------------------------------------------------
SLASH COMMANDS (for those who like them)
------------------------------------------------------------
/ephemera write [n]       open the editor (n = paper number)
/ephemera collection      your collection and rank
/ephemera share           a code with this home's papers
/ephemera import          paste a code
/ephemera mark n          mark the piece you're aiming at as paper n
/ephemera unmark          remove the mark from the piece you're aiming at
/ephemera list            papers in this home
/ephemera button [reset]  show the button / put it back in the corner
/ephemera glow            glows on or off (/ephemera for the full list)
/ephemera explicit        show or hide story links rated Explicit
/ephemera walkin [on|off] check walk-in papers here, or turn them on or off
/ephemera walkin leave    (in the housing editor) never use the aimed piece
/ephemera homes [log]     every home Ephemera has turned pieces in
/ephemera safety [on|off] the safety check that watches turned pieces
/ephemera find <name>     lost a piece? a beacon shows every placed piece with
                          that name, through walls and floors

------------------------------------------------------------
NOTES
------------------------------------------------------------
- Visitors need the addon to see the glows and your pages. Without it they
  just see your normal books and letters.
- Back up your papers: post your share code somewhere safe (a Discord
  channel, a note to yourself). Papers you write live in one file,
  SavedVariables\HousersEphemera.lua; turning the addon off or reinstalling it
  never touches it. If your PC ever dies, reinstall, import your code and
  press Save on each paper to make it yours again. Your marks are stored in
  the house itself and are never lost.
- PC only (NA and EU). "Apply to join" works for visitors on your guild's
  server.
- Walk-in papers use a word list from wordfreq (github.com/rspeer/wordfreq)
  to pack text small.
- This addon's code was written by Claude, an AI by Anthropic, working with
  Guardianwulf, who designed and tested every feature in game. The art was
  made for the addon. Fonts are free open-licence fonts (licences in fonts\).
- The first glows were inspired by the effects in Essential Housing Tools (EHT)
  by @Cardinal05 and @Architectura, and drawing pictures in the 3D world
  follows the way EHT does it. With thanks to them both.
- Your papers and settings are saved separately for each server (NA, EU, PTS).

------------------------------------------------------------



GLOWS ON PILES AND SUNKEN PIECES (new in 1.3.1)
On anything taller than a book (a stack or pile of books, a piece sunk into the floor with one book
showing), the glow now sits on the piece's highest part instead of down at its base. Ordinary books
and papers are unchanged. If the part you see is off to one side, stand near it and type
/ephemera moveglow: a small panel opens, and its arrows (Up, Down, Left, Right, Closer, Further,
as you see it from where you stand) move the glow while you watch. "Start over" puts it back.
For now a glow you move by hand shows for you; visitors see Ephemera's own placement until a coming
update carries your change to them too. Thanks to GusThermopyle for spotting it.

Looking at a marked paper now shows the paper's own title in the prompt ("Read  On Caring for
Gryphons") instead of the furnishing's name. /ephemera prompt off goes back to the furnishing's name.

THE AYLEID SET (new in 1.3.1)
Papers: Ayleid tablet (ancient, worn white marble with faded blue inlay and a band of glyphs) and
Altmer marble (polished, gold inlay). Inks: Welkynd light (pale glowing blue, best on dark papers)
and Meteoric silver. Voices: Ayleid script title, and Ayleid script, all of it (for a tablet nobody
can read). Glows: Welkynd stone, Varla stone, Starlight of the Ayleids, Ring of Ayleid glyphs.
The Ayleid letters are Houser's Ephemera's own, drawn in the spirit of the Ayleid script in the game.

TITLE PAGES (new in 1.3.1)
The cover only has room for a short title. For a proper title page, start the book with a line
[title page], then the full title, any subtitle lines, the author's line starting with "by", and
any lines for the foot of the page (a place, a date). End it with a line of just --- and the
book carries on as usual:

  [title page: vine]
  On Caring for Gryphons
  Being a Practical Treatise for Keepers of the Alinor Sanctuary
  by Keeper Ilwarin
  Alinor, 2E 582
  ---

Pick the ornament under the title after the colon: flourish (the default), rule, stars, vine,
knot or none. Add "gold" to gild it ([title page: stars gold]); otherwise it is in the paper's
own ink. The title and lines use the paper's own title and body fonts. Stamps and seals land on
the title page (page 1); whole-page wear (grime, burns, stains, margin doodles) stays on every page.

THANK YOU, TESTERS
------------------------------------------------------------
Every fix below started with a houser who took the time to tell us.
  GusThermopyle     Bug Hunter. Found the double-marked book (fixed in
                    1.2.3) and the vanishing ink: a paper's text missing on
                    the first read after logging in (fixed in 1.2.4). Also
                    found the runaway character count and the glows at the
                    foot of book piles (both fixed in 1.3.1).
  CeeCee            First visitor tests: share codes in two houses (1.0) and
                    the walk-in tests that shaped 1.1 and 1.2.
  DreamerEternal888 A careful report of furniture shifting by a centimetre
                    or two, which led to 1.2.4's safety check, so Ephemera
                    now watches every piece it turns.

Feedback and bug reports: the comments on the ESOUI page.
