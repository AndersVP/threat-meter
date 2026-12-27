-- Two original, noninteractive displays for the actual selected hostile NPC.
-- A single readable threat snapshot drives both; native unit frames are never changed.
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

local function CanTrack(api, settings)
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
local labelColors = {
    normal = {0.87, 0.78, 0.53},
    warning = {1, 0.72, 0.26},
    danger = {1, 0.43, 0.36},
    unavailable = {0.68, 0.65, 0.60}
}

function addon.CreateTargetBar(api, settings, driver)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(BAR_WIDTH, BAR_HEIGHT)
    frame:EnableMouse(false)
    frame:Hide()
    local border = frame:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.55, 0.43, 0.25, 0.95)
    local background = frame:CreateTexture(nil, "BORDER")
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.055, 0.05, 0.04, 0.86)
    local fill = frame:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetAllPoints()
    label:SetTextColor(1, 0.94, 0.8)
    label:SetShadowColor(0, 0, 0, 1)
    label:SetShadowOffset(1, -1)

    -- Text only above the primary target unit frame. It has no border, fill,
    -- click target or interaction with the native target/target-of-target controls.
    -- Anchor the addon-owned region outside combat, then only update our text.
    local targetText = CreateFrame("Frame", nil, UIParent)
    targetText:SetSize(102, 14)
    targetText:EnableMouse(false)
    targetText:Hide()
    local unitLabel = targetText:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    unitLabel:SetAllPoints()
    unitLabel:SetShadowColor(0, 0, 0, 1)
    unitLabel:SetShadowOffset(1, -1)
    local anchoredTarget, targetAnchor
    local function PrepareTargetFrame()
        if SafeCall(api, "InCombatLockdown") == true then return end
        local native = SafeCall(api, "GetTargetFrame")
        if not Accessible(api, native) then return end
        if native == anchoredTarget then return end
        local anchor = native
        local ok = pcall(function()
            targetText:ClearAllPoints()
            targetText:SetPoint("BOTTOM", anchor, "TOP", 0, 3)
            local strata = RegionCall(api, native, "GetFrameStrata")
            if addon.Readable(api, strata, "string") then targetText:SetFrameStrata(strata) end
            local level = RegionCall(api, native, "GetFrameLevel")
            if addon.IsNumber(api, level) then targetText:SetFrameLevel(level + 5) end
        end)
        if ok then anchoredTarget, targetAnchor = native, anchor end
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
        targetText:Hide()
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
        if not CanTrack(api, settings) then Stop(); return end
        local plate = settings.targetThreatBar and addon.GetTargetNameplate(api) or nil
        local plateVisible = AttachPlate(plate)
        local unitVisible = settings.targetFrameThreat and anchoredTarget and targetAnchor
            and RegionCall(api, anchoredTarget, "IsVisible") == true
            and SafeCall(api, "GetTargetFrame") == anchoredTarget
        if not unitVisible then targetText:Hide() end
        if not plateVisible and not unitVisible then return end

        local state = addon.ReadThreatState(api, "player", "target")
        local text, level, fraction = addon.TargetBarPresentation(state, settings)
        local color = colors[level] or colors.unavailable
        local textColor = labelColors[level] or labelColors.unavailable
        if plateVisible then
            label:SetText(text)
            if fraction and fraction > 0 then
                fill:SetWidth((BAR_WIDTH - 2) * math.min(1, fraction))
                fill:SetColorTexture(color[1], color[2], color[3], 0.90)
                fill:Show()
            else
                fill:Hide()
            end
            frame:Show()
        end
        if unitVisible then
            unitLabel:SetText("Threat: " .. text)
            unitLabel:SetTextColor(textColor[1], textColor[2], textColor[3])
            targetText:Show()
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
        if not CanTrack(api, settings) then Stop(); return end
        if not ticking then
            ticking, elapsed = true, 0
            driver:SetScript("OnUpdate", Tick)
        end
        if refreshNow then
            failedPlate = nil
            HidePlate()
            targetText:Hide()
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
    return controller
end
