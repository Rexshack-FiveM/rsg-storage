fx_version 'cerulean'
game 'gta5'
name 'rsg-storage'
author 'RexShack'
version '1.0.0'
repository 'https://github.com/Rexshack-FiveM/rsg-storage'
description 'RSG storage units for FiveM for GTA V Enhanced: rent a unit by the week, and bid blind on the contents of units whose tenant stopped paying'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/sites.lua' }
client_scripts { 'client/main.lua', 'client/page.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/money.lua', 'server/auction.lua', 'server/requests.lua', 'server/admin.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
