-- Sharpening Overhaul configuration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.version = "0.4.0"

-- Increment whenever hook wrapper implementations change.
mod._runtimeRevision = 22

mod.Config = {
    defaults = {
        enabled = true,
        difficultyOffsetPercent = 0,
        craftsmanshipInfluencePercent = 100,
        randomizeRejectionMessages = true,
        debug = false,
    },

    -- Authored in percentage points so ModMenu exposes the same units players
    -- see in the inventory UI.
    minimumConditionPercentBySkill = {
        [1] = 75,
        [2] = 73,
        [3] = 71,
        [4] = 69,
        [5] = 67,
        [6] = 65,
        [7] = 62,
        [8] = 59,
        [9] = 56,
        [10] = 53,
        [11] = 50,
        [12] = 47,
        [13] = 44,
        [14] = 41,
        [15] = 38,
        [16] = 34,
        [17] = 30,
        [18] = 26,
        [19] = 23,
        [20] = 20,
        [21] = 17,
        [22] = 14,
        [23] = 11,
        [24] = 8,
        [25] = 5,
        [26] = 5,
        [27] = 5,
        [28] = 5,
        [29] = 5,
        [30] = 5,
    },

    maximumConditionPercentBySkill = {
        [1] = 76,
        [2] = 76,
        [3] = 77,
        [4] = 77,
        [5] = 78,
        [6] = 78,
        [7] = 79,
        [8] = 79,
        [9] = 80,
        [10] = 80,
        [11] = 81,
        [12] = 82,
        [13] = 83,
        [14] = 84,
        [15] = 85,
        [16] = 86,
        [17] = 87,
        [18] = 88,
        [19] = 89,
        [20] = 90,
        [21] = 92,
        [22] = 94,
        [23] = 96,
        [24] = 98,
        [25] = 100,
        [26] = 100,
        [27] = 100,
        [28] = 100,
        [29] = 100,
        [30] = 100,
    },

    upperLimit = {
        comparisonEpsilon = 0.0005,
        pollIntervalMs = 50,
        maxPollTicks = 2400, -- Two-minute safety limit.
    },

    upperAtLimitMessageGroup = {
        name = "upper_at_limit",
        messages = {
            "@ui_cannot_improve_1",
            "@ui_cannot_improve_2",
            "@ui_cannot_improve_3",
        },
    },

    upperReachedMessageGroup = {
        name = "upper_reached",
        messages = {
            "@ui_sharpening_limit_1",
            "@ui_sharpening_limit_2",
            "@ui_sharpening_limit_3",
        },
    },

    perfectConditionMessage =
        "@ui_blade_already_perfect",

    rejectionMessage = "@ui_cannot_repair_lvl1_1",

    rejectionMessageBands = {
        {
            name = "beginner",
            minimumSkill = 1,
            maximumSkill = 4,
            messages = {
                "@ui_cannot_repair_lvl1_1",
                "@ui_cannot_repair_lvl1_2",
                "@ui_cannot_repair_lvl1_3",
            },
        },
        {
            name = "novice",
            minimumSkill = 5,
            maximumSkill = 9,
            messages = {
                "@ui_cannot_repair_lvl2_1",
                "@ui_cannot_repair_lvl2_2",
                "@ui_cannot_repair_lvl2_3",
            },
        },
        {
            name = "apprentice",
            minimumSkill = 10,
            maximumSkill = 14,
            messages = {
                "@ui_cannot_repair_lvl3_1",
                "@ui_cannot_repair_lvl3_2",
                "@ui_cannot_repair_lvl3_3",
            },
        },
        {
            name = "journeyman",
            minimumSkill = 15,
            maximumSkill = 19,
            messages = {
                "@ui_cannot_repair_lvl4_1",
                "@ui_cannot_repair_lvl4_2",
                "@ui_cannot_repair_lvl4_3",
            },
        },
        {
            name = "master",
            minimumSkill = 20,
            maximumSkill = 30,
            messages = {
                "@ui_cannot_repair_lvl5_1",
                "@ui_cannot_repair_lvl5_2",
                "@ui_cannot_repair_lvl5_3",
            },
        },
    },
}

