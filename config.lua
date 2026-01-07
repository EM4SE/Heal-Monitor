-- config.lua
Config = {}

Config.DiscordWebhook = ""

-- Detection settings
Config.CheckInterval = 250 -- Check every 0.25 seconds
Config.HealthThreshold = 35
Config.ArmorThreshold = 40

-- Advanced detection: Track inventory changes
Config.InventoryCheckInterval = 500 -- Check inventory every 0.5 seconds
Config.ItemUseWindow = 6000 -- 6 second window

-- Items that legitimately increase health
Config.HealthItems = {
    'bandage',
    'medkit',
    'firstaid',
    'painkillers',
    'ifaks',
}

-- Items that legitimately increase armor
Config.ArmorItems = {
    'armour',
    'armor',
    'heavyarmor',
    'bodyarmor',
}

-- Ignore settings
Config.IgnoreOnSpawn = true
Config.SpawnGracePeriod = 8000
Config.IgnoreVehicleExit = true

-- Enable/disable features
Config.Debug = false -- Shows all health/armor changes with detection status
Config.ConsoleAlerts = false -- Show alerts in console