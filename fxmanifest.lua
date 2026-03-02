fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'AXILES'
description 'Job Gouvernement (stash commun/perso + accueil citoyen + menu gouvernement)'
version '2.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server.lua'
}

dependencies {
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'es_extended'
}