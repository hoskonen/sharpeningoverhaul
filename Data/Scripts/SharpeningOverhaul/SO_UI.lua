-- Sharpening Overhaul logging and player messages.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.UI = {}

local function write(message)
    System.LogAlways(
        "[SharpeningOverhaul] "
        .. tostring(message)
    )
end

function mod.LogAlways(message)
    write(message)
end

function mod.LogError(message)
    write("ERROR: " .. tostring(message))
end

function mod.Log(message)
    if mod.Config
        and type(mod.Config.IsDebugEnabled)
            == "function"
        and mod.Config.IsDebugEnabled() then

        write(message)
    end
end

function mod.UI.ShowPlayerMessage(message)
    local function show()
        if Game
            and type(Game.SendInfoText) == "function" then

            local ok = pcall(
                Game.SendInfoText,
                message,
                true,
                0,
                4.0
            )

            if ok then
                return
            end
        end

        if UIAction
            and type(UIAction.CallFunction) == "function" then

            local ok = pcall(
                UIAction.CallFunction,
                "HUD",
                -1,
                "ShowNotification",
                message
            )

            if ok then
                return
            end
        end

        mod.Log(
            "rejection message API unavailable: "
            .. tostring(message)
        )
    end

    -- Allow native sharpening shutdown to begin before displaying HUD text.
    if Script
        and type(Script.SetTimer) == "function" then

        Script.SetTimer(100, show)
    else
        show()
    end
end
