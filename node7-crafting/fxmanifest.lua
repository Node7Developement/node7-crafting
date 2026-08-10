fx_version 'cerulean'
game 'rdr3'

rdr3_warning 'I acknowledge that this is a prerelease build of RedM, and I am aware my resources *will* become incompatible once RedM ships.'

lua54 'yes'

author 'NODE7 Development Studios'
description 'Server-authoritative universal crafting system for the NODE7 RedM framework.'
version '1.0.1'

shared_scripts {
    'config.lua',
    'shared/recipes.lua'
}

client_scripts {
    'client/animation.lua',
    'client/placement.lua',
    'client/tables.lua',
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/bridge.lua',
    'server/recipes.lua',
    'server/tables.lua',
    'server/crafting.lua',
    'server/main.lua'
}

dependencies {
    'oxmysql',
    'ox_target',
    'node7-core',
    'node7-inventory',
    'node7-crafting-ui'
}
