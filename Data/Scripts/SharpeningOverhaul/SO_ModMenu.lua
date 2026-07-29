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
        "enabled",
        "Enable",
        "Enable the Craftsmanship-based sharpening condition gate. When disabled, grindstones use the unmodified vanilla behavior.",
        controlDefault(
            defaults.enabled and 1 or 0,
            enabledValue
        )
    )

    setCurrentValue("enabled", enabledValue)

    MCM.AddToggle(
        MOD_ID,
        "randomize_messages",
        "Randomize Failure Messages",
        "Choose among three localized failure lines for Henry's current Craftsmanship range. Disable this to always use the first line.",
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
        "Repair Difficulty",
        "Adjust the minimum visible weapon condition Henry can sharpen. The two controls combine, and the final requirement is limited to 0-100%. They never write internal item health."
    )

    MCM.AddSlider(
        MOD_ID,
        "difficulty_offset",
        "Overall Difficulty",
        "Shift every minimum-condition requirement by percentage points. 0 uses the authored difficulty. Positive values require a healthier weapon and make sharpening harder; negative values allow more damaged weapons and make it easier.",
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
        "Craftsmanship Influence",
        "Control how strongly Craftsmanship changes the repair limit. 100% uses the authored curve. Lower values compress all levels toward a 50% condition requirement; higher values make beginners less capable and masters more capable.",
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

    if settingId == "enabled" then
        local enabled = toggleValue(value)

        if enabled ~= nil then
            settings.SetEnabled(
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
