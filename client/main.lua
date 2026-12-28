-- The storage sites on the map: blips, markers and the target. The server decides everything that matters.
Storage = {}
local zones, blips = {}, {}

function Storage.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function removeZones()
    if GetResourceState('rsg-target') == 'started' then for _, z in ipairs(zones) do exports['rsg-target']:removeZone(z) end end
    zones = {}
end
local function addZones()
    if not useTarget() then return end
    removeZones()
    for key, site in pairs(Config.Sites) do
        zones[#zones + 1] = exports['rsg-target']:addSphereZone({ coords = site.door + vector3(0.0, 0.0, 1.0), radius = 1.5, name = 'rsg-storage:' .. key, options = { {
            name = 'storage_site', label = L('target'), icon = 'fa-solid fa-warehouse', distance = Config.Distance,
            canInteract = function() return not Storage.isOpen() end,
            onSelect = function() CreateThread(function() Storage.open('here') end) end,
        } } })
    end
end
AddEventHandler('onClientResourceStart', function(res) if res == 'rsg-target' then zones = {} addZones() end end)

CreateThread(function()
    if Config.Blip then
        for _, site in pairs(Config.Sites) do
            local b = AddBlipForCoord(site.door.x, site.door.y, site.door.z)
            SetBlipSprite(b, Config.Blip.sprite)
            SetBlipColour(b, Config.Blip.colour)
            SetBlipScale(b, Config.Blip.scale)
            SetBlipAsShortRange(b, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(L('blip'))
            EndTextCommandSetBlipName(b)
            blips[#blips + 1] = b
        end
    end
    if #zones == 0 then addZones() end
    while true do
        local ped, wait = PlayerPedId(), 700
        if not IsPedInAnyVehicle(ped, true) then
            local pos, near, gap = GetEntityCoords(ped), nil, 25.0
            for _, site in pairs(Config.Sites) do
                local d = #(pos - site.door)
                if d < gap then near, gap = site.door, d end
            end
            local till = GetGameTimer() + 700
            while near and GetGameTimer() < till do
                wait = 0
                DrawMarker(1, near.x, near.y, near.z, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 0.5, 125, 211, 192, 130, false, false, 2, false, nil, nil, false)
                if not useTarget() and gap < Config.Distance and not Storage.isOpen() and not IsNuiFocused() then
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName(L('prompt'))
                    EndTextCommandDisplayHelp(0, false, true, -1)
                    if IsControlJustPressed(0, 38) then CreateThread(function() Storage.open('here') end) end
                end
                Wait(0)
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    removeZones()
end)
