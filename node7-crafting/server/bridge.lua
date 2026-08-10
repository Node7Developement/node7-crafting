Node7CraftingServer = Node7CraftingServer or {}
local S = Node7CraftingServer

S.Core = exports['node7-core']:GetCoreObject()
S.Tables = S.Tables or {}
S.Recipes = S.Recipes or {}
S.Queues = S.Queues or {}
S.RateLimits = S.RateLimits or {}

function S.Debug(message)
    if Config.Debug then
        print(('[node7-crafting] %s'):format(tostring(message)))
    end
end

function S.Warn(message)
    print(('[node7-crafting] WARNING: %s'):format(tostring(message)))
end

function S.GetPlayer(source)
    local ok, player = pcall(function()
        return exports['node7-core']:GetPlayer(source)
    end)
    if ok and player then return player end
    return S.Core and S.Core.Functions and S.Core.Functions.GetPlayer(source) or nil
end

function S.GetCitizenId(source)
    local player = S.GetPlayer(source)
    return player and player.PlayerData and player.PlayerData.citizenid or nil
end

function S.GetSharedItems()
    local ok, items = pcall(function()
        return exports['node7-core']:GetShared('Items')
    end)
    if ok and type(items) == 'table' then return items end
    return S.Core and S.Core.Shared and S.Core.Shared.Items or {}
end

function S.ResolveItem(name)
    if type(name) ~= 'string' then return nil end
    return S.GetSharedItems()[name:lower()]
end

local function normalizeAmount(entry)
    return math.max(0, tonumber(entry and (entry.amount or entry.count or entry.quantity)) or 0)
end

function S.GetItemCount(source, itemName)
    itemName = type(itemName) == 'string' and itemName:lower() or ''
    if itemName == '' then return 0 end

    local ok, count = pcall(function()
        return exports['node7-inventory']:GetItemCount(source, itemName)
    end)
    if ok and tonumber(count) then
        return math.max(0, math.floor(tonumber(count)))
    end

    ok, count = pcall(function()
        local item = exports['node7-inventory']:GetItemByName(source, itemName)
        if type(item) == 'table' then
            if item.amount or item.count or item.quantity then return normalizeAmount(item) end
            local total = 0
            for _, entry in pairs(item) do
                if type(entry) == 'table' and tostring(entry.name or ''):lower() == itemName then
                    total = total + normalizeAmount(entry)
                end
            end
            return total
        end
        return 0
    end)
    if ok and tonumber(count) and tonumber(count) > 0 then
        return math.floor(tonumber(count))
    end

    local player = S.GetPlayer(source)
    local items = player and player.PlayerData and player.PlayerData.items
    if type(items) ~= 'table' then return 0 end

    local total = 0
    for _, entry in pairs(items) do
        if type(entry) == 'table' and tostring(entry.name or ''):lower() == itemName then
            total = total + normalizeAmount(entry)
        end
    end
    return total
end

function S.HasItem(source, itemName, amount)
    amount = math.max(1, math.floor(tonumber(amount) or 1))
    local ok, result = pcall(function()
        return exports['node7-inventory']:HasItem(source, itemName, amount)
    end)
    if ok and result ~= nil then
        return result == true
    end
    return S.GetItemCount(source, itemName) >= amount
end

function S.AddItem(source, itemName, amount, metadata)
    amount = math.max(1, math.floor(tonumber(amount) or 1))
    local ok, result, reason = pcall(function()
        return exports['node7-inventory']:AddItem(source, itemName, amount, false, metadata)
    end)
    if not ok then
        S.Warn(('AddItem failed for %s x%s: %s'):format(itemName, amount, tostring(result)))
        return false, tostring(result)
    end
    if result == false then
        return false, tostring(reason or 'inventory_rejected')
    end
    return true
end

function S.RemoveItem(source, itemName, amount)
    amount = math.max(1, math.floor(tonumber(amount) or 1))
    local ok, result, reason = pcall(function()
        return exports['node7-inventory']:RemoveItem(source, itemName, amount)
    end)
    if not ok then
        S.Warn(('RemoveItem failed for %s x%s: %s'):format(itemName, amount, tostring(result)))
        return false, tostring(result)
    end
    if result == false then
        return false, tostring(reason or 'inventory_rejected')
    end
    return true
end

function S.Notify(source, message, kind)
    TriggerClientEvent('node7-crafting:client:notify', source, tostring(message or ''), kind or 'info')
end

function S.IsAdmin(source)
    return source == 0
        or IsPlayerAceAllowed(source, Config.AdminAce)
        or IsPlayerAceAllowed(source, 'node7.admin')
        or IsPlayerAceAllowed(source, 'node7.owner')
end

function S.RateLimit(source, key, milliseconds)
    local now = GetGameTimer()
    local bucket = S.RateLimits[source] or {}
    S.RateLimits[source] = bucket
    local previous = bucket[key] or 0
    if now - previous < milliseconds then return false end
    bucket[key] = now
    return true
end

function S.DistanceTo(source, coords)
    if not coords then return math.huge end
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return math.huge end
    local p = GetEntityCoords(ped)
    local dx, dy, dz = p.x - coords.x, p.y - coords.y, p.z - coords.z
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function S.SafeJsonEncode(value)
    local ok, result = pcall(json.encode, value)
    return ok and result or '[]'
end

function S.SafeJsonDecode(value, fallback)
    local ok, result = pcall(json.decode, value or '')
    return ok and result or fallback
end
