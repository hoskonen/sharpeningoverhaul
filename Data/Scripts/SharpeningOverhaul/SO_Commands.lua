-- Sharpening Overhaul console-command handlers.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local function devTools()
    return SharpeningOverhaul
        and SharpeningOverhaul.DevTools
        or nil
end

function SharpeningOverhaul_Cmd_Help()
    local dev = devTools()

    if dev
        and type(dev.PrintHelp) == "function" then

        dev.PrintHelp()
    else
        System.LogAlways(
            "[SharpeningOverhaul]"
            .. " DevTools.PrintHelp unavailable"
        )
    end
end

function SharpeningOverhaul_Cmd_Spawn(
    item,
    health,
    quantity
)
    local dev = devTools()

    if dev
        and type(dev.SpawnItem) == "function" then

        dev.SpawnItem(
            item,
            health,
            quantity
        )
    else
        System.LogAlways(
            "[SharpeningOverhaul]"
            .. " DevTools.SpawnItem unavailable"
        )
    end
end

function SharpeningOverhaul_Cmd_ProbeSetHealth()
    local dev = devTools()

    if dev
        and type(dev.ProbeSetHealth)
            == "function" then

        dev.ProbeSetHealth()
    else
        System.LogAlways(
            "[SharpeningOverhaul]"
            .. " DevTools.ProbeSetHealth unavailable"
        )
    end
end