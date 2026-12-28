-- The storage sites on the map: blips, the clerks and the target. The server decides everything that matters.
Storage = {}
local clerks, blips = {}, {} -- clerks: [site] = { ped, zone, target }

function Storage.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'lock' }) end
local function useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end

local function options()
    return { {
        name = 'storage_site', label = L('target'), icon = 'fa-solid fa-warehouse', distance = Config.Distance,
        canInteract = function() return not Storage.isOpen() end,
        onSelect = function() CreateThread(function() Storage.open('here') end) end,
    } }
end

local function loadModel(name)
    local model = joaat(name)
    if not IsModelInCdimage(model) then return end
    RequestModel(model)
    local till = GetGameTimer() + 5000
    while not HasModelLoaded(model) and GetGameTimer() < till do Wait(20) end
    return HasModelLoaded(model) and model or nil
end

-- The clerk with the clipboard. Only this player's game has them.
local function makeClerk(site)
    local model = Config.Npc and loadModel(Config.Npc.Model)
    if not model then return end
    local at = site.door
    local ok, z = GetGroundZFor_3dCoord(at.x, at.y, at.z + 1.0, false)
    local ped = CreatePed(4, model, at.x, at.y, ok and math.abs(z - at.z) < 1.0 and z or at.z, site.heading or 0.0, false, false)
    SetModelAsNoLongerNeeded(model)
    if ped == 0 then return end
    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    SetPedCanRagdoll(ped, false)
    FreezeEntityPosition(ped, true)
    TaskStartScenarioInPlace(ped, Config.Npc.Scenario, 0, true)
    return ped
end

local function removeClerk(key)
    local c = clerks[key]
    if not c then return end
    local target = GetResourceState('rsg-target') == 'started'
    if c.zone and target then exports['rsg-target']:removeZone(c.zone) end
    if c.ped and DoesEntityExist(c.ped) then
        if c.target and target then exports['rsg-target']:removeLocalEntity(c.ped, { 'storage_site' }) end
        DeleteEntity(c.ped)
    end
    clerks[key] = nil
end

-- Makes what is missing: the clerk, and the target on them. Without a clerk (switched off, or no model) the spot itself is the target.
local function keepClerk(key, site)
    local c = clerks[key]
    if c and c.ped and not DoesEntityExist(c.ped) then c = nil end
    if not c then
        c = { ped = makeClerk(site) }
        clerks[key] = c
    end
    if not useTarget() then return end
    if c.ped and not c.target then
        c.target = true
        exports['rsg-target']:addLocalEntity(c.ped, options())
    elseif not c.ped and not c.zone then
        c.zone = exports['rsg-target']:addSphereZone({ coords = site.door + vector3(0.0, 0.0, 1.0), radius = 1.5, name = 'rsg-storage:' .. key, options = options() })
    end
end
-- A restarted rsg-target has forgotten everything; the loop below adds it again.
AddEventHandler('onClientResourceStart', function(res)
    if res == 'rsg-target' then for _, c in pairs(clerks) do c.zone, c.target = nil, nil end end
end)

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
    local range = Config.Npc and Config.Npc.Range or 50.0
    while true do
        local pos = GetEntityCoords(PlayerPedId())
        for key, site in pairs(Config.Sites) do
            local gap = #(pos - site.door)
            if gap < range then keepClerk(key, site) elseif gap > range + 20.0 then removeClerk(key) end
        end
        Wait(1000)
    end
end)

-- Without rsg-target: the E key next to the clerk.
CreateThread(function()
    while true do
        local wait, ped = 1000, PlayerPedId()
        if not useTarget() and not IsPedInAnyVehicle(ped, true) then
            local pos = GetEntityCoords(ped)
            for _, site in pairs(Config.Sites) do
                local gap = #(pos - site.door)
                if gap < 15.0 then wait = math.min(wait, 200) end
                if gap < Config.Distance and not Storage.isOpen() and not IsNuiFocused() then
                    wait = 0
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName(L('prompt'))
                    EndTextCommandDisplayHelp(0, false, true, -1)
                    if IsControlJustPressed(0, 38) then CreateThread(function() Storage.open('here') end) end
                end
            end
        end
        Wait(wait)
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for _, b in ipairs(blips) do RemoveBlip(b) end
    for key in pairs(clerks) do removeClerk(key) end
end)
