-- Sharpening Overhaul runtime settings and optional LuaDB persistence.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Settings = mod.Settings or {}

local settings = mod.Settings
local config = mod.Config
local DB_NAMESPACE = "sharpeningoverhaul"
local SETTINGS_KEY = "settings:v1"
local SETTINGS_VERSION = 2

local FIELD_RULES = {
    enabled = {
        kind = "boolean",
    },
    lowerLimitEnabled = {
        kind = "boolean",
    },
    upperLimitEnabled = {
        kind = "boolean",
    },
    difficultyOffsetPercent = {
        kind = "integer",
        minimum = -20,
        maximum = 20,
    },
    craftsmanshipInfluencePercent = {
        kind = "integer",
        minimum = 50,
        maximum = 150,
    },
    upperConditionOffsetPercent = {
        kind = "integer",
        minimum = -20,
        maximum = 20,
    },
    upperCraftsmanshipInfluencePercent = {
        kind = "integer",
        minimum = 50,
        maximum = 150,
    },
    randomizeRejectionMessages = {
        kind = "boolean",
    },
    debug = {
        kind = "boolean",
    },
}

local function debugLog(message)
    if type(mod.Log) == "function" then
        mod.Log("settings " .. tostring(message))
    end
end

local function normalizeBoolean(value)
    if type(value) == "boolean" then
        return value
    end

    if type(value) == "number" then
        if value == 1 then
            return true
        end

        if value == 0 then
            return false
        end
    end

    if type(value) == "string" then
        local lower = string.lower(value)

        if lower == "true"
            or lower == "1" then

            return true
        end

        if lower == "false"
            or lower == "0" then

            return false
        end
    end

    return nil
end

local function normalizeValue(
    value,
    rule
)
    if rule.kind == "boolean" then
        return normalizeBoolean(value)
    end

    local numeric = tonumber(value)

    if numeric == nil
        or numeric ~= numeric
        or numeric == math.huge
        or numeric == -math.huge then

        return nil
    end

    numeric = math.floor(numeric + 0.5)

    if numeric < rule.minimum
        or numeric > rule.maximum then

        return nil
    end

    return numeric
end

local function ensureDB()
    if settings._db then
        return settings._db
    end

    if not (
        KCDUtils
        and KCDUtils.DB
        and type(KCDUtils.DB.Factory)
            == "function"
    ) then
        if config.IsDebugEnabled()
            and not settings._dbUnavailableLogged then

            settings._dbUnavailableLogged = true

            debugLog(
                "KCDUtils LuaDB unavailable;"
                .. " using Lua defaults"
            )
        end

        return nil
    end

    local ok, db = pcall(
        KCDUtils.DB.Factory,
        DB_NAMESPACE
    )

    if ok and db then
        settings._db = db
        settings._dbUnavailableLogged = nil
        return db
    end

    debugLog("could not open LuaDB namespace")
    return nil
end

local function readRecord(db)
    if type(db.GetG) ~= "function" then
        return nil, "global read unavailable"
    end

    local ok, rawRecord = pcall(
        db.GetG,
        db,
        SETTINGS_KEY
    )

    if not ok then
        return nil, "read failed"
    end

    if rawRecord == nil then
        return nil, "missing"
    end

    if type(rawRecord) ~= "table" then
        return nil, "record is not a table"
    end

    local record = {
        version = tonumber(rawRecord.version) or 1,
    }

    for key, rule in pairs(FIELD_RULES) do
        record[key] = normalizeValue(
            rawRecord[key],
            rule
        )
    end

    return record, nil
end

local function buildRecord()
    local record = {
        version = SETTINGS_VERSION,
    }

    for key, rule in pairs(FIELD_RULES) do
        local value = normalizeValue(
            config.values[key],
            rule
        )

        if value == nil then
            value = config.defaults[key]
            config.values[key] = value
        end

        if rule.kind == "boolean" then
            record[key] = value and 1 or 0
        else
            record[key] = value
        end
    end

    return record
end

local function applyRecord(record)
    for key, defaultValue in pairs(
        config.defaults
    ) do
        if record[key] == nil then
            config.values[key] = defaultValue
        else
            config.values[key] = record[key]
        end
    end
end

local function recordMatchesCurrent(record)
    if not record then
        return false
    end

    for key in pairs(FIELD_RULES) do
        if record[key] ~= config.values[key] then
            return false
        end
    end

    return true
end

