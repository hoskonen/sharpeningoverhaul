-- Sharpening Overhaul native minigame integration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Minigame = {}

local minigameApi = mod.Minigame

function minigameApi.GetCapabilities()
    local native = rawget(_G, "Minigame")

    local capabilities = {
        minigame = type(native),
        requestExit = "nil",
        available = false,
    }

    if type(native) == "table" then
        capabilities.requestExit =
            type(native.RequestExit)
    end

    capabilities.available =
        capabilities.requestExit == "function"

    return capabilities
end

function minigameApi.RequestExit(rawUserId)
    if type(rawUserId) ~= "number"
        or rawUserId ~= rawUserId then

        return false,
            "raw player id is not numeric"
    end

    local native = rawget(_G, "Minigame")

    if type(native) ~= "table"
        or type(native.RequestExit) ~= "function" then

        return false,
            "Minigame.RequestExit unavailable"
    end

    -- LuaUtils registers this as a dot-call on the vanilla Minigame table.
    -- It expects the numeric raw entity id used by the native session map.
    local ok, result = pcall(
        native.RequestExit,
        rawUserId
    )

    if not ok then
        return false, tostring(result)
    end

    if result ~= true then
        return false,
            "RequestExit found no live session"
    end

    return true, nil
end
