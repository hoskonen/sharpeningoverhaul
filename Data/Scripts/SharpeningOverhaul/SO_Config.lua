-- Sharpening Overhaul configuration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.version = "0.3.0"

-- Increment whenever hook wrapper implementations change.
mod._runtimeRevision = 16

mod.Config = {
    -- Authored in percentage points so a future mod-menu control can expose
    -- the same units players see in the UI.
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
    },

    -- Menu-ready global difficulty adjustment. A future slider can bind to
    -- this value without changing condition or hook code.
    minimumConditionOffsetPercent = 0,

    rejectionMessage = "@ui_cannot_repair_lvl1_1",

    -- Keep this as a direct setting so a future mod-menu toggle can bind to
    -- it without changing the selection policy.
    randomizeRejectionMessages = true,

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
            maximumSkill = 20,
            messages = {
                "@ui_cannot_repair_lvl5_1",
                "@ui_cannot_repair_lvl5_2",
                "@ui_cannot_repair_lvl5_3",
            },
        },
    },
}

local config = mod.Config

local function clamp(value, minimum, maximum)
    return math.max(
        minimum,
        math.min(maximum, value)
    )
end

function config.GetMinimumCondition(skillLevel)
    if type(skillLevel) ~= "number"
        or skillLevel ~= skillLevel then

        return nil
    end

    local evaluatedSkillLevel = clamp(
        math.floor(skillLevel),
        1,
        20
    )

    local basePercent =
        config.minimumConditionPercentBySkill[
            evaluatedSkillLevel
        ]

    if type(basePercent) ~= "number" then
        return nil
    end

    local offsetPercent =
        config.minimumConditionOffsetPercent

    if type(offsetPercent) ~= "number"
        or offsetPercent ~= offsetPercent then

        offsetPercent = 0
    end

    local effectivePercent = clamp(
        basePercent + offsetPercent,
        0,
        100
    )

    return effectivePercent / 100,
        evaluatedSkillLevel,
        basePercent / 100,
        offsetPercent / 100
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
        20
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
