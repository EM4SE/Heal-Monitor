-- server.lua
local QBCore = exports['qb-core']:GetCoreObject()
local playerData = {}
local playerInventory = {}
local recentItemUse = {}
local playerSpawnTime = {}

-- Initialize player
AddEventHandler('playerJoining', function()
    local src = source
    playerSpawnTime[src] = GetGameTimer()
end)

RegisterNetEvent('QBCore:Server:OnPlayerLoaded', function()
    local src = source
    playerData[src] = {
        health = 200,
        armor = 0,
        lastUpdate = GetGameTimer()
    }
    playerSpawnTime[src] = GetGameTimer()
    
    -- Initialize inventory tracking
    updatePlayerInventory(src)
end)

AddEventHandler('playerDropped', function()
    local src = source
    playerData[src] = nil
    playerInventory[src] = nil
    recentItemUse[src] = nil
    playerSpawnTime[src] = nil
end)

-- Track inventory changes to detect item consumption
function updatePlayerInventory(src)
    if GetResourceState('ox_inventory') ~= 'started' then return end
    
    local inventory = exports.ox_inventory:GetInventory(src)
    if not inventory then return end
    
    local currentItems = {}
    
    if inventory.items then
        for slot, item in pairs(inventory.items) do
            if item and item.name then
                currentItems[item.name] = (currentItems[item.name] or 0) + (item.count or 1)
            end
        end
    end
    
    -- Check if items were consumed
    if playerInventory[src] then
        for itemName, oldCount in pairs(playerInventory[src]) do
            local newCount = currentItems[itemName] or 0
            
            if newCount < oldCount then
                -- Item was consumed!
                local consumed = oldCount - newCount
                
                -- Check if it's a health or armor item
                for _, healthItem in ipairs(Config.HealthItems) do
                    if itemName == healthItem then
                        markItemAsUsed(src, itemName)
                        if Config.Debug then
                            print('[ANTI-CHEAT] Player ' .. GetPlayerName(src) .. ' consumed: ' .. itemName)
                        end
                        break
                    end
                end
                
                for _, armorItem in ipairs(Config.ArmorItems) do
                    if itemName == armorItem then
                        markItemAsUsed(src, itemName)
                        if Config.Debug then
                            print('[ANTI-CHEAT] Player ' .. GetPlayerName(src) .. ' consumed: ' .. itemName)
                        end
                        break
                    end
                end
            end
        end
    end
    
    playerInventory[src] = currentItems
end

function markItemAsUsed(src, itemName)
    if not recentItemUse[src] then
        recentItemUse[src] = {}
    end
    
    recentItemUse[src][itemName] = GetGameTimer()
    
    SetTimeout(Config.ItemUseWindow, function()
        if recentItemUse[src] and recentItemUse[src][itemName] then
            recentItemUse[src][itemName] = nil
        end
    end)
end

-- Periodic inventory check
CreateThread(function()
    while true do
        Wait(Config.InventoryCheckInterval)
        
        for playerId, _ in pairs(playerData) do
            updatePlayerInventory(playerId)
        end
    end
end)

-- Manual item use notification from client
RegisterNetEvent('anticheat:itemUsed', function(itemName)
    local src = source
    if itemName then
        markItemAsUsed(src, itemName)
    end
end)

