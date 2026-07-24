-- Sharpening Overhaul main module (KCD2 Lua 5.1).
--
-- Research-only hooks observe sharpening lifecycle and quality without
-- changing vanilla behavior.

SharpeningOverhaul = SharpeningOverhaul or {}
local mod = SharpeningOverhaul

if type(mod.StopQualityPoller) == "function" then
    pcall(mod.StopQualityPoller, "script reload")
end

mod.version = "0.1.0"
mod._runtimeRevision = 7
mod._grindstoneHook = mod._grindstoneHook or {}
mod._sharpeningHook = mod._sharpeningHook or {}
mod._qualitySession = mod._qualitySession or { active = false }

local POLL_INTERVAL_MS = 250
local MAX_POLL_TICKS = 480 -- Two-minute safety limit.

-- Temporary research mapping. Replace this with the immersive progression
-- table after the selection gates and live minigame exit are proven.
local RESEARCH_SKILL_LIMITS = {
    [6] = {
        minimum = 0.25,
        maximum = 0.50,
    },
}

local function log(message)
    System.LogAlways("[SharpeningOverhaul] " .. tostring(message))
end

local function idOf(entity)
    if entity and entity.id ~= nil then
        return tostring(entity.id)
    end

    return "nil"
end

local function dumpItemShape(session)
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

local function readCraftsmanshipLevel(user)
    local soul = user and user.soul
    if not soul or type(soul.GetSkillLevel) ~= "function" then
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

local function readTotalQuality(session)
    local sharpening = rawget(_G, "Sharpening")
    if type(sharpening) ~= "table"
        or type(sharpening.GetTotalQuality) ~= "function" then
        return nil, "Sharpening.GetTotalQuality unavailable"
    end

    local ok, quality = pcall(sharpening.GetTotalQuality)

    -- ScriptBind documentation is inconsistent about whether a user argument
    -- is required. Prefer the documented no-argument syntax, then probe the
    -- described user argument only if that call fails.
    if (not ok or type(quality) ~= "number")
        and session
        and session.userId ~= nil then
        ok, quality = pcall(
            sharpening.GetTotalQuality,
            session.userId
        )
    end

    if not ok then
        return nil, tostring(quality)
    end

    if type(quality) ~= "number" or quality ~= quality then
        return nil, "GetTotalQuality returned " .. type(quality)
    end

    return quality, nil
end

local function readItemHealth(session)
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
        -- method first, then the documented bound zero-argument form.
        local okWithSelf, valueWithSelf = pcall(
            method,
            session.item
        )

        if okWithSelf and type(valueWithSelf) == "number" then
            return valueWithSelf, nil
        end

        local okWithoutSelf, valueWithoutSelf = pcall(method)

        if okWithoutSelf and type(valueWithoutSelf) == "number" then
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
            return nil, "global Item." .. methodName .. " unavailable"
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

    -- ItemManager's plain item table exposes persistent condition directly as
    -- normalized `health` in the 0..1 range and does not expose maxHealth.
    if maximum == nil
        and healthError == "field:health"
        and health >= 0
        and health <= 1 then
        maximum = 1
        maximumError = "normalized health field"
    end

    if health == nil or maximum == nil then
        dumpItemShape(session)

        if health == nil then
            return nil, nil, "Item.GetHealth failed: " .. healthError
        end

        return nil, nil, "Item.GetMaxHealth failed: " .. maximumError
    end

    return health, maximum, nil
end

local function normalizedItemHealth(health, maximum)
    if type(health) ~= "number"
        or type(maximum) ~= "number"
        or maximum <= 0 then
        return nil
    end

    return health / maximum
end

local function showPlayerMessage(message)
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
                log("failure message shown via Game.SendInfoText")
                return
            end
        end

        if UIAction and type(UIAction.CallFunction) == "function" then
            local ok = pcall(
                UIAction.CallFunction,
                "HUD",
                -1,
                "ShowNotification",
                message
            )

            if ok then
                log("failure message shown via HUD notification")
                return
            end
        end

        log("failure message API unavailable: " .. message)
    end

    -- Let the selection UI close before displaying HUD text.
    if Script and type(Script.SetTimer) == "function" then
        Script.SetTimer(100, show)
    else
        show()
    end
end

