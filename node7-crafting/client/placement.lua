local C = Node7CraftingClient
C.Placement = C.Placement or {
    active = false,
    pending = false,
    entity = nil,
    headingOffset = 0.0,
    prompts = nil,
    promptGroup = nil
}

-- NODE7 uses the native RDR3 prompt stack. These are the same prompt natives
-- used by node7-core/client/prompts.lua, kept local so placement does not need
-- a second UI or RegisterKeyMapping commands.
local PROMPT_REGISTER_BEGIN = 0x04F97DE45A519419
local PROMPT_SET_CONTROL_ACTION = 0xB5352B7494A08258
local PROMPT_SET_TEXT = 0x5DD02A8318420DD7
local PROMPT_SET_ENABLED = 0x8A0FB4D03A630D21
local PROMPT_SET_VISIBLE = 0x71215ACCFDE075EE
local PROMPT_SET_STANDARD_MODE = 0xCC6656799977741B
local PROMPT_SET_GROUP = 0x2F11D3A254169EA4
local PROMPT_REGISTER_END = 0xF7AA2696A22AD8B9
local PROMPT_ACTIVE_GROUP_THIS_FRAME = 0xC65A45D4453C2627

local function notify(message, kind)
    TriggerEvent('node7-crafting:client:localNotify', message, kind)
end

local function controlHash(name, fallback)
    if Node7Shared and Node7Shared.Keybinds and Node7Shared.Keybinds[name] then
        return Node7Shared.Keybinds[name]
    end
    return fallback
end

local configured = Config.PlacementControls or {}
local Controls = {
    Confirm = configured.Confirm or controlHash('E', 0xCEFD9220),
    Cancel = configured.Cancel or controlHash('BACKSPACE', 0x156F7119),
    RotateLeft = configured.RotateLeft or controlHash('LEFT', 0xA65EBAB4),
    RotateRight = configured.RotateRight or controlHash('RIGHT', 0xDEB34313)
}

local function requestModel(modelName)
    local model = type(modelName) == 'number' and modelName or (joaat and joaat(modelName) or GetHashKey(modelName))

    local valid = true
    if type(IsModelInCdimage) == 'function' then
        local ok, result = pcall(IsModelInCdimage, model)
        if ok and result == false then valid = false end
    end
    if valid and type(IsModelValid) == 'function' then
        local ok, result = pcall(IsModelValid, model)
        if ok and result == false then valid = false end
    end
    if not valid then return nil, 'invalid_model' end

    RequestModel(model)
    local started = GetGameTimer()
    while not HasModelLoaded(model) do
        Wait(0)
        if GetGameTimer() - started > 7000 then
            return nil, 'model_timeout'
        end
    end
    return model
end

local function createPrompt(control, text, group)
    local prompt = Citizen.InvokeNative(PROMPT_REGISTER_BEGIN, Citizen.ReturnResultAnyway())
    if not prompt then return nil end

    Citizen.InvokeNative(PROMPT_SET_CONTROL_ACTION, prompt, control)
    Citizen.InvokeNative(PROMPT_SET_TEXT, prompt, CreateVarString(10, 'LITERAL_STRING', text))
    Citizen.InvokeNative(PROMPT_SET_ENABLED, prompt, true)
    Citizen.InvokeNative(PROMPT_SET_VISIBLE, prompt, true)
    Citizen.InvokeNative(PROMPT_SET_STANDARD_MODE, prompt, true)
    Citizen.InvokeNative(PROMPT_SET_GROUP, prompt, group, 0)
    Citizen.InvokeNative(PROMPT_REGISTER_END, prompt)
    return prompt
end

local function setPromptVisible(prompt, visible)
    if not prompt then return end
    Citizen.InvokeNative(PROMPT_SET_ENABLED, prompt, visible == true)
    Citizen.InvokeNative(PROMPT_SET_VISIBLE, prompt, visible == true)
end

local function setPromptsVisible(visible)
    local prompts = C.Placement.prompts
    if not prompts then return end
    for _, prompt in pairs(prompts) do
        setPromptVisible(prompt, visible)
    end
end

local function destroyPrompts()
    local state = C.Placement
    if state.prompts then
        for _, prompt in pairs(state.prompts) do
            if prompt then
                pcall(function() UiPromptDelete(prompt) end)
            end
        end
    end
    state.prompts = nil
    state.promptGroup = nil
end

local function setupPrompts()
    destroyPrompts()
    local state = C.Placement
    state.promptGroup = (joaat and joaat('NODE7_CRAFTING_PLACEMENT')) or GetHashKey('NODE7_CRAFTING_PLACEMENT')
    state.prompts = {
        place = createPrompt(Controls.Confirm, 'Place Table', state.promptGroup),
        left = createPrompt(Controls.RotateLeft, 'Rotate Left', state.promptGroup),
        right = createPrompt(Controls.RotateRight, 'Rotate Right', state.promptGroup),
        cancel = createPrompt(Controls.Cancel, 'Cancel', state.promptGroup)
    }
end

local function showPromptGroup()
    local state = C.Placement
    if not state.active or state.pending or not state.promptGroup then return end
    Citizen.InvokeNative(
        PROMPT_ACTIVE_GROUP_THIS_FRAME,
        state.promptGroup,
        CreateVarString(10, 'LITERAL_STRING', 'CRAFTING TABLE'),
        1
    )
