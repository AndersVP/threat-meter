-- Coalesce updates while visible; no polling or threat collection while hidden.
local addonName, addon = ...
local frame = CreateFrame("Frame")
local window, settings, activeMeter, targetBar, selectors
local lastEnemyKey, lastSourceMode, lastView
local inspected, clickRows, inspectionNotice = nil, {}, nil
local elapsedSinceUpdate = 0
local watchSnapshot, watchTime
local api = {
    issecretvalue = issecretvalue,
    UnitExists = UnitExists,
    UnitCanAttack = UnitCanAttack,
    UnitIsPlayer = UnitIsPlayer,
    UnitIsDeadOrGhost = UnitIsDeadOrGhost,
    UnitIsFriend = UnitIsFriend,
    UnitIsUnit = UnitIsUnit,
    UnitName = UnitName,
    GetRaidTargetIndex = GetRaidTargetIndex,
    UnitThreatSituation = UnitThreatSituation,
    UnitGUID = UnitGUID,
    UnitAffectingCombat = UnitAffectingCombat,
    GetNamePlates = C_NamePlate and C_NamePlate.GetNamePlates,
    GetNamePlateForUnit = C_NamePlate and C_NamePlate.GetNamePlateForUnit,
    GetTargetFrame = function() return _G.TargetFrame end,
    GetPlayerFrame = function() return _G.PlayerFrame end,
    GetPlayerName = function() return _G.PlayerName end,
    GetTime = GetTime,
    InCombatLockdown = InCombatLockdown,
    UnitGroupRolesAssigned = UnitGroupRolesAssigned,
    GetPartyAssignment = GetPartyAssignment,
    UnitClass = UnitClass,
    IsInRaid = IsInRaid,
    GetNumGroupMembers = GetNumGroupMembers,
    GetNumSubgroupMembers = GetNumSubgroupMembers,
    UnitDetailedThreatSituation = UnitDetailedThreatSituation
}

local function PrintMessage(message)
    print("|cff70d8cfThreat Meter:|r " .. message)
end

-- Share one bounded current-enemy scan between the meter and personal
-- portrait. Never persist threat information or use aged data after churn.
local function InvalidateWatch()
    watchSnapshot, watchTime = nil, nil
end

local function ReadWatchSnapshot(units, candidates, ambiguous, limited)
    local now = addon.SafeCall(api, "GetTime")
    if watchSnapshot and addon.IsNumber(api, now) and watchTime
        and now >= watchTime and now - watchTime < 0.5 then
        return watchSnapshot
    end
    watchSnapshot = addon.BuildOverview(api, settings, units, candidates, ambiguous, limited)
    watchTime = addon.IsNumber(api, now) and now or nil
    return watchSnapshot
end

local function Refresh()
    if not window or not activeMeter or not window:IsVisible()
        or not addon.NativeMeterBodyVisible(activeMeter) then return end
    local snapshot
    if settings.viewMode == addon.View.Multi then
        local units, candidates, ambiguous, limited, enemy
        if inspected then
            units = addon.CollectGroupUnits(api)
            candidates, ambiguous, limited = addon.DiscoverEnemies(api, units)
            enemy = addon.FindInspectedEnemy(candidates, inspected)
        end
        if inspected and not enemy then
            inspected = nil
            inspectionNotice = "Enemy no longer available."
        end
        if enemy then
            snapshot = addon.BuildEnemySnapshot(api, settings, enemy.queryToken or enemy.token,
                enemy.guid and "Inspect" or "Nameplate", nil, units)
            snapshot.inspected = true
            snapshot.enemyKey = enemy.key
            clickRows = {}
        else
            snapshot = ReadWatchSnapshot(units, candidates, ambiguous, limited)
            snapshot.notice = inspectionNotice
            inspectionNotice = nil
            snapshot.enemyKey = "overview"
            clickRows = {}
            for _, row in ipairs(snapshot.rows) do clickRows[row.key] = row end
        end
    else
        inspected, clickRows, inspectionNotice = nil, {}, nil
        snapshot = addon.BuildSnapshot(api, settings)
    end
    if snapshot.enemyKey ~= lastEnemyKey or settings.sourceMode ~= lastSourceMode
        or settings.viewMode ~= lastView then
        window:ResetScroll()
    end
    lastEnemyKey, lastSourceMode, lastView = snapshot.enemyKey, settings.sourceMode, settings.viewMode
    window:Render(snapshot)
    elapsedSinceUpdate = 0
