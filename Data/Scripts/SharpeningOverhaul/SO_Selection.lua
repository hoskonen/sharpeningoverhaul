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

    if mod.Config.randomizeRejectionMessages
            ~= true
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
