-- Sharpening Overhaul selection policy.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Selection = {}

function mod.Selection.ShowTooDamagedMessage(
    skillLevel
)
    mod.Log(
        "weapon rejected"
        .. " reason=too_damaged"
        .. " craftsmanship="
        .. tostring(skillLevel)
    )

    mod.UI.ShowPlayerMessage(
        mod.Config.rejectionMessage
    )
end
