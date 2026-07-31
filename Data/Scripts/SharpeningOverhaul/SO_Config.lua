-- Sharpening Overhaul configuration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.version = "0.4.0"

-- Increment whenever hook wrapper implementations change.
mod._runtimeRevision = 20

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
