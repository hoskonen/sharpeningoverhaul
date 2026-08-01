-- Sharpening Overhaul selection policy.
-- KCD2 Lua 5.1.

SharpeningOverhaul = SharpeningOverhaul or {}

local mod = SharpeningOverhaul

mod.Selection = {}

local selection = mod.Selection

local lastMessageByBand = {}

local function chooseMessage(
    group,
    fallbackMessage
)
    local messages = group
        and group.messages

    if type(messages) ~= "table"
        or #messages == 0 then

        return fallbackMessage, 1
    end

    if not mod.Config.ShouldRandomizeMessages()
        or #messages == 1 then

        return messages[1], 1
    end

    local previousMessage =
        lastMessageByBand[group.name]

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

    lastMessageByBand[group.name] =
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
        chooseMessage(
            band,
            mod.Config.rejectionMessage
        )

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


function selection.ShowUpperLimitMessage(
    skillLevel,
    selectedCondition,
    maximumAllowed
)
    local isPerfect =
        type(selectedCondition) == "number"
        and selectedCondition >= 0.9995

    local message
    local messageVariant = 1

    if isPerfect then
        message =
            mod.Config.perfectConditionMessage
    else
        message, messageVariant =
            chooseMessage(
                mod.Config.upperAtLimitMessageGroup,
                "@ui_cannot_improve_1"
            )
    end

    mod.Log(
        "weapon rejected"
        .. " reason="
        .. (
            isPerfect
            and "already_perfect"
            or "upper_skill_limit"
        )
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " condition="
        .. tostring(selectedCondition)
        .. " maximum="
        .. tostring(maximumAllowed)
        .. " messageVariant="
        .. tostring(messageVariant)
        .. " message="
        .. tostring(message)
    )

    mod.UI.ShowPlayerMessage(message)
end


function selection.RejectAtUpperLimit(
    skillLevel,
    selectedCondition,
    maximumAllowed
)
    local closeRequested,
        closeRoute,
        closeError =
        selection.CloseItemSelection()

    mod.Log(
        "pre-start selection rejected"
        .. " reason=upper_limit"
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " condition="
        .. tostring(selectedCondition)
        .. " maximum="
        .. tostring(maximumAllowed)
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
        selection.ShowUpperLimitMessage(
            skillLevel,
            selectedCondition,
            maximumAllowed
        )
    end

    return closeRequested, closeRoute, closeError
end


function selection.ShowUpperLimitReachedMessage(
    skillLevel,
    finalCondition,
    maximumAllowed,
    overshoot
)
    local message, messageVariant =
        chooseMessage(
            mod.Config.upperReachedMessageGroup,
            "@ui_sharpening_limit_1"
        )

    mod.Log(
        "upper sharpening limit message"
        .. " craftsmanship="
        .. tostring(skillLevel)
        .. " finalCondition="
        .. tostring(finalCondition)
        .. " maximum="
        .. tostring(maximumAllowed)
        .. " overshoot="
        .. tostring(overshoot)
        .. " messageVariant="
        .. tostring(messageVariant)
        .. " message="
        .. tostring(message)
    )

    mod.UI.ShowPlayerMessage(message)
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
