Auto Daily Tome Rewards
=======================

Version: 1.9.0
Authors: SDPhantom, PhoenixWeb

Overview
--------
Automatically claims completed daily activities in Tamriel Tomes, including
the Daily Login activity. Claims are requested only when ESO reports that an
activity can be claimed.

How it works
------------
- Checks for claimable daily activities after player activation.
- Checks again when Tome activity progress or activity data updates.
- Uses ESO's timed-activity CanClaim() and Claim() APIs.
- Includes /adt status to list activity progress and claim availability.
- Use /adt to manually check for and request claimable rewards.
- The name "Daily Login" is also recognized as a target activity.

Languages
---------
English, German, Spanish, French, Japanese, Russian, and Simplified Chinese.

Installation
------------
Place the AutoDailyRewards folder in the ESO AddOns directory and enable it
from the game's Add-Ons menu.

Compatibility
-------------
Manifest API versions: 101051, 101052, and 101053.
