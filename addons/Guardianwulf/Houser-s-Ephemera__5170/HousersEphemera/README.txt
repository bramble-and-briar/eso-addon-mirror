Houser's Ephemera  1.2.1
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
3. Choose the paper (68 to pick from: parchment, letters, wanted posters,
   a bounty notice, scouting reports, a stretched hide, illuminated
   manuscript pages, Dibella's page, Vows of Mara, Hircine's hunt,
   playbills, a brass plate, a Summerset gryphon paper, a Dragonguard
   banner, festival cards for Hanukkah, Diwali, Kwanzaa and Lunar New
   Year...), the voice (handwriting), text size and ink, plus up to two
   overlays (burns, blood, mold, water stains, margin notes...) and a seal.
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

Feedback and bug reports: the comments on the ESOUI page.
