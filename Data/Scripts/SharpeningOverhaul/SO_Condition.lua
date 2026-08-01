-- Sharpening Overhaul condition and Craftsmanship reads.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Condition = {}

local condition = mod.Condition

local function readLuaUtilsNumber(
    itemManager,
    functionName,
    itemId
)
    local reader = itemManager[functionName]

    if type(reader) ~= "function" then
        return nil,
            functionName .. " unavailable"
    end

    local ok, value = pcall(reader, itemId)

    if not ok then
        return nil,
            functionName .. " failed: "
            .. tostring(value)
    end

    if type(value) ~= "number"
        or value ~= value then

        return nil,
            functionName .. " returned "
            .. type(value)
    end

    return value, nil
end

function condition.GetLuaUtilsCapabilities()
    local itemManager = rawget(_G, "ItemManager")

    local capabilities = {
        itemManager = type(itemManager),
        getItemEx = "nil",
        getItemCondition = "nil",
        getItemQuality = "nil",
        getItemMaxQuality = "nil",
        setItemCondition = "nil",
        setItemQuality = "nil",
    }

    if type(itemManager) == "table" then
        capabilities.getItemEx =
            type(itemManager.GetItemEx)
        capabilities.getItemCondition =
            type(itemManager.GetItemCondition)
        capabilities.getItemQuality =
            type(itemManager.GetItemQuality)
        capabilities.getItemMaxQuality =
            type(itemManager.GetItemMaxQuality)
        capabilities.setItemCondition =
            type(itemManager.SetItemCondition)
        capabilities.setItemQuality =
            type(itemManager.SetItemQuality)
    end

    capabilities.readAvailable =
        capabilities.getItemEx == "function"
        and capabilities.getItemCondition
            == "function"
        and capabilities.getItemQuality
            == "function"
        and capabilities.getItemMaxQuality
            == "function"

    capabilities.writeAvailable =
        capabilities.setItemCondition
            == "function"
        and capabilities.setItemQuality
            == "function"

    capabilities.available =
        capabilities.readAvailable
        and capabilities.writeAvailable

    return capabilities
end

function condition.ReadLuaUtilsSnapshot(itemId)
    local capabilities =
        condition.GetLuaUtilsCapabilities()

    if not capabilities.readAvailable then
        return nil,
            "LuaUtils read API unavailable"
    end

    local itemManager = rawget(_G, "ItemManager")
    local ok, item = pcall(
        itemManager.GetItemEx,
        itemId
    )

    if not ok then
        return nil, tostring(item)
    end

    if type(item) ~= "table" then
        return nil,
            "GetItemEx returned " .. type(item)
    end

    local directCondition, readError =
        readLuaUtilsNumber(
            itemManager,
            "GetItemCondition",
            itemId
        )

    if directCondition == nil then
        return nil, readError
    end

    local directQuality
    directQuality, readError =
        readLuaUtilsNumber(
            itemManager,
            "GetItemQuality",
            itemId
        )

    if directQuality == nil then
        return nil, readError
    end

    local directMaxQuality
    directMaxQuality, readError =
        readLuaUtilsNumber(
            itemManager,
            "GetItemMaxQuality",
            itemId
        )

    if directMaxQuality == nil then
        return nil, readError
    end

    return {
        item = item,
        condition = directCondition,
        quality = directQuality,
        maxQuality = directMaxQuality,
    }, nil
end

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

function condition.GetMaximumCondition(
    skillLevel,
    minimumCondition
)
    if type(mod.Config) ~= "table"
        or type(mod.Config.GetMaximumCondition)
            ~= "function" then

        return nil
    end

    return mod.Config.GetMaximumCondition(
        skillLevel,
        minimumCondition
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
