-- Sharpening Overhaul configuration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.version = "0.1.0"

-- Increment whenever hook wrapper implementations change.
mod._runtimeRevision = 14

-- Temporary test mapping. The final Craftsmanship progression will replace
-- this table after the cleaned implementation has passed regression testing.
mod.Config = {
    minimumConditionBySkill = {
        [6] = 0.80,
    },

    rejectionMessage = "@ui_cannot_repair_lvl1_1",
}
