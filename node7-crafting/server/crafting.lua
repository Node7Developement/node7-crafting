local S = Node7CraftingServer

local function queueFor(source)
    local queue = S.Queues[source]
    if not queue then
        queue = { items = {}, active = nil, nextId = 1 }
        S.Queues[source] = queue
    end
    return queue
end

local function resolvedQueueEntry(entry)
    local recipe = S.GetRecipe(entry.recipeId)
    local item = recipe and S.ResolveItem(recipe.output) or nil
    return {
        id = entry.id,
        recipeId = entry.recipeId,
        item = recipe and recipe.output or nil,
        image = item and item.image or nil,
        label = item and item.label or entry.recipeId,
        quantity = entry.quantity,
        output = recipe and recipe.amount or 1,
        duration = entry.duration,
        status = entry.status or 'queued',
        progress = entry.progress or 0,
        cancellable = entry.status ~= 'complete' and entry.status ~= 'failed'
    }
end

function S.BuildQueuePayload(source)
    local queue = queueFor(source)
    local payload = {}
    if queue.active then payload[#payload + 1] = resolvedQueueEntry(queue.active) end
    for i = 1, #queue.items do payload[#payload + 1] = resolvedQueueEntry(queue.items[i]) end
    return payload
end

local function syncQueue(source)
    TriggerClientEvent('node7-crafting:client:setQueue', source, S.BuildQueuePayload(source))
end

local function saveRefund(citizenid, items, reason)
    if not citizenid or type(items) ~= 'table' or #items == 0 then return end
    local ok, err = pcall(function()
        MySQL.insert.await(
            'INSERT INTO node7_crafting_refunds (citizenid, items_json, reason) VALUES (?, ?, ?)',
            { citizenid, S.SafeJsonEncode(items), tostring(reason or 'craft_refund') }
        )
    end)
    if not ok then S.Warn(('Could not persist refund for %s: %s'):format(citizenid, tostring(err))) end
end

local function refundItems(source, citizenid, items, reason)
    if type(items) ~= 'table' or #items == 0 then return true end
    local remaining = {}
    local online = source and source > 0 and GetPlayerPing(source) > 0
    for i = 1, #items do
        local row = items[i]
        local added = false
        if online then
            added = S.AddItem(source, row.item, row.amount)
        end
        if not added then remaining[#remaining + 1] = row end
    end
    if #remaining > 0 then saveRefund(citizenid, remaining, reason) end
    return #remaining == 0
end

function S.DeliverPendingRefunds(source)
    local citizenid = S.GetCitizenId(source)
    if not citizenid then return 0 end

    local rows = MySQL.query.await(
        'SELECT id, items_json FROM node7_crafting_refunds WHERE citizenid = ? ORDER BY id ASC',
        { citizenid }
    ) or {}

    local delivered = 0
    for i = 1, #rows do
        local row = rows[i]
        local items = S.SafeJsonDecode(row.items_json, {})
        local remaining = {}
        for j = 1, #items do
            local item = items[j]
            local ok = S.AddItem(source, item.item, item.amount)
            if ok then delivered = delivered + (tonumber(item.amount) or 0)
            else remaining[#remaining + 1] = item end
        end

        if #remaining == 0 then
            MySQL.update.await('DELETE FROM node7_crafting_refunds WHERE id = ?', { row.id })
        else
            MySQL.update.await(
                'UPDATE node7_crafting_refunds SET items_json = ? WHERE id = ?',
                { S.SafeJsonEncode(remaining), row.id }
            )
        end
    end

    if delivered > 0 then
        S.Notify(source, ('Returned %d reserved crafting item(s).'):format(delivered), 'success')
    end
    return delivered
end

local function validateRequirements(source, recipe, quantity)
    if not recipe then return false, 'recipe_not_found' end
    quantity = math.max(1, math.floor(tonumber(quantity) or 1))

    if recipe.blueprint and not S.HasItem(source, recipe.blueprint, 1) then
        return false, 'missing_blueprint'
    end
    for _, tool in pairs(recipe.tools or {}) do
        if not S.HasItem(source, tool, 1) then
            return false, ('missing_tool:%s'):format(tool)
        end
    end
    for itemName, amount in pairs(recipe.ingredients or {}) do
        local needed = math.max(1, math.floor(tonumber(amount) or 1)) * quantity
        if not S.HasItem(source, itemName, needed) then
            return false, ('missing_ingredient:%s'):format(itemName)
        end
    end
    return true
end

local function reserveRecipe(source, recipe, quantity)
    local reservation = {}
    for itemName, amount in pairs(recipe.ingredients or {}) do
        local total = math.max(1, math.floor(tonumber(amount) or 1)) * quantity
        local ok, reason = S.RemoveItem(source, itemName, total)
        if not ok then
            refundItems(source, S.GetCitizenId(source), reservation, 'reservation_rollback')
            return false, reason or ('remove_failed:%s'):format(itemName)
        end
        reservation[#reservation + 1] = { item = itemName, amount = total }
    end

    if recipe.blueprint and recipe.consumeBlueprint == true then
        local total = quantity
        local ok, reason = S.RemoveItem(source, recipe.blueprint, total)
        if not ok then
            refundItems(source, S.GetCitizenId(source), reservation, 'blueprint_rollback')
            return false, reason or 'blueprint_remove_failed'
        end
        reservation[#reservation + 1] = { item = recipe.blueprint, amount = total }
    end

    return true, reservation
end

local function refreshUi(source, tableId)
    local payload = S.BuildUiPayload(source, tableId)
    if payload then TriggerClientEvent('node7-crafting:client:updateUi', source, payload) end
end

local function finishEntry(source, entry, status, message, kind)
    entry.status = status
    TriggerClientEvent('node7-crafting:client:craftFinished', source, {
        id = entry.id,
        recipeId = entry.recipeId,
        status = status,
        message = message,
        kind = kind
    })
end

local function processNext(source)
    local queue = queueFor(source)
    if queue.active or #queue.items == 0 then return end

    local entry = table.remove(queue.items, 1)
    queue.active = entry
    entry.status = 'crafting'
    entry.progress = 0
    syncQueue(source)

    local recipe = S.GetRecipe(entry.recipeId)
    local output = recipe and S.ResolveItem(recipe.output)
    if not recipe or not output then
        refundItems(source, entry.citizenid, entry.reservation, 'invalid_recipe')
        finishEntry(source, entry, 'failed', 'Recipe is no longer available.', 'error')
        queue.active = nil
        syncQueue(source)
        processNext(source)
        return
    end

    TriggerClientEvent('node7-crafting:client:craftStarted', source, {
        id = entry.id,
        recipeId = entry.recipeId,
        item = recipe.output,
        image = output.image,
        label = output.label or recipe.output,
        quantity = entry.quantity,
        output = recipe.amount,
        duration = entry.duration,
        tableId = entry.tableId
    })

    CreateThread(function()
        local started = GetGameTimer()
        local cancelledReason = nil

        while GetGameTimer() - started < entry.duration do
            Wait(400)
            if entry.cancelled then
                cancelledReason = entry.cancelReason or 'cancelled'
                break
            end
            if GetPlayerPing(source) <= 0 then
                cancelledReason = 'player_disconnected'
                break
            end
            local near = S.IsNearTable(source, entry.tableId, Config.CancelDistance)
            if not near then
                cancelledReason = 'moved_too_far'
                break
            end
        end

        if cancelledReason then
            if Config.RefundOnCancel then
                refundItems(source, entry.citizenid, entry.reservation, cancelledReason)
            end
            finishEntry(source, entry, 'cancelled', 'Craft cancelled.', 'warning')
        else
            local totalOutput = math.max(1, recipe.amount) * entry.quantity
            local added, addReason = S.AddItem(source, recipe.output, totalOutput, recipe.metadata)
            if not added then
                refundItems(source, entry.citizenid, entry.reservation, 'output_delivery_failed')
                finishEntry(source, entry, 'failed', ('Craft failed: %s'):format(tostring(addReason)), 'error')
            else
                finishEntry(source, entry, 'complete', ('Crafted %dx %s.'):format(totalOutput, output.label or recipe.output), 'success')
            end
        end

        -- The source may have disconnected while this timer was running. playerDropped
        -- clears S.Queues[source] and persists reservations; never revive an old queue if
        -- that numeric source id is later reused by another player.
        if S.Queues[source] ~= queue then
            return
        end

        queue.active = nil
        syncQueue(source)
        if GetPlayerPing(source) > 0 then refreshUi(source, entry.tableId) end
        Wait(250)
        if S.Queues[source] == queue then
            processNext(source)
        end
    end)
end

function S.QueueCraft(source, tableId, recipeId, quantity)
    if not S.RateLimit(source, 'craft', 250) then return false, 'slow_down' end
    local near, tableData = S.IsNearTable(source, tableId, Config.CraftDistance)
    if not near then return false, tableData end

    local recipe = S.GetRecipe(tostring(recipeId or ''))
    if not recipe then return false, 'recipe_not_found' end

    quantity = math.floor(tonumber(quantity) or 1)
    if quantity < 1 or quantity > Config.MaxQuantityPerRequest then
        return false, 'invalid_quantity'
    end

    local queue = queueFor(source)
    local queueLength = #queue.items + (queue.active and 1 or 0)
    if queueLength >= Config.MaxQueue then return false, 'queue_full' end

    local maxCraftable = S.GetMaxCraftable(source, recipe)
    if quantity > maxCraftable then return false, 'not_enough_materials' end

    local valid, reason = validateRequirements(source, recipe, quantity)
    if not valid then return false, reason end

    local reserved, reservationOrReason = reserveRecipe(source, recipe, quantity)
    if not reserved then return false, reservationOrReason end

    local duration = recipe.duration * quantity
    local id = ('craft_%d_%d_%d'):format(source, GetGameTimer(), queue.nextId)
    queue.nextId = queue.nextId + 1

    local entry = {
        id = id,
        recipeId = tostring(recipeId),
        quantity = quantity,
        duration = duration,
        tableId = tonumber(tableId),
        citizenid = S.GetCitizenId(source),
        reservation = reservationOrReason,
        status = 'queued',
        cancelled = false
    }

    queue.items[#queue.items + 1] = entry
    syncQueue(source)
    refreshUi(source, tableId)
    processNext(source)
    return true, id
end

function S.CancelCraft(source, id)
    local queue = queueFor(source)
    id = tostring(id or '')

    if queue.active and queue.active.id == id then
        queue.active.cancelled = true
        queue.active.cancelReason = 'player_cancelled'
        return true
    end

    for i = 1, #queue.items do
        local entry = queue.items[i]
        if entry.id == id then
            table.remove(queue.items, i)
            if Config.RefundOnCancel then
                refundItems(source, entry.citizenid, entry.reservation, 'queued_cancel')
            end
            finishEntry(source, entry, 'cancelled', 'Queued craft cancelled.', 'warning')
            syncQueue(source)
            refreshUi(source, entry.tableId)
            return true
        end
    end

    return false, 'queue_entry_not_found'
end

RegisterNetEvent('node7-crafting:server:queueCraft', function(tableId, recipeId, quantity)
    local src = source
    local ok, result = S.QueueCraft(src, tableId, recipeId, quantity)
    if not ok then
        S.Notify(src, ('Cannot craft: %s'):format(tostring(result)), 'error')
        refreshUi(src, tableId)
    end
end)

RegisterNetEvent('node7-crafting:server:cancelCraft', function(id)
    local src = source
    local ok, reason = S.CancelCraft(src, id)
    if not ok then S.Notify(src, ('Cannot cancel craft: %s'):format(tostring(reason)), 'error') end
end)

AddEventHandler('playerDropped', function()
    local src = source
    local queue = S.Queues[src]
    if not queue then return end

    if queue.active then
        saveRefund(queue.active.citizenid, queue.active.reservation, 'disconnect_active')
        queue.active.reservation = {}
    end
    for i = 1, #queue.items do
        local entry = queue.items[i]
        saveRefund(entry.citizenid, entry.reservation, 'disconnect_queue')
        entry.reservation = {}
    end
    S.Queues[src] = nil
    S.RateLimits[src] = nil
end)

AddEventHandler('Node7Core:Server:PlayerLoaded', function(Player)
    local src = Player and Player.PlayerData and Player.PlayerData.source
    if src then
        CreateThread(function()
            Wait(1500)
            S.DeliverPendingRefunds(src)
        end)
    end
end)

exports('QueueCraft', function(source, tableId, recipeId, quantity) return S.QueueCraft(source, tableId, recipeId, quantity) end)
exports('CancelCraft', function(source, id) return S.CancelCraft(source, id) end)
exports('GetQueue', function(source) return S.BuildQueuePayload(source) end)
