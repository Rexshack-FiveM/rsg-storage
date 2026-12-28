-- The weekly rent, and bids that go back to bidders.
local core = S.core
local WEEK = Config.Rent.Days * 86400
local GRACE = Config.Rent.GraceHours * 3600

-- Takes money from a player who is here. Returns the account, or nil.
function S.take(src, amount, reason)
    for _, account in ipairs(Config.PayFrom) do
        if (core:GetMoney(src, account) or 0) >= amount and core:RemoveMoney(src, account, amount, reason) then return account end
    end
end

-- A payment was made: the next one is a week later. Weeks in which the server was down are not charged afterwards.
function S.paid(u)
    local now = os.time()
    u.due = u.due + WEEK > now and u.due + WEEK or now + WEEK
    u.late, u.tryAt = 0, nil
    Economy.Collect(u.rent, 'service:storage')
    S.save(u)
end

-- true: paid. false: there is not enough. nil: cannot be said now, try again. gone: the character does not exist any more. Yields when they are offline.
local function charge(u)
    local src = S.srcOf[u.cid]
    if src then return (core:GetMoney(src, 'bank') or 0) >= u.rent and core:RemoveMoney(src, 'bank', u.rent, 'service:storage') == true end
    if not Config.Rent.Offline then return false end
    local ok, err = core:OfflineMoney(u.cid, 'bank', -u.rent, 'service:storage')
    if ok then return true end
    if err == 'funds' then return false end
    if err == 'not_found' then return 'gone' end
end

function S.tickRent(u, now)
    if u.due > now then return end
    local over = u.late > 0 and now >= u.late + GRACE
    if not over and not S.srcOf[u.cid] and u.tryAt and now < u.tryAt then return end
    local res = S.lock(u, function() return charge(u) end)
    if res == true then
        local late = u.late > 0
        S.paid(u)
        return S.notify(S.srcOf[u.cid], late and 'late_paid' or 'rent_paid', 'info', S.label(u), u.rent)
    elseif res == nil then return
    elseif res == 'gone' or over then return S.startAuction(u) end
    u.tryAt = now + Config.Rent.RetryMinutes * 60
    if u.late > 0 then return end
    u.late = now
    S.shut(u)
    S.save(u)
    S.tell(u.cid, 'late', 'error', S.label(u), u.rent, S.hours(GRACE))
    S.log(Config.LogRent, 'late', 'Storage rent not paid', 'warn', S.srcOf[u.cid], { { 'Unit', S.label(u) }, { 'Tenant', ('%s (%s)'):format(u.name, u.cid) }, { 'Rent', '$' .. u.rent } })
end

---------------------------------------------------------------- bids that go back
-- They wait in the database until they are paid, so a restart never loses one.
local refunds = {}
function S.loadRefunds()
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_storage_refunds') or {}) do refunds[#refunds + 1] = { id = r.id, cid = r.citizenid, unit = r.unit, amount = r.amount } end
end

local function forget(r)
    for i, x in ipairs(refunds) do if x == r then table.remove(refunds, i) break end end
    MySQL.update.await('DELETE FROM rsg_storage_refunds WHERE id = ?', { r.id })
end

-- Yields.
local function pay(r)
    if r.busy then return end
    r.busy = true
    S.guard(function()
        local src, ok, err = S.srcOf[r.cid], nil, nil
        if src then ok = core:AddMoney(src, 'bank', r.amount, 'transfer:storage_back') == true
        else ok, err = core:OfflineMoney(r.cid, 'bank', r.amount, 'transfer:storage_back') end
        if ok or err == 'not_found' then
            if not ok then S.ledger(-r.amount, 'character') end
            r.paid = true
            forget(r)
        end
    end)
    r.busy = r.paid -- a payment that was made is never made twice
end

function S.refund(cid, unit, amount)
    if amount < 1 or cid == '' then return end
    CreateThread(function()
        local r = { cid = cid, unit = unit, amount = amount }
        local ok, id = pcall(MySQL.insert.await, 'INSERT INTO rsg_storage_refunds (citizenid, unit, amount) VALUES (?, ?, ?)', { cid, unit, amount })
        r.id = ok and id or 0
        refunds[#refunds + 1] = r
        pay(r)
    end)
end
function S.payRefunds()
    for _, r in ipairs({ table.unpack(refunds) }) do pay(r) end
end

-- Money that leaves the game without passing a player's account, for the ledger of rsg-economy.
function S.ledger(amount, reason) TriggerEvent('rsg-core:server:offlineMoneyChanged', '', 'bank', amount, reason, GetCurrentResourceName()) end