function mod.CloseSelectionWithMessage(reason, skillLevel)
    local message

    if reason == "too_damaged" then
        message = "This blade is out of my skill to repair."
    else
        message = "I cannot improve this blade any further."
    end

    local minigame = rawget(_G, "Minigame")
    local closeRequested = false
    local closeRoute = nil
    local closeError = nil

    if type(minigame) == "table"
        and type(minigame.CloseInventory) == "function" then
        local ok, result = pcall(minigame.CloseInventory)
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

function mod.EvaluateSelectedItem(user, itemId)
    local skillLevel, skillError = readCraftsmanshipLevel(user)
    if skillLevel == nil then
        return {
            allowed = true,
            error = skillError,
        }
    end

    local skillKey = math.floor(skillLevel)
    local limits = RESEARCH_SKILL_LIMITS[skillKey]
    if not limits then
        return {
            allowed = true,
            skillLevel = skillLevel,
        }
    end

    local itemProbe = { itemId = itemId }
    local health, maximum, healthError =
        readItemHealth(itemProbe)
    local normalized =
        normalizedItemHealth(health, maximum)

    if normalized == nil then
        return {
            allowed = true,
            skillLevel = skillLevel,
            error = healthError or "item health could not be normalized",
        }
    end

    local reason = nil
    if limits.minimum and normalized < limits.minimum then
        reason = "too_damaged"
    elseif limits.maximum and normalized >= limits.maximum then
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

function mod.SampleQuality(label)
    local session = mod._qualitySession
    if not session or not session.active then
        return nil
    end

    local quality, err = readTotalQuality(session)
    if quality == nil then
        if session.lastQualityError ~= err then
            session.lastQualityError = err
            log("quality read failed: " .. tostring(err))
        end

        return nil
    end

    session.lastQualityError = nil

    if session.lastQuality == nil
        or math.abs(quality - session.lastQuality) >= 0.000001 then
        session.lastQuality = quality
        log(
            "totalQuality=" .. string.format("%.6f", quality)
            .. " sample=" .. tostring(label or "poll")
            .. " itemId=" .. tostring(session.itemId)
        )
    end

    return quality
end

function mod.SampleItemHealth(label)
    local session = mod._qualitySession
    if not session or not session.active then
        return nil
    end

    local health, maximum, err = readItemHealth(session)
    if health == nil then
        if session.lastItemHealthError ~= err then
            session.lastItemHealthError = err
            log("item health read failed: " .. tostring(err))
        end

        return nil
    end

    session.lastItemHealthError = nil

    local changed =
        session.lastItemHealth == nil
        or math.abs(health - session.lastItemHealth) >= 0.000001
        or session.lastItemMaxHealth == nil
        or math.abs(maximum - session.lastItemMaxHealth) >= 0.000001

    session.lastItemHealth = health
    session.lastItemMaxHealth = maximum

    if changed then
        local normalized =
            normalizedItemHealth(health, maximum)

        session.lastItemHealthNormalized = normalized

        log(
            "itemHealth=" .. string.format("%.6f", health)
            .. " itemMaxHealth=" .. string.format("%.6f", maximum)
            .. " normalized=" .. (
                normalized
                and string.format("%.6f", normalized)
                or "nil"
            )
            .. " sample=" .. tostring(label or "poll")
            .. " itemId=" .. tostring(session.itemId)
        )
    end

    return health, maximum
end

function mod.StopQualityPoller(reason, sampleFinal)
    local session = mod._qualitySession
    if not session or not session.active then
        return
    end

    if sampleFinal then
        mod.SampleQuality("final")
        -- ItemManager returns a plain snapshot table. Resolve it again after
        -- sharpening closes so committed persistent health is visible.
        session.item = nil
        mod.SampleItemHealth("final")
    end

    session.active = false

    if session.timerId and Script and Script.KillTimer then
        pcall(Script.KillTimer, session.timerId)
    end

    session.timerId = nil

    log(
        "quality poller stopped"
        .. " reason=" .. tostring(reason or "unknown")
        .. " ticks=" .. tostring(session.ticks or 0)
        .. " lastTotalQuality=" .. tostring(session.lastQuality)
        .. " lastItemHealth=" .. tostring(session.lastItemHealth)
        .. " lastItemMaxHealth=" .. tostring(session.lastItemMaxHealth)
        .. " lastItemNormalized="
        .. tostring(session.lastItemHealthNormalized)
    )
end

