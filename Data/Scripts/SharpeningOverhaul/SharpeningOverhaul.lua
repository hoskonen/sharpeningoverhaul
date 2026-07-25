-- Sharpening Overhaul main module and lifecycle coordinator.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

-- Stop an active poller before replacing module implementations.
--
-- The first branch handles modular script reloads. The fallback handles
-- migration from the previous monolithic implementation.
if mod.Session
    and type(mod.Session.Stop) == "function" then

    pcall(
        mod.Session.Stop,
        "script reload",
        false
    )
elseif type(mod.StopQualityPoller) == "function" then
    pcall(
        mod.StopQualityPoller,
        "script reload",
        false
    )
end

mod.version = "0.1.0"

-- Increment this whenever hook wrapper implementations change.
--
-- Revision 9 distinguishes the modular hooks from the previous
-- monolithic revision 8 wrappers.
mod._runtimeRevision = 9

-- These tables must survive script reloads so the hook installer can
-- recover the original vanilla functions rather than stacking wrappers.
mod._grindstoneHook =
    mod._grindstoneHook or {}

mod._sharpeningHook =
    mod._sharpeningHook or {}

mod._qualitySession =
    mod._qualitySession or {
        active = false,
    }

-- Never carry incomplete selection context across a script reload.
mod._pendingSelection = nil

local function log(message)
    if mod.Util
        and type(mod.Util.Log) == "function" then

        mod.Util.Log(message)
        return
    end

    System.LogAlways(
        "[SharpeningOverhaul] "
        .. tostring(message)
    )
end

function mod.OnGameplayStarted()
    if mod.Session
        and type(mod.Session.Stop) == "function" then

        mod.Session.Stop(
            "gameplay restarted",
            false
        )
    else
        log(
            "ERROR: Session.Stop unavailable"
        )
    end

    log("initialized on OnGameplayStarted")

    if not mod.Hooks
        or type(mod.Hooks.InstallAll) ~= "function" then

        log(
            "ERROR: Hooks.InstallAll unavailable"
        )

        return
    end

    local installed =
        mod.Hooks.InstallAll()

    if not installed then
        log(
            "ERROR: one or more hooks failed to install"
        )
    end
end