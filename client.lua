-- client.lua
local lastHealth = 0
local lastArmor = 0
local isDead = false

-- Monitor inventory changes on client side
CreateThread(function()
    while GetResourceState('ox_inventory') ~= 'started' do
        Wait(1000)
    end
    
    Wait(2000)
    
    -- Try to hook ox_inventory events
    AddEventHandler('ox_inventory:usedItem', function(itemName)
        TriggerServerEvent('anticheat:itemUsed', itemName)
    end)
    
    AddEventHandler('ox_inventory:itemUsed', function(itemName)
        TriggerServerEvent('anticheat:itemUsed', itemName)
    end)
    
    -- Monitor item usage via exports
    local lastInventory = {}
    
    CreateThread(function()
        while true do
            Wait(500)
            
            local inventory = exports.ox_inventory:GetPlayerItems()
            
            if inventory and lastInventory then
                for _, item in pairs(lastInventory) do
                    local found = false
                    local currentCount = 0
                    
                    for _, currentItem in pairs(inventory) do
                        if currentItem.name == item.name then
                            found = true
                            currentCount = currentItem.count or 0
                            break
                        end
                    end
                    
                    local oldCount = item.count or 0
                    
                    if not found or currentCount < oldCount then
                        -- Item was used/removed
                        TriggerServerEvent('anticheat:itemUsed', item.name)
                    end
                end
            end
            
            lastInventory = inventory
        end
    end)
end)

-- Monitor stat changes
CreateThread(function()
    Wait(5000)
    
    local playerPed = PlayerPedId()
    lastHealth = GetEntityHealth(playerPed)
    lastArmor = GetPedArmour(playerPed)
    
    while true do
        Wait(Config.CheckInterval)
        
        playerPed = PlayerPedId()
        
        -- Death detection
        if IsEntityDead(playerPed) then
            if not isDead then
                isDead = true
                lastHealth = 0
                lastArmor = 0
            end
            goto continue
        else
            if isDead then
                isDead = false
                Wait(Config.SpawnGracePeriod)
                playerPed = PlayerPedId()
                lastHealth = GetEntityHealth(playerPed)
                lastArmor = GetPedArmour(playerPed)
                goto continue
            end
        end
        
        local currentHealth = GetEntityHealth(playerPed)
        local currentArmor = GetPedArmour(playerPed)
        local isInVehicle = IsPedInAnyVehicle(playerPed, false)
        
        if currentHealth ~= lastHealth or currentArmor ~= lastArmor then
            TriggerServerEvent('anticheat:updateStats', currentHealth, currentArmor, isInVehicle)
            lastHealth = currentHealth
            lastArmor = currentArmor
        end
        
        ::continue::
    end
end)