local S = Node7CraftingServer

local function ensureSchema()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `node7_crafting_tables` (
            `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
            `owner_citizenid` VARCHAR(64) NOT NULL,
            `model` VARCHAR(100) NOT NULL,
            `x` DOUBLE NOT NULL,
            `y` DOUBLE NOT NULL,
            `z` DOUBLE NOT NULL,
            `heading` DOUBLE NOT NULL DEFAULT 0,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `idx_node7_crafting_tables_owner` (`owner_citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])

    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `node7_crafting_refunds` (
            `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
            `citizenid` VARCHAR(64) NOT NULL,
            `items_json` LONGTEXT NOT NULL,
            `reason` VARCHAR(64) NOT NULL DEFAULT 'craft_refund',
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            KEY `idx_node7_crafting_refunds_citizenid` (`citizenid`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])

    S.SchemaReady = true
end

local function registerTableItem()
    local items = S.GetSharedItems()
    if not items[Config.TableItem] then
        local ok, success, reason = pcall(function()
            return exports['node7-core']:AddItem(Config.TableItem, Config.TableItemDefinition)
        end)
        if not ok or success == false then
            S.Warn(('Could not register %s in node7-core: %s'):format(Config.TableItem, tostring(reason or success)))
        else
            print(('[node7-crafting] Registered runtime core item: %s'):format(Config.TableItem))
        end
    end

    if S.Core and S.Core.Functions and S.Core.Functions.CreateUseableItem then
        S.Core.Functions.CreateUseableItem(Config.TableItem, function(source)
            if not S.HasItem(source, Config.TableItem, 1) then
                S.Notify(source, 'You do not have a crafting table.', 'error')
                return
            end
            TriggerClientEvent('node7-crafting:client:startPlacement', source)
        end)
        print(('[node7-crafting] Usable item ready: %s'):format(Config.TableItem))
    else
        S.Warn('CreateUseableItem was not available from node7-core.')
    end
end

local function canTest(source)
    return source == 0
        or IsPlayerAceAllowed(source, Config.TestAce)
        or IsPlayerAceAllowed(source, ('command.%s'):format(Config.Commands.GiveTable))
        or S.IsAdmin(source)
end

RegisterCommand(Config.Commands.GiveTable, function(source)
    if source == 0 then
        print(('[node7-crafting] /%s must be run in-game.'):format(Config.Commands.GiveTable))
        return
    end
    if not canTest(source) then
        S.Notify(source, 'Missing crafting test permission.', 'error')
        return
    end
    local ok, reason = S.AddItem(source, Config.TableItem, 1)
    if ok then S.Notify(source, 'Crafting Table added. Use it from your inventory.', 'success')
    else S.Notify(source, ('Could not give table: %s'):format(tostring(reason)), 'error') end
end, false)

RegisterCommand(Config.Commands.ListTables, function(source)
    if source ~= 0 and not S.IsAdmin(source) then
        S.Notify(source, 'Missing crafting admin permission.', 'error')
        return
    end

    local count = 0
    for id, data in pairs(S.Tables) do
        count = count + 1
        print(('[node7-crafting] table=%s owner=%s coords=%.2f %.2f %.2f heading=%.2f'):format(
            id, data.owner_citizenid, data.x, data.y, data.z, data.heading
        ))
    end
    print(('[node7-crafting] %d crafting table(s) loaded.'):format(count))
    if source ~= 0 then S.Notify(source, ('%d crafting table(s). Check server console.'):format(count), 'info') end
end, false)

RegisterCommand(Config.Commands.RemoveTable, function(source, args)
    if source ~= 0 and not S.IsAdmin(source) then
        S.Notify(source, 'Missing crafting admin permission.', 'error')
        return
    end

    local id = tonumber(args[1])
    if not id then
        if source == 0 then print(('Usage: %s <tableId>'):format(Config.Commands.RemoveTable))
        else S.Notify(source, ('Usage: /%s <tableId>'):format(Config.Commands.RemoveTable), 'error') end
        return
    end

    local ok, reason = S.RemoveTable(source, id, false)
    if source ~= 0 then
        S.Notify(source, ok and ('Removed crafting table %d.'):format(id) or ('Remove failed: %s'):format(tostring(reason)), ok and 'success' or 'error')
    end
end, false)

RegisterCommand(Config.Commands.ReloadTables, function(source)
    if source ~= 0 and not S.IsAdmin(source) then
        S.Notify(source, 'Missing crafting admin permission.', 'error')
        return
    end
    S.LoadTables()
    if source ~= 0 then S.Notify(source, 'Crafting tables reloaded from database.', 'success') end
end, false)

CreateThread(function()
    Wait(150)
    local ok, err = pcall(ensureSchema)
    if not ok then
        S.SchemaReady = false
        S.Warn(('Database schema initialization failed: %s'):format(tostring(err)))
        return
    end

    Wait(150)
    registerTableItem()
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName == 'node7-core' and GetCurrentResourceName() ~= resourceName then
        CreateThread(function()
            Wait(1000)
            S.Core = exports['node7-core']:GetCoreObject()
            registerTableItem()
        end)
    end
end)
