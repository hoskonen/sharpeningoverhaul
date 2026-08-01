-- Optional Sharpening Overhaul Mod Configuration Menu integration.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.ModMenu = mod.ModMenu or {}

local menu = mod.ModMenu
local MOD_ID = "sharpeningoverhaul"
local MOD_NAME = "Sharpening Overhaul"

local function debugLog(message)
    if type(mod.Log) == "function" then
        mod.Log("mod menu " .. tostring(message))
    end
end

local function toggleValue(value)
    local numeric = tonumber(value)

    if numeric == nil then
        return nil
    end

    return numeric ~= 0
end

local function integerValue(
    value,
    minimum,
    maximum
)
    local numeric = tonumber(value)

    if numeric == nil
        or numeric ~= numeric then

        return nil
    end

    numeric = math.floor(numeric + 0.5)

    if numeric < minimum
        or numeric > maximum then

        return nil
    end

    return numeric
end

local function controlDefault(
    defaultValue,
    currentValue
)
    if MCM
        and type(MCM.SetValue) == "function" then

        return defaultValue
    end

    -- Compatibility with older MCM builds that expose no separate current
    -- value API.
    return currentValue
end

local function setCurrentValue(
    settingId,
    value
)
    if MCM
        and type(MCM.SetValue) == "function" then

        pcall(
            MCM.SetValue,
            MOD_ID,
            settingId,
            value
        )
    end
end

function menu.BuildSettings()
    if mod.Settings
        and type(mod.Settings.Initialize)
            == "function" then

        mod.Settings.Initialize()
    end

    local values = mod.Config.values
    local defaults = mod.Config.defaults
    local enabledValue =
        values.enabled and 1 or 0

    local lowerLimitValue =
        values.lowerLimitEnabled and 1 or 0

    local upperLimitValue =
        values.upperLimitEnabled and 1 or 0

    local randomizeValue =
        values.randomizeRejectionMessages
        and 1
        or 0

    local debugValue =
        values.debug and 1 or 0

    MCM.AddMod(MOD_ID, MOD_NAME)

    MCM.AddCategory(
        MOD_ID,
        "General",
        "Enable Sharpening Overhaul and configure its player-facing feedback."
    )

    MCM.AddToggle(
        MOD_ID,
        "mod_enabled",
        "Enable",
        "Enable Sharpening Overhaul. When disabled, both condition limits are bypassed and grindstones use the unmodified vanilla behavior.",
        controlDefault(
            defaults.enabled and 1 or 0,
            enabledValue
        )
    )

    setCurrentValue("mod_enabled", enabledValue)

    MCM.AddToggle(
        MOD_ID,
        "randomize_messages",
        "Randomize Messages",
        "Choose among localized lines for damaged weapons and sharpening limits. Disable this to always use the first line in each message group.",
        controlDefault(
            defaults.randomizeRejectionMessages
                and 1
                or 0,
            randomizeValue
        )
    )

    setCurrentValue(
        "randomize_messages",
        randomizeValue
    )

    MCM.AddCategory(
        MOD_ID,
        "Lower Sharpening Limit",
        "Control how badly damaged a weapon may be before Henry lacks the skill to sharpen it. This limit is checked before the minigame starts when LuaUtils is available."
    )

    MCM.AddToggle(
        MOD_ID,
        "lower_limit_enabled",
        "Enable Lower Limit",
        "Reject weapons whose displayed condition is below Henry's Craftsmanship-based minimum. Disable this to allow damaged weapons while retaining the upper sharpening limit.",
        controlDefault(
            defaults.lowerLimitEnabled and 1 or 0,
            lowerLimitValue
        )
    )

    setCurrentValue(
        "lower_limit_enabled",
        lowerLimitValue
    )

    MCM.AddSlider(
        MOD_ID,
        "difficulty_offset",
        "Minimum Condition Offset",
        "Shift every minimum-condition requirement by percentage points. Positive values require a healthier weapon and make repair harder; negative values allow more damaged weapons. 0 uses the authored lower curve.",
        -20,
        20,
        1,
        controlDefault(
            defaults.difficultyOffsetPercent,
            values.difficultyOffsetPercent
        ),
        "%"
    )

    setCurrentValue(
        "difficulty_offset",
        values.difficultyOffsetPercent
    )

    MCM.AddSlider(
        MOD_ID,
        "craftsmanship_influence",
        "Lower Skill Influence",
        "Control how strongly Craftsmanship changes the minimum repair condition. 100% uses the authored curve. Lower values compress levels toward a 50% minimum; higher values make the difference between beginners and masters stronger.",
        50,
        150,
        5,
        controlDefault(
            defaults
                .craftsmanshipInfluencePercent,
            values.craftsmanshipInfluencePercent
        ),
        "%"
    )

    setCurrentValue(
        "craftsmanship_influence",
        values.craftsmanshipInfluencePercent
    )

    MCM.AddCategory(
        MOD_ID,
        "Upper Sharpening Limit",
        "Control the best displayed condition Henry can produce. Reaching this limit exits through the native ESC/back route and preserves the result. When the lower limit is enabled, the final maximum stays at least one percentage point above the minimum."
    )

    MCM.AddToggle(
        MOD_ID,
        "upper_limit_enabled",
        "Enable Upper Limit",
        "Stop sharpening when the weapon reaches Henry's Craftsmanship-based maximum. Weapons already at or above that maximum are rejected before the minigame starts.",
        controlDefault(
            defaults.upperLimitEnabled and 1 or 0,
            upperLimitValue
        )
    )

    setCurrentValue(
        "upper_limit_enabled",
        upperLimitValue
    )

    MCM.AddSlider(
        MOD_ID,
        "upper_condition_offset",
        "Maximum Condition Offset",
        "Shift every maximum-condition cap by percentage points. Positive values let Henry sharpen further and make the mechanic easier; negative values lower his attainable condition. 0 uses the authored upper curve.",
        -20,
        20,
        1,
        controlDefault(
            defaults.upperConditionOffsetPercent,
            values.upperConditionOffsetPercent
        ),
        "%"
    )

    setCurrentValue(
        "upper_condition_offset",
        values.upperConditionOffsetPercent
    )

    MCM.AddSlider(
        MOD_ID,
        "upper_craftsmanship_influence",
        "Upper Skill Influence",
        "Control how strongly Craftsmanship limits the best attainable condition. 100% uses the authored curve. Lower values move non-master caps toward 100%; higher values make low-skill sharpening more restrictive. Mastery at 100% is unaffected unless the offset is negative.",
        50,
        150,
        5,
        controlDefault(
            defaults
                .upperCraftsmanshipInfluencePercent,
            values.upperCraftsmanshipInfluencePercent
        ),
        "%"
    )

    setCurrentValue(
        "upper_craftsmanship_influence",
        values.upperCraftsmanshipInfluencePercent
    )

    MCM.AddCategory(
        MOD_ID,
        "Debug",
        "Additional targeted diagnostics for sharpening hooks, condition checks, settings, and UI behavior."
    )

    MCM.AddToggle(
        MOD_ID,
        "debug",
        "Enable",
        "Write detailed Sharpening Overhaul diagnostics to kcd.log. Initialization and critical errors are logged regardless of this setting.",
        controlDefault(
            defaults.debug and 1 or 0,
            debugValue
        )
    )

    setCurrentValue("debug", debugValue)
