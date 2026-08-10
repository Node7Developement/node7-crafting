Node7CraftingClient = Node7CraftingClient or {}
local C = Node7CraftingClient

C.Crafting = C.Crafting or false
C.ActiveCraft = C.ActiveCraft or nil

function C.StartAnimation(payload)
    if not Config.Animation.enabled then return end
    local ped = PlayerPedId()
    C.Crafting = true
    C.ActiveCraft = payload

    local tableEntity = C.SpawnedTables and C.SpawnedTables[tonumber(payload.tableId)]
    if tableEntity and DoesEntityExist(tableEntity) then
        pcall(function() TaskTurnPedToFaceEntity(ped, tableEntity, 700) end)
        Wait(350)
    end

    if Config.Animation.freeze then
        pcall(function() FreezeEntityPosition(ped, true) end)
    end

    local scenario = Config.Animation.scenario
    if type(scenario) == 'string' and scenario ~= '' then
        local scenarioHash = joaat and joaat(scenario) or GetHashKey(scenario)
        local ok, err = pcall(function()
            TaskStartScenarioInPlace(ped, scenarioHash, -1, true, false, false, false)
        end)
        if not ok and Config.Debug then
            print(('[node7-crafting] Scenario animation failed: %s'):format(tostring(err)))
        end
    end

    TriggerEvent('node7-crafting:client:animationStarted', payload)
end

function C.StopAnimation(reason)
    if not C.Crafting then return end
    local ped = PlayerPedId()
    pcall(function() ClearPedTasks(ped) end)
    pcall(function() FreezeEntityPosition(ped, false) end)
    TriggerEvent('node7-crafting:client:animationStopped', reason, C.ActiveCraft)
    C.Crafting = false
    C.ActiveCraft = nil
end

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        C.StopAnimation('resource_stop')
    end
end)
