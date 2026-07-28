-- Sharpening Overhaul explicit development tools.
-- KCD2 Lua 5.1.
--
-- Nothing in this module runs automatically.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.DevTools = mod.DevTools or {}

local devTools = mod.DevTools
local log = mod.Util.Log

local MAX_SPAWN_QUANTITY = 20

local ITEM_ALIASES = {
    huntingsword = {
        name = "Hunting Sword",
        classId = "c164f346-0463-4116-b790-094b11274e5e",
    },
}

local function errorLog(message)
    log(
        "[DevTools][ERROR] "
        .. tostring(message)
    )
end

local function normalizeItemName(value)
    if type(value) ~= "string" then
        return nil
    end

    return string.lower(value):gsub(
        "[%s_%-]",
        ""
    )
end

local function safeMemberType(target, memberName)
    if target == nil then
        return "nil", nil
    end

    local ok, value = pcall(function()
        return target[memberName]
    end)

    if not ok then
        return "lookup-error", tostring(value)
    end

    return type(value), nil
end

local function getPlayer()
    return rawget(_G, "player")
end

local function getInventory(playerEntity)
    if not playerEntity then
        return nil
    end

    if playerEntity.inventory then
        return playerEntity.inventory
    end

    if type(playerEntity.GetInventory) == "function" then
        local ok, inventory = pcall(
            playerEntity.GetInventory,
            playerEntity
        )

        if ok then
            return inventory
        end
    end

    return nil
end

local function getInventoryCount(inventory, classId)
    if not inventory
        or type(inventory.GetCountOfClass) ~= "function" then

        return nil
    end

    local ok, count = pcall(
        inventory.GetCountOfClass,
        inventory,
        classId
    )

    if not ok or type(count) ~= "number" then
        return nil
    end

    return math.floor(count + 0.00001)
end

local function resolveItem(itemArgument)
    local normalized =
        normalizeItemName(itemArgument)

    if normalized
        and ITEM_ALIASES[normalized] then

        return ITEM_ALIASES[normalized]
    end

    -- Also accept a direct class UUID so future quality fixtures do not
    -- require a new alias for every item.
    if type(itemArgument) == "string"
        and itemArgument ~= "" then

        return {
            name = itemArgument,
            classId = itemArgument,
        }
    end

    return nil
end

local function parseHealth(healthArgument)
    local percentage =
        tonumber(healthArgument)

    if not percentage then
        return nil,
            "health must be a number from 0 to 100"
    end

    if percentage < 0 or percentage > 100 then
        return nil,
            "health must be between 0 and 100"
    end

    return percentage / 100, nil
end

local function parseQuantity(quantityArgument)
    local quantity =
        math.floor(
            tonumber(quantityArgument) or 1
        )

    quantity = math.max(
        1,
        math.min(
            quantity,
            MAX_SPAWN_QUANTITY
        )
    )

    return quantity
end

function devTools.PrintHelp()
    log("[DevTools] Commands:")
    log(
        "  so_help"
        .. " - show this command list"
    )
    log(
        "  so_spawn <item|classId>"
        .. " <health 0-100> [quantity]"
    )
    log(
        "  so_probe_sethealth"
        .. " - inspect SetHealth bindings"
        .. " on the active sharpening item"
    )
    log(
        "  example:"
        .. " so_spawn huntingsword 40 1"
    )
    log(
        "  alias:"
        .. " huntingsword"
        .. " -> c164f346-0463-4116-b790-094b11274e5e"
    )
    log(
        "Health is converted from a percentage:"
        .. " 40 becomes CreateItem health 0.40."
    )
end

