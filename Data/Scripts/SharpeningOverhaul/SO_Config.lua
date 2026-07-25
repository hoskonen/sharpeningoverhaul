-- Sharpening Overhaul configuration and temporary research values.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Config = mod.Config or {}

local config = mod.Config

config.pollIntervalMs = 250
config.maxPollTicks = 480 -- Two-minute safety limit.

-- The ItemManager health probe does not currently return the weapon
-- condition shown by the inventory UI. Keep selection-time condition
-- enforcement disabled until a reliable value is found.
config.enableSelectionHealthGate = false

-- Temporary research mapping.
--
-- These values are not the final progression design. Craftsmanship level 6
-- is currently used to test a permitted sharpening range of 25% to 80%.
config.skillLimits = {
    [6] = {
        minimum = 0.25,
        maximum = 0.80,
    },
}