-- Main detection
RegisterNetEvent('anticheat:updateStats', function(health, armor, isInVehicle)
    local src = source
    if not src or src == 0 then return end
    
    -- Initialize
    if not playerData[src] then
        playerData[src] = {
            health = health,
            armor = armor,
            lastUpdate = GetGameTimer(),
            wasInVehicle = isInVehicle
        }
        return
    end
    
    -- Grace period check
    if Config.IgnoreOnSpawn and playerSpawnTime[src] then
        local timeSinceSpawn = GetGameTimer() - playerSpawnTime[src]
        if timeSinceSpawn < Config.SpawnGracePeriod then
            playerData[src].health = health
            playerData[src].armor = armor
            playerData[src].wasInVehicle = isInVehicle
            return
        end
    end
    
    -- Ignore vehicle exit
    if Config.IgnoreVehicleExit and playerData[src].wasInVehicle and not isInVehicle then
        playerData[src].health = health
        playerData[src].armor = armor
        playerData[src].wasInVehicle = isInVehicle
        return
    end
    
    local oldHealth = playerData[src].health
    local oldArmor = playerData[src].armor
    local healthGain = health - oldHealth
    local armorGain = armor - oldArmor
    
    -- Detect suspicious health gain
    if healthGain >= Config.HealthThreshold then
        if not hasRecentlyUsedItem(src, Config.HealthItems) then
            logToDiscord(src, 'Health', oldHealth, health, healthGain)
            if Config.ConsoleAlerts then
                print('^1[ANTI-CHEAT] 🚨  SUSPICIOUS HEALTH: ^7' .. GetPlayerName(src) .. ' ^1+' .. healthGain .. ' HP (NO ITEM USED)^7')
            end
        else
            if Config.Debug then
                print('^2[ANTI-CHEAT] 🚨  LEGITIMATE HEALTH: ^7' .. GetPlayerName(src) .. ' ^2+' .. healthGain .. ' HP (Item was used)^7')
            end
        end
    end
    
    -- Detect suspicious armor gain
    if armorGain >= Config.ArmorThreshold then
        if not hasRecentlyUsedItem(src, Config.ArmorItems) then
            logToDiscord(src, 'Armor', oldArmor, armor, armorGain)
            if Config.ConsoleAlerts then
                print('^1[ANTI-CHEAT] 🚨 SUSPICIOUS ARMOR: ^7' .. GetPlayerName(src) .. ' ^1+' .. armorGain .. ' Armor (NO ITEM USED)^7')
            end
        else
            if Config.Debug then
                print('^3[ANTI-CHEAT] 🚨  LEGITIMATE ARMOR: ^7' .. GetPlayerName(src) .. ' ^3+' .. armorGain .. ' Armor (Item was used)^7')
            end
        end
    end
    
    playerData[src].health = health
    playerData[src].armor = armor
    playerData[src].lastUpdate = GetGameTimer()
    playerData[src].wasInVehicle = isInVehicle
end)

function hasRecentlyUsedItem(src, itemList)
    if not recentItemUse[src] then return false end
    
    local currentTime = GetGameTimer()
    
    for _, itemName in ipairs(itemList) do
        if recentItemUse[src][itemName] then
            local timeSinceUse = currentTime - recentItemUse[src][itemName]
            if timeSinceUse <= Config.ItemUseWindow then
                return true
            end
        end
    end
    
    return false
end

function logToDiscord(src, statType, oldValue, newValue, gain)
    local playerName = GetPlayerName(src)
    local identifiers = GetPlayerIdentifiers(src)
    local steamId = 'Unknown'
    local license = 'Unknown'
    local discord = 'Unknown'
    
    for _, id in ipairs(identifiers) do
        if string.match(id, 'steam:') then
            steamId = id
        elseif string.match(id, 'license:') then
            license = id
        elseif string.match(id, 'discord:') then
            discord = '<@' .. string.gsub(id, 'discord:', '') .. '>'
        end
    end
    
    local embed = {
        {
            ['title'] = '🚨 CHEAT DETECTED - ' .. statType .. ' Menu',
            ['color'] = 15158332,
            ['description'] = '**' .. playerName .. '** increased ' .. statType:lower() .. ' without consuming items.',
            ['fields'] = {
                {
                    ['name'] = '👤 Player',
                    ['value'] = '```' .. playerName .. ' [ID: ' .. src .. ']```',
                    ['inline'] = false
                },
                {
                    ['name'] = '💬 Discord',
                    ['value'] = discord,
                    ['inline'] = true
                },
                {
                    ['name'] = '📊' .. statType .. ' Change',
                    ['value'] = '```diff\n- Before: ' .. oldValue .. '\n+ After:  ' .. newValue .. '\n+ Gained: +' .. gain .. '```',
                    ['inline'] = false
                },
                {
                    ['name'] = '🔑 Steam',
                    ['value'] = '`' .. steamId .. '`',
                    ['inline'] = false
                },
                {
                    ['name'] = '📝 License',
                    ['value'] = '`' .. license .. '`',
                    ['inline'] = false
                },
                {
                    ['name'] = '⏰ Time',
                    ['value'] = '`' .. os.date('%Y-%m-%d %H:%M:%S') .. '`',
                    ['inline'] = false
                }
            },
            ['footer'] = {
                ['text'] = 'Anti-Cheat System | Qbox Framework'
            },
            ['timestamp'] = os.date('!%Y-%m-%dT%H:%M:%S')
        }
    }
    
    PerformHttpRequest(Config.DiscordWebhook, function(err, text, headers) end, 'POST', json.encode({
        username = 'Anti-Cheat',
        embeds = embed
    }), { ['Content-Type'] = 'application/json' })
end