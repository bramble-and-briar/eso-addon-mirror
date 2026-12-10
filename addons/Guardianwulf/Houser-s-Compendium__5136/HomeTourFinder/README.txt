Houser's Compendium 1.4.0
by @Guardianwulf (with Claude)

Adds three pages under Home Tours in the Group & Activity Finder:

  Name Search      Search every Home Tours listing you've come across by the builder's build name.
                   Double-click to visit, right-click for more. Grow Catalog... has quick grow,
                   Deep Grow (every house type), friends / guild scans and Clean Up.
  My Collections   Unlimited folders (and folders inside folders) of homes, on NA and EU.
                   Add This House, Import (favorites or a shared list), notes, highlights, photo links,
                   Check Listings for unlisted homes.
  Contest Winners  Ribboned housing contest results. Includes Houseborn 2025 and 2026, the yearly
                   community housing championship hosted by Divine Design Alliance and The Real Endgame.
                   Import Results reads a contest's results post with /script JumpToSpecificHouse lines,
                   or a plain winner announcement (@name "Build title" lines) - houses are then found
                   by build title in your catalog. Each contest can show who hosted it (Hosted by).

Friends and guildmates (new in 1.1.0):
  On the game's own Recommended / Browse / Favorites tiles, and in Name Search and My Collections:
  a small house in each shared guild's chat colour with the guild number on it, and a person
  silhouette for friends. Hover a tile to see the full build title and which guilds. /htf markers turns them off and on.

Send a sweetroll (new in 1.1.0):
  Loved a build? Right-click it - on the game's own Home Tours tiles, or in Name Search, My Collections
  or Contest Winners - > Send a sweetroll, or
  /htf sweetroll in the house you're in. The game's mail opens to the builder: "@You has sent you a
  sweetroll!", with the build's name and house in the note. Pick a tier: a sweetroll (just the note),
  A Sweetroll, Extra Frosting (5,000 gold), A Baker's Dozen Sweetrolls (13,000) or The Jarl's Sweetroll
  Platter (100,000) - or /htf sweetroll 10000 for your own amount. You check it and press Send - the addon never sends anything itself.
  Got real Sweetrolls in your bag? Drag one in to send the genuine article.
  No key needed for any of that - right-click a home on the Favorite Homes, Browse or Recommended tiles.
  On the F5 housing bar (new in 1.2.0): "Send a sweetroll" sits next to Favorite/Recommend when
  you're visiting. Set its key once in Controls > Keybindings > Houser's Compendium. J works well
  (EHT uses Y in that mode, and plain S is walk backwards).

Sharing a folder (new in 1.1.0):
  Right-click a folder > Copy folder list, paste it into Discord. Friends with the addon use
  My Collections > Import... > A shared list - folders, sub-folders, titles, highlights and photo
  links come across. Your private notes don't. Long lists can go in several posts - import each into
  the same folder name and they add up.

Skip this home (new in 1.2.0, private):
  Right-click a home (anywhere, including the game's own tiles) > Skip this home. It leaves your Name
  Search results, gets a small bow icon, and its tile is dimmed - only you can see this, it's never
  shared. If the home grows later, the skip lifts by itself. Type !skipped to see your list;
  right-click > Unskip to undo.

Skipped homes leave Browse (new in 1.4.0):
  Homes you skip no longer turn up in the game's Recommended and Browse lists at all (Favorites are
  left alone - you chose those). They come back by themselves once the builder adds items.
  /htf hideskipped switches back to the old dimmed tiles. /htf hidden says what's being kept out.
  Optional: /htf hidebelow 25 also hides homes with fewer than 25 items until they grow
  (/htf hidebelow off to stop). Your own homes are never hidden.

Photos as an idea board (new in 1.2.0):
  Saved homes with a photo link get a painting icon. My Collections > Photos only shows just those,
  so you can browse the cobbles you saved. Right-click > Open photo in browser.

