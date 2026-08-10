Config = Config or {}

Config.Debug = false

Config.TableItem = 'crafting_table'
Config.TableItemDefinition = {
    name = 'crafting_table',
    label = 'Crafting Table',
    weight = 5000,
    type = 'item',
    image = 'crafting_table.png',
    unique = false,
    useable = true,
    shouldClose = true,
    description = 'A portable work table used for crafting goods.'
}

Config.TableModel = 'p_workbench01x'

Config.MaxTablesPerCharacter = 3
Config.PlacementDistance = 2.0
Config.MaxPlacementDistance = 4.5
Config.MinimumTableSpacing = 1.5
Config.TargetDistance = 2.25
Config.CraftDistance = 3.0
Config.CancelDistance = 4.5

Config.MaxQueue = 5
Config.MaxQuantityPerRequest = 50
Config.RefundOnCancel = true
Config.PersistTables = true

Config.RequireOwnerForPickup = true
Config.AdminAce = 'node7.crafting.admin'
Config.TestAce = 'node7.crafting.test'

Config.Commands = {
    GiveTable = 'crafttabletest',
    ListTables = 'craftingtables',
    RemoveTable = 'craftingremove',
    ReloadTables = 'craftingreload'
}

Config.Animation = {
    enabled = true,
    scenario = 'WORLD_HUMAN_CROUCH_INSPECT',
    freeze = true
}

Config.UI = {
    title = 'CRAFTING',
    subtitle = 'Frontier Workbench',
    station = 'CRAFTING TABLE',
    maxQuantity = 50
}

-- Placement input is handled through native RedM prompts.
-- Hashes match node7-core/shared/keybinds.lua.
Config.PlacementControls = {
    Confirm = 0xCEFD9220, -- E
    Cancel = 0x156F7119, -- Backspace
    RotateLeft = 0xA65EBAB4, -- Left Arrow
    RotateRight = 0xDEB34313 -- Right Arrow
}
