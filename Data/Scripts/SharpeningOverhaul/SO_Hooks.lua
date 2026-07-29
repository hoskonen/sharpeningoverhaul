-- Sharpening Overhaul engine hooks.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Hooks = {}

local hooks = mod.Hooks
local condition = mod.Condition
local selection = mod.Selection
local log = mod.Log
local errorLog = mod.LogError

local function isEnabled()
    return mod.Config
        and type(mod.Config.IsEnabled)
            == "function"
        and mod.Config.IsEnabled()
end

local function restoreLegacySharpeningStop(
    sharpening,
    hook
)
    if hook.target ~= sharpening
        or hook.stop == nil
        or sharpening.Stop ~= hook.stop
        or type(hook.originalStop) ~= "function" then

        return true
    end

    local ok, err = pcall(function()
        sharpening.Stop = hook.originalStop
    end)

    if not ok then
        errorLog(
            "could not restore legacy Sharpening.Stop wrapper: "
            .. tostring(err)
        )

        return false
    end

    log("legacy Sharpening.Stop wrapper removed")
    return true
end

function hooks.InstallSharpening()
    local sharpening = rawget(_G, "Sharpening")
    local hook = mod._sharpeningHook

    if type(sharpening) ~= "table" then
        errorLog("Sharpening ScriptBind table unavailable")
        return false
    end

    if not restoreLegacySharpeningStop(
        sharpening,
        hook
    ) then
        return false
    end

    if hook.target == sharpening
        and hook.revision == mod._runtimeRevision
        and sharpening.Start == hook.start then

        return true
    end

    local originalStart = sharpening.Start
    local originalStop = sharpening.Stop

    -- Recover vanilla functions when replacing a wrapper from an older runtime
    -- revision.
    if hook.target == sharpening
        and sharpening.Start == hook.start
        and type(hook.originalStart) == "function" then

        originalStart = hook.originalStart
    end

    if hook.target == sharpening
        and type(hook.originalStop) == "function"
        and (
            sharpening.Stop == hook.stop
            or hook.stop == nil
        ) then

        originalStop = hook.originalStop
    end

    if type(originalStart) ~= "function"
        or type(originalStop) ~= "function"
        or type(sharpening.GetTotalQuality)
            ~= "function" then

        errorLog(
            "Sharpening hooks unavailable:"
            .. " Start=" .. type(originalStart)
            .. " Stop=" .. type(originalStop)
            .. " GetTotalQuality="
            .. type(sharpening.GetTotalQuality)
        )

        return false
    end

    local function start(
        userId,
        grindstoneId,
        itemId
    )
        local context = mod._pendingSelection

        local result = originalStart(
            userId,
            grindstoneId,
            itemId
        )

        if not isEnabled() then
            return result
        end

        -- Sharpening.Start may be called outside the player weapon-selection
        -- route. Those calls remain entirely vanilla.
        if not context
            or context.minimumAllowed == nil then

            return result
        end

        local liveCondition, conditionError =
            condition.ReadTotalQuality(userId)

        if liveCondition == nil then
            log(
                "condition unavailable after Sharpening.Start;"
                .. " allowing vanilla sharpening"
                .. " error="
                .. tostring(conditionError)
            )

            return result
        end

        if liveCondition >= context.minimumAllowed then
            log(
                "weapon accepted"
                .. " condition="
                .. string.format("%.6f", liveCondition)
                .. " minimum="
                .. string.format(
                    "%.6f",
                    context.minimumAllowed
                )
                .. " craftsmanship="
                .. tostring(context.skillLevel)
            )

            return result
        end

        log(
            "lower condition rejection requested"
            .. " condition="
            .. string.format("%.6f", liveCondition)
            .. " minimum="
            .. string.format(
                "%.6f",
                context.minimumAllowed
            )
            .. " craftsmanship="
            .. tostring(context.skillLevel)
            .. " itemId=" .. tostring(itemId)
        )

        -- Call the captured native binding directly. Calling Sharpening.Stop
        -- through the global table could enter another wrapper.
        local stopOk, stopResult = pcall(
            originalStop,
            userId
        )

        log(
            "lower condition native stop"
            .. " success=" .. tostring(stopOk)
            .. " result=" .. tostring(stopResult)
            .. " grindstoneUser="
            .. tostring(
                context.grindstone
                and context.grindstone.nUserId
            )
        )

        if stopOk then
            selection.ShowTooDamagedMessage(
                context.skillLevel
            )
        else
            errorLog(
                "rejected sharpening session"
                .. " could not be stopped"
            )
        end

        return result
    end

    local ok, err = pcall(function()
        sharpening.Start = start
    end)

    if not ok then
        errorLog(
            "could not install Sharpening.Start hook: "
            .. tostring(err)
        )

        return false
    end

    hook.target = sharpening
    hook.revision = mod._runtimeRevision
    hook.originalStart = originalStart
    hook.originalStop = originalStop
    hook.start = start

    -- The clean implementation does not wrap Stop.
    hook.stop = nil

    log(
        "Sharpening.Start condition gate installed"
    )

    return true
