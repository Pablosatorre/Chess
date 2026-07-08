fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Pablosatorre'
description 'Chess - playable 3D chess on a real in-world board (PvP, AI, betting)'
version '1.0.1'

shared_scripts {
    'config.lua',
    'locales/*.lua',
    'shared/chess.lua',         
    'shared/movegen.lua',
    'shared/rules.lua',
}

client_scripts {
    'client/*.lua',
}

server_scripts {
    'server/*.lua',
}

ui_page 'web/build/index.html'

files {
    'web/build/index.html',
    'web/build/**/*',
    'locales/*.lua',
}

dependency 'bzzz_chess'