function devTools.ProbeSetHealth()
    local state = mod._qualitySession

    if not state or not state.active then
        errorLog(
            "SetHealth probe requires"
            .. " an active sharpening session"
        )

        return false
    end

    if state.itemId == nil then
        errorLog(
            "active sharpening session"
            .. " has no itemId"
        )

        return false
    end

    local itemManager =
        rawget(_G, "ItemManager")

    if type(itemManager) ~= "table"
        or type(itemManager.GetItem)
            ~= "function" then

        errorLog(
            "ItemManager.GetItem unavailable"
        )

        return false
    end

    local okItem, item = pcall(
        itemManager.GetItem,
        state.itemId
    )

    if not okItem then
        errorLog(
            "ItemManager.GetItem raised: "
            .. tostring(item)
        )

        return false
    end

    if item == nil then
        errorLog(
            "ItemManager.GetItem returned nil"
        )

        return false
    end

    local itemGetHealthType,
        itemGetHealthError =
        safeMemberType(item, "GetHealth")

    local itemSetHealthType,
        itemSetHealthError =
        safeMemberType(item, "SetHealth")

    local globalItem =
        rawget(_G, "Item")

    local globalGetHealthType,
        globalGetHealthError =
        safeMemberType(
            globalItem,
            "GetHealth"
        )

    local globalSetHealthType,
        globalSetHealthError =
        safeMemberType(
            globalItem,
            "SetHealth"
        )

    local okMetatable, metatable =
        pcall(getmetatable, item)

    log(
        "[DevTools] SetHealth probe"
        .. " itemId=" .. tostring(state.itemId)
        .. " itemType=" .. type(item)
        .. " item.GetHealth="
        .. tostring(itemGetHealthType)
        .. " item.SetHealth="
        .. tostring(itemSetHealthType)
        .. " globalItem="
        .. type(globalItem)
        .. " globalItem.GetHealth="
        .. tostring(globalGetHealthType)
        .. " globalItem.SetHealth="
        .. tostring(globalSetHealthType)
        .. " metatable="
        .. (
            okMetatable
            and tostring(metatable)
            or "error:" .. tostring(metatable)
        )
        .. (
            itemGetHealthError
            and " item.GetHealthError="
                .. itemGetHealthError
            or ""
        )
        .. (
            itemSetHealthError
            and " item.SetHealthError="
                .. itemSetHealthError
            or ""
        )
        .. (
            globalGetHealthError
            and " globalItem.GetHealthError="
                .. globalGetHealthError
            or ""
        )
        .. (
            globalSetHealthError
            and " globalItem.SetHealthError="
                .. globalSetHealthError
            or ""
        )
    )

    local found =
        itemSetHealthType == "function"
        or globalSetHealthType == "function"

    if found then
        log(
            "[DevTools] SetHealth candidate found;"
            .. " no mutation performed"
        )
    else
        log(
            "[DevTools] SetHealth unavailable;"
            .. " no mutation performed"
        )
    end

    return found, item
end

function devTools.SpawnItem(
    itemArgument,
    healthArgument,
    quantityArgument
)
    local definition =
        resolveItem(itemArgument)

    if not definition then
        errorLog(
            "Usage: so_spawn"
            .. " <item|classId>"
            .. " <health 0-100>"
            .. " [quantity]"
        )

        return false
    end

    local health, healthError =
        parseHealth(healthArgument)

    if health == nil then
        errorLog(healthError)
        return false
    end

    local quantity =
        parseQuantity(quantityArgument)

    local playerEntity = getPlayer()
    local inventory =
        getInventory(playerEntity)

    if not inventory then
        errorLog(
            "player inventory is unavailable"
        )

        return false
    end

    if type(inventory.CreateItem)
        ~= "function" then

        errorLog(
            "player.inventory:CreateItem"
            .. " is unavailable"
        )

        return false
    end

    local classId = definition.classId
    local before =
        getInventoryCount(inventory, classId)

    if before == nil then
        errorLog(
            "could not read inventory count"
            .. " before spawning"
        )

        return false
    end

    local target = before + quantity
    local current = before
    local attempts = 0
    local maxAttempts = quantity + 5

    -- CreateItem may add fewer items than requested. Repeat only while
    -- inventory count is making observable progress.
    while current < target
        and attempts < maxAttempts do

        attempts = attempts + 1

        local remaining =
            target - current

        local ok, result = pcall(
            inventory.CreateItem,
            inventory,
            classId,
            health,
            remaining
        )

        if not ok then
            errorLog(
                "CreateItem raised an error: "
                .. tostring(result)
            )

            return false
        end

        local nextCount =
            getInventoryCount(
                inventory,
                classId
            )

        if nextCount == nil then
            errorLog(
                "CreateItem returned, but"
                .. " inventory count could"
                .. " not be read"
            )

            return false
        end

        if nextCount <= current then
            errorLog(
                "CreateItem made no progress"
                .. " item=" .. tostring(definition.name)
                .. " classId=" .. tostring(classId)
                .. " health=" .. tostring(health)
                .. " return=" .. tostring(result)
                .. " current=" .. tostring(current)
                .. " target=" .. tostring(target)
            )

            return false
        end

        current = nextCount
    end

    local added =
        current - before

    if added ~= quantity then
        errorLog(
            "spawn quantity mismatch"
            .. " requested=" .. tostring(quantity)
            .. " added=" .. tostring(added)
            .. " attempts=" .. tostring(attempts)
        )

        return false
    end

    if Game
        and type(Game.ShowItemsTransfer)
            == "function" then

        pcall(
            Game.ShowItemsTransfer,
            classId,
            added
        )
    end

    log(
        "[DevTools] spawned"
        .. " item=" .. tostring(definition.name)
        .. " classId=" .. tostring(classId)
        .. " requestedHealthPercent="
        .. tostring(healthArgument)
        .. " createItemHealth="
        .. string.format("%.4f", health)
        .. " quantity=" .. tostring(quantity)
        .. " before=" .. tostring(before)
        .. " after=" .. tostring(current)
        .. " attempts=" .. tostring(attempts)
    )

    return true, classId, added
end