end

local function RefreshSelectors()
    if selectors then
        selectors:ObserveOwner()
        selectors:Refresh()
    end
end

local function ApplyVisibility()
    if not settings or not window then return end
    local visible = activeMeter and settings.enabled and addon.NativeMeterVisible(activeMeter)
        and (not settings.combatOnly or addon.SafeCall(api, "UnitAffectingCombat", "player") == true)
    if visible and not window:UpdateHeader(settings.viewMode) then
        window:Detach()
        activeMeter = nil
        inspected, clickRows, inspectionNotice = nil, {}, nil
        PrintMessage("Native title is unavailable. The stock meter was restored.")
        RefreshSelectors()
        return
    end
    window:SetThreatVisible(visible == true)
    if visible then Refresh() end
    RefreshSelectors()
end

local function LeaveNativeMeter(native)
    if not activeMeter or (native and activeMeter.native ~= native) then return end
    activeMeter = nil
    inspected, clickRows, inspectionNotice = nil, {}, nil
    window:Detach()
    RefreshSelectors()
end

local function NativeLayoutChanged(native)
    if activeMeter and activeMeter.native == native then ApplyVisibility() else RefreshSelectors() end
end

local function OpenNativeMeter(index, view)
    if InCombatLockdown and InCombatLockdown() then
        PrintMessage("Select a Threat view after combat.")
        return false
    end
    local record = addon.GetNativeMeter(index)
    if not record or not addon.ObserveNativeMeter(record, LeaveNativeMeter, NativeLayoutChanged) then
        PrintMessage("Native meter unavailable. Enable the built-in meter, then click Threat or Watch above it.")
        return false
    end
    LeaveNativeMeter()
    local ok = pcall(window.Attach, window, record)
    if not ok then
        window:Detach()
        PrintMessage("Native meter layout is unsupported. No separate window was opened.")
        return false
    end
    activeMeter = record
    settings.enabled = true
    settings.viewMode = view or settings.viewMode
    inspected, clickRows, inspectionNotice = nil, {}, nil
    window:ResetScroll()
    local shown = pcall(ApplyVisibility)
    if not shown then
        LeaveNativeMeter()
        PrintMessage("Native meter layout is unsupported. No separate window was opened.")
        return false
    end
    pcall(addon.RefreshSettings, Settings)
    return activeMeter ~= nil
end

local function SetView(view)
    if not activeMeter then return OpenNativeMeter(1, view) end
    if settings.viewMode ~= view and InCombatLockdown and InCombatLockdown() then
        PrintMessage("Switch Threat views after combat.")
        return false
    end
    settings.viewMode = view
    settings.enabled = true
    inspected, clickRows, inspectionNotice = nil, {}, nil
    window:ResetScroll()
    ApplyVisibility()
    pcall(addon.RefreshSettings, Settings)
end

local function BackToOverview()
    SetView(addon.View.Multi)
end

local function InspectEnemy(key)
    local row = clickRows[key]
    if not row or not row.inspectable then
        PrintMessage("Enemy identity unavailable. Use Single target or select a visible nameplate.")
        return
    end
    inspected = {guid = row.guid, token = row.token, plate = row.plate}
    Refresh()
end

local function SetEnabled(enabled)
    settings.enabled = enabled == true
    if settings.enabled and not activeMeter then
        OpenNativeMeter(1, settings.viewMode)
    elseif not settings.enabled then
        LeaveNativeMeter()
    else
        ApplyVisibility()
    end
    pcall(addon.RefreshSettings, Settings)
end

local function SelectorAction(index, view)
    if InCombatLockdown and InCombatLockdown() then
        PrintMessage("Switch Threat views after combat.")
        return
    end
    if not activeMeter or activeMeter.index ~= index then
        OpenNativeMeter(index, view)
    elseif settings.viewMode ~= view then
        SetView(view)
    else
        LeaveNativeMeter()
    end
end

