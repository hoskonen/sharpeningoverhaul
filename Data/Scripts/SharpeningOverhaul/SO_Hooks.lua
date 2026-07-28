-- Sharpening Overhaul engine hooks.
-- KCD2 Lua 5.1.
--
-- This module wraps the vanilla Sharpening ScriptBind and Grindstone
-- entity callbacks. It should be loaded after Util, Selection, and Session.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Hooks = mod.Hooks or {}

mod._grindstoneHook =
    mod._grindstoneHook or {}

mod._sharpeningHook =
    mod._sharpeningHook or {}

local hooks = mod.Hooks
local util = mod.Util
local selection = mod.Selection
local session = mod.Session

local log = util.Log
local idOf = util.IdOf

local function probeTotalQuality(
    stage,
    userId,
    itemId
)
    if not session
        or type(session.ReadTotalQuality)
            ~= "function" then

        log(
            "lower-limit probe"
            .. " stage=" .. tostring(stage)
            .. " unavailable"
        )

        return nil
    end

    local quality, err =
        session.ReadTotalQuality(userId)

    log(
        "lower-limit probe"
        .. " stage=" .. tostring(stage)
        .. " itemId=" .. tostring(itemId)
        .. " totalQuality="
        .. (
            type(quality) == "number"
            and string.format("%.6f", quality)
            or "nil"
        )
        .. (
            err
            and " error=" .. tostring(err)
            or ""
        )
    )

    return quality
end

function hooks.InstallSharpening()
    local sharpening = rawget(_G, "Sharpening")
    local hook = mod._sharpeningHook

    if type(sharpening) ~= "table" then
        log(
            "Sharpening hooks unavailable:"
            .. " ScriptBind table is not loaded"
        )

        return false
    end

    -- Migration cleanup for runtime revision 10.
    --
    -- That research revision wrapped DoStepOnGrindstone. Native sharpening
    -- did not dispatch through the Lua table entry, so restore the original
    -- binding before installing the current Start and Stop wrappers.
    if hook.target == sharpening
        and hook.doStepOnGrindstone ~= nil
        and sharpening.DoStepOnGrindstone
            == hook.doStepOnGrindstone
        and type(hook.originalDoStepOnGrindstone)
            == "function" then

        local restored, restoreError =
            pcall(function()
                sharpening.DoStepOnGrindstone =
                    hook.originalDoStepOnGrindstone
            end)

        if not restored then
            log(
                "Sharpening hook migration failed:"
                .. " could not restore"
                .. " DoStepOnGrindstone: "
                .. tostring(restoreError)
            )

            return false
        end

        log(
            "previous DoStepOnGrindstone"
            .. " observer removed"
        )
    end

    if hook.target == sharpening
        and hook.revision == mod._runtimeRevision
        and sharpening.Start == hook.start
        and sharpening.Stop == hook.stop then

        return true
    end

    local originalStart =
        sharpening.Start

    local originalStop =
        sharpening.Stop

    -- When scripts are reloaded, recover the original vanilla functions
    -- instead of wrapping a previous Sharpening Overhaul wrapper.
    if hook.target == sharpening
        and sharpening.Start == hook.start then

        originalStart =
            hook.originalStart
    end

    if hook.target == sharpening
        and sharpening.Stop == hook.stop then

        originalStop =
            hook.originalStop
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
        log(
            "Sharpening.Start called"
            .. " playerId=" .. tostring(userId)
            .. " grindstoneId="
            .. tostring(grindstoneId)
            .. " itemId=" .. tostring(itemId)
        )

        -- OnInventoryItemUsed sets this immediately before the vanilla
        -- callback invokes Sharpening.Start.
        local context =
            mod._pendingSelection or {}

        probeTotalQuality(
            "Sharpening.Start.before",
            userId,
            itemId
        )

        local result =
            originalStart(
                userId,
                grindstoneId,
                itemId
            )

        local liveCondition =
            probeTotalQuality(
                "Sharpening.Start.after",
                userId,
                itemId
            )

        if liveCondition ~= nil
            and context.minimumAllowed ~= nil
            and liveCondition < context.minimumAllowed then

            log(
                "lower health limit rejection requested"
                .. " liveCondition="
                .. string.format(
                    "%.6f",
                    liveCondition
                )
                .. " minimum="
                .. string.format(
                    "%.6f",
                    context.minimumAllowed
                )
                .. " userId="
                .. tostring(userId)
                .. " itemId="
                .. tostring(itemId)
            )

            -- Call the captured native binding directly. Calling
            -- Sharpening.Stop here would enter our wrapper.
            local stopOk, stopResult =
                pcall(
                    originalStop,
                    userId
                )

            log(
                "lower health limit native stop"
                .. " success="
                .. tostring(stopOk)
                .. " result="
                .. tostring(stopResult)
                .. " grindstoneUser="
                .. tostring(
                    context.grindstone
                    and context.grindstone.nUserId
                )
            )

            -- Do not create a polling session for a rejected weapon.
            return result
        end

        session.Start({
            user =
                context.user
                or rawget(_G, "player"),

            userId = userId,
            grindstoneId = grindstoneId,
            itemId = itemId,
            grindstone = context.grindstone,
            item = context.item,

            minimumAllowed =
                context.minimumAllowed,

            maximumAllowed =
                context.maximumAllowed,
        })

        return result
    end

    local function stop(...)
        local state =
            mod._qualitySession

        if state and state.active then
            session.SampleQuality(
                "before Sharpening.Stop"
            )

            session.SampleItemHealth(
                "before Sharpening.Stop"
            )

            log("Sharpening.Stop called")
        end

        local result =
            originalStop(...)

        session.Stop(
            "Sharpening.Stop returned",
            true
        )

        return result
    end

    local ok, err = pcall(function()
        sharpening.Start = start
        sharpening.Stop = stop
    end)

    if not ok then
        log(
            "Sharpening hooks unavailable: "
            .. tostring(err)
        )

        return false
    end

    hook.target = sharpening
    hook.revision = mod._runtimeRevision

    hook.originalStart =
        originalStart

    hook.originalStop =
        originalStop

    hook.start = start
    hook.stop = stop

    -- Clear metadata left by the discarded revision 10 observer.
    hook.originalDoStepOnGrindstone = nil
    hook.doStepOnGrindstone = nil
    hook.doStepCallCount = nil

    log(
        "Sharpening Start, Stop,"
        .. " and GetTotalQuality hooks installed"
    )

    return true
