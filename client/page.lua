-- The page: the units of a site, the player's own units and the auctions. It only shows what the server sends and asks for changes.
local isOpen, opening = false, false
local GENERIC = { ok = false, err = 'err_generic' }

function Storage.isOpen() return isOpen end

local function close()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- tab: 'here' (the units of the site), 'mine' or 'auctions'.
function Storage.open(tab)
    if isOpen or opening or IsPauseMenuActive() or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    opening = true
    local res = Callback.await('page') or GENERIC
    opening = false
    if not res.ok then return Storage.notify(res.err, 'error', table.unpack(res.args or {})) end
    if isOpen or IsNuiFocused() then return end
    local sites = {}
    for key, s in pairs(Config.Sites) do sites[key] = { name = s.name, area = s.area } end
    isOpen = true
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', labels = LocaleTable(), data = res, sites = sites, tab = tab })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) then close() end
            Wait(0)
        end
    end)
end

RegisterNUICallback('close', function(_, cb) cb({}) close() end)
-- While a text box has the cursor the game gets no keys.
RegisterNUICallback('typing', function(d, cb)
    cb({})
    if isOpen then SetNuiFocusKeepInput(not (type(d) == 'table' and d.on == true)) end
end)

local ASKS = { page = {}, rent = { 'id', 'price' }, open = { 'id' }, pay = { 'id' }, leave = { 'id' }, bid = { 'id', 'amount' } }
for name, f in pairs(ASKS) do
    RegisterNUICallback(name, function(d, cb)
        if not isOpen or type(d) ~= 'table' then return cb(GENERIC) end
        if name == 'open' then close() end -- first, so the inventory gets the mouse
        local res = Callback.await(name, d[f[1] or ''], d[f[2] or '']) or GENERIC
        if name == 'open' and not res.ok then Storage.notify(res.err, 'error', table.unpack(res.args or {})) end
        cb(res)
    end)
end

RegisterNUICallback('waypoint', function(d, cb)
    cb({ ok = true })
    local site = type(d) == 'table' and Config.Sites[d.site or '']
    if not site then return end
    SetNewWaypoint(site.door.x, site.door.y)
    Storage.notify('waypoint', 'success')
end)

local function openAny(tab) CreateThread(function() Storage.open(tab == 'auctions' and 'auctions' or 'mine') end) end
exports('Open', openAny)
if Config.Command then RegisterCommand(Config.Command, function() openAny() end, false) end

AddEventHandler('rsg-core:client:dataChanged', function(data) if not data then close() end end)
AddEventHandler('onResourceStop', function(res) if res == GetCurrentResourceName() then close() end end)