local function SelectorView(index)
    if activeMeter and activeMeter.index == index then return settings.viewMode end
end

local function HandleCommand(message)
    local command = string.lower(string.match(message or "", "^%s*(.-)%s*$"))
    if command == "" or command == "toggle" then
        SetEnabled(not activeMeter or not settings.enabled)
    elseif command == "show" or command == "on" then
        SetEnabled(true)
    elseif command == "hide" or command == "off" then
        SetEnabled(false)
    elseif command == "target" or command == "focus" or command == "tank" then
        settings.sourceMode = command == "target" and addon.Source.Target
            or command == "focus" and addon.Source.Focus or addon.Source.Tank
        SetView(addon.View.Single)
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Tracking: " .. addon.SourceNames[settings.sourceMode] .. ".")
    elseif command == "single" or command == "multi" or command == "watch" then
        if command == "watch" then
            settings.overviewRole = addon.OverviewRole.Personal
            InvalidateWatch()
        end
        SetView(command == "single" and addon.View.Single or addon.View.Multi)
    elseif command == "personal" or command == "control" then
        settings.overviewRole = command == "control" and addon.OverviewRole.Tank or addon.OverviewRole.Personal
        InvalidateWatch()
        SetView(addon.View.Multi)
        pcall(addon.RefreshSettings, Settings)
    elseif command == "playerframe" then
        settings.playerFrameThreat = not settings.playerFrameThreat
        InvalidateWatch()
        if targetBar then targetBar:Sync(true) end
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Personal threat bar: " .. (settings.playerFrameThreat and "on" or "off") .. ".")
    elseif command == "targetframe" then
        settings.targetFrameThreat = not settings.targetFrameThreat
        if targetBar then targetBar:Sync(true) end
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Target frame threat bar: " .. (settings.targetFrameThreat and "on" or "off") .. ".")
    elseif command == "bar" then
        settings.targetThreatBar = not settings.targetThreatBar
        if targetBar then targetBar:Sync(true) end
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Target nameplate threat bar: " .. (settings.targetThreatBar and "on" or "off") .. ".")
    elseif command == "pets" then
        settings.showPets = not settings.showPets
        window:ResetScroll()
        ApplyVisibility()
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Pets: " .. (settings.showPets and "shown" or "hidden") .. ".")
    elseif command:match("^warning%s+%d+$") or command:match("^danger%s+%d+$") then
        local kind, number = command:match("^(%a+)%s+(%d+)$")
        addon.SetThreshold(settings, kind == "warning" and "warningAt" or "dangerAt", tonumber(number))
        InvalidateWatch()
        if targetBar then targetBar:Sync(true) end
        ApplyVisibility()
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Warning " .. settings.warningAt .. "%; danger " .. settings.dangerAt .. "%.")
    elseif command == "float" or command == "reset" then
        PrintMessage("Use the native meter's Create New Window or Edit Mode. Threat does not create a floating window.")
    elseif command == "options" then
        if InCombatLockdown and InCombatLockdown() then
            PrintMessage("Open settings after combat.")
        else
            local success, opened = pcall(addon.OpenSettings, Settings)
            if not success or not opened then PrintMessage("Settings page unavailable.") end
        end
    elseif command == "status" then
        PrintMessage("Enabled: " .. (settings.enabled and "yes" or "no")
            .. "; combat only: " .. (settings.combatOnly and "yes" or "no")
            .. "; native window: " .. (activeMeter and tostring(activeMeter.index) or "none")
            .. "; view: " .. (settings.viewMode == addon.View.Multi and "watch" or "single")
            .. "; tracking: " .. addon.SourceNames[settings.sourceMode]
            .. "; target bar: " .. (settings.targetThreatBar and "on" or "off")
            .. "; target frame: " .. (settings.targetFrameThreat and "on" or "off")
            .. "; personal bar: " .. (settings.playerFrameThreat and "on" or "off")
            .. "; pets: " .. (settings.showPets and "shown" or "hidden")
            .. "; warning/danger: " .. settings.warningAt .. "%/" .. settings.dangerAt .. "%.")
    else
        PrintMessage("Commands: /threatmeter show | hide | toggle | options | status | target | focus | tank | single | watch | personal | control | bar | targetframe | playerframe | pets | warning <percent> | danger <percent>")
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("PLAYER_FOCUS_CHANGED")
frame:RegisterEvent("PLAYER_ROLES_ASSIGNED")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("RAID_TARGET_UPDATE")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(self, event, loadedAddonName)
    if event == "ADDON_LOADED" and loadedAddonName == addonName then
        CWThreatMeterSettings = addon.NormalizeSettings(CWThreatMeterSettings)
        settings = CWThreatMeterSettings
        window = addon.CreateWindow(settings, BackToOverview, InspectEnemy, function()
            LeaveNativeMeter()
            PrintMessage("Threat view could not render. The native meter was restored.")
        end)
        window:SetScript("OnUpdate", function(self, elapsed)
            elapsedSinceUpdate = elapsedSinceUpdate + elapsed
            if elapsedSinceUpdate >= 0.5 then Refresh() end
        end)
        -- Own bar controller is independent of native window visibility.
        local ok, controller = pcall(addon.CreateTargetBar, api, settings, frame, ReadWatchSnapshot)
        if ok then targetBar = controller end
        SLASH_CWTHREATMETER1 = "/threatmeter"
        SlashCmdList.CWTHREATMETER = HandleCommand
        local success, registered = pcall(addon.RegisterSettings, Settings, settings, function()
            InvalidateWatch()
            if not settings.enabled then LeaveNativeMeter() end
            if targetBar then targetBar:Sync(true) end
            ApplyVisibility()
        end)
        if not success or not registered then
            PrintMessage("Settings page unavailable. Use /threatmeter show or hide.")
        end
        selectors = addon.CreateMeterSelectors(SelectorAction, SelectorView, function(record)
            return addon.ObserveNativeMeter(record, LeaveNativeMeter, NativeLayoutChanged)
        end)
        RefreshSelectors()
    elseif event == "ADDON_LOADED" then
        RefreshSelectors()
        if targetBar then targetBar:Sync(false) end
    elseif window then
        if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_DISABLED"
            or event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_TARGET_CHANGED"
            or event == "PLAYER_FOCUS_CHANGED" or event == "GROUP_ROSTER_UPDATE"
            or event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED"
            or event == "RAID_TARGET_UPDATE" then InvalidateWatch() end
        -- Run before the multi-view coalescing paths can return early.
        if targetBar then
            if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
                targetBar:NameplateChanged(event, loadedAddonName)
            elseif event == "PLAYER_ENTERING_WORLD" then
                targetBar:Reset()
                targetBar:Sync(true)
            elseif event == "PLAYER_TARGET_CHANGED" or event == "PLAYER_REGEN_DISABLED"
                or event == "PLAYER_REGEN_ENABLED" then
                targetBar:Sync(true)
            end
        end
        if event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
            -- Do not query on each nameplate event; the next visible tick
            -- refreshes. Invalidate slot-only identity before another click.
            if addon.InspectionInvalidated(api, inspected, loadedAddonName) then
                inspected = nil
                inspectionNotice = "Nameplate changed; inspection ended."
            end
            for key, row in pairs(clickRows) do
                if addon.InspectionInvalidated(api, row, loadedAddonName) then clickRows[key] = nil end
            end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" then
            inspected, clickRows, inspectionNotice = nil, {}, nil
        end
        if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_REGEN_ENABLED" then RefreshSelectors() end
        -- Roster/selection churn in multi mode is coalesced into its next
        -- half-second tick. Combat and world changes still update visibility.
        if settings.viewMode == addon.View.Multi and (event == "PLAYER_TARGET_CHANGED"
            or event == "PLAYER_FOCUS_CHANGED" or event == "PLAYER_ROLES_ASSIGNED"
            or event == "GROUP_ROSTER_UPDATE" or event == "RAID_TARGET_UPDATE") then return end
        if settings.viewMode == addon.View.Single and ((event == "PLAYER_TARGET_CHANGED" and settings.sourceMode == addon.Source.Target)
            or (event == "PLAYER_FOCUS_CHANGED" and settings.sourceMode == addon.Source.Focus)) then
            window:ResetScroll()
        end
        ApplyVisibility()
    end
end)
