-- Sharpening Overhaul engine hooks.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Hooks = {}

local hooks = mod.Hooks
local condition = mod.Condition
local session = mod.Session
local selection = mod.Selection
local log = mod.Log
local errorLog = mod.LogError

local function formatProbeNumber(value)
    if type(value) == "number" then
        return string.format("%.6f", value)
    end

    return tostring(value)
end

local function formatProbeDelta(left, right)
    if type(left) ~= "number"
        or type(right) ~= "number" then

        return "nil"
    end

    return string.format("%.6f", left - right)
end

local function probeLuaUtilsItem(
    phase,
    itemId,
    totalQuality
)
    local capabilities =
        condition.GetLuaUtilsCapabilities()

    if not capabilities.readAvailable then
        return nil,
            "LuaUtils read API unavailable"
    end

    local snapshot, probeError =
        condition.ReadLuaUtilsSnapshot(itemId)

    if not snapshot then
        mod.Log(
            "LuaUtils item probe failed"
            .. " phase=" .. tostring(phase)
            .. " itemId=" .. tostring(itemId)
            .. " error=" .. tostring(probeError)
        )

        return nil, probeError
    end

    local item = snapshot.item

    mod.Log(
        "LuaUtils item snapshot"
        .. " phase=" .. tostring(phase)
        .. " itemId=" .. tostring(itemId)
        .. " className=" .. tostring(item.className)
        .. " type=" .. tostring(item.type)
        .. " rawHealth="
        .. formatProbeNumber(item.health)
        .. " exCondition="
        .. formatProbeNumber(item.condition)
        .. " directCondition="
        .. formatProbeNumber(snapshot.condition)
        .. " totalQuality="
        .. formatProbeNumber(totalQuality)
        .. " exVsDirectDelta="
        .. formatProbeDelta(
            item.condition,
            snapshot.condition
        )
        .. " directVsTotalDelta="
        .. formatProbeDelta(
            snapshot.condition,
            totalQuality
        )
        .. " exQuality="
        .. tostring(item.quality)
        .. " directQuality="
        .. tostring(snapshot.quality)
        .. " exMaxQuality="
        .. tostring(item.maxQuality)
        .. " directMaxQuality="
        .. tostring(snapshot.maxQuality)
        .. " equipped="
        .. tostring(item.isEquipped)
    )

    return snapshot, nil
end

local function isEnabled()
    return mod.Config
        and type(mod.Config.IsEnabled)
            == "function"
        and mod.Config.IsEnabled()
end