function settings.SaveAll()
    -- Any direct save supersedes an older delayed slider write.
    settings._saveGeneration =
        (settings._saveGeneration or 0) + 1

    local db = ensureDB()

    if not db then
        settings._dirty = true
        settings._source = "session"
        return false, "db unavailable"
    end

    if type(db.SetG) ~= "function" then
        settings._dirty = true
        settings._source = "session"
        return false, "global write unavailable"
    end

    local writeOk = pcall(
        db.SetG,
        db,
        SETTINGS_KEY,
        buildRecord()
    )

    if not writeOk then
        settings._dirty = true
        settings._source = "session"
        debugLog("save failed")
        return false, "write failed"
    end

    local saved, reason = readRecord(db)

    if not recordMatchesCurrent(saved) then
        settings._dirty = true
        settings._source = "session"
        debugLog(
            "save verification failed: "
            .. tostring(reason)
        )

        return false,
            reason or "verification failed"
    end

    settings._dirty = false
    settings._loaded = true
    settings._source = "luadb"
    debugLog("saved and verified")
    return true, nil
end

function settings.Initialize()
    if settings._loaded then
        return true, settings._source
    end

    local db = ensureDB()

    if not db then
        settings._source =
            settings._dirty
            and "session"
            or "defaults"

        return false, "db unavailable"
    end

    -- Session changes made before LuaDB became ready take precedence over an
    -- older persisted record.
    if settings._dirty then
        return settings.SaveAll()
    end

    local record, reason = readRecord(db)

    if not record then
        settings._loaded = true
        settings._source = "defaults"
        debugLog(
            "no saved settings: "
            .. tostring(reason)
        )

        return false, reason
    end

    applyRecord(record)
    settings._loaded = true
    settings._dirty = false
    settings._source = "luadb"
    debugLog("loaded persisted settings")
    return true, nil
end

function settings.GetSource()
    return settings._source or "defaults"
end

function settings.ScheduleSave(delayMs)
    settings._saveGeneration =
        (settings._saveGeneration or 0) + 1

    local generation =
        settings._saveGeneration

    local function saveLatest()
        if generation
            == settings._saveGeneration then

            settings.SaveAll()
        end
    end

    if Script
        and type(Script.SetTimer)
            == "function" then

        Script.SetTimer(
            tonumber(delayMs) or 300,
            saveLatest
        )
    else
        saveLatest()
    end
end

function settings.Set(
    key,
    value,
    source,
    persist
)
    local rule = FIELD_RULES[key]

    if not rule then
        return false, "unknown setting"
    end

    local normalized = normalizeValue(
        value,
        rule
    )

    if normalized == nil then
        return false, "invalid value"
    end

    config.values[key] = normalized
    settings._dirty = true
    settings._source = "session"

    if (
            key == "enabled"
            or key == "lowerLimitEnabled"
            or key == "upperLimitEnabled"
        ) and not normalized then

        mod._pendingSelection = nil
    end

    if (
            key == "enabled"
            or key == "upperLimitEnabled"
        ) and not normalized
        and mod.Session
        and type(mod.Session.Stop) == "function" then

        mod.Session.Stop(
            tostring(key) .. " disabled",
            false
        )
    end

    debugLog(
        tostring(key)
        .. "=" .. tostring(normalized)
        .. " source=" .. tostring(source)
    )

    if persist then
        settings.SaveAll()
    end

    return true, nil
end

function settings.SetEnabled(
    value,
    source,
    persist
)
    return settings.Set(
        "enabled",
        value,
        source,
        persist
    )
end

function settings.SetLowerLimitEnabled(
    value,
    source,
    persist
)
    return settings.Set(
        "lowerLimitEnabled",
        value,
        source,
        persist
    )
end

function settings.SetUpperLimitEnabled(
    value,
    source,
    persist
)
    return settings.Set(
        "upperLimitEnabled",
        value,
        source,
        persist
    )
end

function settings.SetDifficultyOffset(
    value,
    source,
    persist
)
    return settings.Set(
        "difficultyOffsetPercent",
        value,
        source,
        persist
    )
end

function settings.SetCraftsmanshipInfluence(
    value,
    source,
    persist
)
    return settings.Set(
        "craftsmanshipInfluencePercent",
        value,
        source,
        persist
    )
end

function settings.SetUpperConditionOffset(
    value,
    source,
    persist
)
    return settings.Set(
        "upperConditionOffsetPercent",
        value,
        source,
        persist
    )
end

function settings.SetUpperCraftsmanshipInfluence(
    value,
    source,
    persist
)
    return settings.Set(
        "upperCraftsmanshipInfluencePercent",
        value,
        source,
        persist
    )
end

function settings.SetRandomizeMessages(
    value,
    source,
    persist
)
    return settings.Set(
        "randomizeRejectionMessages",
        value,
        source,
        persist
    )
end

function settings.SetDebug(
    value,
    source,
    persist
)
    return settings.Set(
        "debug",
        value,
        source,
        persist
    )
end
