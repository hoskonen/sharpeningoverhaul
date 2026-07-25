-- Sharpening Overhaul item and player-data probes.
-- KCD2 Lua 5.1.
--
-- This module contains experimental access to item data. Values returned
-- through ItemManager must not be assumed to represent the condition shown
-- by the inventory UI unless runtime testing confirms that relationship.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.ItemProbe = mod.ItemProbe or {}

local probe = mod.ItemProbe
local log = mod.Util.Log

function probe.DumpItemShape(session)
    if session.itemShapeDumped then
        return
    end

    session.itemShapeDumped = true

    local entries = {}
    local okPairs, pairsError = pcall(function()
        for key, value in pairs(session.item or {}) do
            if #entries >= 60 then
                entries[#entries + 1] = "<truncated>"
                break
            end

            local valueType = type(value)
            local rendered = valueType

            if valueType == "number"
                or valueType == "string"
                or valueType == "boolean"
                or valueType == "nil" then

                rendered = valueType .. "=" .. tostring(value)
            end

            entries[#entries + 1] =
                tostring(key) .. ":" .. rendered
        end
    end)

    table.sort(entries)

    log(
        "item shape"
        .. " itemId=" .. tostring(session.itemId)
        .. " keys=[" .. table.concat(entries, ", ") .. "]"
        .. (
            okPairs
            and ""
            or " pairsError=" .. tostring(pairsError)
        )
    )

    local okMetatable, metatable = pcall(
        getmetatable,
        session.item
    )

    local globalItem = rawget(_G, "Item")
    local globalGetHealth = nil
    local globalGetMaxHealth = nil

    if type(globalItem) == "table" then
        globalGetHealth = globalItem.GetHealth
        globalGetMaxHealth = globalItem.GetMaxHealth
    end

    log(
        "item bindings"
        .. " metatable=" .. (
            okMetatable
            and tostring(metatable)
            or "error:" .. tostring(metatable)
        )
        .. " globalItem=" .. type(globalItem)
        .. " globalItem.GetHealth=" .. type(globalGetHealth)
        .. " globalItem.GetMaxHealth=" .. type(globalGetMaxHealth)
    )
end

function probe.ReadCraftsmanshipLevel(user)
    local soul = user and user.soul

    if not soul
        or type(soul.GetSkillLevel) ~= "function" then

        return nil, "player soul GetSkillLevel unavailable"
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
        return nil, "craftsmanship returned " .. type(level)
    end

    return level, nil
end

function probe.ReadItemHealth(session)
    local itemManager = rawget(_G, "ItemManager")

    if type(itemManager) ~= "table"
        or type(itemManager.GetItem) ~= "function" then

        return nil, nil, "ItemManager.GetItem unavailable"
    end

    if session.item == nil then
        local okItem, item = pcall(
            itemManager.GetItem,
            session.itemId
        )

        if not okItem then
            return nil, nil, tostring(item)
        end

        if item == nil then
            return nil, nil, "ItemManager.GetItem returned nil"
        end

        session.item = item

        log(
            "selected item resolved"
            .. " itemId=" .. tostring(session.itemId)
            .. " itemType=" .. type(item)
        )
    end

    local function callItemNumberMethod(methodName)
        local okLookup, method = pcall(function()
            return session.item[methodName]
        end)

        if not okLookup or type(method) ~= "function" then
            return nil, "Item." .. methodName .. " unavailable"
        end

        -- KCD bindings are inconsistent here. Try a conventional instance
        -- method first, followed by the documented bound zero-argument form.
        local okWithSelf, valueWithSelf = pcall(
            method,
            session.item
        )

        if okWithSelf
            and type(valueWithSelf) == "number" then

            return valueWithSelf, nil
        end

        local okWithoutSelf, valueWithoutSelf = pcall(method)

        if okWithoutSelf
            and type(valueWithoutSelf) == "number" then

            return valueWithoutSelf, nil
        end

        return nil,
            "withSelf=" .. tostring(valueWithSelf)
            .. " withoutSelf=" .. tostring(valueWithoutSelf)
    end

    local function readNumberField(fieldNames)
        for _, fieldName in ipairs(fieldNames) do
            local ok, value = pcall(function()
                return session.item[fieldName]
            end)

            if ok and type(value) == "number" then
                return value, "field:" .. fieldName
            end
        end

        return nil, nil
    end

    local function callGlobalItemMethod(methodName)
        local itemApi = rawget(_G, "Item")
        local method =
            type(itemApi) == "table"
            and itemApi[methodName]
            or nil

        if type(method) ~= "function" then
            return nil,
                "global Item."
                .. methodName
                .. " unavailable"
        end

        local attempts = {
            {
                name = "wuid",
                call = function()
                    return method(session.itemId)
                end,
            },
            {
                name = "item",
                call = function()
                    return method(session.item)
                end,
            },
            {
                name = "noArgs",
                call = function()
                    return method()
                end,
            },
        }

        local errors = {}

        for _, attempt in ipairs(attempts) do
            local ok, value = pcall(attempt.call)

            if ok and type(value) == "number" then
                return value, "global:" .. attempt.name
            end

            errors[#errors + 1] =
                attempt.name .. "=" .. tostring(value)
        end

        return nil, table.concat(errors, " ")
    end

    local health, healthError =
        callItemNumberMethod("GetHealth")

    if health == nil then
        local healthSource

        health, healthSource = readNumberField({
            "health",
            "Health",
            "itemHealth",
            "condition",
            "Condition",
            "durability",
        })

        if health ~= nil then
            healthError = healthSource
        else
            local globalError

            health, globalError =
                callGlobalItemMethod("GetHealth")

            healthError =
                tostring(healthError)
                .. " global=" .. tostring(globalError)
        end
    end

    local maximum, maximumError =
        callItemNumberMethod("GetMaxHealth")

    if maximum == nil then
        local maximumSource

        maximum, maximumSource = readNumberField({
            "maxHealth",
            "MaxHealth",
            "itemMaxHealth",
            "maxCondition",
            "maxDurability",
        })

        if maximum ~= nil then
            maximumError = maximumSource
        else
            local globalError

            maximum, globalError =
                callGlobalItemMethod("GetMaxHealth")

            maximumError =
                tostring(maximumError)
                .. " global=" .. tostring(globalError)
        end
    end

    -- Research-only fallback.
    --
    -- ItemManager's plain item table exposes a numeric `health` field in the
    -- 0..1 range, but testing shows that it does not match the condition shown
    -- in the inventory UI. Preserve this fallback for diagnostics only. Do not
    -- use it for gameplay enforcement until its actual meaning is identified.
    if maximum == nil
        and healthError == "field:health"
        and health >= 0
        and health <= 1 then

        maximum = 1
        maximumError = "normalized health field"
    end

    if health == nil or maximum == nil then
        probe.DumpItemShape(session)

        if health == nil then
            return nil,
                nil,
                "Item.GetHealth failed: " .. healthError
        end

        return nil,
            nil,
            "Item.GetMaxHealth failed: " .. maximumError
    end

    return health, maximum, nil
end

function probe.NormalizeHealth(health, maximum)
    if type(health) ~= "number"
        or type(maximum) ~= "number"
        or maximum <= 0 then

        return nil
    end

    return health / maximum
end