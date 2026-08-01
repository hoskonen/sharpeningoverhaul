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
mod.Minigame = nil
mod.ItemProbe = nil
mod.DevTools = nil
mod.Util = nil
mod.StopQualityPoller = nil
mod._qualitySession = nil
mod._upperLimitSession = nil

-- Reset replaceable modules so every reload receives one coherent
-- implementation. Settings state and stable ModMenu listener closures remain
-- on the root table across reloads.
mod.Config = nil
mod.UI = nil
mod.Condition = nil
mod.Selection = nil
mod.Hooks = nil
mod.Log = nil
mod.LogAlways = nil
mod.LogError = nil

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Config.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_UI.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Settings.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Condition.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Minigame.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Selection.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Session.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Hooks.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_ModMenu.lua"
)

local function modulesReady()
    return type(mod.Config) == "table"
        and type(mod.Config.IsEnabled)
            == "function"
        and type(mod.Config.IsDebugEnabled)
            == "function"
        and type(mod.Config.IsLowerLimitEnabled)
            == "function"
        and type(mod.Config.IsUpperLimitEnabled)
            == "function"
        and type(mod.Config.GetMinimumCondition)
            == "function"
        and type(mod.Config.GetMaximumCondition)
            == "function"
        and type(mod.Log) == "function"
        and type(mod.LogAlways) == "function"
        and type(mod.LogError) == "function"
        and type(mod.UI) == "table"
        and type(mod.Settings) == "table"
        and type(mod.Settings.Initialize)
            == "function"
        and type(mod.Settings.GetSource)
            == "function"
        and type(mod.Settings.SetLowerLimitEnabled)
            == "function"
        and type(mod.Settings.SetUpperLimitEnabled)
            == "function"
        and type(mod.Settings.SetUpperConditionOffset)
            == "function"
        and type(
            mod.Settings.SetUpperCraftsmanshipInfluence
        ) == "function"
        and type(mod.ModMenu) == "table"
        and type(mod.ModMenu.Register)
            == "function"
        and type(mod.Condition) == "table"
        and type(mod.Minigame) == "table"
        and type(mod.Minigame.RequestExit)
            == "function"
        and type(mod.Session) == "table"
        and type(mod.Session.Start) == "function"
        and type(mod.Session.Stop) == "function"
        and type(mod.Selection) == "table"
        and type(mod.Hooks) == "table"
        and type(mod.Hooks.InstallSharpening)
            == "function"
        and type(mod.Hooks.InstallGrindstone)
            == "function"
end

function mod.OnGameplayStarted()
    if mod.Session
        and type(mod.Session.Stop) == "function" then

        mod.Session.Stop(
            "gameplay started",
            false
        )
    end

    mod._pendingSelection = nil

    if not modulesReady() then
        rawLog(
            "ERROR: one or more core modules are unavailable"
        )

        return
    end

    mod.Settings.Initialize()
    mod.ModMenu.Register()

    mod.LogAlways(
        "initialized on OnGameplayStarted"
        .. " version=" .. tostring(mod.version)
        .. " enabled="
        .. tostring(mod.Config.IsEnabled())
        .. " settings="
        .. tostring(mod.Settings.GetSource())
    )

    local luaUtils =
        mod.Condition.GetLuaUtilsCapabilities()

    mod.LogAlways(
        "LuaUtils API probe"
        .. " available="
        .. tostring(luaUtils.available)
        .. " readAvailable="
        .. tostring(luaUtils.readAvailable)
        .. " writeAvailable="
        .. tostring(luaUtils.writeAvailable)
        .. " ItemManager="
        .. tostring(luaUtils.itemManager)
        .. " GetItemEx="
        .. tostring(luaUtils.getItemEx)
        .. " GetItemCondition="
        .. tostring(luaUtils.getItemCondition)
        .. " GetItemQuality="
        .. tostring(luaUtils.getItemQuality)
        .. " GetItemMaxQuality="
        .. tostring(luaUtils.getItemMaxQuality)
        .. " SetItemCondition="
        .. tostring(luaUtils.setItemCondition)
        .. " SetItemQuality="
        .. tostring(luaUtils.setItemQuality)
    )

    local minigameCapabilities =
        mod.Minigame.GetCapabilities()

    mod.LogAlways(
        "LuaUtils minigame probe"
        .. " available="
        .. tostring(minigameCapabilities.available)
        .. " Minigame="
        .. tostring(minigameCapabilities.minigame)
        .. " RequestExit="
        .. tostring(minigameCapabilities.requestExit)
    )

    local sharpeningInstalled =
        mod.Hooks.InstallSharpening()

    local grindstoneInstalled =
        mod.Hooks.InstallGrindstone()

    if not sharpeningInstalled
        or not grindstoneInstalled then

        mod.LogError(
            "one or more hooks failed to install"
        )
    end
end
