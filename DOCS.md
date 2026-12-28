# rsg-storage documentation

> **For FiveM for GTA V Enhanced only.** Nothing here has been tested in game.

## Overview
| File | What it does |
|---|---|
| `shared/config.lua`, `shared/sites.lua` | settings; the sites and their units |
| `server/main.lua` | the units, their stashes, the database, players coming and going |
| `server/money.lua` | the weekly rent, and bids that go back |
| `server/auction.lua` | auctions and the days to clear out |
| `server/requests.lua` | what the page asks for |
| `server/admin.lua` | the staff command and the export |
| `client/` | blips, the clerks, target and the page |

## The life of a unit
| Status | Meaning | Ends |
|---|---|---|
| `free` | can be rented | when somebody rents it |
| `rented` | the tenant uses it. When a payment fails it is locked (`late`) | given back, or `GraceHours` after the first failed payment |
| `auction` | open for bids | after `Hours`, at least `ExtendMinutes` after the last bid |
| `clear` | the winner takes things out | when it is empty, handed in, or after `ClearDays` |

Every tenancy has its own stash (`storage:<unit>:<number>`), so the next tenant can never find anything of the last one.

## Settings
| Setting | Meaning |
|---|---|
| `Sizes`, `Price` | slots and grams of each size; the rent is `Base + slots * Slot + kilograms * Kilo` |
| `Units`, or `units` of a site | the units of a site, in order. Add new ones at the end; the number of a unit never changes |
| `Npc` | the clerk with a clipboard at every site: `Model`, `Scenario` and the `Range` in metres from which they are there. Only the player's own game makes them, the server does not know them. `false`: no clerk, only the spot. The same spot is used when the model cannot be loaded |
| `door`, `heading` of a site | where the clerk stands (z is the ground) and where they look |
| `MaxUnits` | units one character can rent. Units won at an auction do not count |
| `Rent.Days`, `GraceHours` | days between payments; hours to pay after one failed |
| `Rent.Offline` | take rent from the bank of a tenant who is offline. With `false`, whoever is away on the day of payment is late |
| `Auction.Hours`, `ExtendMinutes`, `ClearDays` | how long things take, in real time |
| `Auction.Start`, `Step`, `MinStep`, `MaxBid` | the first bid (part of the weekly rent), the least step up, and the highest bid |
| `Auction.Anywhere` | bid with `/storage` from anywhere, or only at a site |
| `Auction.TenantMayBid` | whether the character who lost the unit can bid on it |
| `Auction.Announce` | a message to everybody online when an auction starts |

A tenant keeps the rent, slots and weight they signed for, also when you change the settings. New prices are for new tenants. A unit that you remove from the config while it is in use stays in the database and is not touched; the console says so.

When the server was down for more than a week, the missed weeks are not charged.

## Commands and exports
| | |
|---|---|
| `/storage` | the player's units and the auctions |
| `/storageadmin <option> <unit>` | `rsg.admin`. `due`: the rent is due now. `auction`: start the auction now, as if the tenant did not pay. `end`: end the auction now. `expire`: the winner's time is over. `release`: free the unit, delete the contents and give a bid back |
| client `exports['rsg-storage']:Open('mine' or 'auctions')` | opens the page |
| server `exports['rsg-storage']:GetUnits(citizenid)` | list of `{ id, label, status, due, late }` |

## Money
Rent is `service:storage` (service price and sales tax). A bid is held as `transfer:storage_bid` and goes back as `transfer:storage_back`; both are neutral. The winning bid leaves the economy as `service:storage_auction`, with its sales tax for the treasury. Nothing of it goes to the old tenant. Bids that still have to go back wait in the table `rsg_storage_refunds`, so a restart does not lose them.

## Database
`rsg_storage_units` (every unit that was ever used) and `rsg_storage_refunds`. The contents are in `rsg_stashes` of rsg-inventory.

## Security
The server decides everything: place, price, money, who can open a unit, and what can go in or out. Every item that is moved is checked again through a hook in rsg-inventory, also when somebody still has the window open. The page never receives anything about what is in an auctioned unit. Staff with `rsg.admin` are not stopped by that hook. A player can still use a second character to bid on their own lost unit.

A deleted character: their unit goes to auction, their highest bid is dropped (the auction goes on for at least an hour), and what they won is deleted.

## Discord log
Channel `storage`: `set rsg_webhook_storage "<url>"`. Events: `rented`, `left`, `late`, `lost`, `auction`, `bid`, `won`, `no_bids`, `cleared`, `expired`, `admin`. Switches: `Config.LogRent`, `LogAuctions`, `LogBids` (off), `LogClear`, `LogAdmin`; `Config.LogAlert` marks large winning bids.

## To check in game
- The clerk of each of the 13 sites stands on the ground in front of a door, not in a wall, looks away from it and can be reached on foot. The places come from the game's own scripts (doors of cargo warehouses and private garages) but were not visited. To move a clerk, change `door` and `heading` in `shared/sites.lua`; the server measures the distance to `door`.
- The blip (sprite 473, a warehouse) and its colour.
- The inventory opens right after the page closes, with the mouse.
- The mails in the phone.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store
