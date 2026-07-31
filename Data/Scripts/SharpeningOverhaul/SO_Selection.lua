-- Sharpening Overhaul selection policy.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Selection = {}

local selection = mod.Selection

local lastMessageByBand = {}

local function chooseMessage(band)
    local messages = band
        and band.messages

    if type(messages) ~= "table"
        or #messages == 0 then

        return mod.Config.rejectionMessage, 1
    end

    if not mod.Config.ShouldRandomizeMessages()
        or #messages == 1 then

        return messages[1], 1
    end

    local previousMessage =
        lastMessageByBand[band.name]

    local candidates = {}

    for index, message in ipairs(messages) do
        if message ~= previousMessage then
            candidates[#candidates + 1] = {
                index = index,
                message = message,
            }
        end
    end

    if #candidates == 0 then
        return messages[1], 1
    end

    local candidateIndex = 1
    local ok, randomIndex = pcall(
        math.random,
        #candidates
    )

    if ok
        and type(randomIndex) == "number"
        and candidates[randomIndex] then

        candidateIndex = randomIndex
    end

    local selected = candidates[
        candidateIndex
    ]

    lastMessageByBand[band.name] =
        selected.message

    return selected.message, selected.index
end

function selection.CloseItemSelection()
    local uiAction = rawget(_G, "UIAction")

    if uiAction == nil
        or type(uiAction.CallFunction)
            ~= "function" then

        return false, nil,
            "UIAction.CallFunction unavailable"
    end

    local ok, result = pcall(
        uiAction.CallFunction,
        "ItemSelection",
        -1,
        "Close",
        true
    )

    if not ok then
        return false, nil, tostring(result)
    end

    return true,
        "UIAction.ItemSelection.Close",
        nil
end

function selection.ShowTooDamagedMessage(
    skillLevel
)
    local band, evaluatedSkillLevel =
        mod.Config.GetRejectionMessageBand(
            skillLevel
        )

    local message, messageVariant =
        chooseMessage(band)

    mod.Log(
        "weapon rejected"
        .. " reason=too_damaged"
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " evaluatedCraftsmanship="
        .. tostring(evaluatedSkillLevel)
        .. " messageBand="
        .. tostring(band and band.name)
        .. " messageVariant="
        .. tostring(messageVariant)
        .. " message="
        .. tostring(message)
    )

    mod.UI.ShowPlayerMessage(
        message
    )
end

function selection.RejectTooDamagedAtSelection(
    skillLevel
)
    local closeRequested,
        closeRoute,
        closeError =
        selection.CloseItemSelection()

    mod.Log(
        "pre-start selection rejected"
        .. " reason=too_damaged"
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " closeRequested="
        .. tostring(closeRequested)
        .. " closeRoute="
        .. tostring(closeRoute)
        .. (
            closeError
            and " closeError="
                .. tostring(closeError)
            or ""
        )
    )

    if closeRequested then
        selection.ShowTooDamagedMessage(skillLevel)
    end

    return closeRequested, closeRoute, closeError
end
