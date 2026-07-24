System.LogAlways("[SharpeningOverhaul] loading..")

Script.ReloadScript("Scripts/SharpeningOverhaul/SharpeningOverhaul.lua")


if UIAction and UIAction.RegisterEventSystemListener and not GraveSense._gameplayListenerBound then
    UIAction.RegisterEventSystemListener(GraveSense, "System", "OnGameplayStarted", "OnGameplayStarted")
    GraveSense._gameplayListenerBound = true
end

-- Polling starts only from OnGameplayStarted, after KCDUtils/LuaDB is ready
-- and the persisted master setting has been resolved.
