-- Sharpening Overhaul active sharpening-session management.
-- KCD2 Lua 5.1.
--
-- Sharpening.GetTotalQuality is used as the live weapon-condition signal.
-- ItemManager health access remains diagnostic because its raw `health`
-- field does not match the condition displayed by the inventory UI.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Session = mod.Session or {}
mod._qualitySession =
    mod._qualitySession or { active = false }

local sessionApi = mod.Session
local config = mod.Config
local probe = mod.ItemProbe
local log = mod.Util.Log

local function readTotalQuality(state)
    local sharpening = rawget(_G, "Sharpening")

    if type(sharpening) ~= "table"
        or type(sharpening.GetTotalQuality) ~= "function" then

        return nil, "Sharpening.GetTotalQuality unavailable"
    end

    local ok, quality =
        pcall(sharpening.GetTotalQuality)

    -- ScriptBind documentation is inconsistent about whether a user
    -- argument is required. Prefer the documented zero-argument call,
    -- then probe the user ID form only if that call fails.
    if (not ok or type(quality) ~= "number")
        and state
        and state.userId ~= nil then

        ok, quality = pcall(
            sharpening.GetTotalQuality,
            state.userId
        )
    end

    if not ok then
        return nil, tostring(quality)
    end

    if type(quality) ~= "number"
        or quality ~= quality then

        return nil,
            "GetTotalQuality returned " .. type(quality)
    end

    return quality, nil
end

function sessionApi.ReadTotalQuality(userId)
    return readTotalQuality({
        userId = userId,
    })
end

function sessionApi.SampleQuality(label)
    local state = mod._qualitySession

    if not state or not state.active then
        return nil
    end

    local quality, err =
        readTotalQuality(state)

    if quality == nil then
        if state.lastQualityError ~= err then
            state.lastQualityError = err

            log(
                "quality read failed: "
                .. tostring(err)
            )
        end

        return nil
    end

    state.lastQualityError = nil

    if state.lastQuality == nil
        or math.abs(
            quality - state.lastQuality
        ) >= 0.000001 then

        state.lastQuality = quality

        log(
            "totalQuality="
            .. string.format("%.6f", quality)
            .. " sample="
            .. tostring(label or "poll")
            .. " itemId="
            .. tostring(state.itemId)
        )
    end

    return quality
end

function sessionApi.SampleItemHealth(label)
    local state = mod._qualitySession

    if not state or not state.active then
        return nil
    end

    local health, maximum, err =
        probe.ReadItemHealth(state)

    if health == nil then
        if state.lastItemHealthError ~= err then
            state.lastItemHealthError = err

            log(
                "item health read failed: "
                .. tostring(err)
            )
        end

        return nil
    end

    state.lastItemHealthError = nil

    local changed =
        state.lastItemHealth == nil
        or math.abs(
            health - state.lastItemHealth
        ) >= 0.000001
        or state.lastItemMaxHealth == nil
        or math.abs(
            maximum - state.lastItemMaxHealth
        ) >= 0.000001

    state.lastItemHealth = health
    state.lastItemMaxHealth = maximum

    if changed then
        local normalized =
            probe.NormalizeHealth(health, maximum)

        state.lastItemHealthNormalized = normalized

        log(
            "itemHealth="
            .. string.format("%.6f", health)
            .. " itemMaxHealth="
            .. string.format("%.6f", maximum)
            .. " normalized="
            .. (
                normalized
                and string.format(
                    "%.6f",
                    normalized
                )
                or "nil"
            )
            .. " sample="
            .. tostring(label or "poll")
            .. " itemId="
            .. tostring(state.itemId)
        )
    end

    return health, maximum
end

function sessionApi.Stop(reason, sampleFinal)
    local state = mod._qualitySession

    if not state or not state.active then
        return
    end

    if sampleFinal then
        sessionApi.SampleQuality("final")

        -- ItemManager returns a plain snapshot table. Resolve it again
        -- after sharpening closes so any changed diagnostic values can
        -- be observed.
        state.item = nil

        sessionApi.SampleItemHealth("final")
    end

    state.active = false

    if state.timerId
        and Script
        and Script.KillTimer then

        pcall(
            Script.KillTimer,
            state.timerId
        )
    end

    state.timerId = nil

    log(
        "quality poller stopped"
        .. " reason="
        .. tostring(reason or "unknown")
        .. " ticks="
        .. tostring(state.ticks or 0)
        .. " lastTotalQuality="
        .. tostring(state.lastQuality)
        .. " lastItemHealth="
        .. tostring(state.lastItemHealth)
        .. " lastItemMaxHealth="
        .. tostring(state.lastItemMaxHealth)
        .. " lastItemNormalized="
        .. tostring(
            state.lastItemHealthNormalized
        )
    )
