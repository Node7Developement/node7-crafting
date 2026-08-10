local S = Node7CraftingServer

local function tableCountForCitizen(citizenid)
    local count = 0
    for _, data in pairs(S.Tables) do
        if data.owner_citizenid == citizenid then count = count + 1 end
    end
    return count
end

local function broadcastTables(target)
    local list = {}
    for _, data in pairs(S.Tables) do
        list[#list + 1] = data
    end
    table.sort(list, function(a, b) return a.id < b.id end)
    TriggerClientEvent('node7-crafting:client:setTables', target or -1, list)
end

function S.LoadTables()
    local rows = MySQL.query.await('SELECT id, owner_citizenid, model, x, y, z, heading, created_at FROM node7_crafting_tables ORDER BY id ASC') or {}
    S.Tables = {}
    for i = 1, #rows do
        local row = rows[i]
        local id = tonumber(row.id)
        if id then
            S.Tables[id] = {
                id = id,
                owner_citizenid = tostring(row.owner_citizenid or ''),
                model = tostring(row.model or Config.TableModel),
                x = tonumber(row.x) or 0.0,
                y = tonumber(row.y) or 0.0,
                z = tonumber(row.z) or 0.0,
                heading = tonumber(row.heading) or 0.0
            }
        end
    end
    print(('[node7-crafting] Loaded %d persistent crafting tables.'):format(#rows))
    broadcastTables(-1)
end

function S.GetTable(id)
    return S.Tables[tonumber(id)]
end

function S.IsNearTable(source, id, distance)
    local data = S.GetTable(id)
    if not data then return false, 'table_not_found' end
    local dist = S.DistanceTo(source, data)
    if dist > (distance or Config.CraftDistance) then
        return false, 'too_far'
    end
    return true, data
end

function S.CreateTable(source, coords, heading)
    if not S.RateLimit(source, 'place', 750) then return false, 'slow_down' end
    local citizenid = S.GetCitizenId(source)
    if not citizenid then return false, 'player_not_loaded' end
    if type(coords) ~= 'table' then return false, 'invalid_coords' end

    local x, y, z = tonumber(coords.x), tonumber(coords.y), tonumber(coords.z)
    if not x or not y or not z then return false, 'invalid_coords' end

    if S.DistanceTo(source, { x = x, y = y, z = z }) > Config.MaxPlacementDistance then
        return false, 'placement_too_far'
    end

    if tableCountForCitizen(citizenid) >= Config.MaxTablesPerCharacter then
        return false, 'table_limit'
    end

    for _, existing in pairs(S.Tables) do
        local dx, dy, dz = existing.x - x, existing.y - y, existing.z - z
        local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
        if distance < Config.MinimumTableSpacing then
            return false, 'too_close_to_table'
        end
    end

    if not S.HasItem(source, Config.TableItem, 1) then
        return false, 'missing_table_item'
    end

    local removed, removeReason = S.RemoveItem(source, Config.TableItem, 1)
    if not removed then return false, removeReason or 'remove_failed' end

    local ok, idOrError = pcall(function()
        return MySQL.insert.await(
            'INSERT INTO node7_crafting_tables (owner_citizenid, model, x, y, z, heading) VALUES (?, ?, ?, ?, ?, ?)',
            { citizenid, Config.TableModel, x, y, z, tonumber(heading) or 0.0 }
        )
    end)

    local id = ok and tonumber(idOrError) or nil
    if not id then
        S.AddItem(source, Config.TableItem, 1)
        S.Warn(('Table insert failed for %s: %s'):format(citizenid, tostring(idOrError)))
        return false, 'database_error'
    end

    local data = {
        id = id,
        owner_citizenid = citizenid,
        model = Config.TableModel,
        x = x, y = y, z = z,
        heading = tonumber(heading) or 0.0
    }
    S.Tables[id] = data
    TriggerClientEvent('node7-crafting:client:addTable', -1, data)
    return true, data
end

function S.RemoveTable(source, id, returnItem)
    id = tonumber(id)
    local data = S.Tables[id]
    if not data then return false, 'table_not_found' end

    if source ~= 0 then
        local near, reason = S.IsNearTable(source, id, Config.CraftDistance + 1.0)
        if not near then return false, reason end

        local citizenid = S.GetCitizenId(source)
        local allowed = citizenid and citizenid == data.owner_citizenid
        if not allowed and not S.IsAdmin(source) then
            return false, 'not_owner'
        end
    end

    if returnItem and source ~= 0 then
        local added, reason = S.AddItem(source, Config.TableItem, 1)
        if not added then return false, reason or 'inventory_full' end
    end

    local ok, affected = pcall(function()
        return MySQL.update.await('DELETE FROM node7_crafting_tables WHERE id = ?', { id })
    end)

    if not ok then
        if returnItem and source ~= 0 then
            S.RemoveItem(source, Config.TableItem, 1)
        end
        S.Warn(('Failed deleting crafting table %s: %s'):format(id, tostring(affected)))
        return false, 'database_error'
    end

    S.Tables[id] = nil
    TriggerClientEvent('node7-crafting:client:removeTable', -1, id)
    return true
end

RegisterNetEvent('node7-crafting:server:requestTables', function()
    broadcastTables(source)
end)

RegisterNetEvent('node7-crafting:server:placeTable', function(coords, heading)
    local src = source
    local ok, result = S.CreateTable(src, coords, heading)
    TriggerClientEvent('node7-crafting:client:placementResult', src, ok, result)
    if not ok then S.Notify(src, ('Could not place crafting table: %s'):format(tostring(result)), 'error') end
end)

RegisterNetEvent('node7-crafting:server:pickupTable', function(id)
    local src = source
    local ok, reason = S.RemoveTable(src, id, true)
    if ok then
        S.Notify(src, 'Crafting table picked up.', 'success')
    else
        S.Notify(src, ('Could not pick up table: %s'):format(tostring(reason)), 'error')
    end
end)

RegisterNetEvent('node7-crafting:server:openTable', function(id)
    local src = source
    if not S.RateLimit(src, 'open', 300) then return end
    local near, reason = S.IsNearTable(src, id, Config.CraftDistance)
    if not near then
        S.Notify(src, ('Cannot open crafting table: %s'):format(tostring(reason)), 'error')
        return
    end
    S.DeliverPendingRefunds(src)
    local payload, payloadReason = S.BuildUiPayload(src, id)
    if not payload then
        S.Notify(src, ('Crafting UI failed: %s'):format(tostring(payloadReason)), 'error')
        return
    end
    TriggerClientEvent('node7-crafting:client:openUi', src, payload)
end)

exports('GetTable', function(id) return S.GetTable(id) end)
exports('GetTables', function() return S.Tables end)
exports('CreateTable', function(source, coords, heading) return S.CreateTable(source, coords, heading) end)
exports('RemoveTable', function(source, id, returnItem) return S.RemoveTable(source, id, returnItem == true) end)

CreateThread(function()
    local waited = 0
    while not S.SchemaReady and waited < 10000 do
        Wait(200)
        waited = waited + 200
    end

    if not S.SchemaReady then
        S.Warn('Crafting tables were not loaded because the database schema is unavailable.')
        return
    end

    local ok, err = pcall(S.LoadTables)
    if not ok then
        S.Warn(('Crafting table load failed: %s'):format(tostring(err)))
    end
end)
