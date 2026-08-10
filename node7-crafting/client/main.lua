local C = Node7CraftingClient
local Core = exports['node7-core']:GetCoreObject()

local function uiStarted()
    return GetResourceState('node7-crafting-ui') == 'started'
end

local function uiIsOpen()
    if not uiStarted() then return false end
    local ok, result = pcall(function() return exports['node7-crafting-ui']:IsOpen() end)
    return ok and result == true
end

local function localNotify(message, kind)
    message = tostring(message or '')
    kind = kind or 'info'

    if uiIsOpen() then
        pcall(function() exports['node7-crafting-ui']:Notify(message, kind) end)
        return
    end

    local ok = pcall(function()
        exports['node7-core']:Notify(message, kind, 4500, 'CRAFTING')
    end)
    if not ok then
        TriggerEvent('chat:addMessage', { args = { 'NODE7', message } })
    end
end

AddEventHandler('node7-crafting:client:localNotify', localNotify)
RegisterNetEvent('node7-crafting:client:notify', localNotify)

RegisterNetEvent('node7-crafting:client:openUi', function(payload)
    if not uiStarted() then
        localNotify('node7-crafting-ui is not started.', 'error')
        return
    end

    payload = type(payload) == 'table' and payload or {}
    payload.actionEvent = 'node7-crafting:client:uiAction'

    local ok, result = pcall(function()
        return exports['node7-crafting-ui']:Open(payload)
    end)

    if not ok or result == false then
        localNotify(('Crafting UI failed to open: %s'):format(tostring(result)), 'error')
    end
end)

RegisterNetEvent('node7-crafting:client:updateUi', function(payload)
    if uiIsOpen() then
        pcall(function() exports['node7-crafting-ui']:Update(payload) end)
    end
end)

RegisterNetEvent('node7-crafting:client:setQueue', function(queue)
    if uiIsOpen() then
        pcall(function() exports['node7-crafting-ui']:SetQueue(queue or {}) end)
    end
end)

AddEventHandler('node7-crafting:client:uiAction', function(action, data, context)
    data = type(data) == 'table' and data or {}
    context = type(context) == 'table' and context or {}
    local tableId = tonumber(context.tableId)

    if action == 'craft' then
        if not tableId then
            localNotify('Crafting table context was missing.', 'error')
            return
        end
        TriggerServerEvent(
            'node7-crafting:server:queueCraft',
            tableId,
            tostring(data.recipeId or ''),
            math.floor(tonumber(data.quantity) or 1)
        )
    elseif action == 'cancelCraft' then
        TriggerServerEvent('node7-crafting:server:cancelCraft', tostring(data.id or ''))
    end
end)

RegisterNetEvent('node7-crafting:client:craftStarted', function(payload)
    payload = type(payload) == 'table' and payload or {}
    local id = tostring(payload.id or '')
    if id == '' then return end

    C.ProgressToken = id
    C.StartAnimation(payload)

    if uiIsOpen() then
        pcall(function() exports['node7-crafting-ui']:SetBusy(true, 'CRAFTING') end)
    end

    CreateThread(function()
        local started = GetGameTimer()
        local duration = math.max(500, math.floor(tonumber(payload.duration) or 3000))

        while C.ProgressToken == id do
            local elapsed = GetGameTimer() - started
            local fraction = math.min(1.0, elapsed / duration)
            local progress = math.floor(fraction * 100)

            if uiIsOpen() then
                pcall(function()
                    exports['node7-crafting-ui']:SetProgress({
                        id = id,
                        recipeId = payload.recipeId,
                        item = payload.item,
                        image = payload.image,
                        label = payload.label,
                        quantity = payload.quantity,
                        output = payload.output,
                        duration = duration,
                        remainingMs = math.max(0, duration - elapsed),
                        progress = progress,
                        status = progress >= 100 and 'complete' or 'crafting'
                    })
                end)
            end

            if elapsed >= duration then break end
            Wait(100)
        end
    end)
end)

RegisterNetEvent('node7-crafting:client:craftFinished', function(payload)
    payload = type(payload) == 'table' and payload or {}
    local id = tostring(payload.id or '')
    if C.ProgressToken == id then
        C.ProgressToken = nil
        C.StopAnimation(payload.status or 'finished')
    end

    if uiIsOpen() then
        pcall(function()
            exports['node7-crafting-ui']:SetBusy(false)
            exports['node7-crafting-ui']:SetProgress({
                id = id,
                recipeId = payload.recipeId,
                progress = payload.status == 'complete' and 100 or 0,
                remainingMs = 0,
                status = payload.status or 'complete'
            })
        end)
    end

    if payload.message then
        localNotify(payload.message, payload.kind or (payload.status == 'complete' and 'success' or 'warning'))
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        C.ProgressToken = nil
        C.StopAnimation('resource_stop')
        if uiIsOpen() then pcall(function() exports['node7-crafting-ui']:Close() end) end
    end
end)