end

function sessionApi.Start(context)
    sessionApi.Stop(
        "replaced by new sharpening session",
        true
    )

    local skillLevel, skillError =
        probe.ReadCraftsmanshipLevel(
            context and context.user
        )

    local state = {
        active = true,
        timerId = nil,
        ticks = 0,

        itemId =
            context and context.itemId,

        userId =
            context and context.userId,

        grindstoneId =
            context and context.grindstoneId,

        grindstone =
            context and context.grindstone,

        craftsmanship = skillLevel,

        minimumAllowed =
            context and context.minimumAllowed,

        maximumAllowed =
            context and context.maximumAllowed,

        -- Ensures the upper-limit message is emitted only once per session.
        upperLimitObserved = false,

        lastQuality = nil,
        lastQualityError = nil,

        item =
            context and context.item,

        lastItemHealth = nil,
        lastItemMaxHealth = nil,
        lastItemHealthNormalized = nil,
        lastItemHealthError = nil,

        lastOccupancy = nil,
        sawOccupied = false,
    }

    mod._qualitySession = state

    log(
        "quality poller started"
        .. " playerId="
        .. tostring(state.userId)
        .. " grindstoneId="
        .. tostring(state.grindstoneId)
        .. " itemId="
        .. tostring(state.itemId)
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " minimumAllowed="
        .. tostring(state.minimumAllowed)
        .. " maximumAllowed="
        .. tostring(state.maximumAllowed)
        .. (
            skillError
            and " skillError=" .. skillError
            or ""
        )
    )

    local function tick()
        if mod._qualitySession ~= state
            or not state.active then

            return
        end

        state.timerId = nil
        state.ticks = state.ticks + 1

        -- Native minigame shutdown can make GetTotalQuality unavailable before
        -- this timer observes the exit. Check grindstone occupancy first so we
        -- do not probe a sharpening state that has already ended.
        local occupancy = tostring(
            state.grindstone
            and state.grindstone.nUserId
        )

        if occupancy ~= state.lastOccupancy then
            state.lastOccupancy = occupancy

            log(
                "grindstone nUserId="
                .. occupancy
            )
        end

        if occupancy ~= "nil"
            and occupancy ~= "0" then

            state.sawOccupied = true
        elseif state.sawOccupied then
            -- Refresh the ItemManager snapshot after native sharpening shutdown.
            -- The live GetTotalQuality value is no longer available at this point,
            -- so retain the last valid polled value instead of requesting a final
            -- quality sample.
            state.item = nil
            sessionApi.SampleItemHealth("final")

            sessionApi.Stop(
                "grindstone released",
                false
            )

            return
        end

        -- Despite the API name, GetTotalQuality reports the live weapon
        -- condition used by the sharpening minigame.
        local liveHealth =
            sessionApi.SampleQuality("poll")

        if liveHealth ~= nil
            and state.maximumAllowed ~= nil
            and liveHealth >= state.maximumAllowed
            and not state.upperLimitObserved then

            log(
                "upper health limit reached"
                .. " liveHealth="
                .. string.format(
                    "%.6f",
                    liveHealth
                )
                .. " limit="
                .. string.format(
                    "%.6f",
                    state.maximumAllowed
                )
                .. " itemId="
                .. tostring(state.itemId)
            )

            state.upperLimitObserved = true

            log(
                "upper health limit observed;"
                .. " enforcement not implemented"
                .. " liveHealth="
                .. string.format(
                    "%.6f",
                    liveHealth
                )
                .. " limit="
                .. string.format(
                    "%.6f",
                    state.maximumAllowed
                )
            )
        end

        if state.ticks >= config.maxPollTicks then
            sessionApi.Stop(
                "safety timeout",
                true
            )

            return
        end

        state.timerId = Script.SetTimer(
            config.pollIntervalMs,
            tick
        )
    end

    if Script
        and type(Script.SetTimer) == "function" then

        state.timerId = Script.SetTimer(
            config.pollIntervalMs,
            tick
        )
    else
        sessionApi.Stop(
            "Script.SetTimer unavailable",
            false
        )
    end
end