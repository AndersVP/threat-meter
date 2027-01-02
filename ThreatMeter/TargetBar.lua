-- Original, noninteractive selected-enemy indicators and personal Threat Watch.
-- Only addon widgets are changed; native unit frames are never modified.
local addonName, addon = ...
local BAR_WIDTH, BAR_HEIGHT, BAR_OFFSET = 104, 11, 3
local REFRESH_SECONDS = 0.25
local SafeCall = addon.SafeCall

function addon.TargetBarPresentation(state, settings)
    if state.isTanking == true then return "AGGRO", "danger", 1 end
    if state.pullPercent ~= nil then
        return string.format("%.0f%%", state.pullPercent), addon.WarningLevel(state, settings),
            math.min(1, state.pullPercent / 100)
    end
    if state.status == 1 then return "HIGH", "warning", nil end
    if state.status == 0 then return "LOW", "normal", nil end
    return "NO DATA", "unavailable", nil
end

local function CanTrackTarget(api, settings)
    return (settings.targetThreatBar == true or settings.targetFrameThreat == true)
        and SafeCall(api, "UnitAffectingCombat", "player") == true
        and addon.IsEnemyNPC(api, "target")
        and SafeCall(api, "UnitIsPlayer", "target") == false
        and SafeCall(api, "UnitIsDeadOrGhost", "target") == false
end

local function RegionCall(api, region, method)
    if not region or type(region[method]) ~= "function" then return nil end
    local ok, value = pcall(region[method], region)
    if ok and not addon.IsSecret(api, value) then return value end
end

local function Accessible(api, region)
    if addon.IsSecret(api, region) then return false end
    local kind = type(region)
    if kind ~= "table" and kind ~= "userdata" then return false end
    if type(region.IsForbidden) == "function" and RegionCall(api, region, "IsForbidden") ~= false then return false end
    return true
end

function addon.GetTargetNameplate(api)
    local plate = SafeCall(api, "GetNamePlateForUnit", "target", false)
    if Accessible(api, plate) and RegionCall(api, plate, "IsVisible") == true then return plate end
end

-- Original slim bronze-edged bar, muted fill and native small type.
local colors = {
    normal = {0.24, 0.42, 0.28},
    warning = {0.63, 0.40, 0.14},
    danger = {0.60, 0.17, 0.14},
    unavailable = {0.36, 0.35, 0.33}
}
-- Both displays use the same bronze outline, recessed track and muted fill.
local function CreateBar(width, height)
    local bar = CreateFrame("Frame", nil, UIParent)
    bar:SetSize(width, height)
    bar:EnableMouse(false)
    bar:Hide()
    local border = bar:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.55, 0.43, 0.25, 1)
    local background = bar:CreateTexture(nil, "BORDER")
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.055, 0.05, 0.04, 0.94)
    local fill = bar:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    local label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetAllPoints()
    label:SetTextColor(1, 0.94, 0.8)
    label:SetShadowColor(0, 0, 0, 1)
    label:SetShadowOffset(1, -1)
    return bar, fill, label
end

local function UpdateBar(bar, fill, label, width, text, color, fraction)
    label:SetText(text)
    if fraction and fraction > 0 then
        fill:SetWidth((width - 2) * math.min(1, fraction))
        fill:SetColorTexture(color[1], color[2], color[3], 0.96)
        fill:Show()
    else
        fill:Hide()
    end
    bar:Show()
end

-- Read existing target-frame layout only. The reputation texture includes
-- extra horizontal padding; the health container is the visible bar span.
local function TargetRegions(api, native)
    local content = native.TargetFrameContent
    if not Accessible(api, content) then return nil end
    local main = content.TargetFrameContentMain
    if not Accessible(api, main) then return nil end
    local strip, health = main.ReputationColor, main.HealthBarsContainer
    if not Accessible(api, strip) then return nil end
    if not Accessible(api, health) then health = nil end
    return strip, health
end

local function RegionWidth(api, region)
    local width = RegionCall(api, region, "GetWidth")
    if addon.IsNumber(api, width) and width >= 72 and width <= 200 then return width end
end

local function RegionScale(api, region)
    local scale = RegionCall(api, region, "GetEffectiveScale")
    if addon.IsNumber(api, scale) and scale > 0 then return scale end
end

local function PlayerRegions(api, native)
    local content = native.PlayerFrameContent
    if not Accessible(api, content) then return nil end
    local main = content.PlayerFrameContentMain
    if not Accessible(api, main) then return nil end
    -- PlayerName is a named FontString in the verified Forever XML.
    local name = SafeCall(api, "GetPlayerName")
    local health = main.HealthBarsContainer
    if not Accessible(api, name) then name = nil end
    if not Accessible(api, health) then health = nil end
    return name, health
end

