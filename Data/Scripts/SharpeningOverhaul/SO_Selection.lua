-- Sharpening Overhaul weapon-selection evaluation.
-- KCD2 Lua 5.1.
--
-- Selection-time condition enforcement remains experimental because the
-- ItemManager item's `health` field does not match the weapon condition
-- displayed by the inventory UI.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Selection = mod.Selection or {}

local selection = mod.Selection
local config = mod.Config
local util = mod.Util
local probe = mod.ItemProbe

local log = util.Log
local showPlayerMessage = util.ShowPlayerMessage

function selection.ShowRejectionMessage(reason, skillLevel)
    local message

    -- Temporary localization mapping.
    --
    -- The final implementation should choose a localization key according
    -- to both the rejection reason and the player's Craftsmanship band.
    if reason == "too_damaged" then
        message = "@ui_cannot_repair_lvl1_1"
    else
        message = "@ui_cannot_repair_lvl1_2"
    end

    local minigame = rawget(_G, "Minigame")
    local closeRequested = false
    local closeRoute = nil
    local closeError = nil

    if type(minigame) == "table"
        and type(minigame.CloseInventory) == "function" then

        local ok, result = pcall(
            minigame.CloseInventory
        )

        closeRequested = ok
        closeRoute = "Minigame.CloseInventory"

        if not ok then
            closeError = tostring(result)
        end
    else
        closeError = "Minigame.CloseInventory unavailable"
    end

    if not closeRequested
        and UIAction
        and type(UIAction.CallFunction) == "function" then

        local ok, result = pcall(
            UIAction.CallFunction,
            "ItemSelection",
            -1,
            "Close",
            true
        )

        if ok then
            closeRequested = true
            closeRoute = "UIAction.ItemSelection.Close"
            closeError = nil
        else
            closeError =
                tostring(closeError)
                .. " UIActionClose=" .. tostring(result)
        end
    end

    log(
        "selection rejected"
        .. " reason=" .. tostring(reason)
        .. " craftsmanship=" .. tostring(skillLevel)
        .. " closeRequested=" .. tostring(closeRequested)
        .. " closeRoute=" .. tostring(closeRoute)
        .. (
            closeError
            and " closeError=" .. closeError
            or ""
        )
    )

    showPlayerMessage(message)
end

function selection.EvaluateItem(user, itemId)
    local skillLevel, skillError =
        probe.ReadCraftsmanshipLevel(user)

    if skillLevel == nil then
        return {
            allowed = true,
            error = skillError,
        }
    end

    local skillKey = math.floor(skillLevel)
    local limits = config.skillLimits[skillKey]

    if not limits then
        return {
            allowed = true,
            skillLevel = skillLevel,
        }
    end

    -- Selection-time health enforcement is disabled while the only available
    -- ItemManager `health` field is known not to match displayed condition.
    if not config.enableSelectionHealthGate then
        return {
            allowed = true,
            skillLevel = skillLevel,
            minimum = limits.minimum,
            maximumAllowed = limits.maximum,
        }
    end

    local itemProbe = {
        itemId = itemId,
    }

    local health, maximum, healthError =
        probe.ReadItemHealth(itemProbe)

    local normalized =
        probe.NormalizeHealth(health, maximum)

    if normalized == nil then
        return {
            allowed = true,
            skillLevel = skillLevel,
            minimum = limits.minimum,
            maximumAllowed = limits.maximum,
            error =
                healthError
                or "item health could not be normalized",
        }
    end

    local reason = nil

    if limits.minimum
        and normalized < limits.minimum then

        reason = "too_damaged"
    elseif limits.maximum
        and normalized >= limits.maximum then

        reason = "cannot_improve"
    end

    return {
        allowed = reason == nil,
        reason = reason,
        skillLevel = skillLevel,
        health = health,
        maximum = maximum,
        normalized = normalized,
        minimum = limits.minimum,
        maximumAllowed = limits.maximum,
        item = itemProbe.item,
    }
end