Houser's Ephemera papers (new in 1.3.0):
  With Houser's Ephemera installed too, homes where you've found papers get its parchment - like the
  game's star on homes you've recommended. You'll see it on the game's own Home Tours tiles (next to
  the visit dot) and in Name Search, My Collections and Contest Winners. Plain parchment = papers still
  to find; gold = you've found them all. Your own homes with papers get a gold one.
  Hover for "2 of 5 papers found". Search !papers (homes where you've found papers) or !unfinished
  (papers still to find). Right-click > Reread this home's papers opens them in Ephemera's collection.
  It's your own record only, and it only knows homes you've visited with Ephemera on (papers are read
  from the house itself). /htf ephemera turns the marks off and on.

Visit dots:  grey ring = not visited, red = visited, green = reworked since your visit.
             Also on the game's own Home Tours tiles (visited and reworked only).
             (Counted from the day you install - ESO keeps no history of earlier visits.)
Ribbons:     gold 1st, silver 2nd, bronze 3rd, blue other places, purple special mentions.
             New in 1.4.0: on the game's own Home Tours tiles too. Houseborn homes get a trophy cup in
             their best placing's colour; other contests show the ribbon. Hover for the awards.

Slash commands:
  /htf or /compendium   Name Search (any /htf command also works with /compendium)
  /htf c              My Collections
  /htf w              Contest Winners
  /htf import         Import contest results
  /htf add            Add the house you're in to a folder
  /htf copy           Copy info for the house you're in (for streams / Discord)
  /htf sweetroll      Send a sweetroll to the builder of the house you're in (/htf sweetroll 10000 adds a tip)
  /htf check          Check your saved homes are still listed
  /htf grow           Quick grow (5 random Browse searches)
  /htf deep           Deep Grow - one search per house type (resumes if interrupted)
  /htf scan friends   Add your friends' listed homes
  /htf scan guild 2   Add guild 2's listed homes (1 to 5)
  /htf stop           Stop a running Deep Grow or scan
  /htf pace gentle    Slower, gentler Deep Grow / scans (/htf pace normal to go back)
  /htf skip           Skip the house you're in (private); /htf unskip to undo
  /htf skipped        Show your skipped homes in Name Search
  /htf hideskipped    Skipped homes: hidden from Browse (default) or dimmed
  /htf hidebelow 25   Also hide homes under 25 items from Browse (/htf hidebelow off)
  /htf hidden         How many homes the last list kept out
  /htf trophies       Houseborn trophies / contest ribbons on the game's Home Tours tiles on/off
  /htf trophyicons    Preview the trophy icons; /htf trophyicon 2 to switch
  /htf skipicons      Preview the skip icons; /htf skipicon 2 to switch
  /htf photos         My Collections: Photos only on/off
  /htf photoicons     Preview the photo icons; /htf photoicon 2 to switch
  /htf clean 6        Clean up homes not seen listed for 6 months (asks first)
  /htf new            Show the What's new message again
  /htf ephemera       Houser's Ephemera parchment marks on or off
  /htf markers        Friend / guild markers on or off
  /htf icons          Preview the marker icons; /htf icon 2 to switch

Search shortcuts: @name !award !gold !podium !houseborn !new !updated !visited !unvisited !revisit
                  !friends !guild !guild1 ... !guild5 !skipped

Your own growing database:
  The game only ever shows a random batch of ~900 Home Tours listings. Houser's Compendium keeps every
  listing it sees, so your searchable catalog grows over time (saved between sessions, per server).
  Quick grow pulls fresh random batches; Deep Grow searches house type by house type to reach much
  further. Scans and Deep Grow run in the background at the pace of the game's search cooldown.

Good to know:
  - Clean Up never removes a home you visited, saved in a folder, favorited, or that won an award.
  - While a Deep Grow or scan runs, it borrows the Browse search - your own Browse filters come back after.
  - Addons can't write to your clipboard: the copy window highlights the text, you press Ctrl+C.
  - ESO chat takes one line, so paste the /script travel line on its own.
  - Your data is saved in SavedVariables\HomeTourFinder.lua when you /reloadui or log out.

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates.
The Elder Scrolls(R) and related logos are registered trademarks or trademarks of ZeniMax Media Inc.
in the United States and/or other countries. All rights reserved.