local config = mod.Config

local function copyTable(source)
    local result = {}

    for key, value in pairs(source) do
        result[key] = value
    end

    return result
end

local function clamp(value, minimum, maximum)
    return math.max(
        minimum,
        math.min(maximum, value)
    )
end

local values = mod._settingsValues

if type(values) ~= "table" then
    values = copyTable(config.defaults)
    mod._settingsValues = values
else
    for key, value in pairs(config.defaults) do
        if values[key] == nil then
            values[key] = value
        end
    end
end

config.values = values

function config.IsEnabled()
    return values.enabled == true
end

function config.IsDebugEnabled()
    return values.debug == true
end

function config.ShouldRandomizeMessages()
    return values.randomizeRejectionMessages
        == true
end

function config.GetMinimumCondition(skillLevel)
    if type(skillLevel) ~= "number"
        or skillLevel ~= skillLevel then

        return nil
    end

    local evaluatedSkillLevel = clamp(
        math.floor(skillLevel),
        1,
        30
    )

    local basePercent =
        config.minimumConditionPercentBySkill[
            evaluatedSkillLevel
        ]

    if type(basePercent) ~= "number" then
        return nil
    end

    local offsetPercent =
        tonumber(values.difficultyOffsetPercent)

    if offsetPercent == nil
        or offsetPercent ~= offsetPercent then

        offsetPercent = 0
    end

    offsetPercent = clamp(
        offsetPercent,
        -20,
        20
    )

    local influencePercent = tonumber(
        values.craftsmanshipInfluencePercent
    )

    if influencePercent == nil
        or influencePercent
            ~= influencePercent then

        influencePercent = 100
    end

    influencePercent = clamp(
        influencePercent,
        50,
        150
    )

    -- Fifty percent is the neutral pivot. Scaling the authored curve around
    -- it changes how strongly Craftsmanship matters without changing overall
    -- difficulty at the pivot.
    local shapedPercent =
        50
        + (basePercent - 50)
        * (influencePercent / 100)

    local effectivePercent = clamp(
        shapedPercent + offsetPercent,
        0,
        100
    )

    return effectivePercent / 100,
        evaluatedSkillLevel,
        basePercent / 100,
        offsetPercent / 100,
        influencePercent / 100,
        shapedPercent / 100
end

function config.GetMaximumCondition(
    skillLevel,
    minimumCondition
)
    if type(skillLevel) ~= "number"
        or skillLevel ~= skillLevel then

        return nil
    end

    local evaluatedSkillLevel = clamp(
        math.floor(skillLevel),
        1,
        30
    )

    local basePercent =
        config.maximumConditionPercentBySkill[
            evaluatedSkillLevel
        ]

    if type(basePercent) ~= "number" then
        return nil
    end

    local maximumCondition =
        clamp(basePercent / 100, 0, 1)

    local adjustedForMinimum = false

    if type(minimumCondition) == "number"
        and minimumCondition == minimumCondition then

        local requiredMaximum = math.min(
            1,
            minimumCondition + 0.01
        )

        if maximumCondition < requiredMaximum then
            maximumCondition = requiredMaximum
            adjustedForMinimum = true
        end
    end

    return maximumCondition,
        evaluatedSkillLevel,
        basePercent / 100,
        adjustedForMinimum
end

function config.GetRejectionMessageBand(
    skillLevel
)
    if type(skillLevel) ~= "number"
        or skillLevel ~= skillLevel then

        return nil
    end

    local evaluatedSkillLevel = clamp(
        math.floor(skillLevel),
        1,
        30
    )

    for _, band in ipairs(
        config.rejectionMessageBands
    ) do
        if evaluatedSkillLevel
                >= band.minimumSkill
            and evaluatedSkillLevel
                <= band.maximumSkill then

            return band, evaluatedSkillLevel
        end
    end

    return nil, evaluatedSkillLevel
end
