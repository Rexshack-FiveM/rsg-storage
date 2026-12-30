-- The units: who has them, what is in them and how they change hands. Everything is loaded at the start, kept in memory and written to
-- the database after every change, so a decision never waits for the database.
--   free     can be rented
--   rented   due: the next payment. late: since when a payment is missing (0 when all is paid)
--   auction  the tenant did not pay. due: the end. bid: what the highest bidder already paid
--   clear    citizenid won the auction. due: the moment the contents are deleted
S = {
    core = exports['rsg-core'],
    inv = exports['rsg-inventory'],
    ready = false,
    units = {},   -- [unit id] = row
    order = {},   -- every unit id, sorted
    srcOf = {},   -- [citizenid] = src; cleared on logout because server IDs are reused
    viewing = {}, -- [src] = unit id they opened last
}
local core, inv, units = S.core, S.inv, S.units

function S.fail(err, ...) return { ok = false, err = err, args = select('#', ...) > 0 and { ... } or nil } end
function S.log(on, event, title, level, src, fields)
    if not on then return end
    local out = {}
    for i, f in ipairs(fields) do out[i] = { name = f[1], value = tostring(f[2]) } end
    core:Log('storage', event, { src = src, title = title, level = level, fields = out })
end
function S.guard(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then print(('^1[rsg-storage] %s^0'):format(err)) end
    return ok
end

function S.notify(src, key, kind, ...)
    if src then core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'lock' }) end
end
-- On the screen when they are here, and in the mail app of their phone.
function S.tell(cid, key, kind, ...)
    if cid == '' then return end
    S.notify(S.srcOf[cid], key, kind, ...)
    if GetResourceState('rsg-phone') ~= 'started' then return end
    local text = L(key, ...)
    CreateThread(function() pcall(function() exports['rsg-phone']:SendMail(cid, L('company'), L('mail_subject'), text) end) end)
end