end

local function deletePreview()
    local state = C.Placement
    if state.entity and DoesEntityExist(state.entity) then
        pcall(function() FreezeEntityPosition(state.entity, false) end)
        DeleteEntity(state.entity)
    end
    state.entity = nil
end

local function stopPlacement()
    local state = C.Placement
    setPromptsVisible(false)
    destroyPrompts()
    deletePreview()
    state.active = false
    state.pending = false
    state.headingOffset = 0.0
end

local function groundPreview(entity)
    if not entity or not DoesEntityExist(entity) then return end
    -- Ground first, then freeze. The previous version froze the preview before
    -- asking RedM to ground it, which could leave the prop stuck or floating.
    pcall(function() FreezeEntityPosition(entity, false) end)
    pcall(function() PlaceObjectOnGroundProperly(entity) end)
    pcall(function() FreezeEntityPosition(entity, true) end)
end

local function updatePreview()
    local state = C.Placement
    if not state.active or state.pending or not state.entity or not DoesEntityExist(state.entity) then return end

    local ped = PlayerPedId()
    local heading = GetEntityHeading(ped) + state.headingOffset
    local position = GetOffsetFromEntityInWorldCoords(ped, 0.0, Config.PlacementDistance, 0.35)

    pcall(function() FreezeEntityPosition(state.entity, false) end)
    SetEntityCoordsNoOffset(state.entity, position.x, position.y, position.z, false, false, false)
    SetEntityHeading(state.entity, heading)
    groundPreview(state.entity)
end

local function rotatePlacement(amount)
    local state = C.Placement
    if not state.active or state.pending then return end
    state.headingOffset = (state.headingOffset + amount) % 360.0
    updatePreview()
end

local function confirmPlacement()
    local state = C.Placement
    if not state.active or state.pending or not state.entity or not DoesEntityExist(state.entity) then return end

    groundPreview(state.entity)
    state.pending = true
    setPromptsVisible(false)

    local coords = GetEntityCoords(state.entity)
    local heading = GetEntityHeading(state.entity)

    TriggerServerEvent('node7-crafting:server:placeTable', {
        x = coords.x,
        y = coords.y,
        z = coords.z
    }, heading)

    -- Do not leave placement permanently locked if a server response is lost.
    CreateThread(function()
        Wait(8000)
        if state.active and state.pending then
            state.pending = false
            setPromptsVisible(true)
            notify('Crafting table placement timed out. Try placing it again.', 'error')
        end
    end)
end

local function cancelPlacement()
    if not C.Placement.active or C.Placement.pending then return end
    stopPlacement()
    notify('Crafting table placement cancelled.', 'warning')
end

function C.StartPlacement()
    local state = C.Placement
    if state.active or C.ProgressToken then
        notify('You cannot place a crafting table right now.', 'error')
        return
    end

    local ped = PlayerPedId()
    if not ped or ped == 0 then
        notify('Your character is not ready for table placement.', 'error')
        return
    end

    local dead = false
    pcall(function() dead = IsEntityDead(ped) end)
    if dead then
        notify('You cannot place a crafting table while dead.', 'error')
        return
    end

    local model, modelReason = requestModel(Config.TableModel)
    if not model then
        notify(('Crafting table model failed to load (%s): %s'):format(tostring(modelReason), tostring(Config.TableModel)), 'error')
        return
    end

    local p = GetEntityCoords(ped)
    local ok, entity = pcall(function()
        return CreateObject(model, p.x, p.y, p.z, false, false, false)
    end)

    if not ok or not entity or entity == 0 then
        SetModelAsNoLongerNeeded(model)
        notify('Crafting table preview could not be created.', 'error')
        return
    end

    state.active = true
    state.pending = false
    state.entity = entity
    state.headingOffset = 0.0

    pcall(function() SetEntityAlpha(entity, 155, false) end)
    pcall(function() SetEntityCollision(entity, false, false) end)
    pcall(function() SetEntityInvincible(entity, true) end)

    updatePreview()
    setupPrompts()
    SetModelAsNoLongerNeeded(model)

    CreateThread(function()
        while state.active do
            if not state.pending then
                updatePreview()
                showPromptGroup()

                if IsControlJustPressed(0, Controls.Confirm) then
                    confirmPlacement()
                elseif IsControlJustPressed(0, Controls.Cancel) then
                    cancelPlacement()
                elseif IsControlJustPressed(0, Controls.RotateLeft) then
                    rotatePlacement(-15.0)
                elseif IsControlJustPressed(0, Controls.RotateRight) then
                    rotatePlacement(15.0)
                end
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('node7-crafting:client:startPlacement', C.StartPlacement)

RegisterNetEvent('node7-crafting:client:placementResult', function(success, result)
    local state = C.Placement
    if not state.active then return end

    if success then
        stopPlacement()
        notify('Crafting table placed.', 'success')
    else
        state.pending = false
        setPromptsVisible(true)
        notify(('Placement failed: %s'):format(tostring(result)), 'error')
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == GetCurrentResourceName() then
        stopPlacement()
    end
end)