function mod.StartQualityPoller(context)
    mod.StopQualityPoller("replaced by new sharpening session", true)

    local skillLevel, skillError =
        readCraftsmanshipLevel(context and context.user)
    local session = {
        active = true,
        timerId = nil,
        ticks = 0,
        itemId = context and context.itemId,
        userId = context and context.userId,
        grindstoneId = context and context.grindstoneId,
        grindstone = context and context.grindstone,
        craftsmanship = skillLevel,
        lastQuality = nil,
        lastQualityError = nil,
        item = context and context.item,
        lastItemHealth = nil,
        lastItemMaxHealth = nil,
        lastItemHealthNormalized = nil,
        lastItemHealthError = nil,
        lastOccupancy = nil,
        sawOccupied = false,
    }

    mod._qualitySession = session

    log(
        "quality poller started"
        .. " playerId=" .. tostring(session.userId)
        .. " grindstoneId=" .. tostring(session.grindstoneId)
        .. " itemId=" .. tostring(session.itemId)
        .. " craftsmanship=" .. tostring(skillLevel)
        .. (skillError and " skillError=" .. skillError or "")
    )

    local function tick()
        if mod._qualitySession ~= session or not session.active then
            return
        end

        session.timerId = nil
        session.ticks = session.ticks + 1

        mod.SampleQuality("poll")
        mod.SampleItemHealth("poll")

        local occupancy = tostring(
            session.grindstone and session.grindstone.nUserId
        )

        if occupancy ~= session.lastOccupancy then
            session.lastOccupancy = occupancy
            log("grindstone nUserId=" .. occupancy)
        end

        if occupancy ~= "nil" and occupancy ~= "0" then
            session.sawOccupied = true
        elseif session.sawOccupied then
            mod.StopQualityPoller("grindstone released", true)
            return
        end

        if session.ticks >= MAX_POLL_TICKS then
            mod.StopQualityPoller("safety timeout", true)
            return
        end

        session.timerId = Script.SetTimer(POLL_INTERVAL_MS, tick)
    end

    if Script and type(Script.SetTimer) == "function" then
        session.timerId = Script.SetTimer(POLL_INTERVAL_MS, tick)
    else
        mod.StopQualityPoller("Script.SetTimer unavailable", false)
    end
end

function mod.InstallSharpeningHooks()
    local sharpening = rawget(_G, "Sharpening")
    local hook = mod._sharpeningHook

    if type(sharpening) ~= "table" then
        log("Sharpening hooks unavailable: ScriptBind table is not loaded")
        return false
    end

    if hook.target == sharpening
        and hook.revision == mod._runtimeRevision
        and sharpening.Start == hook.start
        and sharpening.Stop == hook.stop then
        return true
    end

    local originalStart = sharpening.Start
    local originalStop = sharpening.Stop

    -- On script reload, unwrap our previous revision instead of wrapping it.
    if hook.target == sharpening and sharpening.Start == hook.start then
        originalStart = hook.originalStart
    end

    if hook.target == sharpening and sharpening.Stop == hook.stop then
        originalStop = hook.originalStop
    end

    if type(originalStart) ~= "function"
        or type(originalStop) ~= "function"
        or type(sharpening.GetTotalQuality) ~= "function" then
        log(
            "Sharpening hooks unavailable:"
            .. " Start=" .. type(originalStart)
            .. " Stop=" .. type(originalStop)
            .. " GetTotalQuality=" .. type(sharpening.GetTotalQuality)
        )
        return false
    end

    local function start(userId, grindstoneId, itemId)
        log(
            "Sharpening.Start called"
            .. " playerId=" .. tostring(userId)
            .. " grindstoneId=" .. tostring(grindstoneId)
            .. " itemId=" .. tostring(itemId)
        )

        local result = originalStart(userId, grindstoneId, itemId)
        local context = mod._pendingSelection or {}

        mod.StartQualityPoller({
            user = context.user or rawget(_G, "player"),
            userId = userId,
            grindstoneId = grindstoneId,
            itemId = itemId,
            grindstone = context.grindstone,
            item = context.item,
        })

        return result
    end

    local function stop(...)
        if mod._qualitySession and mod._qualitySession.active then
            mod.SampleQuality("before Sharpening.Stop")
            mod.SampleItemHealth("before Sharpening.Stop")
            log("Sharpening.Stop called")
        end

        local result = originalStop(...)
        mod.StopQualityPoller("Sharpening.Stop returned", true)
        return result
    end

    local ok, err = pcall(function()
        sharpening.Start = start
        sharpening.Stop = stop
    end)

    if not ok then
        log("Sharpening hooks unavailable: " .. tostring(err))
        return false
    end

    hook.target = sharpening
    hook.revision = mod._runtimeRevision
    hook.originalStart = originalStart
    hook.originalStop = originalStop
    hook.start = start
    hook.stop = stop

    log("Sharpening Start, Stop, and GetTotalQuality hooks installed")
    return true
