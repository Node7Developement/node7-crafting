[README.md](https://github.com/user-attachments/files/30894880/README.md)
# node7-crafting











<img width="1920" height="1080" alt="craftinguiiiii" src="https://github.com/user-attachments/assets/43c36b78-f3a8-4db8-b099-70396ae01a22" />
<img width="816" height="640" alt="craftingtable" src="https://github.com/user-attachments/assets/4ee2a576-8f63-4aad-a8a3-0f3042eee550" />
<img width="1429" height="868" alt="craftinggggggggg" src="https://github.com/user-attachments/assets/d5e80c4d-e264-42eb-9635-7c443fe971fa" />

Server-authoritative universal crafting backend for the NODE7 RedM framework.

`node7-crafting-ui` remains UI-only. This resource owns portable crafting tables, ox_target interaction, recipes, inventory transactions, crafting queues, animation, persistence and exploit protection.

## Requirements

Start these first:

```cfg
ensure oxmysql
ensure ox_target
ensure node7-core
ensure node7-inventory
ensure node7-crafting-ui
exec @node7-crafting/permissions.cfg
ensure node7-crafting
```

The resource creates its required MySQL tables automatically on startup. `recipe/node7-crafting.sql` is included for txAdmin/manual installs as well.

## Crafting Table Item

The resource automatically registers this item into the running NODE7 Core if it is not already present:

```lua
crafting_table = {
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
```

For the inventory icon, add your preferred `crafting_table.png` to:

```text
node7-inventory/html/images/crafting_table.png
```

No inventory image copies are stored inside this resource.

## Player Flow

1. Use `crafting_table` from node7-inventory.
2. A local placement preview appears.
3. `E` confirms placement.
4. `Backspace` cancels.
5. `Left Arrow` / `Right Arrow` rotates.
6. The server validates distance, ownership, table limit, spacing and the table item.
7. The item is removed only after a valid placement request.
8. The persistent table is saved to MySQL and restored after restart.
9. `ox_target` on the table provides:
   - `Craft Items`
   - `Pick Up Crafting Table` for the owner.
10. Craft Items opens `node7-crafting-ui`.

## Any Core Item Can Be Crafted

Recipes do not duplicate item definitions.

This is enough:

```lua
exports['node7-crafting']:RegisterRecipe('my_recipe', {
    category = 'general',
    output = 'any_item_that_exists_in_node7_core',
    amount = 1,
    duration = 5000,
    ingredients = {
        wood_plank = 2,
        iron_ingot = 1
    }
})
```

The crafting system automatically resolves the output label, image, description, type, weight and unique state from NODE7 Core.

## Recipe Fields

```lua
{
    category = 'weapons',
    output = 'weapon_rifle_boltaction',
    amount = 1,
    duration = 34000,

    ingredients = {
        gun_frame = 1,
        gun_barrel = 1,
        steel_ingot = 4
    },

    -- Optional possession requirement.
    blueprint = 'blueprint_weapon_rifle_boltaction',

    -- Optional. Default false.
    consumeBlueprint = false,

    -- Optional items that must be possessed but are not consumed.
    tools = {
        'gunsmith_hammer',
        'gunsmith_file',
        'gunsmith_vise'
    },

    -- Optional metadata passed to the output AddItem call.
    metadata = {}
}
```

## Included Recipes

The default file contains practical starter recipes for:

- wood and lumber
- ingots / steel
- metal parts, screws and nails
- tanned leather
- bandages / first aid
- horse feed / horseshoes
- revolver, repeater, rifle and shotgun ammunition
- standard / improved / fire / poison / dynamite arrows
- standard bow
- Cattleman Revolver
- Carbine Repeater
- Bolt Action Rifle
- Double Barrel Shotgun
- weapon repair kit
- bread, cornbread, biscuits and cooked meats

All starter recipes only reference item names found in the supplied NODE7 Core item catalog.

## Server Authority

The client sends only:

```text
tableId
recipeId
quantity
```

The server independently verifies:

- the table exists
- player distance
- recipe registration
- output exists in Node7 Core
- quantity limits
- blueprint
- tools
- ingredient amounts
- queue size
- inventory removal
- output delivery

The client cannot choose the output or ingredient list.

## Reservation / Anti-Duplication

Ingredients are reserved when a craft is queued.

If one removal fails, already removed ingredients are rolled back.

If a craft is legitimately cancelled, reserved ingredients are returned.

If output delivery fails, reserved ingredients are returned instead of silently disappearing.

If the player disconnects while reservations exist, the reservation is stored in `node7_crafting_refunds` and returned on the next NODE7 player load / crafting table use.

## Queue

Default maximum queue size:

```lua
Config.MaxQueue = 5
```

Queue states sent to the UI:

```text
queued
crafting
complete
failed
cancelled
```

The server owns craft completion timing. The client only animates the progress display.

## Animation

The default adapter uses:

```lua
Config.Animation.scenario = 'WORLD_HUMAN_CROUCH_INSPECT'
```

The player faces the local table when possible and is frozen while the craft is active.

The resource also emits:

```lua
AddEventHandler('node7-crafting:client:animationStarted', function(craft) end)
AddEventHandler('node7-crafting:client:animationStopped', function(reason, craft) end)
```

This keeps animation customization isolated from crafting logic.

## Exports

### Recipes

```lua
exports['node7-crafting']:RegisterRecipe(id, recipe)
exports['node7-crafting']:RegisterRecipes(recipes)
exports['node7-crafting']:GetRecipe(id)
exports['node7-crafting']:GetRecipes()
```

### Crafting

```lua
exports['node7-crafting']:QueueCraft(source, tableId, recipeId, quantity)
exports['node7-crafting']:CancelCraft(source, queueId)
exports['node7-crafting']:GetQueue(source)
```

### Tables

```lua
exports['node7-crafting']:GetTable(id)
exports['node7-crafting']:GetTables()
exports['node7-crafting']:CreateTable(source, coords, heading)
exports['node7-crafting']:RemoveTable(source, id, returnItem)
```

## Test / Admin Commands

```text
/crafttabletest
```

Gives the executing player one `crafting_table`. ACE: `node7.crafting.test`.

```text
/craftingtables
```

Prints loaded persistent table IDs and coordinates.

```text
/craftingremove <id>
```

Administrator removal without returning an item.

```text
/craftingreload
```

Reloads persistent tables from MySQL.

## No Silent Failures

Critical integration failures are written to the server/client console with the `[node7-crafting]` prefix. Player-facing validation failures are surfaced through the crafting UI or NODE7 notifications.

## Native placement prompts

Using `crafting_table` enters physical placement mode with native RedM prompts:

- **E** — Place Table
- **Left Arrow** — Rotate Left
- **Right Arrow** — Rotate Right
- **Backspace** — Cancel

Placement does not use NUI or RegisterKeyMapping. The item is removed only after the server validates and persists the table. Cancelling placement does not consume the item.

