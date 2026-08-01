-- Sharpening Overhaul active sharpening-session management.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Session = {}
mod._upperLimitSession =
    mod._upperLimitSession or { active = false }

local sessionApi = mod.Session
local condition = mod.Condition
local minigameApi = mod.Minigame
local selection = mod.Selection

local function upperLimitConfig()
    return mod.Config
        and mod.Config.upperLimit
end

local function formatNumber(value)
    if type(value) == "number" then
        return string.format("%.6f", value)
    end

    return tostring(value)
end

local function logCommittedCondition(state, phase)
    local snapshot, snapshotError =
        condition.ReadLuaUtilsSnapshot(
            state.itemId
        )

    if snapshot then
        mod.LogAlways(
            "native exit item snapshot"
            .. " phase=" .. tostring(phase)
            .. " itemId=" .. tostring(state.itemId)
            .. " condition="
            .. formatNumber(snapshot.condition)
            .. " quality="
            .. tostring(snapshot.quality)
            .. " maxQuality="
            .. tostring(snapshot.maxQuality)
        )

        return snapshot.condition
    else
        mod.LogAlways(
            "native exit item snapshot unavailable"
            .. " phase=" .. tostring(phase)
            .. " itemId=" .. tostring(state.itemId)
            .. " error=" .. tostring(snapshotError)
        )
    end

    return nil
end

function sessionApi.Stop(reason, sampleCommitted)
    local state = mod._upperLimitSession

    if not state or not state.active then
        return false
    end

    state.active = false

    if state.timerId
        and Script
        and type(Script.KillTimer) == "function" then

        pcall(
            Script.KillTimer,
            state.timerId
        )
    end

    state.timerId = nil

    local finalCondition
    local overshoot

    if sampleCommitted then
        finalCondition = logCommittedCondition(
            state,
            "after_exit"
        )

        if type(finalCondition) == "number"
            and type(state.upperLimit) == "number" then

            overshoot =
                finalCondition - state.upperLimit
        end
    end

    mod.LogAlways(
        "upper limit poller stopped"
        .. " reason=" .. tostring(reason)
        .. " ticks=" .. tostring(state.ticks)
        .. " exitRequested="
        .. tostring(state.exitRequested)
        .. " lastTotalQuality="
        .. formatNumber(state.lastCondition)
        .. " upperLimit="
        .. formatNumber(state.upperLimit)
        .. " finalCondition="
        .. formatNumber(finalCondition)
        .. " overshoot="
        .. formatNumber(overshoot)
    )

    if sampleCommitted
        and state.exitRequested then

        selection.ShowUpperLimitReachedMessage(
            state.skillLevel,
            finalCondition,
            state.upperLimit,
            overshoot
        )
    end

    return true
end

function sessionApi.Start(context)
    sessionApi.Stop(
        "replaced by new sharpening session",
        false
    )

    local config = upperLimitConfig()
    local capabilities =
        minigameApi.GetCapabilities()

    if not config
        or not mod.Config.IsUpperLimitEnabled()
        or not capabilities.available then

        return false,
            "native upper limit unavailable"
    end

    if type(context) ~= "table"
        or type(context.rawUserId) ~= "number"
        or context.itemId == nil
        or type(context.upperLimit) ~= "number" then

        return false,
            "native upper limit context incomplete"
    end

    local initialCondition =
        tonumber(context.initialCondition)

    local upperLimit = math.max(
        0,
        math.min(1, context.upperLimit)
    )

    local state = {
        active = true,
        timerId = nil,
        ticks = 0,
        rawUserId = context.rawUserId,
        scriptUserId = context.scriptUserId,
        grindstoneId = context.grindstoneId,
        grindstone = context.grindstone,
        itemId = context.itemId,
        skillLevel = context.skillLevel,
        initialCondition = initialCondition,
        upperLimit = upperLimit,
        exitRequested = false,
        lastCondition = nil,
        lastConditionError = nil,
        sawOccupied = false,
        lastOccupancy = nil,
    }

    mod._upperLimitSession = state

    mod.LogAlways(
        "upper limit poller started"
        .. " rawUserId="
        .. tostring(state.rawUserId)
        .. " scriptUserId="
        .. tostring(state.scriptUserId)
        .. " grindstoneId="
        .. tostring(state.grindstoneId)
        .. " itemId=" .. tostring(state.itemId)
        .. " initialCondition="
        .. formatNumber(state.initialCondition)
        .. " upperLimit="
        .. formatNumber(state.upperLimit)
    )

    local function tick()
        if mod._upperLimitSession ~= state
            or not state.active then

            return
        end

        state.timerId = nil
        state.ticks = state.ticks + 1

        if not mod.Config.IsEnabled()
            or not mod.Config.IsUpperLimitEnabled() then

            sessionApi.Stop(
                not mod.Config.IsEnabled()
                    and "mod disabled"
                    or "upper limit disabled",
                false
            )

            return
        end

        local liveCondition, readError =
            condition.ReadTotalQuality(
                state.scriptUserId
            )

        if liveCondition ~= nil then
            state.lastConditionError = nil
            state.lastCondition = liveCondition

            if liveCondition >= state.upperLimit
                    - (
                        tonumber(
                            config.comparisonEpsilon
                        ) or 0
                    )
                and not state.exitRequested then

                -- Latch before entering native code so this session can never
                -- dispatch the exit request more than once.
                state.exitRequested = true

                local requested, requestError =
                    minigameApi.RequestExit(
                        state.rawUserId
                    )

                mod.LogAlways(
                    "native minigame exit requested"
                    .. " success="
                    .. tostring(requested)
                    .. " rawUserId="
                    .. tostring(state.rawUserId)
                    .. " totalQuality="
                    .. formatNumber(liveCondition)
                    .. " upperLimit="
                    .. formatNumber(state.upperLimit)
                    .. " error="
                    .. tostring(requestError)
                )

                if not requested then
                    sessionApi.Stop(
                        "native exit request failed",
                        false
                    )

                    return
                end
            end
        elseif readError
                ~= "GetTotalQuality returned nil"
            and state.lastConditionError
                ~= readError then

            state.lastConditionError = readError

            mod.Log(
                "native exit quality read failed: "
                .. tostring(readError)
            )
        end

        local occupancy = state.grindstone
            and state.grindstone.nUserId

        if occupancy ~= state.lastOccupancy then
            state.lastOccupancy = occupancy

            mod.Log(
                "native exit grindstone nUserId="
                .. tostring(occupancy)
            )
        end

        if occupancy ~= nil
            and occupancy ~= 0 then

            state.sawOccupied = true
        elseif state.sawOccupied then
            sessionApi.Stop(
                state.exitRequested
                    and "native exit completed"
                    or "grindstone released manually",
                state.exitRequested
            )

            return
        end

        if state.ticks >= (
            tonumber(config.maxPollTicks)
            or 2400
        ) then
            sessionApi.Stop(
                "safety timeout",
                false
            )

            return
        end

        state.timerId = Script.SetTimer(
            tonumber(config.pollIntervalMs)
                or 50,
            tick
        )
    end

    if Script
        and type(Script.SetTimer) == "function" then

        state.timerId = Script.SetTimer(
            tonumber(config.pollIntervalMs)
                or 50,
            tick
        )

        return true, nil
    end

    sessionApi.Stop(
        "Script.SetTimer unavailable",
        false
    )

    return false,
        "Script.SetTimer unavailable"
end