local function BarLayout(api, native, strip, health, inset)
    local parentScale = RegionScale(api, UIParent)
    local stripScale = RegionScale(api, strip)
    local healthScale = RegionScale(api, health)
    local healthWidth = RegionWidth(api, health)

    -- Match the real health-bar width and center, but keep the bottom
    -- just above the name strip. Convert coordinates to the health
    -- container's units so independent UI scales do not introduce drift.
    if strip and health and parentScale and stripScale and healthScale and healthWidth then
        local stripTop = RegionCall(api, strip, "GetTop")
        local healthTop = RegionCall(api, health, "GetTop")
        if addon.IsNumber(api, stripTop) and addon.IsNumber(api, healthTop) then
            local offset = stripTop * stripScale / healthScale - healthTop + 2
            if offset >= 0 and offset <= 80 then
                return health, healthWidth, offset, healthScale / parentScale, true
            end
        end
    end

    -- If layout data is withheld or the client layout differs, use a
    -- conservative centered strip anchor rather than guessing geometry.
    local anchor = strip or native
    local anchorScale = RegionScale(api, anchor)
    local width = RegionWidth(api, strip)
    if width then width = width - inset else width = BAR_WIDTH end
    local scale = parentScale and anchorScale and anchorScale / parentScale or 1
    return anchor, width, 2, scale, false
end

