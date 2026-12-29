![Fury's Guild Toolset](../docs/images/banner.png)

# Fury's Guild Toolset

**Website:** guides, videos and what's new. [toolset.furyous.me](https://toolset.furyous.me/addons/guild.html)

*This is the full guide. The [ESOUI page](https://www.esoui.com/downloads/info5063.html) has the short version. Download it there or in Minion.*

**AI disclosure:** This addon's code was written with the assistance of AI, working from my designs and direction. I test every release in game in my own guilds before it goes up, and I maintain it.  

**Credits**

- Guild history is read through **LibHistoire** by sirinsidiator (Artistic License 2.0).
- Settings pages use **LibAddonMenu-2.0** by Seerah and sirinsidiator.
- Right-click menus use **LibCustomMenu** by votan.
- Game API details from the ESOUI wiki and ZeniMax's ESO UI source code.
- Thanks to Dack for code review feedback on how guild history should be read.
- The zone tour (Recruit tab) is built from the idea of **AutoRecruit** by peniku8 and SirNightstorm. The code is my own; thank you for the idea.
- Guild bank restack is built from the idea of **Roomba** by Masteroshi430, Wobin, CrazyDutchGuy, Ayantir and silvereyes. The code is my own; thank you for the idea.
- The Guild Crier started as my own separate addon, "Fury's Guild Crier", and is now part of this toolset.
- License: free to use and share for noncommercial purposes under the **PolyForm Noncommercial License 1.0.0** (the LICENSE file on GitHub). Selling it, or any other commercial use, needs a separate license from me: send me a private message on ESOUI.

*Bank, roster, trader, recruiting, raffles and events. One window, your rules.*  
FURY'S ADDONS   [Account Sync](https://www.esoui.com/downloads/info5106.html)   |   [Armory Toolset](https://www.esoui.com/downloads/info5236-FurysArmory.html)   |   [Character Toolset](https://www.esoui.com/downloads/info5078.html)   |   [Command Center](https://www.esoui.com/downloads/info5131.html)   |   **Guild Toolset**   |   [Inventory Toolset](https://www.esoui.com/downloads/info5099.html)   |   [Quality of Life](https://www.esoui.com/downloads/info5115.html)   |   [Tank Toolset](https://www.esoui.com/downloads/info5134-FurysTankTools.html)  

**Video tutorial:** new to the toolset? See how everything works in my video. [Watch it on YouTube](https://www.youtube.com/live/Mu5XLmR2MXA).  

**Built for the leaders and officers who keep a guild running.** It watches your guild banks, rosters, trader and guild store, tells you when something needs your attention, and lets you deal with it in a click or two. It also helps you advertise, recruit, welcome new members, run raffles and fill your guild events from Discord sign-ups (sesh or any sign-up sheet).  

### Your first five minutes

1. Install the addon and the five libraries (see **What you need** below), then start the game.
2. Type `/fgt` in chat and press Enter. The report window opens.
3. The first time, the **Start here** guide opens too. Follow it. Each step has the real switches in it.
4. In the guide, tick the guilds you look after, then turn on what you want.
5. If the last step says something is waiting for a reload, click **Reload to apply**.

### Guided setup: Start here

Start here is a short guide with the addon's real switches in it. What you set in the guide is really set. It has 7 steps and takes about 2 minutes.

- It opens by itself the first time you open the report window.
- **Back**, **Next** and **Skip** are at the bottom. **Skip** goes to the last step. Click a dot to jump to any step.
- Nothing turns on by itself. Some switches are tagged **(suggested)** as a good first setup for an officer, but each one stays off until you click it.
- The first and the last step have a button for the intro video.
- The last step shows what is on and what is off.
- Want it again? Click **Start here** next to the window title, or type `/fgt start`.

The 7 steps:

1. **Welcome to Fury's Guild Toolset**: Running a guild is a lot of work. Guild Toolset watches your guilds, so you don't have to.
2. **Pick your guilds**: Tick the guilds you help run. Alerts come only from the guilds you tick.
3. **Guard the guild bank**: See who takes too much from the bank, and who joins only to empty it.
4. **Know your members**: Find members who went quiet. Cheer for the ones who stay.
5. **Grow your guild**: Three helpers for a busy guild. Turn on only the ones you use.
6. **Handy extras**: Small helpers that save time. Take them or leave them.
7. **You're set**: Good work. Here is what you turned on.

Nothing happens unless you switch it on. Auto-demote is the only thing that changes ranks.

### Get your data out of the game

ESO keeps your guild's records locked inside the game. Here, every tab has an **Export / copy** button: the member list, inactive members, bank alerts, hoppers, the watchlist, the bank and roster history, trader weeks and member sales all come out as text you paste straight into Excel, Google Sheets or Discord.

- **Everything starts turned off.**  Nothing runs, alerts, logs or mails until you turn it on, so you switch on only what you want. Updating keeps your settings as they were.
- **You stay in control.**  Nothing is done to a member without your click, unless you turn on auto-demote or automatic invites yourself. It never kicks or posts in chat on its own: chat text waits in the chat box for your Enter, and mails open for your Send unless you set that mail to send automatically.
- **Easy on the server.**  Guild history comes through **LibHistoire**, the way the ESO addon community asks. No polling. It reads history only in the guilds you tick, so LibHistoire has less to download.

### What you need

You need five small libraries. They are free, and the addon won't load without them. In Minion, search for each one and install it.

- **LibHistoire** (AddOn version 1112 or newer), by sirinsidiator. It downloads guild history.
- [LibAddonMenu-2.0](https://www.esoui.com/downloads/info7-LibAddonMenu.html) (version 43 or newer). It makes the settings pages.
- [LibFury](https://www.esoui.com/downloads/info5161-LibFury.html) (2026.12.21.07 or newer). It holds the look, pop-ups and settings windows that all Fury addons share.
- [LibCustomMenu](https://www.esoui.com/downloads/info1146-LibCustomMenu.html) (7.3.0 or newer), by votan. It makes the right-click menus.
- [LibAsync](https://www.esoui.com/downloads/info2125-LibAsync.html) (3.1.6 or newer), by votan, Sharlikran and Dack. It spreads the addon's work out so your game stays smooth.

The addon is made for keyboard and mouse. It is not built or tested for gamepad mode.

**Optional:** [Fury's Command Center](https://www.esoui.com/downloads/info5131.html) shows this addon's counts on its strip and a card in its window (applications, bank alerts, warn or demote due, inactive members, watched players, the raffle, anniversaries and trader sales). With its inbox turned on, this addon's alerts also leave a line there, so you can catch up on what happened while you were away.

## At a glance

*Every part has its own tab in the report window and its own section below.*  

- **Bank alerts:**  Catch members who take more than your rules allow. Warn, demote or remove them from one menu.
- **Members:**  Your whole roster with everything the game's roster shows (status, alliance, rank, location, class, level) plus time in guild and time at rank, and everyone who has been gone too long for their rank.
- **Hoppers:**  Spot people who join, empty the bank and leave, and keep a watchlist across all your guilds.
- **Bank report:**  After a bank robbery, everything one member took and put back, with when they joined and left, ready to copy for Discord, another guild leader or a ZOS ticket.
- **Restack:**  One button at the guild bank puts part stacks back together to free bank slots. Your own items stay yours.
- **Guild bank junk:**  Right-click junk in a guild bank to mark it; one button takes it all out and deconstructs, sells or destroys it.
- **History:**  The game's guild history for your ticked guilds at once, with search, dates, and what was taken and what came back.
- **Guild:**  The game's guild screens in one tab: message of the day, About us, your Guild Finder listing, and ranks and permissions.
- **Trader:**  Weekly trader results, what each trader really cost, what each member sold, and Trader bidding: your own list of traders and amounts, a key that takes you to the next one, and a check that your bids went in.
- **Crier:**  A clickable menu of ready-made guild, zone and whisper messages.
- **Recruiting:**  Up to five saved zone ads you can rotate, a zone tour, a scoreboard of the zones and ads that bring in members, a log of every guild application with one-click accept, invites from whispers (by click, or automatic if you turn it on), and welcomes for new members.
- **Raffle:**  Tickets bought with bank deposits or mailed gold (or given as gifts), numbers that never move, a random draw with an on-screen draw show, and the winners ready to post.
- **Events:**  Read Discord sign-ups (sesh or any sheet), see who showed up, fill the empty slots, and mail the week's events to the guild.

## Getting started

1. Install the five libraries (see **What you need** above). The addon won't load without them.
2. Log in and type `/fgt`. The first time, the **Start here** guide opens with the window. Later: click **Start here** next to the window title, or type `/fgt start`.
3. In the guide, tick the guilds you look after. Bank, hopper, inactivity and bank space alerts only happen in these.
4. Turn on the features you want, a few at a time. Rest your mouse on one to see what it does.
5. In the **Catch bank theft** and **Who went quiet** steps, pick a guild and set its basics: the bank warn and demote levels, and the days offline for each rank. Each guild's full rules are on the Guild rules settings page. **Copy rules from** gives a guild the same rules as another in one click.
6. Set up LibHistoire so it downloads only the history you use (see **Set up LibHistoire** below). The last step of the guide points here.
7. At the end, if something waits for a reload, click **Reload to apply** (it asks first). Closing Guild Toolset settings with such a change asks too.
8. Each feature has its own tab. A tab with nothing to list yet tells you what it is for, and its **Set up** button opens that feature's settings.

Every choice in the guide is also in Guild Toolset settings (`/fgtsettings`), with all the details.

## Set up LibHistoire

**LibHistoire** (by sirinsidiator) downloads guild history for every addon that uses it. Out of the box it downloads every guild and category some addon reads, and each server request can take minutes. Tell it to download only what you use and the history that matters to you stays up to date much faster. This is recommended, not required.  

1. Open the game's Guild window (**G**) and its **History**. LibHistoire's status window opens beside it: your guilds at the top, the selected guild's history categories below.
2. Click a guild in LibHistoire's window, then the gear icon at the right end of a category's row, then **Request Mode**. **Automatic**: it downloads while an addon reads that category. **Force off**: it never downloads. **Force on**: it always downloads, even with no addon reading it (not needed for this Toolset).
3. In the guilds you look after (the ones you ticked in the Start here guide), keep **Roster**, **Bank Items**, **Bank Gold** and **Trader** on **Automatic**. The Toolset reads these four: Roster for Members and Inactive, join dates, welcomes, hoppers and member anniversaries; Bank Items and Bank Gold for bank alerts, auto-demote and the History log; Bank Gold for the raffle; Trader for the Trader and Member sales tabs.
4. Set **Unlocks**, **Customization** and **Alliance War** to **Force off**. The Toolset only reads them when you pick that category on the History tab (the **All** list leaves them out), and with Force off those views show what LibHistoire has already saved.
5. In guilds you don't look after, set every category to **Force off**, unless another addon of yours needs it (an addon that tracks prices may read **Trader** in your trading guilds). The Toolset reads no history in a guild you haven't ticked, so it never asks LibHistoire for those.
6. LibHistoire saves these choices **for each account**. Do it once on every account you play.
7. **Catching up:** Automatic categories catch up by themselves after time away (after a long break it can take a while; LibHistoire's window shows how far along it is). A category on **Force off** gets no new history; a crossed-out eye next to its name in LibHistoire's window shows it. Set it back to **Automatic** when you want it again, and it catches up by itself.

## Finding your way around

**The report window**

- The tabs are grouped by job: the top row is the guild, your people and your trader (Guild, Members, Inactive, Recruit, Events, Raffle, Trader), the bottom row is the bank and communications (Bank, Bad Guys, History, Communications).
- A tab whose feature is turned off has a dimmed name. Open it for what it does and a **Set up** button that opens that feature's settings.
- **Right-click any row** for what you can do with it: whisper, mail, set rank, kick, dismiss and more. The line at the top of each tab reminds you.
- On every tab, a member's right-click menu ends with **Kick** and **Kick and blacklist** when they are in your guild, you are allowed to remove members and their rank is below yours. Where they are not a member, you get **Blacklist in (guild)** for each guild whose blacklist you can change. Both ask first. If they are in more than one of your guilds, each guild gets its own line.
- To copy someone's @name, right-click their row > **Copy @name**. The name shows up selected in a small window; press Ctrl+C.
- Right-click a member's row > **Travel to @name** jumps to them (like the game's Travel to Player), and **Visit @name's Primary Residence** takes you to their main house. Hover a menu option to see what it does.
- **Hover** over any button, tab, column header or row for a short tip or the full details.
- The small icons in the title bar are your other Fury addons: left-click one to open that addon, right-click for its settings.
- Click a column header to sort, and again to reverse. Tabs with a search box have a small X to clear it.
- Guild and Rank drop-downs take several ticks. On Members, Bad Guys and Applications, Ctrl-click or Shift-click picks several rows; the **N selected** button acts on all of them (asks first, one at a time).
- **Export / copy** copies with tabs between the columns, so a spreadsheet splits it into columns by itself.
- The gear at the top right opens the settings for the tab you're on (for example the Crier page on the Communications tab, the Guild rules page on Members). Tabs without settings of their own open the main page.

**The settings pages**

- Esc > Settings > Add-Ons, or `/fgtsettings`. There are six pages, all starting with "Fury's Guild Toolset":
- **Fury's Guild Toolset** (main page): four groups of boxes. Set up first (1. Guilds to get alerts from, 2. First scan and rescan), Bank, Members and trader, and Pages of their own, with a button that opens each of the other pages.
- **- Guild rules:** a **Rules for (guild)** box for each ticked guild, with the same ten numbered parts in every box, and Rescan alerts at the top.
- **- Recruiting**, **- Raffle**, **- Events** and **- Crier:** everything for those features.

**Commands**

The old names (`/gt`, `/gtsettings`, `/crier`) still work.

- `/fgt`: open or close the report window.
- `/fgt start`: open the Start here guide.
- `/fgt guild, bank, badguys, history, members, inactive, trader, sales, auto, recruit, raffle, events, crier`: open that tab.
- `/fgtsettings` (or `/fgt settings`): open the settings.
- `/fgt report @name`: open the Bank report for that member.
- `/fgt tour`: start or stop the recruiting zone tour.
- `/fgt raffle add @name 3 (reason)` and `/fgt raffle remove @name 3`: change someone's raffle tickets by hand.
- `/fgt congrats`: put the next member anniversary congratulation in chat.
- `/fcrier`: the Guild Crier menu. `/fcrier next` posts the next message, `/fcrier reset` restarts the rotation.
- `/fgt status`: how much history has loaded per guild, and the biggest withdrawers. `/fgt guilds`: which guilds have alerts on.
- `/fgt reset`: rebuild the alerts from the logged history with your current settings (what you already did is kept). `/fgt reset full`: wipe the log and trader totals and download the look-back period again (settings and watchlist are kept; it asks first, because it reloads the UI).

**Keybinds**

- Press Esc, click **Controls**, then click **Fury's Addons**. Under **Fury's Guild Toolset** there are 12 keys: open or close the report window, open or close the Crier menu, post the next Crier message, put the zone ad in chat, start or stop the zone tour, travel to the next ready zone, switch to the next saved ad, put the next anniversary congratulation in chat, travel to the next trader on your list, restack the guild bank, clear out marked guild bank junk, and deconstruct guild bank junk at a crafting station.

## Guild tab

*The guild as a whole, like the game's Guild home, Guild listing and Ranks screens. One guild at a time (Guild drop-down).*

- **View: About us and MOTD:** read and edit the message of the day and About us. **Save** asks first. **Post MOTD in guild chat** puts it in the chat box for you to send. A line shows members, trader, claimed keep and pending applications. With a keep claimed, **Release keep ownership** opens the game's own confirm.
- **View: Guild finder listing:** every field of the game's Guild listing screen (listed or not, focus, activities, roles, personality, language, minimum CP, play hours, headline, recruitment message). **Save listing** asks first and saves everything at once. **Copy listing from** fills the form from another of your guilds. **Put guild link in chat** adds the game's clickable guild finder link.
- **View: Ranks and permissions:** pick a rank in the **Rank** drop-down to see every permission it has, each with a check box. Click a permission to turn it on or off for that rank. **Edit rank** renames the rank, changes its icon, moves it, adds a rank below it or deletes it if nobody holds it. Every change asks first, then saves all ranks at once, like the game. **Export / copy** gives every rank against every permission.
- Each part needs the same rank permission as in the game (Edit Message of the Day, Edit About Us, Edit Recruitment, Edit Guild Permissions, Release AvA Resource). Without it, the boxes are read-only.
- Also new on other tabs: Bad Guys rows have **Edit blacklist note** and **Remove from blacklist**; Recruit > Applications has **Cancel invite** on invites not answered yet; Members has **Make guild master** for the guild master, on someone one rank below (asks twice).
- Communications > Guild mail has a **View** drop-down: **Active mails** (every guild mail still out, with Read, Edit, Copy and Delete on each row), **Create a new message** (write and send any guild mail to the ranks you pick) and **Weekly events** (the sesh calendar mail). **Edit** opens a mail that is out; **Replace mail** then sends the changed one and deletes the old one, because the game can't change a mail after it is sent. Everyone gets it as a new mail.

## Bank alerts

*Catch members who take more from the guild bank than your rules allow.*  

**Turn it on**

- In Guild Toolset settings, tick your guilds under **Guilds to get alerts from** and turn on **Bank alerts > Enable bank alerts**, and reload. (The Start here guide has the same switches.)
- On the **Guild rules** page, set each guild's limits with the **Items: warn at**, **demote at** and **kick at** sliders: X stacks per day (0 = never). Demote starts at 50; warn and kick start turned off.
- Tick the ranks of your bankers and restocking officers under **Ignore these ranks** (one checkbox per rank of that guild), and add bank alts under **Ignore these @names**. The top 2 ranks are ticked from the start.
- Optional: gold withdrawals, with their own **Gold: warn at**, **demote at** and **kick at** sliders (all start at 0, which means gold is not watched), counting items instead of stacks, or a rolling window of hours instead of midnight to midnight.

**Use it**

- You get a chat and on-screen alert as it happens while you're online, and a summary at login.
- The **Bank** tab (`/fgt bank`) lists everyone over a limit: how many stacks and items they took, and how many came back. Alerts you haven't looked at yet are marked **NEW**; the tag goes away when you leave the tab or close the window, or with **Mark seen** (right-click) or **Mark all seen**. Seen alerts stay in the list until you deal with them. Hover for the full item list.
- Right-click an alert for **Whisper**, **Mail**, **Warn** (by whisper or mail), **Demote**, **Set rank**, **Add to guild note**, **Kick**, **Kick and blacklist** and **Dismiss**. Anything that changes the guild asks first.
- Warn and Demote open a filled-in message: the date, what they took, and your bank rules (from the Crier's "Guild Bank 101" message unless you write your own). Every text can be changed in the guild's rules.

**Good to know**

- A stack put back whole within 72 hours (adjustable) doesn't count. A partly used stack still counts. An alert that drops under every limit once stacks come back (for example after someone restacks the bank) leaves the list by itself.
- Deposits never count, so stocking the bank never triggers anything.
- The first time, the addon looks back 30 days (change it with **First run: look back**, up to 365 days, before a guild is first read). Old withdrawals show up as alerts to review; nothing is done to anyone for them.
- After changing limits, click **Rescan alerts** (main page) or type `/fgt reset`.

## Auto-demote and the Auto tab

*Optional: let the addon demote someone the moment they reach a guild's demote limit.*  

**Turn it on**

- On the **Guild rules** page, in that guild's rules, turn on **Auto-demote at the demote threshold**. Each guild is separate.
- Optional, in the same place: **Send the demotion mail automatically** and **Note the reason in their guild note**.
- Optional, on the main page under **Automatic actions**: **Alert window for auto-demotes** (a big window that stays until you close it). **Test the alert window** shows you what it looks like.

**Use it**

- Each auto-demote is explained in chat: old and new rank, the rule they hit, and each withdrawal.
- **History > Auto** (`/fgt auto`; Show, Guild and search narrow it) keeps everything the addon did by itself, with the reason: auto-demotes, demotion mails and hoppers added to the watchlist. It shows whether the server confirmed the new rank and the mail. If a mail failed, right-click to send it.

**Good to know**

- Only withdrawals after you turn it on count. It never touches anyone at or above your rank or on your ignore lists.
- At most 5 per session over all guilds (change it under **Bank alerts**).
- Kick and blacklist always need your click. The addon never kicks anyone by itself.

## Members and Inactive

*See your whole roster, and who has been offline too long.*  

**Members tab**

- `/fgt members`: every member's rank, time in guild, time at rank, last online and guild note (hover a row for their last promotion). Join and rank dates come from all the roster history LibHistoire has saved for the guild and from the toolset's own History log (the first time, reading it can take a minute); anyone who joined or got their rank before the oldest history it has shows **before** that date. Drop-downs pick **Show** (Everyone, Online or Offline), **Rank**, **Group** and **Guild**; search and sort. Offline members are drawn a bit faded, so the ones online now stand out. **Add member** opens the game's guild invite box. **Show: Removed** lists people who left or were kicked, with the rank they had then; when one of them joins again, right-click them for **Give back old rank** (asks first). Members and inactivity settings can also put a chat line up when they come back. Returning members show in gold with the game's returning player icon for 14 days (also former members who apply, on the Recruit tab's Applications view); the Recruit tab's **View: Removed** shows the same Removed list.
- Right-click a member to whisper or mail them, **Invite to group**, **Invite to Tales of Tribute**, **Add friend**, **Edit note** (the game's own note box), **Promote**, **Demote**, **Set rank**, **Kick** or **Kick and blacklist**. Each rank change and kick asks first.

**Turn on inactivity alerts**

- On the **Guild rules** page, in each guild's rules, turn on **Inactivity alerts**.
- Set the limits: officers 30, members 21, recruits 14 days offline to start with. For each rank, pick which limit applies, or no check.
- Optional, on the main page under **Members and inactivity**: **Alert at login** tells you how many are over the limit.

**Member anniversaries**

- Turn on **Member anniversaries** on the main settings page (or in the Start here guide) and reload. It starts turned off.
- When a member of a guild you get alerts from reaches 30, 90 or 365 days in the guild (your own list of days, plus every year after if you like), a congratulation goes in that guild's chat box for you to press Enter. While you're typing you get a [Say congrats] link instead.
- Rather pick the moment yourself? Turn off **Put it in the chat box by itself**: you get one chat line with up to 3 [Say congrats] links you click one at a time (once per login), and **Ding when one is waiting** plays a short sound with it.
- By default it waits until the member is online, so they see it. Waiting congratulations are on the **Anniversaries** button on the Members tab (the Command Center tile opens that list), and `/fgt congrats` (or a keybind) puts the next one for someone online in chat. A name stays on the list until your own line naming them shows in guild chat, so pressing Esc loses nothing.
- Write your own message: `{member}`, `{guild}`, `{time}` ("30 days" or "1 year") and `{days}` are filled in.
- **Each guild has its own days and message:** Guild rules page > that guild > **10. Member anniversaries** (days, **Every year after that too**, message). What you had before carries over to every guild. To leave a guild out, empty its days and untick **Every year after that too**.
- Join dates come from roster history (Time in guild on the Members tab), so members who joined before your oldest roster history are left out. A milestone counts on the day or up to 3 days later, and each one is offered once.

**Inactive tab**

- `/fgt inactive`: members over the limit for their rank, how long they have been in the guild, and how many guild slots each guild has open (out of 500).
- Right-click for a **"we miss you" mail**, a blank mail, **Edit note**, **Promote**, **Demote**, **Set rank**, **Kick**, **Kick and blacklist** or **Dismiss**. A dismissed member comes back if they go over the limit again after logging in.
- Tip: pick Rank: Recruit and sort by Offline to go through recruits from most to least inactive.

**Good to know**

- The game doesn't store when someone got their rank, so rank dates come from roster history. Older changes show as "since before (date)".

## Kick and blacklist mails

*Optional: mail people why they were removed.*  

**Turn it on**

- On the **Guild rules** page, in each guild's rules under **Mail when you kick or blacklist**, turn on **Mail members kicked for inactivity** and/or **Mail members you blacklist**, and edit the texts if you like.

**Use it**

- **Kick** on the Inactive tab mails them why (days offline and their limit) and that they're welcome back if they return to the game.
- **Kick and blacklist** or **Blacklist** on any tab opens a confirm window with a reason box, filled in for you. The reason becomes their blacklist note and goes in the mail.
- The **Send mail** button in the confirm window skips the mail for one person. Hover it to read the mail. The mail goes out after you click Confirm, with normal postage.
- In the **kick mail** text: `<<1>>` is their @name, `<<2>>` the guild, `<<3>>` the days offline and `<<4>>` their limit.
- In the **blacklist mail** text: `<<1>>` is their @name, `<<2>>` the guild and `<<3>>` the reason.

## Bank hoppers and watchlist

*Spot people who join, empty the bank and leave.*  

**Turn it on**

- Turn on **Bank hoppers and watchlist > Enable hopper report** (main settings page).
- On the **Guild rules** page, set how soon a leave counts (48 hours to start with), and optionally **Add hoppers to the watchlist automatically** and **Alert when a watched or blacklisted person joins**.

**Use it**

- The **Bad Guys** tab (`/fgt badguys`) is one list, one row per person. **Level**: **Blacklisted** (the game's blacklist of those guilds), **Hopper (new)** (joined and left within your limit) or **Watch** (your own watchlist, shared by all your guilds, blocks nothing). **Blacklisted by** names the officer who blacklisted them (one name per guild), read from the guild history and kept for good; it says unknown for anyone blacklisted before the history saved on your PC starts. **Note** holds blacklist notes, hops and your watch reason. **Show**, **Guild** and the search box narrow the list.
- Right-click to dismiss a hop, watch, whisper, mail, kick or blacklist. Blacklisting fills in the hopper note or watch reason. **Blacklist all new hoppers** does them all, asking once.
- You get an alert when someone watched or blacklisted joins one of your guilds.

## Bank report

*After a guild bank robbery: everything one member took from and put in the bank, ready to post in Discord, send to another guild leader or attach to a ZOS ticket.*  

**Use it**

- Right-click a member in any tab > **Bank report for @name**, or type `/fgt report @name`. Nothing to turn on.
- The top shows when they joined and who invited them (or accepted their application), when they left or were kicked and by whom, how long they were in the guild, and their rank.
- Four boxes add it up: items taken, put back, gold taken and what they deposited and the time span.
- Every event with whether it was put back, or **View: by item**.
- **Covers** starts at "since they joined". Also: the last 7, 30 or 90 days, everything there is, or dates you pick.
- **Copy report**: the whole report for a ZOS ticket, another guild leader or a spreadsheet. Every time is in your time and in UTC, numbers are plain, and the columns are split by tabs (shown as | on screen).
- **Copy for Discord**: a short post with the items added up and the times as Discord time codes, so every reader sees their own time. Each part is one Discord message, under 2,000 characters.
- **Kick or blacklist...** (**Blacklist...** once they left) opens the usual window that asks first.

## History

*The guild history of your ticked guilds in one place, laid out like the game's own guild history, with search, dates and the put back matching added.*  

**Turn it on**

- Turn on **History log and export > Keep a history log** (main settings page). Roster, bank item and bank gold events are kept 90 days to start with (up to 40,000).

**Use it**

- `/fgt history` opens it. The **Category** drop-down at the bottom picks **All**, then **Alliance War, Auto, Bank gold, Bank items, Customization, Roster, Trader** or **Unlocks**.
- The drop-downs next to it pick:

- **Type**: the game's own subcategories (Deposits, Withdrawals, Hired trader) and finer ones, like Joined, Kicked, Promotions and demotions, Kicks and blacklist, or **Withdrawals not put back**.
- **When**: today, the last 24 hours, 7, 30 or 90 days, everything kept, or **Pick dates...** for exact dates on a calendar.
- **Guild**: one guild or all of them at once.
- **View**: **Events** (one row each), **Taken / put back** (bank items summed up per member and item: taken, put back, kept), **By member**, **By day** or **By seller** (Trader).
- **Quick views**: one click for common questions, like "Withdrawals not put back (7 days)", "Joined (7 days)" or "Trader bids and hires".

- Each category shows its own columns, like the game: **Trader** shows seller, buyer, item, price and tax (and **View: By seller** totals them per seller); **Unlocks**, **Customization** and **Alliance War** show the game's own words. **View** only offers what fits the category.
- The search box finds a member, the member it was done to, an item, a rank or a trader.
- Click a column header to sort. Right-click a row to whisper or mail them, see all their history, add them to the watchlist, open Bank alerts, or kick them.
- **Bank items** matches every withdrawal with what the same member put back within the guild's put back time: "returned after 4m", "returned 3 of 5" or "not returned".
- The top line always says what you are looking at and how far back the log goes. **Export / copy** gives you exactly the rows shown.
- Roster, bank items and bank gold deposits and withdrawals come from the Toolset's own log, so they go back further than the game keeps them. **Trader**, **Unlocks**, **Customization**, **Alliance War** and hired trader bids and heraldry are read from LibHistoire's saved history when you pick that category and are not copied into your saved file (trader sales alone can be thousands a week). If LibHistoire hasn't downloaded a category for a guild yet, the top line says so; **Quick views > Reload from LibHistoire** reads it again.
- **Gap check:** events LibHistoire skipped are added from the game's own guild history.
- The log is saved as one line per event, so even a full log keeps your saved file small. If you update from a version before 1.28.0, your log is moved over at your first login, every event is checked, and the old copy stays as a backup for 7 days (**History log and export > Remove old log backup** removes it sooner).

## Bank space

*Know when a guild bank is getting full.*  

**Turn it on**

- Turn on **Bank space > Alert when a guild bank is nearly full** (main settings page). Each guild's alert level (90% to start with) is on the **Guild rules** page.

**Use it**

- Open each guild bank once. The game only shows how full a bank is while it's open, so the count updates every time you open it.
- The **Bank** tab has a line per bank: space, today's withdrawals, last restack (also a Command Center tile).

## Guild bank junk

*Mark junk in a guild bank, then clear it all out with one button.*  

**Turn it on**

- Turn on **Guild Toolset settings > Guild bank junk** (main settings page). It starts off.
- Works in guilds where your rank can take things out of the guild bank. Keep 2 bag slots free while it runs.

**Use it**

- In a guild bank, right-click an item and pick **Mark as guild bank junk**. The mark is for the item's name: every item called the same counts (any trait, weight or quality, every writ of that kind), also ones put in later. Right-click it again to unmark it. **Unmark all** is in the settings box.
- A **Clear guild bank junk** button shows on the key strip at the bottom of that guild bank, with how many marked stacks it holds. It asks first and says what will happen to each stack, then takes them out one at a time.
- Items that can be deconstructed wait in your bag. At your next crafting station or deconstruction assistant that can take them, a **Deconstruct guild bank junk** button shows on the key strip.
- Items a merchant buys are marked as junk in your bag, so they sell with the rest of your junk.
- Anything else is destroyed.
- Both buttons can get a key in Controls > Fury's Addons > Fury's Guild Toolset.

**Good to know**

- Each stack taken out shows in guild history as a withdrawal by you.
- Items you carry (bag or craft bag) are never touched: what comes out of the bank is split off on its own before it is marked or destroyed. If it can't be split off, it stays in your bag and chat names it.
- If the bank closes, it stops and names in chat anything from the bank still in your bag.

## Guild bank restack

*Put part stacks of the same item back together, so a guild bank holds 1 full stack where it held 3 small ones.*  

**Turn it on**

- Turn on **Guild bank restack > Restack button at the guild bank** (main settings page). It starts off.
- Works in guilds where your rank can both take out and put in at the guild bank. Keep 2 bag slots free while it runs.

**Use it**

- Open a guild bank. A **Restack** button shows on the key strip at the bottom, with how many items and stacks can be put together (when there is nothing to restack it reads "Nothing to restack: rescan", and a click checks the bank again). Click it, or give it a key in Controls > Fury's Addons > Fury's Guild Toolset.
- It asks first, then works one item at a time with a small progress window. When it ends, the window shows a summary: items restacked, stacks joined, the bank's free slots before and after, and slots freed. **Stop** finishes the item in hand, so nothing from the bank stays in your bag.

**Good to know**

- The game can't move items inside a guild bank, so each item is taken out into your bag and put back as full stacks. Every move shows in guild history as a withdrawal and a deposit by you. Bank alerts count a stack put back whole as returned.
- Items you carry (bag or craft bag) stay yours: only what came out of the bank goes back in.
- If the bank closes, it stops and names in chat anything from the bank still in your bag.

## Trader and Member sales

*Weekly trader results, and what each member sold.*  

**Turn it on**

- Turn on **Trader and sales > Keep weekly trader and bank totals** (main settings page). 12 weeks are kept to start with (up to 52).

**Trader tab**

- `/fgt trader`: for each guild and trader week (from the Tuesday trader change): your trader, sales and tax, what the trader really cost (every bid marked won or refunded), revenue against cost in green or red, and gold in and out.
- **View** picks the list: Weeks, Traders (did each trader's revenue pay for it), Sales per day, This week vs last, Projected week, Average sale and sellers, Top sellers, Top items, Top buyers and Sales by hour. Click a column header to sort, use the search box to filter, and **When** to pick the weeks. Items and buyers are kept for the last 4 weeks, only for the guilds ticked in the guild settings.
- The top line shows your current trader, today's sales and tax, the bank gold and when traders change next.

**Trader bidding (Trader > View: Bids and Bid history)**

- **View: Bids** is your own list of traders to bid on, next to the bids the game says are in this week (the same list as the game's View weekly bids). You pick the traders, their order and your amounts; Guild Toolset never suggests any of them. **Add trader** picks from every guild trader by zone; right-click a row to type your planned amount, move it up or down, port there or take it off.
- The **Note** column only checks that the bids went in as planned: not in yet, under or over your plan, two bids at the same amount, or a bid that's in but not on your list. The top line says when bidding closes, how many planned bids are in, the gold they hold and whether the bank (as last counted) covers the rest.
- **Check bids** asks the game again and says in chat how the bids stand. **Next trader** (also on a key) takes you to the first trader on your list with no bid in yet or a bid under your plan: free ports first (group, guild, friends), and it asks before a port that costs gold.
- **View: Bid history** shows every trader your guild bid on in the kept weeks: how often the bid won, lost (that trader went for more) or was never opened (a higher bid of yours won first), the latest amount that won there and the highest that lost. **Show** picks all, lost, not opened or won.
- **Trader bidding** settings (all off at first): say your planned amount in chat when you talk to a trader, fill it in the game's bid box (you still press Bid), and a small alert when bidding closes within 24 hours and planned bids are missing.
- The trader list was written by hand from public game knowledge; a trader in a newer zone is learned the first time you talk to it. Port also notes how far each trader stands from the wayshrine you arrived at.

**Member sales (Trader > View)**

- `/fgt sales`: what each member sold in the guild store and the tax it earned, for one week or all stored weeks.
- Right-click to whisper, mail (sellers get a filled-in congratulations note), shout them out in guild chat, or kick them. **Post top ten** puts the top sellers in the guild chat box.

## Guild Crier

*A clickable menu of ready-made guild, zone and whisper messages.*  

**Use it**

- `/fcrier` (or the Communications tab, Saved messages, or a keybind) opens the menu. Click a message to put it in the chat box, then press Enter.
- `/fcrier next` (or a keybind) posts the next message in the rotation. The rotation goes through your list and nothing is left out or bunched up: a message comes back after all weights added up divided by its own weight (weights adding up to 40: weight 1 about every 40 posts, weight 2 about every 20), never in a row. A message you add comes up once soon, then waits its turn like the others. It remembers its place between reloads, logins and characters, and a reminder message you didn't send comes back at the next reminder.

**Set it up**

- Everything about a message is on the **Communications** tab, **Saved messages**. Replace the sample messages and the 19 tips for newer players with your own: **Edit** opens a message beside the list (text, section, channel, rotation, move, copy, delete), **New message** or **Add message** starts one, and the **Section** menu renames, moves, prefixes or deletes a whole section.
- Optional: a **Rotation reminder** every X minutes. It keeps its timing across logouts and reloads.
- Changes are in the menu and the rotation as soon as you click **Save**, without a UI reload. The **Crier** settings page holds the options for all messages: guild, pop-out menu, reminder, and import or reset of the starting list.
- Updates never replace your messages. **Import new tips** adds tips from a newer version.

## Recruiting

*Advertise in zones, invite, and welcome new members. Every part is off until you turn it on.*  

**Set it up**

- Open the **Recruiting** settings page (or the button under Recruiting in `/fgtsettings`).
- Pick the guild you recruit for, write up to five zone ads for each guild (`{guild}` becomes the guild's name), and turn on the parts you want.

**Saved ads**

- Save up to five zone ads per guild and pick the **Ad in use**. **Switch ad** on the Recruit tab, or its keybind, moves to the next one.
- **Switch ads by themselves** rotates for you: the next ad after every post, or the next ad each time you start the tour. Empty ads are skipped.
- Posting any of your saved ads by hand counts as an ad post too.

**Applications log**

- Turn on **Keep a log of guild applications** on the Recruiting page. **View: Applications** on the Recruit tab (or a click on Applications on the status bar) lists every application: @account, character, level, what they wrote, when they applied, and what happened (accepted, declined, blacklisted, withdrawn, expired, joined later) and by whom.
- Right-click a row: Accept (one click), Decline (asks first, with your message and a box to blacklist them), Whisper, Mail, Blacklist. Filters, Accept all pending (asks first) and Export / copy at the bottom.

**Recruit scoreboard**

- Turn on **Turn on the recruit scoreboard** on the Recruiting page. It counts your ad posts and the new members they bring in.
- A join counts for your ad in one of two ways. Zone match: you posted it in the zone the new member is in, within 30 minutes before they joined (you can change it). By time: you invited them or accepted their application, and it was your last post within those minutes before they first whispered you or you invited them, even if they accept hours later. Other joins are counted separately.
- **View: Scoreboard** on the Recruit tab lists your ads and zones, best first: posts, joins, how each join was credited (zone match or by time) and how many posts each join took. Hover over a row to see who joined. Right-click an ad to use it. Change an ad's words and the new wording gets its own score, so you can see which one works.
- The zone list also shows each zone's joins. It covers the last 30 days to start with (up to 90).

**Auto recruit** (zone ads and the zone tour)

- **Put ad in chat** (a button on the Recruit tab, or a keybind) puts your ad in zone chat; press Enter. That zone then goes on cooldown (15 minutes to start with, up to 4 hours), and posting there too soon asks first.
- **Start tour:** each time you press Enter on your ad, you travel to the next ready zone, through a guildmate, a friend or a house you own there, and the ad is waiting when you arrive. Nothing moves until you post. If a jump fails, it tries the next person, then the next zone. If you're in combat, it waits until combat clears and then travels.
- The **Recruit** tab (`/fgt recruit`) lists every zone as ready or on cooldown. Right-click one to travel there, clear its cooldown or leave it out of the tour. **Reset zone timers** at the bottom of the tab (or right-click any zone) clears the cooldown on every zone at once, after asking.

**Invites and leads**

- Right-click a name in chat for **Invite to (guild)**.
- **Whisper leads:** when someone whispers a keyword (inv, invite, join, guild to start with), you get an [Invite] link and a row on the Recruit tab. Nobody is invited without your click, unless you tick **Invite automatically** (off to start with): then the invite goes out right away, with a chat line saying who was invited. One invite per person; whispering again within 10 minutes doesn't send another.
- **Join notices:** who joined, how many slots are left, and a warning when the guild is nearly full or has no trader.

**Welcomes**

- Pick a guild under **Welcome settings for**, tick **Welcome new members in this guild**, and write its welcome message and mail. Each guild has its own.
- Someone who joins while you're online gets the welcome in the guild chat box; press Enter. Someone who joined while offline gets a welcome mail that opens for you to send (or goes out by itself, if you turn on **Send the welcome mail automatically**).
- Mails that go out by themselves wait for other addons that use the mailbox (like Writ Crafter taking hireling mails) to finish, and are tried up to 3 times before you are told one failed.

**Status bar**

- Optional: a small bar you can drag anywhere, with zones posted (for example 5/23), the saved ad in use (click it to switch ads), pending applications and whether whisper leads are listening. Show it during the zone tour or always.

## Raffle

*Sell raffle tickets for gold and draw the winners. Works without a guild too, for housing, fashion or other groups.*  

**Set it up**

- Open the **Raffle** settings page (or the button in the Raffle box of Guild Toolset settings, `/fgtsettings`) and turn on **Turn on the raffle**; reload when asked.
- Pick the raffle guild (or "(no guild)" for mail only), and whether **guild bank deposits**, **mailed gold** or both buy tickets.
- List the prizes, one per line: the first goes to the winner of draw 1, and so on. Set the ticket price, winners, one win per person, an optional limit per person, and when sales start and end: **Pick start date and time** and **Pick end date and time** open a calendar where you click a day and set the time.

**Run it**

- On the **Raffle** tab (`/fgt raffle`), click **Start sales now** (or let your start time arrive). The tab counts down to the end.
- The top line keeps a running total: tickets sold, the number of buyers and the gold paid for them.
- **Announce in guild** puts the announcement in the guild chat box; **Text for Discord** gives you text to paste into Discord, with one line per holder with their ticket numbers. Both include the running totals, and so do the winners posts.
- Each deposit or mail buys its amount divided by the ticket price; the rest is dropped (with 1,000g tickets, 5,600g buys 5). Plain donations count too.
- For mailed gold, open your mailbox: each gold mail is counted once and printed in chat. Open it once more after sales end.
- Gold mailed to you counts for whoever mailed it. When you then put that gold in the guild bank, your deposit buys you no tickets until all the mailed gold is passed on: with 100,000g mailed to you and 101,000g deposited, 1,000g is yours. The top line shows what you have passed on and what you still hold.
- Ticket numbers never change once someone has them. New tickets always get the next numbers after everyone else's, so someone who buys again later holds numbers spread through the list. Tickets you remove by hand take that person's highest numbers out of the draw.
- Right-click a buyer and pick **Add tickets...** or **Remove tickets...**, type how many, and confirm; or leave them out of the draw. To give tickets to someone who hasn't bought any (a helper, say), right-click them on the **Members** tab and pick **Give raffle tickets...**. Every change is logged.

**Draw the winners**

- When sales end, click **Draw winners** (or **End and draw now** while sales run). Each draw picks a random ticket.
- **Ending soon** (raffle settings, starts turned off): a pop-up once per raffle when its sales enter the last hours you pick (12 by default), so you can remind the guild.
- **Ticket confirmations** (raffle settings, starts turned off): a mail to each ticket holder saying their order was received, whether they paid by bank deposit or by mail, with how many tickets they hold, their numbers and when sales end. **Send confirmations** at the top of the Raffle tab mails everyone who hasn't had one for all their tickets yet: it asks first, then sends them one at a time in the background (about one every 15 seconds, normal postage); click it again to stop. The Result column shows who is confirmed. **When a payment arrives** picks what happens for each new payment: nothing (you use the button), a chat line with a **[Mail confirmation]** link that opens the mail for you to press Send, or **Send it automatically**. Right-click a buyer to mail one confirmation or mark them confirmed by hand. The subject and text are yours to change.
- **Draw show** (in the raffle settings, starts turned off): **Draw winners** opens the show window waiting, with nothing drawn yet, so it can sit on screen (or on stream) until you are ready. **Start** draws the winners; then the window counts down, spins through the buyers' names and reveals each winner with a fanfare, one at a time, with a word line (READY, COUNTDOWN, DRAWING, WINNER) and a ticked box for each winner shown. **Next winner** starts the next one. **Full screen** covers the whole screen for streaming, and **Restore window** brings the window back, at any time, even mid-show (Raffle settings > Draw show: open in full screen remembers your choice). Closing the show before Start draws nothing. The report window steps aside during the show so it doesn't give the winners away on stream. **Replay draw show** on the Raffle tab plays it again. **Rehearse draw show** (Raffle tab, raffle settings, or `/fgt raffle rehearse`) opens the same way; its Start picks pretend winners, so you can try it (and full screen) before going live: nothing is drawn, saved, posted or mailed.
- **Winners to guild chat** and **Winners for Discord** post the results. Right-click a winner to mail them their prize, or to draw a replacement if they can't take it.
- **New / other raffles > New raffle** puts the finished raffle away and opens the settings for the next one.

**Several raffles at once**

- **New / other raffles > Add another raffle to sell at the same time** gives you another raffle with its own prizes, price, times, draw and posts. The same button switches between raffles.
- Raffles in different guilds never share bank deposits. Two raffles taking deposits into the same guild bank need different prices: a deposit counts for the raffle whose price it's an exact multiple of, so use odd prices like 1,001g and 1,003g (a new raffle gets one automatically).
- Two raffles taking mail at the same time each need a **mail subject keyword**; a mail counts for the raffle whose keyword is in its subject.
- Anything unclear goes to **Unassigned payments** (in the New / other raffles menu). Right-click to count it for a raffle or ignore it. A raffle won't draw while something unassigned might belong to it.

## Events

*See who signed up for a guild event in Discord and who actually showed up, then fill the empty slots. Reads sesh bot posts and your guild's own sign-up sheets. Works for trials with Tank, Healer and DPS limits, and for classes or any event with no limit. Events starts turned off.*  

**Turn it on**
Nothing happens unless you switch it on. Auto-demote is the only thing that changes ranks. Kick, blacklist and Group Finder listings always need your click, and kicks and blacklists ask to confirm. A few other things can run by themselves, each with its own switch that starts off: inviting someone who types your event invite code and kicking offline group members (Auto invite tab), inviting someone who whispers a recruiting keyword (Invite automatically under Recruiting), sending the welcome mail, sending the demotion mail after an auto-demote, adding hoppers to the watchlist, and mailing raffle ticket confirmations when a payment arrives.  
- Open the **Events** settings page (or the button in the Events box of Guild Toolset settings, `/fgtsettings`) and tick **Turn on Events**.
- Under **Guilds to advertise in**, tick the guilds that should get your ads for open slots.
- **Group forms (minutes before start)** is when your group starts forming (15 minutes before the start time by default). Before then, ads ask people to sign up. From then on, they ask for replacements.
- **Auto invite** (invite by code) has its own **Auto invite** tab, right after Events (the tab says **Auto invite (ON)** or **(FULL)** while it runs): **Turn on** / **Turn off**, the **Code** box, **Fill to**, **Listen in** and kicking offline members, with How it works beside them. It lives in LibFury, so Fury's Quality of Life shows the same thing in a window of its own: one setting and one listener for both. **Fill to** picks how far it goes: **Dynamic group** fills the group (up to 12), then pauses (**FULL**) and starts listening again by itself when a spot opens, until you turn it off; **The event's group** (only with an event pasted) fills the event's group, checks its CP and then turns off; **IA (2)**, **Group (4)** and **Trial (12)** fill the group to that size and then turn off. Only The event's group uses the event: the other picks ignore its size and CP. Picked while it's on, it switches right away. **Listen in** picks the chats where the code counts: **All**, **Public chat** (say, yell and every zone channel) and each of your guilds (their officer chat too); whispers always count. The first time you tick Public chat with a short code, a one-time note says what that means. The **Code ad** row keeps as many ads as you like: pick one in its drop-down, with **Add**, **Edit**, **Copy** and **Delete** beside it. **Copy** puts the picked ad, a short line telling people to type the code in your chat box, ready to paste. It turns off when you leave or disband the group, and always starts turned off when you log in or reload.
- **Kick offline members** (starts turned off; on the Auto invite tab): while Auto invite is on or paused and you lead the group, anyone in the group who has been offline for the minutes you set (10 to start with) is removed from the group, so the spot opens for someone who types the code. A chat line says who and how long they were offline.
- Change the whisper, mail and guild ad texts if you like (one ad for sign-ups, one for replacements). {name}, {event}, {time} (how long until it starts, like "3d 4h 30m from now", right in every time zone), {date}, {need}, {cp}, {code} and {me} are filled in for you. {event} also gets the trial the post names, like "Saturday Vet Training Trials (vRG)", when the title doesn't name it.

**Read the sign-ups**

- In Discord, select the sign-up sheet (a sesh post or your guild's own) from its title down to the last name under the last role, and press Ctrl+C.
- On the **Events** tab (`/fgt events`), click **Paste sign-ups**, click in the box, press Ctrl+V, then **Read sign-ups**. Chat tells you how many sign-ups it read, when the event starts in your time, and how many it matched to accounts.
- **sesh posts:** the addon reads the title, time, CP requirement ("160 CP"), required addons, and every sign-up section with its limit: "Tank (1 / 2)", "DPS (1 / 8)", "Standby (0)" or "Attendees (4)". Any number of tanks or DPS works, and so does a section with no limit. sesh's **Waitlisted (3)** right under a role's names is that role's waitlist (shown as "DPS waitlist"), and **Standby** is for people who can play any role. Neither is counted as missing or sent an invite. Once the group forms, Copy for Discord pings the waitlist of a role that is short, and Standby when any role is.
- **Your own sheet:** line 1 is always the title. Tags have a colon: **Time:** with the time zone written out ("Time: Sat Nov 28 1:00 PM CT", "Time: 2026-11-28 13:00 CT" or "Time: 28.11.2026 13:00 CET"; CT, ET, PT, CET, UTC+2 and others work, and summer time is taken care of), **CP:** ("CP: 600") and **Duration:**. Roles are "Name (have / need)" with the names under them, one per line, as @name or "Name (@Account)". Lines the addon doesn't know are skipped, and lines above the first role are the description.
- Role names with Tank, Heal or DPS in them count as those group roles. Any other role name (Plar, Kite, Portal) is your own role and counts toward the group size. **Standby**, **Tentative**, **Absent** and sesh's **Fills** are never roles. For a class or any event with no roles, use one line **Attending (0 / 20)** (or just "Attending" for no limit) with the names under it.
- **Copy template** (in the Paste sign-ups window) opens with a page on how sheets are read, then gives you blank sheets in that layout to copy into Discord, with an example time in your own time zone: a trial with your own roles (MT, OT, GH, KH, DPS and a Portal role of your own), a trial with Tank, Healer and DPS, a dungeon, and a class with Attending. Pick one with **Next part**, click **Select all** and press Ctrl+C. Mix tags and roles from different examples as you like. Any name before (have / need) is a role, so rename, add or remove them.
- **Discord time** (in the same window): type a date and time ("Sat Nov 28 8:00 PM CT") and get Discord time codes to copy. Discord shows them in each reader's own time zone, with a countdown, and the addon reads them back when you paste the sheet.
- **Other guilds' sheets** are read as well as they can be: one role per line ("MT: @Briar", "DD @Rumple", "R Plar: @Revan (Cantgetright86)"), a role with no name is an open slot, and a boss-by-boss plan that repeats the roles without names only counts the first set. Notes about gear and mechanics are skipped.
- When the event is over, click **Clear** to empty the tab. The accounts you matched to Discord names are kept for the next event.

**Who's here, who's missing**

- Each sign-up shows as **In group**, **In group as (another role)**, **Online, not in group** or **Offline** (with how long), plus their guild rank, group role and CP. CP under the requirement shows in red. With people in several of your guilds, the rank comes from a guild ticked under Guilds to advertise in; hover the row for the others.
- People in your group who didn't sign up show as **Not signed up**.
- Names are matched to @accounts in your guilds and friends by name (fancy letters, emoji and spaces are ignored). An @name on a sheet is often a Discord name, so it's looked up too. "Name (@Account)" uses the account written there, "@Revan (Cantgetright86)" also tries the name in brackets, and when no name matches exactly but only one account has a name like it ("zephyrus" in @zephyrus_eso), that one is used; the row's tip says so. If a match is wrong or missing, right-click the row > **Set account**. **Set account (type it)** suggests names from your guilds, friends, group and recent contacts as you type; click one or use the arrow keys and Tab. A name you type is checked when you save and saved with the game's spelling; if it isn't found, the addon says so and suggests close names, and **Save anyway** keeps it as typed. The addon remembers it for every event.
- The line at the top shows each section's sign-ups and how many are here, and the open slots:
- Before the group forms: **Open sign-up slots** (for example "1 tank, 6 DPS"), the slots nobody has signed up for. Everyone who signed up keeps their slot.
- Once the group forms (start time minus the minutes in the settings): **Need now** (for example "1 tank, 1 healer, 7 DPS"), what your group is missing, so people who signed up and didn't show count as open too.

**Ping the missing people**

- Right-click a sign-up to **Whisper** them (the text waits in the chat box), **Invite** them to the group, or **Mail** them (the mail opens for you to send). If they are in one of your guilds below your rank and your rank may promote or demote, the menu also has **Set rank** (one line for each guild); it asks first. The menu also has the Members tab's other items: **Add friend**, **Invite to Tales of Tribute**, **Travel to**, **Visit primary residence**, **Bank report**, **Give raffle tickets**, and for each of your guilds they are in **Edit note**, **Promote**, **Demote**, **Make guild master** and **Say welcome in guild chat** where your rank allows it. Every change asks first.
- **Invite online** sends a group invite to every sign-up who is online and not in your group (not Standby).
- **Copy for Discord** gives you a ready-made Discord post with headings, emoji and the start time shown in each reader's own time zone. Before the group forms it shows the open slots and who signed up; once it forms, who is still missing. Names are written as Discord mentions (**@name**), so Discord pings those people. Roles are written as Discord role mentions too: the open slots as **@Tank**, **@Healer** and **@DPS**, and the sign-up list with the sheet's own role names (**@MT**, **@Portal**...), so a server with roles of those names gets pinged. Standby, Tentative, Absent and Attending are not roles and stay as they are. A menu lets you pick either; the one that fits the time is first. Events with no limit (Attendees only) always say there's room for more.

**Fill the empty slots**

- With **Auto invite** on, anyone who types your invite code in a chat you listen in, or whispers it to you, gets a group invite (in the chats ticked under Listen in on the Auto invite tab). With no event pasted, that works any time, up to a full group. With an event pasted and **The event's group** picked in Fill to, it starts as soon as you turn it on, before the group forms too (until 2 hours after the start time), and stops at the event's group size. The replacement ad tells people the code; while Invite by code is off, the ad leaves the code out. Nobody is invited when the group is full, when you aren't the group leader, or, with The event's group picked, when their CP (as their guild shows it) is under the post's requirement; you get a chat line saying why instead.
- **Find people** at the bottom of the Events tab holds the ways to fill slots: **Advertise in guilds** and **Copy for Discord** (each with its own short menu) and **Group Finder listing**.
- **Copy for ESO Logs** (its own button at the bottom of the Events tab) gives you one line to paste into the Archon app's report description box when you upload a log, in the form `vLC Friday Fun Run with nUber`: the trial, the event title, and the guild. The trial is the one you're in when you copy (veteran or normal), or else the one the sign-up sheet names. The guild is the first guild ticked for Advertise in the Events settings (left out if the title already names it).
- **Advertise in guilds** puts an ad in the chat box of each ticked guild, one after another. Press Enter for each. Pick the kind from the menu: **Ask for sign-ups** (before the event, for the slots nobody signed up for) or **Ask for replacements, join now** (once the group forms, for no-shows and empty slots). The one that fits the time is first.
- **Group Finder** shows a listing to check: the first line is its title (the event's name, cut to the Group Finder's limit of 5 words, letters and spaces only), the rest the sheet's description. It picks the trial from the post ("Sunspire", "vSS") and lists it as Veteran unless the post says normal (or "nSS") and switches your difficulty to match, the playstyle (Educational when the post says trainer or training, Speed Run for a zerg or loot run, Standard otherwise), Voice Chat Required with VOICE REQUIRED in the description (and in the title when the game takes it) when the post says learn, sets the CP minimum, and sets the group's roles to the sign-up limits (2 tanks, 2 healers, 8 DPS for a trial when the post doesn't say). Edit it, then press **Create listing**. You accept applicants in the game's Group Finder window.

**Weekly events mail**

- Open the **Communications** tab and click **Guild mail** under the tabs.
- On the sesh calendar page, select from the first day number down to the last event, copy (Ctrl+C), paste it into the box on the left (Ctrl+V). The mail on the right is written right away. Each day number, event name and time is read ("8pm" becomes "8 PM"). The month isn't in the copy, so the first day number is taken as the date with that number nearest to today.
- **Show: Next 7 days** (the default) keeps only the events from today to the same day next week, so pasting a whole month still makes one week. **Everything pasted** keeps them all.
- The mail on the right is written from the guild's **mail template** and can be changed by hand. The counter shows how many of the 700 characters a guild mail holds are used (color codes and the icon count too). **Preview** shows it with its colors and icon, the way the game shows it, with Send... to go on to sending. If the mail comes out over 700, it is made to fit: first the days without events are left out, then the colors of the day headings, then the icon. Your events and notes are never cut, and the line under the mail says what was left out.
- **Edit template** (for each guild): **Subject** ({dates} becomes the week's dates, like Dec 16-19), **Time zone**, **Last lines** (dimmed), **Discord invite** ({invite} in the last lines; a line with {invite} is left out while it's empty), **Heading line** ({guild} becomes the guild's name), **Look** (By day: a [Wednesday, Dec 16] header per day with its events under it; Banner days: == WEDNESDAY, DEC 16 == headers; Agenda: the day's name with its events indented under it; Time first: 8 PM  -  Wed Dec 16  -  event; Compact: one line per day, its events joined with /; One line per event: "Wed Dec 16, 8 PM Central - Wednesday Training Trial". All but the last say the time zone once, at the end. **Empty days**: skip them, or show them with "No events" so the mail covers the whole week), **Colors** (a heading color for the heading, day headers and subject, and a note color for the labels of the notes at the top: Fury violet, gold, sky blue, green, teal, red, orange, pink, white, silver or none) and **Icon** (Calendar, Guilds, Heraldry, Achievement, Champion star, Mail, Housing, Tank shield, an alliance banner or none, at Small, Medium or Large size).
- **Notes at the top** (left side, this week only): lines like "Special: Holiday screenshot hunt (see Discord)" go at the top of the mail, the word before the colon colored. They aren't saved in the template, and Clear empties them.
- **Guild** and **Ranks** pick who gets it: all ranks, or only the ranks you tick. Only ranks with the game's **send and delete guild mail** permission can send; guilds where yours can't are dimmed.
- **Send guild mail** asks first, then sends one guild mail with the game's guild mail. The last weekly mail the Toolset sent in that guild is deleted first, so there is only ever one. Mails you wrote yourself are never touched. A guild can have 5 guild mails at a time, and each lasts 14 days.
- **Reminder** (for each guild, starts Off): **Every week** on a day, or **Every month** on a date (1st to 28th, or Last day), at a time on your own clock. When it's due, a small pop-up offers **Open**, **Later today** (asks again in 2 hours) and **Skip this time**. If you weren't logged in then, it shows at your next login. Sending the mail counts as done. It never sends anything by itself.

## Calendar

Your guild's sesh calendar inside Guild Toolset: a month grid like sesh's, with each event colored by kind (trial, dungeon, PvP, social). Hover an event for a quick look, click it for the details on the right.

- **View:** Month or List. **Show:** All, or one kind. **Guild:** which guild's calendar.
- **Event details:** Open in Events (read its sign-ups), Post in guild chat, Copy for Discord (times show in each reader's own time zone), Invite signed up.
- **Tonight in chat:** puts "Tonight: ..." in your guild chat line. You press Enter.
- **Update Message of the day...:** writes the coming events into the guild's Message of the day, after asking. Only the block Guild Toolset wrote is replaced; the rest of the message stays.
- **Weekly guild mail:** fills Communications > Guild mail > Weekly events from the calendar.
- **Paste calendar:** still works without the helper: copy the sesh website calendar and paste it.

### Calendar helper

Addons can't go on the internet, so a small Windows helper reads sesh for Guild Toolset. Set it up once:

1. In Discord, type `/link` in any channel of your guild's server. Sesh answers with your calendar link. Keep it private.
2. In game: Calendar tab > **Sesh link...**, paste the link, and say yes to the reload.
3. Download [FurysGuildToolsetCalendarHelper.zip](https://github.com/AlbertHoffpauir/FurysGuildToolset/raw/main/downloads/FurysGuildToolsetCalendarHelper.zip), unzip it anywhere, and double-click **Calendar helper.cmd**. It reads sesh now and offers to run by itself every 15 minutes (hidden, no admin rights).

**Sign-ups (optional):** pick **3 Sign in to sesh** in the helper: a small sesh window opens, you log in with Discord and click your server, and from then on each event's sign-ups come along, so **Open in Events** fills the sheet. The sign-in lasts 7 days; the helper reminds you before it runs out.

The game picks up new events at your next login or `/reloadui`. Each PC keeps its own copy, so several officers can run it. More: [CalendarHelper/README.md](https://github.com/AlbertHoffpauir/FurysGuildToolset/tree/main/CalendarHelper/README.md).

## Questions

**Will it kick, blacklist or invite people on its own?**  
Kick, blacklist and Group Finder listings always need your click, and kicks and blacklists ask to confirm. It can do three things by itself, and only if you turn them on: demote (auto-demote), invite someone who types your event invite code (Invite by code on the Auto invite tab), and invite someone who whispers a recruiting keyword (Invite automatically under Recruiting).  

**I just installed it and already have a pile of alerts. Did it do anything?**  
No. The first time, it looks back 30 days so you can review older withdrawals. Nothing is done to anyone for those.  

**Why does Warn put the text in my chat box instead of sending it?**  
Addons can't send chat messages. Press Enter to send it. Mails open filled in and you press Send.  

**My bankers keep getting flagged.**  
Tick their rank under **Ignore these ranks** or add their @name to **Ignore these @names** in that guild's rules (Guild rules page), then type `/fgt reset`.  

**I don't see a Rules for section for my guild.**  
Tick it under Guilds to get alerts from in Guild Toolset settings (or in the Start here guide) and reload. The Rules for sections are on the Guild rules page.  

**Why does Bank space say "not counted yet"?**  
The game only shows how full a guild bank is while it's open. Open each guild bank once.  

**Do I need to be online for it to work?**  
Addons only run while you're logged in. Anything that happened while you were away is picked up at your next login.  

**Can my rank use the menus?**  
The menus do what the game lets your rank do. If your rank can't demote, kick or invite in that guild, the game won't allow it.  

## More from Fury

- [**Fury's Account Sync**](https://www.esoui.com/downloads/info5106.html): make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.
- [**Fury's Armory Toolset**](https://www.esoui.com/downloads/info5236-FurysArmory.html): more builds than the armory has slots: unlimited variations of skills, bars, attributes, gear and champion points, loaded with a step-by-step checklist.
- [**Fury's Character Toolset**](https://www.esoui.com/downloads/info5078.html): every character on one board: skill lines, crafting, research, daily writs, wallet and gear.
- [**Fury's Command Center**](https://www.esoui.com/downloads/info5131.html): a small strip of live counts from all your Fury addons (applications, bank alerts, writs, bag space and more), and one window with a card for each.
- [**Fury's Inventory Toolset**](https://www.esoui.com/downloads/info5099.html): every item you own in one list, across all your characters, the bank and your houses, with export to Excel.
- [**Fury's Quality of Life**](https://www.esoui.com/downloads/info5115.html): small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.
- [**Fury's Tank Toolset**](https://www.esoui.com/downloads/info5134-FurysTankTools.html): for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter, a page with your mitigation against the caps, and a full breakdown of every fight you can save.

All free here on ESOUI and in Minion.  

## Bugs, ideas and source

Bug reports and ideas are welcome in the comments.  
Source code: [GitHub](https://github.com/AlbertHoffpauir/FurysGuildToolset)

## Disclaimer

This Add-on is not created by, affiliated with or sponsored by ZeniMax Media Inc. or its affiliates. The Elder Scrolls® and related logos are registered trademarks or trademarks of ZeniMax Media Inc. in the United States and/or other countries. All rights reserved.
