Houser's Ephemera  1.0.0
by Guardianwulf & Claude

Leave stories in your home. Visitors find them, read them, and collect them.

Mark any book, letter, scroll, note or poster in your house as a "paper". Write
what it says, pick the parchment, handwriting and ink, add a seal or a stain,
and give it a glow so visitors know there's something to read. Anyone with the
addon who visits (and has imported your code, see SHARING) sees the glow, walks
up, presses E, and reads your page. Every paper they read goes into their
collection.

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
3. Choose the paper (61 to pick from: parchment, letters, wanted posters,
   a bounty notice, scouting reports, a stretched hide, illuminated
   manuscript pages, Dibella's page, Vows of Mara, Hircine's hunt,
   playbills...), the voice (handwriting), text size and ink, plus an
   optional overlay and seal. Seals include all three alliances, the
   Mages and Fighters Guilds and the Undaunted.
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
The game has no way to store text in a house, so papers travel by code.
Share gives you a code starting with EPH1. Paste it in Discord, a forum or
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

------------------------------------------------------------
NOTES
------------------------------------------------------------
- Visitors need the addon (and your code) to see the glows and your pages.
  Without it they just see your normal books and letters.
- Back up your papers: post your share code somewhere safe (a Discord
  channel, a note to yourself). Papers you write live in one file,
  SavedVariables\HousersEphemera.lua; turning the addon off or reinstalling it
  never touches it. If your PC ever dies, reinstall, import your code and
  press Save on each paper to make it yours again. Your marks are stored in
  the house itself and are never lost.
- PC only (NA and EU). "Apply to join" works for visitors on your guild's
  server.
- This addon's code was written by Claude, an AI by Anthropic, working with
  Guardianwulf, who designed and tested every feature in game. The art was
  made for the addon. Fonts are free open-licence fonts (licences in fonts\).

Feedback and bug reports: the comments on the ESOUI page.
