-- Sharpening Overhaul system entry point.
-- KCD2 Lua 5.1.

System.LogAlways(
    "[SharpeningOverhaul] loading"
)

-- The main module must load first. It establishes the shared namespace,
-- stops any previous session, and updates the runtime hook revision.
Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SharpeningOverhaul.lua"
)

-- Dependency order is critical:
--
-- Config has no module dependencies.
-- Util has no module dependencies.
-- ItemProbe requires Util.
-- Selection requires Config, Util, and ItemProbe.
-- Session requires Config, Util, and ItemProbe.
-- Hooks requires Util, Selection, and Session.
Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Config.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_Util.lua"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SO_ItemProbe.lua"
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

local mod =
    rawget(_G, "SharpeningOverhaul")

local modulesReady =
    mod
    and type(mod.OnGameplayStarted) == "function"

    and type(mod.Config) == "table"

    and type(mod.Util) == "table"
    and type(mod.Util.Log) == "function"

    and type(mod.ItemProbe) == "table"
    and type(
        mod.ItemProbe.ReadCraftsmanshipLevel
    ) == "function"

    and type(mod.Selection) == "table"
    and type(
        mod.Selection.EvaluateItem
    ) == "function"

    and type(mod.Session) == "table"
    and type(mod.Session.Start) == "function"
    and type(mod.Session.Stop) == "function"

    and type(mod.Hooks) == "table"
    and type(
        mod.Hooks.InstallAll
    ) == "function"

if not modulesReady then
    System.LogAlways(
        "[SharpeningOverhaul]"
        .. " ERROR: module initialization incomplete"
    )
elseif UIAction
    and UIAction.RegisterEventSystemListener then

    if not mod._gameplayListenerBound then
        UIAction.RegisterEventSystemListener(
            mod,
            "System",
            "OnGameplayStarted",
            "OnGameplayStarted"
        )

        mod._gameplayListenerBound = true

        System.LogAlways(
            "[SharpeningOverhaul]"
            .. " OnGameplayStarted listener registered"
        )
    end
else
    System.LogAlways(
        "[SharpeningOverhaul]"
        .. " ERROR: UIAction event API unavailable"
    )
end