end

local function restoreLegacyGrindstoneOnUsed(
    grindstone,
    hook
)
    if hook.target ~= grindstone
        or hook.onUsed == nil
        or grindstone.OnUsed ~= hook.onUsed
        or type(hook.originalOnUsed) ~= "function" then

        return true
    end

    local ok, err = pcall(function()
        grindstone.OnUsed = hook.originalOnUsed
    end)

    if not ok then
        errorLog(
            "could not restore legacy Grindstone.OnUsed wrapper: "
            .. tostring(err)
        )

        return false
    end

    log("legacy Grindstone.OnUsed wrapper removed")
    return true
end

function hooks.InstallGrindstone()
    local grindstone = rawget(_G, "Grindstone")
    local hook = mod._grindstoneHook

    if type(grindstone) ~= "table" then
        errorLog("Grindstone entity script unavailable")
        return false
    end

    if not restoreLegacyGrindstoneOnUsed(
        grindstone,
        hook
    ) then
        return false
    end

    if hook.target == grindstone
        and hook.revision == mod._runtimeRevision
        and grindstone.OnInventoryItemUsed
            == hook.onInventoryItemUsed then

        return true
    end

    local originalOnInventoryItemUsed =
        grindstone.OnInventoryItemUsed

    if hook.target == grindstone
        and grindstone.OnInventoryItemUsed
            == hook.onInventoryItemUsed
        and type(hook.originalOnInventoryItemUsed)
            == "function" then

        originalOnInventoryItemUsed =
            hook.originalOnInventoryItemUsed
    end

    if type(originalOnInventoryItemUsed)
        ~= "function" then

        errorLog(
            "Grindstone.OnInventoryItemUsed unavailable"
        )

        return false
    end

    local function onInventoryItemUsed(
        self,
        itemId
    )
        if not isEnabled() then
            mod._pendingSelection = nil

            return originalOnInventoryItemUsed(
                self,
                itemId
            )
        end

        local user = rawget(_G, "player")
        local skillLevel, skillError =
            condition.ReadCraftsmanshipLevel(user)

        local minimumAllowed,
            evaluatedSkillLevel,
            baseMinimum,
            minimumOffset,
            craftsmanshipInfluence,
            shapedMinimum =
            condition.GetMinimumCondition(skillLevel)

        if skillError then
            log(
                "craftsmanship read failed;"
                .. " allowing vanilla sharpening"
                .. " error=" .. tostring(skillError)
            )
        end

        log(
            "weapon selected"
            .. " itemId=" .. tostring(itemId)
            .. " craftsmanship="
            .. tostring(skillLevel)
            .. " evaluatedCraftsmanship="
            .. tostring(evaluatedSkillLevel)
            .. " baseMinimum="
            .. tostring(baseMinimum)
            .. " minimumOffset="
            .. tostring(minimumOffset)
            .. " craftsmanshipInfluence="
            .. tostring(craftsmanshipInfluence)
            .. " shapedMinimum="
            .. tostring(shapedMinimum)
            .. " minimum="
            .. tostring(minimumAllowed)
        )

        mod._pendingSelection = {
            itemId = itemId,
            grindstone = self,
            skillLevel = skillLevel,
            evaluatedSkillLevel =
                evaluatedSkillLevel,
            baseMinimum = baseMinimum,
            minimumOffset = minimumOffset,
            craftsmanshipInfluence =
                craftsmanshipInfluence,
            shapedMinimum = shapedMinimum,
            minimumAllowed = minimumAllowed,
        }

        local ok, result = pcall(
            originalOnInventoryItemUsed,
            self,
            itemId
        )

        mod._pendingSelection = nil

        if not ok then
            errorLog(
                "vanilla"
                .. " Grindstone.OnInventoryItemUsed failed: "
                .. tostring(result)
            )

            return nil
        end

        return result
    end

    local ok, err = pcall(function()
        grindstone.OnInventoryItemUsed =
            onInventoryItemUsed
    end)

    if not ok then
        errorLog(
            "could not install"
            .. " Grindstone.OnInventoryItemUsed hook: "
            .. tostring(err)
        )

        return false
    end

    hook.target = grindstone
    hook.revision = mod._runtimeRevision
    hook.originalOnInventoryItemUsed =
        originalOnInventoryItemUsed
    hook.onInventoryItemUsed =
        onInventoryItemUsed

    -- The clean implementation does not wrap OnUsed.
    hook.originalOnUsed = nil
    hook.onUsed = nil

    log(
        "Grindstone weapon-selection hook installed"
    )

    return true
end