end

function mod.InstallGrindstoneHooks()
    local grindstone = rawget(_G, "Grindstone")
    local hook = mod._grindstoneHook

    if type(grindstone) ~= "table" then
        log("Grindstone hooks unavailable: entity script is not loaded")
        return false
    end

    if hook.target == grindstone
        and hook.revision == mod._runtimeRevision
        and grindstone.OnUsed == hook.onUsed
        and grindstone.OnInventoryItemUsed == hook.onInventoryItemUsed then
        return true
    end

    local originalOnUsed = grindstone.OnUsed
    local originalOnInventoryItemUsed = grindstone.OnInventoryItemUsed

    -- On script reload, unwrap our previous revision instead of stacking.
    if hook.target == grindstone and grindstone.OnUsed == hook.onUsed then
        originalOnUsed = hook.originalOnUsed
    end

    if hook.target == grindstone
        and grindstone.OnInventoryItemUsed == hook.onInventoryItemUsed then
        originalOnInventoryItemUsed = hook.originalOnInventoryItemUsed
    end

    if type(originalOnUsed) ~= "function"
        or type(originalOnInventoryItemUsed) ~= "function" then
        log("Grindstone hooks unavailable: expected callbacks are missing")
        return false
    end

    local function onUsed(self, user)
        local result = originalOnUsed(self, user)

        if user
            and user.class == "Player"
            and self
            and self.user_id == user.id
            and self.bUseableMsgChanged == 1 then
            log(
                "weapon selection opened"
                .. " playerId=" .. idOf(user)
                .. " grindstoneId=" .. idOf(self)
            )
        end

        return result
    end

    local function onInventoryItemUsed(self, itemId)
        log(
            "weapon selected"
            .. " playerId=" .. tostring(self and self.user_id)
            .. " grindstoneId=" .. idOf(self)
            .. " itemId=" .. tostring(itemId)
        )

        local user = rawget(_G, "player")
        local evaluation = mod.EvaluateSelectedItem(user, itemId)

        log(
            "selection evaluation"
            .. " allowed=" .. tostring(evaluation.allowed)
            .. " craftsmanship=" .. tostring(evaluation.skillLevel)
            .. " health=" .. tostring(evaluation.health)
            .. " maxHealth=" .. tostring(evaluation.maximum)
            .. " normalized=" .. tostring(evaluation.normalized)
            .. " minimum=" .. tostring(evaluation.minimum)
            .. " maximum=" .. tostring(evaluation.maximumAllowed)
            .. (
                evaluation.error
                and " error=" .. tostring(evaluation.error)
                or ""
            )
        )

        if not evaluation.allowed then
            mod.CloseSelectionWithMessage(
                evaluation.reason,
                evaluation.skillLevel
            )
            return false
        end

        mod._pendingSelection = {
            user = user,
            userId = self and self.user_id,
            grindstoneId = self and self.id,
            itemId = itemId,
            grindstone = self,
            item = evaluation.item,
        }

        local result = originalOnInventoryItemUsed(self, itemId)
        mod._pendingSelection = nil
        return result
    end

    hook.target = grindstone
    hook.revision = mod._runtimeRevision
    hook.originalOnUsed = originalOnUsed
    hook.originalOnInventoryItemUsed = originalOnInventoryItemUsed
    hook.onUsed = onUsed
    hook.onInventoryItemUsed = onInventoryItemUsed

    grindstone.OnUsed = onUsed
    grindstone.OnInventoryItemUsed = onInventoryItemUsed

    log("Grindstone OnUsed and OnInventoryItemUsed hooks installed")
    return true
end

function mod.OnGameplayStarted()
    mod.StopQualityPoller("gameplay restarted", false)
    log("initialized on OnGameplayStarted")
    mod.InstallSharpeningHooks()
    mod.InstallGrindstoneHooks()
end