function S.nameOf(src)
    local d = core:GetPlayerData(src)
    local c = d and d.charinfo or {}
    return (('%s %s'):format(c.firstname or '', c.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')):sub(1, 60)
end

local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes and true or false
end
-- The player's citizen id when they can do something now, or nil and an error key.
function S.who(src)
    local cid = S.ready and core:GetCitizenId(src)
    if not cid then return nil, 'err_generic' end
    if core:IsDead(src) ~= false then return nil, 'err_dead' end
    if held(src) then return nil, 'err_held' end
    return cid
end

-- The site whose door the player stands at, on foot.
function S.siteAt(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or GetPlayerRoutingBucket(src) ~= 0 or GetVehiclePedIsIn(ped, false) ~= 0 then return nil end
    local pos = GetEntityCoords(ped)
    for key, site in pairs(Config.Sites) do if #(pos - site.door) <= Config.Distance + 2.0 then return key end end
end

function S.label(u) return ('%s (%s)'):format(u.id, Config.Sites[u.site].name) end
-- The rent of a unit for a new tenant.
function S.price(u)
    local P = Config.Price
    local base = P.Base + u.size.slots * P.Slot + u.size.weight / 1000 * P.Kilo
    return math.max(1, math.floor(Economy.Price('service', math.max(5, math.floor(base / 5 + 0.5) * 5))))
end
function S.count(cid)
    local n = 0
    for _, u in pairs(units) do if u.status == 'rented' and u.cid == cid then n = n + 1 end end
    return n
end

---------------------------------------------------------------- the contents
-- Each tenancy has its own stash, so nothing of the last tenant can ever turn up for the next one.
function S.stash(u) return ('storage:%s:%d'):format(u.id, u.tenancy) end
-- The job "none" does not exist, so no client can open the stash by asking rsg-inventory: only this resource opens it.
function S.register(u)
    inv:RegisterStash(S.stash(u), S.label(u), u.slots > 0 and u.slots or u.size.slots, u.weight > 0 and u.weight or u.size.weight, nil, { none = 0 })
end
-- true when nothing is in it, nil when rsg-inventory does not answer. Yields.
function S.empty(u)
    local ok, items = pcall(function()
        S.register(u)
        return inv:GetInventoryItems(S.stash(u))
    end)
    if not ok or type(items) ~= 'table' then return nil end
    return next(items) == nil
end
-- Closes the unit for everybody who looks into it.
function S.shut(u)
    for src, id in pairs(S.viewing) do
        if id == u.id then
            S.viewing[src] = nil
            pcall(function() inv:CloseInventory(src) end)
        end
    end
end

-- Runs fn while nobody can use or change the unit. Returns what fn returns, or nil when somebody else is at it.
function S.lock(u, fn)
    if u.busy then return nil end
    u.busy = true
    local ok, res = pcall(fn)
    u.busy = nil
    if not ok then print(('^1[rsg-storage] %s: %s^0'):format(u.id, res)) return nil end
    return res
end

-- Deletes the contents and offers the unit for rent again. Only inside S.lock. False when rsg-inventory does not answer: try again later.
function S.free(u)
    S.shut(u)
    local stash = S.stash(u)
    local ok, done = pcall(function()
        S.register(u)
        return inv:ClearInventory(stash)
    end)
    if not ok or not done then return false end
    u.tenancy, u.status, u.cid, u.name, u.slots, u.weight, u.rent, u.due, u.late = u.tenancy + 1, 'free', '', '', 0, 0, 0, 0, 0
    u.bid, u.bidder, u.bidderName, u.tryAt, u.warned = 0, '', '', nil, nil
    S.save(u)
    SetTimeout(60000, function() MySQL.update('DELETE FROM rsg_stashes WHERE id = ?', { stash }) end) -- after rsg-inventory saved it empty
    return true
end

-- The last word on every item that goes in or out, whatever somebody still has open on the screen.
local told = {}
local function allowed(p)
    local id, tenancy = tostring(p.toInventory):match('^storage:(.+):(%d+)$')
    local into = id ~= nil
    if not id then id, tenancy = tostring(p.fromInventory):match('^storage:(.+):(%d+)$') end
    if not id then return true end
    if p.source and p.source > 0 and IsPlayerAceAllowed(p.source, Config.Ace) then return true end
    local u = units[id]
    if not u or u.busy or u.tenancy ~= tonumber(tenancy) or u.cid ~= core:GetCitizenId(p.source) then return false end
    if u.status == 'rented' then return u.late == 0 end
    if u.status ~= 'clear' then return false end
    if not into or p.fromInventory == p.toInventory then return true end
    if (told[p.source] or 0) < GetGameTimer() then
        told[p.source] = GetGameTimer() + 5000
        S.notify(p.source, 'only_out', 'warn')
    end
    return false
end
-- No inventoryFilter: rsg-inventory before 2.26.2 never matches it for swapItems.
local function hook() S.guard(function() inv:RegisterHook('swapItems', allowed) end) end

---------------------------------------------------------------- database
function S.save(u)
    MySQL.update([[INSERT INTO rsg_storage_units (id, tenancy, status, citizenid, name, slots, weight, rent, due, late, bid, bidder, bidder_name) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE tenancy = VALUES(tenancy), status = VALUES(status), citizenid = VALUES(citizenid), name = VALUES(name), slots = VALUES(slots), weight = VALUES(weight),
        rent = VALUES(rent), due = VALUES(due), late = VALUES(late), bid = VALUES(bid), bidder = VALUES(bidder), bidder_name = VALUES(bidder_name)]],
        { u.id, u.tenancy, u.status, u.cid, u.name, u.slots, u.weight, u.rent, u.due, u.late, u.bid, u.bidder, u.bidderName })
end

local function load()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(GetCurrentResourceName(), 'sql/rsg-storage.sql') or ''):gmatch('[^;]+') do
            if statement:find('CREATE') then MySQL.query.await(statement) end
        end
    end
    for key, site in pairs(Config.Sites) do
        for n, size in ipairs(site.units or Config.Units) do
            local id = ('%s-%d'):format(key, n)
            units[id] = { id = id, site = key, n = n, sizeName = size, size = Config.Sizes[size] or error(('unknown size %s of unit %s'):format(size, id)), tenancy = 1, status = 'free', cid = '', name = '',
                slots = 0, weight = 0, rent = 0, due = 0, late = 0, bid = 0, bidder = '', bidderName = '' }
            S.order[#S.order + 1] = id
        end
    end
    table.sort(S.order, function(a, b)
        a, b = units[a], units[b]
        if a.site ~= b.site then return a.site < b.site end
        return a.n < b.n
    end)
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_storage_units') or {}) do
        local u = units[r.id]
        if u then
            u.tenancy, u.status, u.cid, u.name, u.slots, u.weight, u.rent = r.tenancy, r.status, r.citizenid, r.name, r.slots, r.weight, r.rent
            u.due, u.late, u.bid, u.bidder, u.bidderName = r.due, r.late, r.bid, r.bidder, r.bidder_name
        elseif r.status ~= 'free' then
            print(('^3[rsg-storage] unit %s is in use (%s) but no longer in the config. It is kept in the database.^0'):format(r.id, r.status))
        end
    end
    S.loadRefunds()
    -- What a crash left behind of earlier tenancies.
    for _, r in ipairs(MySQL.query.await("SELECT id FROM rsg_stashes WHERE id LIKE 'storage:%'") or {}) do
        local id, tenancy = r.id:match('^storage:(.+):(%d+)$')
        if units[id] and tonumber(tenancy) < units[id].tenancy then MySQL.update('DELETE FROM rsg_stashes WHERE id = ?', { r.id }) end
    end
end

---------------------------------------------------------------- players
function S.hours(seconds) return math.max(1, math.ceil(seconds / 3600)) end

local function arrived(src)
    local cid = core:GetCitizenId(src)
    if not cid then return end
    S.srcOf[cid] = src
    local now = os.time()
    for _, u in pairs(units) do
        if u.cid == cid and u.status == 'rented' and u.late > 0 then
            S.notify(src, 'late', 'error', S.label(u), u.rent, S.hours(u.late + Config.Rent.GraceHours * 3600 - now))
        elseif u.cid == cid and u.status == 'clear' then
            S.notify(src, 'clear_soon', 'warn', S.label(u), S.hours(u.due - now))
        end
    end
end
local function gone(src)
    for cid, s in pairs(S.srcOf) do if s == src then S.srcOf[cid] = nil end end
    S.viewing[src], told[src] = nil, nil
end
AddEventHandler('rsg-core:server:playerLoaded', function(src) if S.ready then arrived(src) end end)
AddEventHandler('rsg-core:server:playerUnloaded', gone)
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then for src in pairs(S.viewing) do pcall(function() inv:CloseInventory(src) end) end end
end)
AddEventHandler('onResourceStart', function(res) if res == 'rsg-inventory' and S.ready then hook() end end)

MySQL.ready(function()
    if not S.guard(load) then return end
    hook()
    S.ready = true
    for _, id in ipairs(GetPlayers()) do arrived(tonumber(id)) end
    while true do
        Wait(10000)
        S.guard(S.payRefunds)
        for _, id in ipairs(S.order) do S.guard(S.tick, units[id], os.time()) end
    end
end)
