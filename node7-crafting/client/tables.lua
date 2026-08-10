local C = Node7CraftingClient
C.Tables = C.Tables or {}
C.SpawnedTables = C.SpawnedTables or {}

local Core = exports['node7-core']:GetCoreObject()

local function getCitizenId()
    local data = Core and Core.Functions and Core.Functions.GetPlayerData and Core.Functions.GetPlayerData()
    return data and data.citizenid or nil
end

local function requestModel(modelName)
    local model = type(modelName) == 'number' and modelName or (joaat and joaat(modelName) or GetHashKey(modelName))
    RequestModel(model)
    local started = GetGameTimer()
    while not HasModelLoaded(model) do
        Wait(0)
        if GetGameTimer() - started > 7000 then return nil end
    end
    return model
end

local function removeTarget(entity)
    if GetResourceState('ox_target') ~= 'started' then return end
    local ok, err = pcall(function()
        exports.ox_target:removeLocalEntity(entity)
    end)
    if not ok and Config.Debug then
        print(('[node7-crafting] ox_target removeLocalEntity failed: %s'):format(tostring(err)))
    end
end

local function addTarget(id, entity, data)
    if GetResourceState('ox_target') ~= 'started' then
        print('[node7-crafting] ERROR: ox_target is not started; crafting tables cannot be interacted with.')
        return
    end

    local ok, err = pcall(function()
        exports.ox_target:addLocalEntity(entity, {
            {
                name = ('node7_crafting_open_%s'):format(id),
                icon = 'fa-solid fa-hammer',
                label = 'Craft Items',
                distance = Config.TargetDistance,
                onSelect = function()
                    TriggerServerEvent('node7-crafting:server:openTable', id)
                end
            },
            {
                name = ('node7_crafting_pickup_%s'):format(id),
                icon = 'fa-solid fa-box',
                label = 'Pick Up Crafting Table',
                distance = Config.TargetDistance,
                canInteract = function()
                    if not Config.RequireOwnerForPickup then return true end
                    local citizenid = getCitizenId()
                    return citizenid ~= nil and citizenid == data.owner_citizenid
                end,
                onSelect = function()
                    TriggerServerEvent('node7-crafting:server:pickupTable', id)
                end
            }
        })
    end)

    if not ok then
        print(('[node7-crafting] ERROR: ox_target addLocalEntity failed for table %s: %s'):format(id, tostring(err)))
    end
end

local function despawnTable(id)
    id = tonumber(id)
    local entity = C.SpawnedTables[id]
    if entity and DoesEntityExist(entity) then
        removeTarget(entity)
        DeleteEntity(entity)
    end
    C.SpawnedTables[id] = nil
    C.Tables[id] = nil
end

local function spawnTable(data)
    if type(data) ~= 'table' then return end
    local id = tonumber(data.id)
    if not id then return end

    despawnTable(id)
    C.Tables[id] = data

    local model = requestModel(data.model or Config.TableModel)
    if not model then
        print(('[node7-crafting] ERROR: model %s failed to load for crafting table %s.'):format(tostring(data.model), id))
        return
    end

    local ok, entity = pcall(function()
        return CreateObject(model, tonumber(data.x) or 0.0, tonumber(data.y) or 0.0, tonumber(data.z) or 0.0, false, false, false)
    end)

    if not ok or not entity or entity == 0 then
        print(('[node7-crafting] ERROR: could not spawn crafting table %s.'):format(id))
        return
    end

    SetEntityHeading(entity, tonumber(data.heading) or 0.0)
    pcall(function() FreezeEntityPosition(entity, false) end)
    pcall(function() PlaceObjectOnGroundProperly(entity) end)
    FreezeEntityPosition(entity, true)
    pcall(function() SetEntityInvincible(entity, true) end)
    SetModelAsNoLongerNeeded(model)

    C.SpawnedTables[id] = entity
    addTarget(id, entity, data)
end

RegisterNetEvent('node7-crafting:client:setTables', function(list)
    local wanted = {}
    for i = 1, #(list or {}) do
        local data = list[i]
        wanted[tonumber(data.id)] = true
        spawnTable(data)
    end

    local remove = {}
    for id in pairs(C.SpawnedTables) do
        if not wanted[id] then remove[#remove + 1] = id end
    end
    for i = 1, #remove do despawnTable(remove[i]) end
end)

RegisterNetEvent('node7-crafting:client:addTable', spawnTable)
RegisterNetEvent('node7-crafting:client:removeTable', despawnTable)

CreateThread(function()
    Wait(1000)
    TriggerServerEvent('node7-crafting:server:requestTables')
end)

RegisterNetEvent('Node7Core:Client:OnPlayerLoaded', function()
    Wait(750)
    TriggerServerEvent('node7-crafting:server:requestTables')
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    local ids = {}
    for id in pairs(C.SpawnedTables) do ids[#ids + 1] = id end
    for i = 1, #ids do despawnTable(ids[i]) end
end)