function addon.CreateTargetBar(api, settings, driver, getWatch)
    local frame, fill, label = CreateBar(BAR_WIDTH, BAR_HEIGHT)
    local targetBar, unitFill, unitLabel = CreateBar(BAR_WIDTH, 12)
    local playerBar, playerFill, playerLabel = CreateBar(BAR_WIDTH, 12)
    local targetWidth = BAR_WIDTH
    local anchoredTarget, targetAnchor, targetOffset, targetScale, exactLayout
    local function PrepareTargetFrame()
        if SafeCall(api, "InCombatLockdown") ~= false then return end
        local native = SafeCall(api, "GetTargetFrame")
        if not Accessible(api, native) then return end
        local strip, health = TargetRegions(api, native)
        local anchor, width, offset, scale, exact = BarLayout(api, native, strip, health, 8)
        -- Temporarily unavailable geometry must not undo an already
        -- measured alignment on the same accessible health container.
        if not exact and exactLayout and native == anchoredTarget then
            local _, health = TargetRegions(api, native)
            if health == targetAnchor then return end
        end
        if native == anchoredTarget and anchor == targetAnchor and width == targetWidth
            and offset == targetOffset and scale == targetScale and exact == exactLayout then return end
        local ok = pcall(function()
            targetBar:ClearAllPoints()
            targetBar:SetScale(scale)
            targetBar:SetSize(width, 12)
            targetBar:SetPoint("BOTTOM", anchor, "TOP", 0, offset)
            local strata = RegionCall(api, native, "GetFrameStrata")
            if addon.Readable(api, strata, "string") then targetBar:SetFrameStrata(strata) end
            local level = RegionCall(api, native, "GetFrameLevel")
            if addon.IsNumber(api, level) then targetBar:SetFrameLevel(level + 5) end
        end)
        if ok then
            anchoredTarget, targetAnchor, targetWidth = native, anchor, width
            targetOffset, targetScale, exactLayout = offset, scale, exact
        else
            anchoredTarget, targetAnchor, exactLayout = nil, nil, nil
            targetBar:Hide()
        end
    end

    local playerNative, playerAnchor, playerWidth, playerOffset, playerScale, playerExact
    local function PreparePlayerFrame()
        if not settings.playerFrameThreat or SafeCall(api, "InCombatLockdown") ~= false then return end
        local native = SafeCall(api, "GetPlayerFrame")
        if not Accessible(api, native) then return end
        local name, health = PlayerRegions(api, native)
        local anchor, width, offset, scale, exact = BarLayout(api, native, name, health, 0)
        if not exact and playerExact and native == playerNative and health == playerAnchor then return end
        if native == playerNative and anchor == playerAnchor and width == playerWidth
            and offset == playerOffset and scale == playerScale and exact == playerExact then return end
        local ok = pcall(function()
            playerBar:ClearAllPoints()
            playerBar:SetScale(scale)
            playerBar:SetSize(width, 12)
            playerBar:SetPoint("BOTTOM", anchor, "TOP", 0, offset)
            local strata = RegionCall(api, native, "GetFrameStrata")
            if addon.Readable(api, strata, "string") then playerBar:SetFrameStrata(strata) end
            local level = RegionCall(api, native, "GetFrameLevel")
            if addon.IsNumber(api, level) then playerBar:SetFrameLevel(level + 5) end
        end)
        if ok then
            playerNative, playerAnchor, playerWidth = native, anchor, width
            playerOffset, playerScale, playerExact = offset, scale, exact
        else
            playerNative, playerAnchor, playerExact = nil, nil, nil
            playerBar:Hide()
        end
    end

    local function CanTrackPlayer()
        return settings.playerFrameThreat == true and type(getWatch) == "function"
            and SafeCall(api, "UnitAffectingCombat", "player") == true
            and playerNative ~= nil and playerAnchor ~= nil
    end

    local function RefreshPlayer()
        if not CanTrackPlayer() or SafeCall(api, "GetPlayerFrame") ~= playerNative
            or RegionCall(api, playerNative, "IsVisible") ~= true then
            playerBar:Hide()
            return
        end
        local ok, snapshot = pcall(getWatch)
        local summary = ok and snapshot and snapshot.personal or {display = "—", level = "unavailable"}
        local text = "Threat " .. summary.display
        -- Asterisk means the number is the highest readable one, not a
        -- promise that every enemy is covered. State-only alerts are words.
        if summary.barFraction and summary.display ~= "AGGRO" and summary.partial then text = text .. "*" end
        if summary.level == "danger" then playerLabel:SetTextColor(1, 0.65, 0.60)
        elseif summary.level == "warning" then playerLabel:SetTextColor(1, 0.78, 0.40)
        elseif summary.level == "unavailable" then playerLabel:SetTextColor(0.75, 0.75, 0.75)
        else playerLabel:SetTextColor(1, 0.94, 0.8) end
        UpdateBar(playerBar, playerFill, playerLabel, playerWidth, text,
            colors[summary.level] or colors.unavailable, summary.barFraction)
    end

    local controller = {}
    local attachedPlate, attachedToken, failedPlate
    local elapsed = 0
    local ticking = false

    local function HidePlate()
        frame:Hide()
        if attachedPlate then
            frame:ClearAllPoints()
            pcall(frame.SetParent, frame, UIParent)
        end
        attachedPlate, attachedToken = nil, nil
    end

    local function Stop()
        HidePlate()
        targetBar:Hide()
        playerBar:Hide()
        if ticking then driver:SetScript("OnUpdate", nil) end
        ticking, elapsed, failedPlate = false, 0, nil
    end

    local function AttachPlate(plate)
        if not plate then failedPlate = nil; HidePlate(); return false end
        if plate == failedPlate then HidePlate(); return false end
        if plate ~= attachedPlate then
            HidePlate()
            local ok = pcall(function()
                frame:SetParent(plate)
                frame:ClearAllPoints()
                frame:SetPoint("BOTTOM", plate, "TOP", 0, BAR_OFFSET)
                local strata = RegionCall(api, plate, "GetFrameStrata")
                if addon.Readable(api, strata, "string") then frame:SetFrameStrata(strata) end
                local level = RegionCall(api, plate, "GetFrameLevel")
                if addon.IsNumber(api, level) then frame:SetFrameLevel(level + 5) end
            end)
            if not ok then
                frame:Hide()
                frame:ClearAllPoints()
                pcall(frame.SetParent, frame, UIParent)
                failedPlate = plate
                return false
            end
            attachedPlate = plate
        end
        local token = RegionCall(api, plate, "GetUnit")
        attachedToken = addon.IsNameplateToken(api, token) and token or nil
        return true
    end

    local function Refresh()
        if not CanTrackTarget(api, settings) and not CanTrackPlayer() then Stop(); return end
        RefreshPlayer()
        if not CanTrackTarget(api, settings) then HidePlate(); targetBar:Hide(); return end
        local plate = settings.targetThreatBar and addon.GetTargetNameplate(api) or nil
        local plateVisible = AttachPlate(plate)
        local unitVisible = settings.targetFrameThreat and anchoredTarget and targetAnchor
            and RegionCall(api, anchoredTarget, "IsVisible") == true
            and SafeCall(api, "GetTargetFrame") == anchoredTarget
        if not unitVisible then targetBar:Hide() end
        if not plateVisible and not unitVisible then return end

        local state = addon.ReadThreatState(api, "player", "target")
        local text, level, fraction = addon.TargetBarPresentation(state, settings)
        local color = colors[level] or colors.unavailable
        if plateVisible then
            UpdateBar(frame, fill, label, BAR_WIDTH, text, color, fraction)
        end
        if unitVisible then
            -- Show the actual readable percentage even if holding aggro.
            -- If the API only confirms aggro/state, don't invent 100%.
            local unitText = state.pullPercent ~= nil and string.format("%.0f%%", state.pullPercent)
                or (text == "NO DATA" and "—" or text)
            local unitFraction = state.pullPercent ~= nil and math.min(1, state.pullPercent / 100) or fraction
            UpdateBar(targetBar, unitFill, unitLabel, targetWidth, unitText, color, unitFraction)
        end
    end

    local function Tick(_, delta)
        elapsed = elapsed + delta
        if elapsed >= REFRESH_SECONDS then
            elapsed = 0
            Refresh()
        end
    end

    function controller:Sync(refreshNow)
        PrepareTargetFrame()
        PreparePlayerFrame()
        if not CanTrackTarget(api, settings) and not CanTrackPlayer() then Stop(); return end
        if not ticking then
            ticking, elapsed = true, 0
            driver:SetScript("OnUpdate", Tick)
        end
        if refreshNow then
            failedPlate = nil
            HidePlate()
            targetBar:Hide()
            Refresh()
        end
    end

    function controller:NameplateChanged(event, token)
        if event == "NAME_PLATE_UNIT_REMOVED" and attachedPlate then
            if not attachedToken or not addon.IsNameplateToken(api, token) or token == attachedToken then HidePlate() end
        end
        self:Sync(false)
    end

    function controller:Reset()
        Stop()
    end

    PrepareTargetFrame()
    PreparePlayerFrame()
    return controller
end
