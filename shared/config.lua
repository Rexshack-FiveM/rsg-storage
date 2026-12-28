Config = {}

Config.AutoDatabase = true    -- make the tables on start (otherwise import sql/rsg-storage.sql)
Config.UseTarget = true       -- rsg-target at the storage sites; without it the E key next to the clerk is used
Config.Command = 'storage'    -- opens the page anywhere: your units and the auctions (false for none)
Config.Distance = 3.0         -- metres from the clerk at a site's door
Config.Npc = { Model = 's_m_y_dockwork_01', Scenario = 'WORLD_HUMAN_CLIPBOARD', Range = 50.0 } -- the clerk of every site, seen from Range metres on. false for an invisible spot
Config.Blip = { sprite = 473, colour = 47, scale = 0.7 } -- false for none
Config.MaxUnits = 2           -- units a character can rent at the same time (units won at an auction do not count)

-- The sizes. weight in grams. The rent for a week follows from them:
--   Base + slots * Slot + kilograms * Kilo, rounded to whole $5. rsg-economy's service price and tax are added on top.
Config.Sizes = {
    small  = { slots = 20, weight = 50000 },
    medium = { slots = 40, weight = 150000 },
    large  = { slots = 60, weight = 300000 },
    huge   = { slots = 80, weight = 600000 },
}
Config.Price = { Base = 0, Slot = 4, Kilo = 1.2 } -- small $140, medium $340, large $600, huge $1,040
-- The units of a site, unless the site has its own list in shared/sites.lua. Unit 1 is the first, and so on: add new ones at the end.
Config.Units = { 'small', 'small', 'small', 'medium', 'medium', 'large', 'large', 'huge' }

Config.PayFrom = { 'bank', 'cash' } -- for payments at the desk: the first one that covers the whole price
Config.Rent = {
    Days = 7,                 -- real days between two payments, taken from the bank
    Offline = true,           -- also take the rent from the bank while the tenant is offline. false: whoever is away when it is due is late
    GraceHours = 72,          -- how long a tenant has to pay after a payment failed. Until then the unit is locked; after it comes the auction
    RetryMinutes = 30,        -- how often the bank of an offline tenant is tried again in that time
}

Config.Auction = {
    Hours = 24,               -- real hours an auction lasts
    ExtendMinutes = 5,        -- a bid in the last minutes makes it last this much longer, so there is always time to answer
    Start = 1.0,              -- lowest first bid, as part of the weekly rent of the unit
    Step = 0.05, MinStep = 25, -- the next bid is at least this part, and at least this many dollars, higher
    MaxBid = 10000000,
    Anywhere = true,          -- bid from anywhere with the command. false: only at the door of a storage site
    TenantMayBid = false,     -- the tenant who lost the unit knows what is in it
    Announce = true,          -- tell everybody online when an auction starts
    ClearDays = 3,            -- real days the winner has to clear the unit out. After that the contents are deleted
}

Config.Ace = 'rsg.admin'
Config.AdminCommand = 'storageadmin' -- staff: due, auction, end, expire or release, and the unit (false for none)

-- Discord log (rsg-core webhook channel "storage").
Config.LogRent = true         -- rented, given up, late
Config.LogAuctions = true     -- auctions started, won, without bids
Config.LogBids = false        -- every bid
Config.LogClear = true        -- units cleared out, and contents that were deleted
Config.LogAdmin = true
Config.LogAlert = 100000      -- a winning bid from this amount on is marked as a warning
