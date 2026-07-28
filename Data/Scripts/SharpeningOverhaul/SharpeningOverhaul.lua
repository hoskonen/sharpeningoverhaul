-- Sharpening Overhaul bootstrap.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

local function rawLog(message)
    System.LogAlways(
        "[SharpeningOverhaul] "
        .. tostring(message)
    )
end

-- Stop research-era polling before replacing modules during a script reload.
if mod.Session
    and type(mod.Session.Stop) == "function" then

    pcall(
        mod.Session.Stop,
        "clean core loaded",
        false
    )
elseif type(mod.StopQualityPoller) == "function" then
    pcall(
        mod.StopQualityPoller,
        "clean core loaded",
        false
    )
end

-- Hook metadata survives reloads. The new hook module uses it to recover the
-- original vanilla functions instead of stacking wrappers.
mod._grindstoneHook =
    mod._grindstoneHook or {}

mod._sharpeningHook =
    mod._sharpeningHook or {}

mod._pendingSelection = nil

-- Remove public references left by discarded research modules.
mod.Session = nil
mod.ItemProbe = nil
mod.DevTools = nil
mod.Util = nil
mod.StopQualityPoller = nil
mod._qualitySession = nil

-- Reset current modules so every reload receives one coherent implementation.
mod.Config = nil
mod.UI = nil
mod.Condition = nil
mod.Selection = nil
mod.Hooks = nil
mod.Log = nil

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Config.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_UI.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Condition.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Selection.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Hooks.lua"
)

local function modulesReady()
    return type(mod.Config) == "table"
        and type(mod.Log) == "function"
        and type(mod.UI) == "table"
        and type(mod.Condition) == "table"
        and type(mod.Selection) == "table"
        and type(mod.Hooks) == "table"
        and type(mod.Hooks.InstallSharpening)
            == "function"
        and type(mod.Hooks.InstallGrindstone)
            == "function"
end

function mod.OnGameplayStarted()
    mod._pendingSelection = nil

    local log =
        type(mod.Log) == "function"
        and mod.Log
        or rawLog

    log(
        "initialized on OnGameplayStarted"
        .. " version=" .. tostring(mod.version)
    )

    if not modulesReady() then
        log("ERROR: one or more core modules are unavailable")
        return
    end

    local sharpeningInstalled =
        mod.Hooks.InstallSharpening()

    local grindstoneInstalled =
        mod.Hooks.InstallGrindstone()

    if not sharpeningInstalled
        or not grindstoneInstalled then

        log(
            "ERROR: one or more hooks failed to install"
        )
    end
end