end

function menu.OnValueChanged(
    settingId,
    value
)
    local settings = mod.Settings

    if type(settings) ~= "table" then
        return
    end

    if settingId == "mod_enabled" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetEnabled(
                enabled,
                "mcm",
                true
            )
        end
    elseif settingId == "lower_limit_enabled" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetLowerLimitEnabled(
                enabled,
                "mcm",
                true
            )
        end
    elseif settingId == "upper_limit_enabled" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetUpperLimitEnabled(
                enabled,
                "mcm",
                true
            )
        end
    elseif settingId == "randomize_messages" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetRandomizeMessages(
                enabled,
                "mcm",
                true
            )
        end
    elseif settingId == "difficulty_offset" then
        local offset = integerValue(
            value,
            -20,
            20
        )

        if offset ~= nil then
            local changed =
                settings.SetDifficultyOffset(
                    offset,
                    "mcm",
                    false
                )

            if changed then
                settings.ScheduleSave(300)
            end
        end
    elseif settingId
            == "craftsmanship_influence" then

        local influence = integerValue(
            value,
            50,
            150
        )

        if influence ~= nil then
            local changed =
                settings.SetCraftsmanshipInfluence(
                    influence,
                    "mcm",
                    false
                )

            if changed then
                settings.ScheduleSave(300)
            end
        end
    elseif settingId
            == "upper_condition_offset" then

        local offset = integerValue(
            value,
            -20,
            20
        )

        if offset ~= nil then
            local changed =
                settings.SetUpperConditionOffset(
                    offset,
                    "mcm",
                    false
                )

            if changed then
                settings.ScheduleSave(300)
            end
        end
    elseif settingId
            == "upper_craftsmanship_influence" then

        local influence = integerValue(
            value,
            50,
            150
        )

        if influence ~= nil then
            local changed =
                settings.SetUpperCraftsmanshipInfluence(
                    influence,
                    "mcm",
                    false
                )

            if changed then
                settings.ScheduleSave(300)
            end
        end
    elseif settingId == "debug" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetDebug(
                enabled,
                "mcm",
                true
            )
        end
    else
        return
    end

    debugLog(
        tostring(settingId)
        .. "=" .. tostring(value)
    )
end

-- Stable closures prevent duplicate or stale callbacks after script reloads.
menu._buildListener =
    menu._buildListener
    or function()
        menu.BuildSettings()
    end

menu._valueListener =
    menu._valueListener
    or function(settingId, value)
        menu.OnValueChanged(
            settingId,
            value
        )
    end

function menu.Register()
    if not (
        MCM
        and type(
            MCM.RegisterBuildSettingsListener
        ) == "function"
        and type(
            MCM.RegisterValueChangeListener
        ) == "function"
    ) then
        if mod.Config.IsDebugEnabled()
            and not menu._unavailableLogged then

            menu._unavailableLogged = true

            debugLog(
                "MCM unavailable;"
                .. " menu integration disabled"
            )
        end

        return false
    end

    if menu._buildRegistered
        and menu._valueRegistered then

        menu._registered = true
        return true
    end

    if not menu._buildRegistered then
        local ok = pcall(
            MCM.RegisterBuildSettingsListener,
            menu._buildListener
        )

        if not ok then
            debugLog(
                "build-listener registration failed"
            )

            return false
        end

        menu._buildRegistered = true
    end

    if not menu._valueRegistered then
        local ok = pcall(
            MCM.RegisterValueChangeListener,
            MOD_ID,
            menu._valueListener
        )

        if not ok then
            debugLog(
                "value-listener registration failed"
            )

            return false
        end

        menu._valueRegistered = true
    end

    menu._registered =
        menu._buildRegistered
        and menu._valueRegistered

    menu._unavailableLogged = nil
    debugLog("listeners registered")
    return menu._registered
end

menu.Register()
