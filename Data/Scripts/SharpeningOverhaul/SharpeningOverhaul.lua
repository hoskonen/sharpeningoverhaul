-- Sharpening Overhaul core.
-- KCD2 Lua 5.1.
--
-- Severely damaged weapons are rejected when their displayed condition is
-- below the minimum permitted by the player's Craftsmanship level.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

local function rawLog(message)
    System.LogAlways(
        "[SharpeningOverhaul] "
        .. tostring(message)
    )
end

-- Stop and discard research-era polling state before replacing the old
-- modular implementation. This also makes script reloads safer while
-- migrating from the development build.
if mod.Session
    and type(mod.Session.Stop) == "function" then

    pcall(
        mod.Session.Stop,
        "clean core loaded",
        false
    )
elseif type(mod.StopQualityPoller) == "function" then
    pcall(
        mod.StopQualityPoller,
        "clean core loaded",
        false
    )
end

mod.version = "0.1.0"

-- Increment whenever hook wrapper implementations change.
mod._runtimeRevision = 13

-- Temporary test mapping. The final Craftsmanship progression will replace
-- this table after the cleaned implementation has passed regression testing.
mod.Config = {
    minimumConditionBySkill = {
        [6] = 0.80,
    },

    rejectionMessage = "@ui_cannot_repair_lvl1_1",
}

-- Hook metadata survives script reloads so the installer can recover the
-- original vanilla functions instead of stacking wrappers.
mod._grindstoneHook =
    mod._grindstoneHook or {}

mod._sharpeningHook =
    mod._sharpeningHook or {}

-- Selection context exists only while Grindstone.OnInventoryItemUsed invokes
-- the nested Sharpening.Start call.
mod._pendingSelection = nil

-- Remove public references to discarded research modules. Existing console
-- commands from a hot-reloaded development session may remain registered until
-- the game is restarted, but the release entry point no longer creates them.
mod.Session = nil
mod.ItemProbe = nil
mod.Selection = nil
mod.Hooks = nil
mod.DevTools = nil
mod.Util = nil
mod.StopQualityPoller = nil
mod._qualitySession = nil

local function log(message)
    rawLog(message)
end

local function showPlayerMessage(message)
    local function show()
        if Game
            and type(Game.SendInfoText) == "function" then

            local ok = pcall(
                Game.SendInfoText,
                message,
                true,
                0,
                4.0
            )

            if ok then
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
                return
            end
        end

        log(
            "rejection message API unavailable: "
            .. tostring(message)
        )
    end

    -- Allow the native sharpening shutdown animation to begin before the HUD
    -- message appears.
    if Script
        and type(Script.SetTimer) == "function" then

        Script.SetTimer(100, show)
    else
        show()
    end
end

local function readCraftsmanshipLevel(user)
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

local function getMinimumCondition(skillLevel)
    if type(skillLevel) ~= "number" then
        return nil
    end

    return mod.Config.minimumConditionBySkill[
        math.floor(skillLevel)
    ]
end

local function readTotalQuality(userId)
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

local function showTooDamagedMessage(skillLevel)
    log(
        "weapon rejected"
        .. " reason=too_damaged"
        .. " craftsmanship="
        .. tostring(skillLevel)
    )

    showPlayerMessage(
        mod.Config.rejectionMessage
    )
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
        log(
            "could not restore legacy Sharpening.Stop wrapper: "
            .. tostring(err)
        )

        return false
    end

    log("legacy Sharpening.Stop wrapper removed")
    return true
end

local function installSharpeningHook()
    local sharpening = rawget(_G, "Sharpening")
    local hook = mod._sharpeningHook

    if type(sharpening) ~= "table" then
        log("Sharpening ScriptBind table unavailable")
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

        log(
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

        -- Sharpening.Start may be called outside the player weapon-selection
        -- route. Those calls remain entirely vanilla.
        if not context
            or context.minimumAllowed == nil then

            return result
        end

        local condition, conditionError =
            readTotalQuality(userId)

        if condition == nil then
            log(
                "condition unavailable after Sharpening.Start;"
                .. " allowing vanilla sharpening"
                .. " error="
                .. tostring(conditionError)
            )

            return result
        end

        if condition >= context.minimumAllowed then
            log(
                "weapon accepted"
                .. " condition="
                .. string.format("%.6f", condition)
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
            .. string.format("%.6f", condition)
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
            showTooDamagedMessage(
                context.skillLevel
            )
        else
            log(
                "ERROR: rejected sharpening session"
                .. " could not be stopped"
            )
        end

        return result
    end

    local ok, err = pcall(function()
        sharpening.Start = start
    end)

    if not ok then
        log(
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
        log(
            "could not restore legacy Grindstone.OnUsed wrapper: "
            .. tostring(err)
        )

        return false
    end

    log("legacy Grindstone.OnUsed wrapper removed")
    return true
end

local function installGrindstoneHook()
    local grindstone = rawget(_G, "Grindstone")
    local hook = mod._grindstoneHook

    if type(grindstone) ~= "table" then
        log("Grindstone entity script unavailable")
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

        log(
            "Grindstone.OnInventoryItemUsed unavailable"
        )

        return false
    end

    local function onInventoryItemUsed(
        self,
        itemId
    )
        local user = rawget(_G, "player")
        local skillLevel, skillError =
            readCraftsmanshipLevel(user)

        local minimumAllowed =
            getMinimumCondition(skillLevel)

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
            .. " minimum="
            .. tostring(minimumAllowed)
        )

        mod._pendingSelection = {
            itemId = itemId,
            grindstone = self,
            skillLevel = skillLevel,
            minimumAllowed = minimumAllowed,
        }

        local ok, result = pcall(
            originalOnInventoryItemUsed,
            self,
            itemId
        )

        mod._pendingSelection = nil

        if not ok then
            log(
                "ERROR: vanilla"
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
        log(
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

function mod.OnGameplayStarted()
    mod._pendingSelection = nil

    log(
        "initialized on OnGameplayStarted"
        .. " version=" .. tostring(mod.version)
    )

    local sharpeningInstalled =
        installSharpeningHook()

    local grindstoneInstalled =
        installGrindstoneHook()

    if not sharpeningInstalled
        or not grindstoneInstalled then

        log(
            "ERROR: one or more hooks failed to install"
        )
    end
end