end

function hooks.InstallGrindstone()
    local grindstone = rawget(_G, "Grindstone")
    local hook = mod._grindstoneHook

    if type(grindstone) ~= "table" then
        log(
            "Grindstone hooks unavailable:"
            .. " entity script is not loaded"
        )

        return false
    end

    if hook.target == grindstone
        and hook.revision == mod._runtimeRevision
        and grindstone.OnUsed == hook.onUsed
        and grindstone.OnInventoryItemUsed
            == hook.onInventoryItemUsed then

        return true
    end

    local originalOnUsed =
        grindstone.OnUsed

    local originalOnInventoryItemUsed =
        grindstone.OnInventoryItemUsed

    -- Recover vanilla callbacks when replacing wrappers from an older
    -- Sharpening Overhaul runtime revision.
    if hook.target == grindstone
        and grindstone.OnUsed == hook.onUsed then

        originalOnUsed = hook.originalOnUsed
    end

    if hook.target == grindstone
        and grindstone.OnInventoryItemUsed
            == hook.onInventoryItemUsed then

        originalOnInventoryItemUsed =
            hook.originalOnInventoryItemUsed
    end

    if type(originalOnUsed) ~= "function"
        or type(originalOnInventoryItemUsed)
            ~= "function" then

        log(
            "Grindstone hooks unavailable:"
            .. " expected callbacks are missing"
        )

        return false
    end

    local function onUsed(self, user)
        local result =
            originalOnUsed(self, user)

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
            .. " playerId="
            .. tostring(self and self.user_id)
            .. " grindstoneId=" .. idOf(self)
            .. " itemId=" .. tostring(itemId)
        )

        probeTotalQuality(
            "OnInventoryItemUsed.before",
            self and self.user_id,
            itemId
        )

        local user = rawget(_G, "player")

        local evaluation =
            selection.EvaluateItem(
                user,
                itemId
            )

        log(
            "selection evaluation"
            .. " allowed="
            .. tostring(evaluation.allowed)
            .. " craftsmanship="
            .. tostring(evaluation.skillLevel)
            .. " health="
            .. tostring(evaluation.health)
            .. " maxHealth="
            .. tostring(evaluation.maximum)
            .. " normalized="
            .. tostring(evaluation.normalized)
            .. " minimum="
            .. tostring(evaluation.minimum)
            .. " maximum="
            .. tostring(evaluation.maximumAllowed)
            .. (
                evaluation.error
                and " error="
                    .. tostring(evaluation.error)
                or ""
            )
        )

        if not evaluation.allowed then
            selection.CloseWithMessage(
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
            minimumAllowed =
                evaluation.minimum,
            maximumAllowed =
                evaluation.maximumAllowed,
        }

        local result =
            originalOnInventoryItemUsed(
                self,
                itemId
            )

        probeTotalQuality(
            "OnInventoryItemUsed.after",
            self and self.user_id,
            itemId
        )

        mod._pendingSelection = nil

        return result
    end

    hook.target = grindstone
    hook.revision = mod._runtimeRevision
    hook.originalOnUsed = originalOnUsed
    hook.originalOnInventoryItemUsed =
        originalOnInventoryItemUsed
    hook.onUsed = onUsed
    hook.onInventoryItemUsed =
        onInventoryItemUsed

    grindstone.OnUsed = onUsed
    grindstone.OnInventoryItemUsed =
        onInventoryItemUsed

    log(
        "Grindstone OnUsed"
        .. " and OnInventoryItemUsed hooks installed"
    )

    return true
end

function hooks.InstallAll()
    local sharpeningInstalled =
        hooks.InstallSharpening()

    local grindstoneInstalled =
        hooks.InstallGrindstone()

    return sharpeningInstalled
        and grindstoneInstalled
end