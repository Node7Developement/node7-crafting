Node7Crafting = Node7Crafting or {}
Node7Crafting.Recipes = Node7Crafting.Recipes or {}

local R = Node7Crafting.Recipes

R.wood_plank = { category = 'materials', output = 'wood_plank', amount = 2, duration = 3500, ingredients = { wood_log = 1 } }
R.lumber = { category = 'materials', output = 'lumber', amount = 2, duration = 5000, ingredients = { wood_log = 2 } }
R.iron_ingot = { category = 'materials', output = 'iron_ingot', amount = 1, duration = 5500, ingredients = { iron_ore = 3, coal = 1 } }
R.steel_ingot = { category = 'materials', output = 'steel_ingot', amount = 1, duration = 7000, ingredients = { iron_ingot = 2, coal = 2 } }
R.metal_parts = { category = 'materials', output = 'metal_parts', amount = 2, duration = 5000, ingredients = { scrap_metal = 2, iron_ingot = 1 } }
R.screws = { category = 'materials', output = 'screws', amount = 6, duration = 4000, ingredients = { iron_ingot = 1 } }
R.nails = { category = 'materials', output = 'nails', amount = 6, duration = 4000, ingredients = { iron_ingot = 1 } }
R.tanned_leather = { category = 'materials', output = 'tanned_leather', amount = 1, duration = 5000, ingredients = { leather = 2 } }

R.bandage = { category = 'medical', output = 'bandage', amount = 1, duration = 4000, ingredients = { clean_cloth = 2 } }
R.fieldbandage = { category = 'medical', output = 'fieldbandage', amount = 1, duration = 6000, ingredients = { clean_cloth = 2, medical_gauze = 1 } }
R.firstaid = { category = 'medical', output = 'firstaid', amount = 1, duration = 9000, ingredients = { clean_cloth = 2, medical_gauze = 2, antiseptic = 1 }, tools = { 'medical_alcohol' } }

R.horse_feed = { category = 'stable', output = 'horse_feed', amount = 1, duration = 4500, ingredients = { hay = 2, oats = 2 } }
R.horseshoe = { category = 'stable', output = 'horseshoe', amount = 2, duration = 6500, ingredients = { iron_ingot = 1, coal = 1 } }

R.ammo_revolver = { category = 'ammo', output = 'ammo_revolver', amount = 12, duration = 7000, ingredients = { brass_casing = 2, bullet_lead = 2, gunpowder = 1 }, blueprint = 'blueprint_ammo_revolver' }
R.ammo_repeater = { category = 'ammo', output = 'ammo_repeater', amount = 12, duration = 7500, ingredients = { brass_casing = 2, bullet_lead = 2, gunpowder = 2 }, blueprint = 'blueprint_ammo_repeater' }
R.ammo_rifle = { category = 'ammo', output = 'ammo_rifle', amount = 10, duration = 8000, ingredients = { brass_casing = 2, bullet_lead = 3, gunpowder = 2 }, blueprint = 'blueprint_ammo_rifle' }
R.ammo_shotgun = { category = 'ammo', output = 'ammo_shotgun', amount = 8, duration = 8000, ingredients = { brass_casing = 2, bullet_lead = 3, gunpowder = 2 }, blueprint = 'blueprint_ammo_shotgun' }

R.ammo_arrow = { category = 'archery', output = 'ammo_arrow', amount = 5, duration = 6000, ingredients = { arrow_shaft = 5, arrowhead = 5, feather = 5 }, blueprint = 'blueprint_ammo_arrow' }
R.ammo_arrow_improved = { category = 'archery', output = 'ammo_arrow_improved', amount = 5, duration = 8000, ingredients = { arrow_shaft = 5, improved_arrowhead = 5, feather = 5 }, blueprint = 'blueprint_ammo_arrow_improved' }
R.ammo_arrow_fire = { category = 'archery', output = 'ammo_arrow_fire', amount = 3, duration = 9000, ingredients = { ammo_arrow = 3, animal_fat = 2, canvas = 1 }, blueprint = 'blueprint_ammo_arrow_fire' }
R.ammo_arrow_poison = { category = 'archery', output = 'ammo_arrow_poison', amount = 3, duration = 9000, ingredients = { ammo_arrow = 3, medicinal_herbs = 2, animal_fat = 1 }, blueprint = 'blueprint_ammo_arrow_poison' }
R.ammo_arrow_dynamite = { category = 'archery', output = 'ammo_arrow_dynamite', amount = 2, duration = 11000, ingredients = { ammo_arrow = 2, gunpowder = 3, twine = 1 }, blueprint = 'blueprint_ammo_arrow_dynamite' }
R.weapon_bow = { category = 'weapons', output = 'weapon_bow', amount = 1, duration = 18000, ingredients = { bow_frame = 1, bow_string = 1, tanned_leather = 1 }, blueprint = 'blueprint_weapon_bow' }

