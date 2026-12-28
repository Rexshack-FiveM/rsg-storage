-- What the page asks for. Every request is checked here, never trusted from the client.
local core, inv, units, fail = S.core, S.inv, S.units, S.fail

local function view(u, now, cid)
    local v = { id = u.id, site = u.site, size = u.sizeName, slots = u.slots > 0 and u.slots or u.size.slots, weight = u.weight > 0 and u.weight or u.size.weight }
    if u.status == 'auction' then
        v.bid, v.min, v.left = u.bid, S.minBid(u), math.max(0, u.due - now)
        v.top = u.bidder == cid or nil
        v.lost = u.cid == cid and not Config.Auction.TenantMayBid or nil
    end
    return v
end

Callback.register('page', function(src)
    local cid, err = S.who(src)
    if not cid then return fail(err) end
    local now, site = os.time(), S.siteAt(src)
    local out = { ok = true, site = site, bank = core:GetMoney(src, 'bank') or 0, count = S.count(cid), max = Config.MaxUnits, days = Config.Rent.Days, clearDays = Config.Auction.ClearDays,
        canBid = Config.Auction.Anywhere or site ~= nil, units = {}, mine = {}, auctions = {} }
    for _, id in ipairs(S.order) do
        local u = units[id]
        if u.site == site then
            local v = view(u, now, cid)
            v.status, v.rent = u.status, u.status == 'free' and S.price(u) or nil
            v.mine = u.cid == cid and u.status ~= 'auction' or nil
            out.units[#out.units + 1] = v
        end
        if u.cid == cid and (u.status == 'rented' or u.status == 'clear') then
            local v = view(u, now, cid)
            v.status, v.rent, v.late = u.status, u.rent, u.late > 0 or nil
            v.left = math.max(0, (u.late > 0 and u.late + Config.Rent.GraceHours * 3600 or u.due) - now)
            out.mine[#out.mine + 1] = v
        end
        if u.status == 'auction' and u.due > now then out.auctions[#out.auctions + 1] = view(u, now, cid) end -- never says anything about what is inside
    end
    table.sort(out.auctions, function(a, b) return a.left < b.left end)
    return out
end)

-- The unit and the citizen id, or nil and the answer. here: only at the door of the unit's site.
local function ask(src, id, here)
    local cid, err = S.who(src)
    if not cid then return nil, fail(err) end
    local u = type(id) == 'string' and units[id]
    if not u then return nil, fail('err_generic') end
    if here and S.siteAt(src) ~= u.site then return nil, fail('err_far') end
    if u.busy then return nil, fail('err_busy') end
    return u, cid
end

-- price: what the page showed, so nobody pays more than they saw.
Callback.register('rent', function(src, id, price)
    local u, cid = ask(src, id, true)
    if not u then return cid end
    if u.status ~= 'free' then return fail('err_taken') end
    if S.count(cid) >= Config.MaxUnits then return fail('err_limit', Config.MaxUnits) end
    local rent = S.price(u)
    if price ~= rent then return fail('err_price', rent) end
    if not S.take(src, rent, 'service:storage') then return fail('err_funds', rent) end
    u.status, u.cid, u.name, u.rent, u.slots, u.weight = 'rented', cid, S.nameOf(src), rent, u.size.slots, u.size.weight
    u.due, u.late = os.time(), 0
    S.paid(u)
    S.log(Config.LogRent, 'rented', 'Storage unit rented', 'success', src, { { 'Unit', S.label(u) }, { 'Size', ('%d slots, %d kg'):format(u.slots, u.weight // 1000) }, { 'Rent', ('$%d for %d days'):format(rent, Config.Rent.Days) } })
    return { ok = true, msg = 'rented' }
end)

Callback.register('open', function(src, id)
    local u, cid = ask(src, id, true)
    if not u then return cid end
    if u.cid ~= cid or u.status ~= 'rented' and u.status ~= 'clear' then return fail('err_yours') end
    if u.late > 0 then return fail('err_late') end
    S.viewing[src] = u.id -- before the wait below, so a unit that is lost meanwhile closes
    S.register(u)
    local tenancy = u.tenancy
    if not inv:ForceOpenInventory(src, 'stash', S.stash(u)) then return fail('err_generic') end
    if u.tenancy ~= tenancy or u.cid ~= cid or u.busy or u.late > 0 or core:GetCitizenId(src) ~= cid then
        inv:CloseInventory(src)
        return fail('err_yours')
    end
    return { ok = true, close = true }
end)

Callback.register('pay', function(src, id)
    local u, cid = ask(src, id)
    if not u then return cid end
    if u.cid ~= cid or u.status ~= 'rented' then return fail('err_yours') end
    if u.late == 0 then return fail('err_generic') end
    if not S.take(src, u.rent, 'service:storage') then return fail('err_funds', u.rent) end
    S.paid(u)
    return { ok = true, msg = 'paid' }
end)

-- Giving a unit back. Rent that was paid already is not returned.
Callback.register('leave', function(src, id)
    local u, cid = ask(src, id, true)
    if not u then return cid end
    if u.cid ~= cid or u.status ~= 'rented' and u.status ~= 'clear' then return fail('err_yours') end
    if u.late > 0 then return fail('err_late') end
    local why = 'err_generic'
    local won = u.status == 'clear'
    local done = S.lock(u, function()
        S.shut(u)
        local empty = S.empty(u)
        if empty == false then why = 'err_notempty' end
        return empty and S.free(u)
    end)
    if not done then return fail(why) end
    if won then S.log(Config.LogClear, 'cleared', 'Storage unit cleared out', 'info', src, { { 'Unit', S.label(u) } })
    else S.log(Config.LogRent, 'left', 'Storage unit given up', 'info', src, { { 'Unit', S.label(u) } }) end
    return { ok = true, msg = 'left' }
end)

Callback.register('bid', function(src, id, amount)
    local u, cid = ask(src, id)
    if not u then return cid end
    if not Config.Auction.Anywhere and not S.siteAt(src) then return fail('err_far') end
    amount = math.type(amount) == 'integer' and amount or type(amount) == 'number' and amount == math.floor(amount) and math.tointeger(amount) or nil
    if not amount then return fail('err_low', S.minBid(u)) end
    return S.placeBid(src, cid, u, amount)
end)
