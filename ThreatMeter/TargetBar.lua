-- Only one original, noninteractive personal-threat indicator. No native
-- nameplate property is changed, and no inaccessible unit is tracked.
local addonName, addon = ...
local BAR_WIDTH, BAR_HEIGHT, BAR_OFFSET = 116, 16, 12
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
    return settings.targetThreatBar == true
        and SafeCall(api, "UnitAffectingCombat", "player") == true
        and addon.IsEnemyNPC(api, "target")
        and SafeCall(api, "UnitIsPlayer", "target") == false
        and SafeCall(api, "UnitIsDeadOrGhost", "target") == false
        and type(api.GetNamePlateForUnit) == "function"
end

local function PlateCall(api, plate, method)
    if not plate or type(plate[method]) ~= "function" then return nil end
    local ok, value = pcall(plate[method], plate)
    if ok and not addon.IsSecret(api, value) then return value end
end

function addon.GetTargetNameplate(api)
    -- Only the actual selected target and non-forbidden plate. No scan,
    -- target-of-target inference, or private UnitFrame inspection.
    local plate = SafeCall(api, "GetNamePlateForUnit", "target", false)
    local kind = type(plate)
    if kind ~= "table" and kind ~= "userdata" then return nil end
    if type(plate.IsForbidden) == "function" and PlateCall(api, plate, "IsForbidden") ~= false then return nil end
    if PlateCall(api, plate, "IsVisible") ~= true then return nil end
    return plate
end

local colors = {
    normal = {0.26, 0.54, 0.36},
    warning = {0.80, 0.48, 0.13},
    danger = {0.75, 0.19, 0.15},
    unavailable = {0.42, 0.42, 0.42}
}

function addon.CreateTargetBar(api, settings, driver)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(BAR_WIDTH, BAR_HEIGHT)
    frame:EnableMouse(false)
    frame:Hide()
    local border = frame:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(0.57, 0.45, 0.24, 0.95)
    local background = frame:CreateTexture(nil, "BORDER")
    background:SetPoint("TOPLEFT", 1, -1)
    background:SetPoint("BOTTOMRIGHT", -1, 1)
    background:SetColorTexture(0.06, 0.055, 0.048, 0.88)
    local fill = frame:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMLEFT", 1, 1)
    fill:SetWidth(1)
    local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetAllPoints()
    label:SetTextColor(1, 1, 1)
    label:SetShadowColor(0, 0, 0, 1)
    label:SetShadowOffset(1, -1)

    local controller = {}
    local attachedPlate, attachedToken, failedPlate
    local elapsed = 0
    local ticking = false

    local function Hide()
        frame:Hide()
        if attachedPlate then
            -- Detach immediately on invalidation so a recycled slot
            -- cannot make a stale bar reappear on a different creature.
            frame:ClearAllPoints()
            pcall(frame.SetParent, frame, UIParent)
        end
        attachedPlate, attachedToken = nil, nil
    end

    local function Stop()
        Hide()
        if ticking then driver:SetScript("OnUpdate", nil) end
        ticking, elapsed, failedPlate = false, 0, nil
    end

    local function Refresh()
        if not CanTrack(api, settings) then Stop() return end
        local plate = addon.GetTargetNameplate(api)
        if not plate then
            failedPlate = nil
            Hide()
            return
        end
        if plate == failedPlate then Hide() return end
        if plate ~= attachedPlate then
            Hide()
            local ok = pcall(function()
                frame:SetParent(plate)
                frame:ClearAllPoints()
                frame:SetPoint("BOTTOM", plate, "TOP", 0, BAR_OFFSET)
                local strata = PlateCall(api, plate, "GetFrameStrata")
                if addon.Readable(api, strata, "string") then frame:SetFrameStrata(strata) end
                local level = PlateCall(api, plate, "GetFrameLevel")
                if addon.IsNumber(api, level) then frame:SetFrameLevel(level + 5) end
            end)
            if not ok then
                -- An unsupported attachment must not float at the old location.
                frame:Hide()
                frame:ClearAllPoints()
                pcall(frame.SetParent, frame, UIParent)
                failedPlate = plate
                return
            end
            attachedPlate = plate
        end
        local token = PlateCall(api, plate, "GetUnit")
        attachedToken = addon.IsNameplateToken(api, token) and token or nil
        -- Query only after a visible plate has been safely admitted.
        local state = addon.ReadThreatState(api, "player", "target")
        local text, level, fraction = addon.TargetBarPresentation(state, settings)
        local color = colors[level] or colors.unavailable
        label:SetText(text)
        if fraction and fraction > 0 then
            fill:SetWidth((BAR_WIDTH - 2) * math.min(1, fraction))
            fill:SetColorTexture(color[1], color[2], color[3], 0.95)
            fill:Show()
        else
            fill:Hide()
        end
        border:SetColorTexture(color[1], color[2], color[3], 0.95)
        frame:Show()
    end

    local function Tick(_, delta)
        elapsed = elapsed + delta
        if elapsed >= REFRESH_SECONDS then
            elapsed = 0
            Refresh()
        end
    end

    function controller:Sync(refreshNow)
        if not CanTrack(api, settings) then Stop() return end
        if not ticking then
            ticking, elapsed = true, 0
            driver:SetScript("OnUpdate", Tick)
        end
        if refreshNow then
            -- Selection or settings changes can invalidate the display.
            failedPlate = nil
            Hide()
            Refresh()
        end
    end

    function controller:NameplateChanged(event, token)
        if event == "NAME_PLATE_UNIT_REMOVED" and attachedPlate then
            if not attachedToken or not addon.IsNameplateToken(api, token) or token == attachedToken then Hide() end
        end
        -- The next tick waits for the game's nameplate lifecycle to settle;
        -- never reattach during the removal event itself.
        self:Sync(false)
    end

    function controller:Reset()
        Stop()
    end

    return controller
end
