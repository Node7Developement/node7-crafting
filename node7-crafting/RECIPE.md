# NODE7 Crafting Recipe Integration

1. Keep `node7-crafting-ui` installed as the UI-only resource.
2. Run `recipe/node7-crafting.sql`.
3. Add:

```cfg
exec @node7-crafting/permissions.cfg
ensure node7-crafting
```

4. Start order:

```cfg
ensure oxmysql
ensure ox_target
ensure node7-core
ensure node7-inventory
ensure node7-crafting-ui
exec @node7-crafting/permissions.cfg
ensure node7-crafting
```

5. Optional inventory artwork for the new usable item:

```text
node7-inventory/html/images/crafting_table.png
```

The resource registers `crafting_table` into NODE7 Core at runtime if the item does not already exist.

The resource also creates its required MySQL tables automatically on startup if the SQL import was skipped.
