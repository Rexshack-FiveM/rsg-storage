-- From a tenant who did not pay to the next one: the auction, the days to clear out, and the empty unit.
local core, units = S.core, S.units
local A = Config.Auction

-- Yields. A unit with nothing in it is not worth an auction and is simply free again.
function S.startAuction(u)
    local tenant, name, freed = u.cid, u.name, false
    local done = S.lock(u, function()
        S.shut(u)
        local empty = S.empty(u)
        if empty == nil then return false end
        if empty then
            freed = S.free(u)
            return freed
        end
        u.status, u.due, u.late, u.bid, u.bidder, u.bidderName = 'auction', os.time() + math.floor(A.Hours * 3600), 0, 0, '', ''
        S.save(u)
        return true
    end)
    if not done then return false end
    S.tell(tenant, freed and 'lost_empty' or 'lost', 'error', S.label(u))
    S.log(Config.LogAuctions, freed and 'lost' or 'auction', freed and 'Empty storage unit taken back' or 'Storage auction started', 'warn', nil,
        { { 'Unit', S.label(u) }, { 'Tenant', ('%s (%s)'):format(name, tenant) } })
    if not freed and A.Announce then
        for cid, src in pairs(S.srcOf) do if cid ~= tenant then S.notify(src, 'auction_new', 'info', S.label(u), S.minBid(u)) end end
    end
    return true
end

function S.minBid(u)
    if u.bid < 1 then return math.max(1, math.floor(u.rent * A.Start)) end
    return u.bid + math.max(A.MinStep, math.ceil(u.bid * A.Step))
end

-- Nothing in here waits, so two bids can never both be the highest. The money is taken at once and goes back when somebody bids more.
function S.placeBid(src, cid, u, amount)
    local now = os.time()
    if u.status ~= 'auction' or u.busy or u.due <= now then return S.fail('err_over') end
    if u.cid == cid and not A.TenantMayBid then return S.fail('err_tenant') end
    if u.bidder == cid then return S.fail('err_highest') end
    local min = S.minBid(u)
    if amount < min then return S.fail('err_low', min) end
    if amount > A.MaxBid then return S.fail('err_high', A.MaxBid) end
    if (core:GetMoney(src, 'bank') or 0) < amount or not core:RemoveMoney(src, 'bank', amount, 'transfer:storage_bid') then return S.fail('err_bank', amount) end
    local before, was = u.bidder, u.bid
    u.bid, u.bidder, u.bidderName = amount, cid, S.nameOf(src)
    u.due = math.max(u.due, now + A.ExtendMinutes * 60)
    S.save(u)
    S.refund(before, u.id, was)
    S.tell(before, 'outbid', 'warn', S.label(u), amount, was)
    S.log(Config.LogBids, 'bid', 'Storage bid', 'info', src, { { 'Unit', S.label(u) }, { 'Bid', '$' .. amount } })
    return { ok = true, msg = 'bid_done' }
end

local function finish(u)
    if u.bidder == '' then
        if S.lock(u, function() return S.free(u) end) then
            S.log(Config.LogAuctions, 'no_bids', 'Storage auction without bids, contents deleted', 'info', nil, { { 'Unit', S.label(u) } })
        end
        return
    end
    local bid = u.bid
    u.status, u.cid, u.name, u.due, u.late = 'clear', u.bidder, u.bidderName, os.time() + math.floor(A.ClearDays * 86400), 0
    u.bid, u.bidder, u.bidderName, u.warned = 0, '', '', nil
    S.save(u)
    S.ledger(-bid, 'service:storage_auction') -- the bidder paid with a transfer; now the money is really gone
    Economy.Collect(bid, 'service:storage_auction')
    S.tell(u.cid, 'won', 'success', S.label(u), bid, S.hours(u.due - os.time()))
    S.log(Config.LogAuctions, 'won', 'Storage auction won', bid >= Config.LogAlert and 'warn' or 'success', S.srcOf[u.cid],
        { { 'Unit', S.label(u) }, { 'Winner', ('%s (%s)'):format(u.name, u.cid) }, { 'Bid', '$' .. bid } })
end

-- The winner is done, or out of time. Yields.
local function tickClear(u, now)
    local over = u.due <= now
    local cid, name, empty = u.cid, u.name, nil
    local freed = S.lock(u, function()
        empty = S.empty(u)
        if empty == nil or not empty and not over then return false end
        return S.free(u)
    end)
    if freed then
        S.tell(cid, empty and 'cleared' or 'expired', empty and 'success' or 'warn', S.label(u))
        S.log(Config.LogClear, empty and 'cleared' or 'expired', empty and 'Storage unit cleared out' or 'Storage unit not cleared out, contents deleted', empty and 'info' or 'warn', nil,
            { { 'Unit', S.label(u) }, { 'Winner', ('%s (%s)'):format(name, cid) } })
    elseif u.due - now < 86400 and not u.warned and not over and Config.Auction.ClearDays > 1 then
        u.warned = true
        S.tell(cid, 'clear_soon', 'warn', S.label(u), S.hours(u.due - now))
    end
end

function S.tick(u, now)
    if u.status == 'rented' then S.tickRent(u, now)
    elseif u.status == 'auction' then if u.due <= now and not u.busy then finish(u) end
    elseif u.status == 'clear' then tickClear(u, now) end
end

-- A deleted character: their unit goes to auction, a bid is gone with them, and what they won is deleted.
AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    if not S.ready then return end
    for _, u in pairs(units) do
        if u.status == 'auction' and u.bidder == cid then
            S.ledger(-u.bid, 'character')
            u.bid, u.bidder, u.bidderName = 0, '', ''
            u.due = math.max(u.due, os.time() + 3600) -- time for others to bid again
            S.save(u)
        elseif u.cid == cid and u.status ~= 'auction' then -- the next tick does the rest
            u.cid, u.due = '', 0
            S.shut(u)
            S.save(u)
        end
    end
end)
