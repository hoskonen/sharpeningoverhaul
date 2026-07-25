-- Sharpening Overhaul shared utility functions.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Util = mod.Util or {}

local util = mod.Util

function util.Log(message)
    System.LogAlways(
        "[SharpeningOverhaul] " .. tostring(message)
    )
end

function util.IdOf(entity)
    if entity and entity.id ~= nil then
        return tostring(entity.id)
    end

    return "nil"
end

function util.ShowPlayerMessage(message)
    local function show()
        if Game and type(Game.SendInfoText) == "function" then
            local ok = pcall(
                Game.SendInfoText,
                message,
                true,
                0,
                4.0
            )

            if ok then
                util.Log(
                    "failure message shown via Game.SendInfoText"
                )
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
                util.Log(
                    "failure message shown via HUD notification"
                )
                return
            end
        end

        util.Log(
            "failure message API unavailable: "
            .. tostring(message)
        )
    end

    -- Allow the selection interface to close before HUD text appears.
    if Script and type(Script.SetTimer) == "function" then
        Script.SetTimer(100, show)
    else
        show()
    end
end