local function startUpperLimitSession(
    context,
    scriptUserId,
    grindstoneId,
    itemId,
    initialCondition
)
    if context.maximumAllowed == nil then
        return
    end

    local started, startError = session.Start({
        rawUserId = context.rawUserId,
        scriptUserId = scriptUserId,
        grindstoneId = grindstoneId,
        grindstone = context.grindstone,
        itemId = itemId,
        initialCondition = initialCondition,
        skillLevel = context.skillLevel,
        upperLimit = context.maximumAllowed,
    })

    if not started then
        log(
            "upper limit session not started: "
            .. tostring(startError)
        )
    end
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
            or context.selectedCondition == nil then

            return result
        end

        startUpperLimitSession(
            context,
            userId,
            grindstoneId,
            itemId,
            context.selectedCondition
        )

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
        local rawUserId

        if user
            and type(user.GetRawId) == "function" then

            local rawIdOk, value = pcall(
                user.GetRawId,
                user
            )

            if rawIdOk
                and type(value) == "number" then

                rawUserId = value
            end
        end

        local skillLevel, skillError =
            condition.ReadCraftsmanshipLevel(user)

        local minimumAllowed,
            evaluatedSkillLevel,
            baseMinimum,
            minimumOffset,
            craftsmanshipInfluence,
            shapedMinimum =
            condition.GetMinimumCondition(skillLevel)

        local maximumAllowed,
            maximumEvaluatedSkill,
            baseMaximum,
            maximumOffset,
            maximumCraftsmanshipInfluence,
            shapedMaximum,
            maximumAdjustedForMinimum =
            condition.GetMaximumCondition(
                skillLevel,
                minimumAllowed
            )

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
            .. " baseMaximum="
            .. tostring(baseMaximum)
            .. " maximumOffset="
            .. tostring(maximumOffset)
            .. " maximumCraftsmanshipInfluence="
            .. tostring(
                maximumCraftsmanshipInfluence
            )
            .. " shapedMaximum="
            .. tostring(shapedMaximum)
            .. " maximum="
            .. tostring(maximumAllowed)
            .. " maximumAdjustedForMinimum="
            .. tostring(
                maximumAdjustedForMinimum
            )
        )

        local luaUtilsSnapshot,
            luaUtilsError =
            probeLuaUtilsItem(
                "selected",
                itemId,
                nil
            )

        local selectedCondition =
            luaUtilsSnapshot
            and luaUtilsSnapshot.condition

        local upperComparisonEpsilon =
            tonumber(
                mod.Config.upperLimit
                and mod.Config.upperLimit.comparisonEpsilon
            ) or 0

        if luaUtilsSnapshot
            and minimumAllowed ~= nil then

            if selectedCondition
                < minimumAllowed then

                mod._pendingSelection = nil

                log(
                    "lower condition pre-start rejection"
                    .. " condition="
                    .. string.format(
                        "%.6f",
                        selectedCondition
                    )
                    .. " minimum="
                    .. string.format(
                        "%.6f",
                        minimumAllowed
                    )
                    .. " craftsmanship="
                    .. tostring(skillLevel)
                    .. " itemId="
                    .. tostring(itemId)
                )

                local closeRequested =
                    selection.RejectTooDamagedAtSelection(
                        skillLevel
                    )

                if not closeRequested then
                    errorLog(
                        "could not close rejected"
                        .. " weapon selection;"
                        .. " sharpening start blocked"
                    )

                    selection.ShowTooDamagedMessage(
                        skillLevel
                    )
                end

                return nil
            elseif maximumAllowed ~= nil
                and selectedCondition
                    >= maximumAllowed
                        - upperComparisonEpsilon then

                mod._pendingSelection = nil

                log(
                    "upper condition pre-start rejection"
                    .. " condition="
                    .. string.format(
                        "%.6f",
                        selectedCondition
                    )
                    .. " maximum="
                    .. string.format(
                        "%.6f",
                        maximumAllowed
                    )
                    .. " craftsmanship="
                    .. tostring(skillLevel)
                    .. " itemId="
                    .. tostring(itemId)
                )

                local closeRequested =
                    selection.RejectAtUpperLimit(
                        skillLevel,
                        selectedCondition,
                        maximumAllowed
                    )

                if closeRequested then
                    return nil
                end

                log(
                    "upper pre-start close failed;"
                    .. " using native start/exit recovery"
                )
            else
                log(
                    "weapon prevalidated before sharpening"
                    .. " condition="
                    .. string.format(
                        "%.6f",
                        selectedCondition
                    )
                    .. " minimum="
                    .. string.format(
                        "%.6f",
                        minimumAllowed
                    )
                    .. " maximum="
                    .. tostring(maximumAllowed)
                )
            end
        elseif not luaUtilsSnapshot then
            errorLog(
                "LuaUtils selected-item read failed;"
                .. " allowing vanilla sharpening"
                .. " error="
                .. tostring(luaUtilsError)
            )
        end

        if luaUtilsSnapshot then
            mod._pendingSelection = {
                itemId = itemId,
                rawUserId = rawUserId,
                selectedCondition = selectedCondition,
                grindstone = self,
                skillLevel = skillLevel,
                evaluatedSkillLevel =
                    evaluatedSkillLevel,
                maximumEvaluatedSkill =
                    maximumEvaluatedSkill,
                baseMinimum = baseMinimum,
                minimumOffset = minimumOffset,
                craftsmanshipInfluence =
                    craftsmanshipInfluence,
                shapedMinimum = shapedMinimum,
                minimumAllowed = minimumAllowed,
                baseMaximum = baseMaximum,
                maximumOffset = maximumOffset,
                maximumCraftsmanshipInfluence =
                    maximumCraftsmanshipInfluence,
                shapedMaximum = shapedMaximum,
                maximumAdjustedForMinimum =
                    maximumAdjustedForMinimum,
                maximumAllowed = maximumAllowed,
            }
        else
            mod._pendingSelection = nil
        end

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
