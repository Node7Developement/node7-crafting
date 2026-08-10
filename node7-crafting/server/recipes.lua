local S = Node7CraftingServer

local function copyTable(value)
    if type(value) ~= 'table' then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copyTable(v) end
    return out
end

local function validateRecipe(id, recipe)
    if type(id) ~= 'string' or id == '' or type(recipe) ~= 'table' then
        return false, 'invalid_recipe'
    end
    if type(recipe.output) ~= 'string' or not S.ResolveItem(recipe.output) then
        return false, 'invalid_output'
    end
    if type(recipe.ingredients) ~= 'table' then
        return false, 'missing_ingredients'
    end
    for item, amount in pairs(recipe.ingredients) do
        if type(item) ~= 'string' or not S.ResolveItem(item) or (tonumber(amount) or 0) <= 0 then
            return false, ('invalid_ingredient:%s'):format(tostring(item))
        end
    end
    if recipe.blueprint and not S.ResolveItem(recipe.blueprint) then
        return false, 'invalid_blueprint'
    end
    if type(recipe.tools) == 'table' then
        for _, item in pairs(recipe.tools) do
            if not S.ResolveItem(item) then return false, ('invalid_tool:%s'):format(tostring(item)) end
        end
    end
    recipe.id = id
    recipe.amount = math.max(1, math.floor(tonumber(recipe.amount) or 1))
    recipe.duration = math.max(500, math.floor(tonumber(recipe.duration) or 3000))
    recipe.category = tostring(recipe.category or 'general')
    return true
end

function S.RegisterRecipe(id, recipe)
    local candidate = copyTable(recipe)
    local ok, reason = validateRecipe(id, candidate)
    if not ok then
        S.Warn(('Recipe %s rejected: %s'):format(tostring(id), tostring(reason)))
        return false, reason
    end
    S.Recipes[id] = candidate
    return true
end

function S.RegisterRecipes(recipes)
    local added, rejected = 0, {}
    for id, recipe in pairs(recipes or {}) do
        local ok, reason = S.RegisterRecipe(id, recipe)
        if ok then added = added + 1 else rejected[id] = reason end
    end
    return added, rejected
end

function S.GetRecipe(id)
    return S.Recipes[id]
end

function S.GetRecipes()
    return S.Recipes
end

local function buildRequirement(source, itemName, labelPrefix)
    local item = S.ResolveItem(itemName)
    local owned = S.GetItemCount(source, itemName)
    return {
        item = itemName,
        label = labelPrefix or (item and item.label or itemName),
        value = owned > 0 and 'Available' or 'Missing',
        owned = owned,
        met = owned > 0
    }
end

function S.GetMaxCraftable(source, recipe)
    local maxCraftable = Config.MaxQuantityPerRequest
    for itemName, amount in pairs(recipe.ingredients or {}) do
        local owned = S.GetItemCount(source, itemName)
        maxCraftable = math.min(maxCraftable, math.floor(owned / math.max(1, tonumber(amount) or 1)))
    end
    if recipe.blueprint and S.GetItemCount(source, recipe.blueprint) < 1 then
        return 0
    end
    for _, tool in pairs(recipe.tools or {}) do
        if S.GetItemCount(source, tool) < 1 then return 0 end
    end
    return math.max(0, maxCraftable)
end

function S.BuildUiPayload(source, tableId)
    local tableData = S.Tables[tonumber(tableId)]
    if not tableData then return nil, 'table_not_found' end

    local categories = { { id = 'all', label = 'All Recipes' } }
    local seenCategories = { all = true }
    local recipes = {}

    for id, recipe in pairs(S.Recipes) do
        local output = S.ResolveItem(recipe.output)
        if output then
            if not seenCategories[recipe.category] then
                seenCategories[recipe.category] = true
                categories[#categories + 1] = {
                    id = recipe.category,
                    label = recipe.category:gsub('_', ' '):gsub('(%a)([%w_]*)', function(a, b)
                        return a:upper() .. b:lower()
                    end)
                }
            end

            local maxCraftable = S.GetMaxCraftable(source, recipe)
            local ingredients = {}
            for itemName, required in pairs(recipe.ingredients or {}) do
                local item = S.ResolveItem(itemName)
                ingredients[#ingredients + 1] = {
                    item = itemName,
                    label = item and item.label or itemName,
                    image = item and item.image or nil,
                    required = required,
                    owned = S.GetItemCount(source, itemName)
                }
            end
            table.sort(ingredients, function(a, b) return a.label < b.label end)

            local requirements = {}
            local locked, lockReason = false, nil
            if recipe.blueprint then
                local req = buildRequirement(source, recipe.blueprint, 'Blueprint')
                requirements[#requirements + 1] = req
                if not req.met then locked, lockReason = true, 'Blueprint required' end
            end
            for _, toolName in pairs(recipe.tools or {}) do
                local item = S.ResolveItem(toolName)
                local req = buildRequirement(source, toolName, item and item.label or toolName)
                requirements[#requirements + 1] = req
                if not req.met and not locked then locked, lockReason = true, 'Required tool missing' end
            end

            recipes[#recipes + 1] = {
                id = id,
                item = recipe.output,
                label = output.label or recipe.output,
                category = recipe.category,
                description = output.description or '',
                image = output.image,
                output = recipe.amount,
                duration = recipe.duration,
                rarity = recipe.rarity,
                maxCraftable = maxCraftable,
                ingredients = ingredients,
                requirements = requirements,
                locked = locked,
                lockReason = lockReason
            }
        end
    end

    table.sort(categories, function(a, b)
        if a.id == 'all' then return true end
        if b.id == 'all' then return false end
        return a.label < b.label
    end)
    table.sort(recipes, function(a, b)
        if a.category == b.category then return a.label < b.label end
        return a.category < b.category
    end)

    return {
        title = Config.UI.title,
        subtitle = Config.UI.subtitle,
        station = Config.UI.station,
        maxQuantity = Config.UI.maxQuantity,
        context = { tableId = tonumber(tableId) },
        categories = categories,
        recipes = recipes,
        queue = S.BuildQueuePayload(source)
    }
end

CreateThread(function()
    Wait(500)
    S.RegisterRecipes(Node7Crafting.Recipes or {})
    print(('[node7-crafting] Registered %d recipes from shared/recipes.lua.'):format(
        (function() local n = 0 for _ in pairs(S.Recipes) do n = n + 1 end return n end)()
    ))
end)

exports('RegisterRecipe', function(id, recipe) return S.RegisterRecipe(id, recipe) end)
exports('RegisterRecipes', function(recipes) return S.RegisterRecipes(recipes) end)
exports('GetRecipe', function(id) return S.GetRecipe(id) end)
exports('GetRecipes', function() return S.GetRecipes() end)
