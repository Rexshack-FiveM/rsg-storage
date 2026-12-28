-- For staff: makes days pass for one unit, to test it or to help out.
if not Config.AdminCommand then return end
local units = S.units
local USAGE = ('%s [due | auction | end | expire | release] <unit>, for example: %s auction PB-1'):format(Config.AdminCommand, Config.AdminCommand)

local DO = {
    due = function(u) if u.status == 'rented' and u.late == 0 then u.due = os.time() S.save(u) S.tick(u, os.time()) return true end end, -- the rent is due now
    auction = function(u) -- as if the time to pay was over
        return u.status == 'rented' and S.startAuction(u)
    end,
    ['end'] = function(u) if u.status == 'auction' then u.due = os.time() S.tick(u, os.time()) return true end end,
    expire = function(u) if u.status == 'clear' then u.due = os.time() S.tick(u, os.time()) return true end end,
    release = function(u) -- the contents are deleted and a bid goes back
        if u.status == 'free' then return end
        local bidder, bid = u.bidder, u.bid
        if not S.lock(u, function() return S.free(u) end) then return end
        S.refund(bidder, u.id, bid)
        return true
    end,
}

RegisterCommand(Config.AdminCommand, function(src, args)
    if src ~= 0 and not IsPlayerAceAllowed(src, Config.Ace) then return S.notify(src, 'err_access', 'error') end
    if not S.ready then return end
    local fn, u = DO[args[1] or ''], units[(args[2] or ''):upper()]
    if not fn or not u then return src == 0 and print(USAGE) or S.notify(src, 'err_usage', 'info') end
    local ok = fn(u) and true or false
    if ok then S.log(Config.LogAdmin, 'admin', 'Staff command', 'admin', src ~= 0 and src or nil, { { 'Command', ('%s %s'):format(args[1], u.id) } }) end
    if src == 0 then print(ok and 'Done.' or ('Not possible: the unit is %s.'):format(u.status)) else S.notify(src, ok and 'admin_done' or 'err_state', ok and 'success' or 'warn') end
end, false)

-- For other resources: the units of a character, { id, label, status, due }.
exports('GetUnits', function(cid)
    local list = {}
    for _, id in ipairs(S.order) do
        local u = units[id]
        if u.cid == cid and (u.status == 'rented' or u.status == 'clear') then list[#list + 1] = { id = id, label = S.label(u), status = u.status, due = u.due, late = u.late > 0 } end
    end
    return list
end)
