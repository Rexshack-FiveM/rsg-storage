# rsg-storage
Storage units for the RSG FiveM framework (GTA V Enhanced). Players rent a unit by the week at 13 sites around the map. Whoever stops paying loses it: the contents go to a blind auction, and the winner has a few days to clear the unit out before it is for rent again.

## How it works
1. **Rent.** Go to a storage site (on the map), aim at the clerk with the clipboard with rsg-target (hold Left Alt) and pick a free unit. Without rsg-target: press E next to the clerk. The price follows from the slots and the weight.
2. **Use it.** Open your unit at the clerk of its site. Only you can.
3. **Pay.** The rent is taken from the bank every 7 days, also while you are offline. If there is not enough, the unit is locked and you have 72 hours to pay. You get a message on the screen and in the mail app of the phone.
4. **Auction.** After that the contents are auctioned for 24 hours. Everybody sees the place, the size and the bids, nobody sees what is inside. A bid is taken from the bank at once and comes back as soon as somebody bids more. A bid in the last 5 minutes adds 5 minutes.
5. **Clear out.** The winner has 3 days to take everything out; nothing can be put in. As soon as the unit is empty it is for rent again. What is still in it after 3 days is deleted.

A unit that is empty when its tenant stops paying is simply free again. When nobody bids, the contents are deleted.

`/storage` shows your units and the auctions anywhere, and lets you bid from there.

| Size | Slots | Weight | Rent for 7 days (before the economy's multiplier and tax) |
|---|---|---|---|
| Small | 20 | 50 kg | $140 |
| Medium | 40 | 150 kg | $340 |
| Large | 60 | 300 kg | $600 |
| Huge | 80 | 600 kg | $1,040 |

## Install
1. Put `rsg-storage` in `resources` and add `ensure rsg-storage` after `rsg-inventory` in server.cfg. The two tables are made on start (by hand: `sql/rsg-storage.sql`).
2. Needs rsg-core 2.28.2, rsg-inventory and oxmysql. Optional: rsg-target, rsg-economy 1.7.11, rsg-phone (mail), rsg-police, rsg-chat 1.2.17.

Settings: `shared/config.lua`. Sites, their units and where the clerk stands: `shared/sites.lua`.

## Test without waiting for days
Staff (`rsg.admin`): `/storageadmin auction PB-1`, then `end`, then `expire`. See DOCS.md.

## Discord log
Channel `storage`: `set rsg_webhook_storage "https://discord.com/api/webhooks/..."` in server.cfg (or the default `set rsg_webhook`). Logged: units rented, given back and not paid, auctions started and won, units cleared out or deleted, staff commands, and every bid if you want (`Config.Log...`). The contents of a unit are never logged.

Not tested in game yet; see "To check in game" in DOCS.md.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