local gunsmithTools = { 'gunsmith_hammer', 'gunsmith_file', 'gunsmith_vise' }
R.weapon_revolver_cattleman = {
    category = 'weapons', output = 'weapon_revolver_cattleman', amount = 1, duration = 25000,
    ingredients = { gun_frame = 1, gun_barrel = 1, gun_hammer = 1, gun_cylinder = 1, steel_ingot = 2, wood_plank = 1, screws = 3 },
    blueprint = 'blueprint_weapon_revolver_cattleman', tools = gunsmithTools
}
R.weapon_repeater_carbine = {
    category = 'weapons', output = 'weapon_repeater_carbine', amount = 1, duration = 30000,
    ingredients = { gun_frame = 1, gun_barrel = 1, gun_hammer = 1, metal_spring = 2, steel_ingot = 3, wood_plank = 2, screws = 5 },
    blueprint = 'blueprint_weapon_repeater_carbine', tools = gunsmithTools
}
R.weapon_rifle_boltaction = {
    category = 'weapons', output = 'weapon_rifle_boltaction', amount = 1, duration = 34000,
    ingredients = { gun_frame = 1, gun_barrel = 1, gun_hammer = 1, metal_spring = 2, steel_ingot = 4, wood_plank = 2, screws = 6 },
    blueprint = 'blueprint_weapon_rifle_boltaction', tools = gunsmithTools
}
R.weapon_shotgun_doublebarrel = {
    category = 'weapons', output = 'weapon_shotgun_doublebarrel', amount = 1, duration = 32000,
    ingredients = { gun_frame = 1, gun_barrel = 2, gun_hammer = 1, steel_ingot = 4, wood_plank = 2, screws = 6 },
    blueprint = 'blueprint_weapon_shotgun_doublebarrel', tools = gunsmithTools
}
R.weapon_repair_kit = { category = 'weapons', output = 'weapon_repair_kit', amount = 1, duration = 9000, ingredients = { gun_cleaning_cloth = 2, gun_oil = 1, metal_parts = 1 } }

R.bread_roll = { category = 'food', output = 'bread_roll', amount = 2, duration = 7000, ingredients = { flour = 2, water = 1, salt = 1 } }
R.cornbread = { category = 'food', output = 'cornbread', amount = 1, duration = 8000, ingredients = { cornmeal = 2, water = 1, salt = 1 } }
R.biscuits = { category = 'food', output = 'biscuits', amount = 2, duration = 8000, ingredients = { flour = 2, water = 1, salt = 1 } }
R.cooked_beef = { category = 'food', output = 'cooked_beef', amount = 1, duration = 6500, ingredients = { raw_beef = 1, salt = 1 } }
R.venison_steak = { category = 'food', output = 'venison_steak', amount = 1, duration = 6500, ingredients = { raw_venison = 1, salt = 1 } }
R.cooked_pork = { category = 'food', output = 'cooked_pork', amount = 1, duration = 6500, ingredients = { raw_pork = 1, salt = 1 } }
R.roast_chicken = { category = 'food', output = 'roast_chicken', amount = 1, duration = 6500, ingredients = { raw_chicken = 1, salt = 1 } }
R.cooked_rabbit = { category = 'food', output = 'cooked_rabbit', amount = 1, duration = 6500, ingredients = { raw_rabbit = 1, salt = 1 } }
