-- Sharpening Overhaul condition and Craftsmanship reads.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Condition = {}

local condition = mod.Condition

function condition.ReadCraftsmanshipLevel(user)
    local soul = user and user.soul

    if not soul
        or type(soul.GetSkillLevel) ~= "function" then

        return nil,
            "player soul GetSkillLevel unavailable"
    end

    local ok, level = pcall(
        soul.GetSkillLevel,
        soul,
        "craftsmanship"
    )

    if not ok then
        return nil, tostring(level)
    end

    if type(level) ~= "number" then
        return nil,
            "craftsmanship returned " .. type(level)
    end

    return level, nil
end

function condition.GetMinimumCondition(skillLevel)
    if type(mod.Config) ~= "table"
        or type(mod.Config.GetMinimumCondition)
            ~= "function" then

        return nil
    end

    return mod.Config.GetMinimumCondition(
        skillLevel
    )
end

function condition.ReadTotalQuality(userId)
    local sharpening = rawget(_G, "Sharpening")

    if type(sharpening) ~= "table"
        or type(sharpening.GetTotalQuality)
            ~= "function" then

        return nil,
            "Sharpening.GetTotalQuality unavailable"
    end

    local ok, value = pcall(
        sharpening.GetTotalQuality
    )

    -- Runtime testing shows the zero-argument form works once native
    -- Sharpening.Start has returned. Retain the documented user-id form as a
    -- fallback because ScriptBind signatures are not completely consistent.
    if (not ok or type(value) ~= "number")
        and userId ~= nil then

        ok, value = pcall(
            sharpening.GetTotalQuality,
            userId
        )
    end

    if not ok then
        return nil, tostring(value)
    end

    if type(value) ~= "number"
        or value ~= value then

        return nil,
            "GetTotalQuality returned "
            .. type(value)
    end

    return value, nil
end
