-- Sharpening Overhaul system entry point.
-- KCD2 Lua 5.1.

System.LogAlways(
    "[SharpeningOverhaul] loading"
)

Script.ReloadScript(
    "Scripts/SharpeningOverhaul/SharpeningOverhaul.lua"
)

local mod = rawget(
    _G,
    "SharpeningOverhaul"
)

if not mod
    or type(mod.OnGameplayStarted)
        ~= "function" then

    System.LogAlways(
        "[SharpeningOverhaul]"
        .. " ERROR: core initialization incomplete"
    )
elseif UIAction
    and type(UIAction.RegisterEventSystemListener)
        == "function" then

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
