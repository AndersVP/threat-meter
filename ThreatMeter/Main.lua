-- Coalesce updates while visible; no polling or threat collection while hidden.
local addonName, addon = ...
local frame = CreateFrame("Frame")
local window, settings
local menuRegistered = false
local lastEnemyKey, lastSourceMode, lastView
local inspected, clickRows, inspectionNotice = nil, {}, nil
local elapsedSinceUpdate = 0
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

local function Refresh()
    if not window or not window:IsShown() then return end
    local snapshot
    if settings.viewMode == addon.View.Multi then
        local units = addon.CollectGroupUnits(api)
        local candidates, ambiguous, limited = addon.DiscoverEnemies(api, units)
        local enemy = addon.FindInspectedEnemy(candidates, inspected)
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
            snapshot = addon.BuildOverview(api, settings, units, candidates, ambiguous, limited)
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

local function ApplyVisibility()
    if not settings or not window then return end
    if settings.enabled and (not settings.combatOnly or UnitAffectingCombat("player")) then
        window:Show()
        Refresh()
    else
        window:Hide()
    end
end

local function SetView(view)
    settings.viewMode = view
    inspected, clickRows, inspectionNotice = nil, {}, nil
    if window then window:ResetScroll() end
    ApplyVisibility()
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
    ApplyVisibility()
    pcall(addon.RefreshSettings, Settings)
end

-- Menu registration can happen before or after Blizzard_Menu loads.
local function TryRegisterMenu()
    if menuRegistered or not window then return end
    menuRegistered = addon.RegisterMeterMenu(Menu, function(index)
        window:Dock(index)
        SetEnabled(true)
    end, function()
        window:Float()
        SetEnabled(true)
    end, function()
        SetEnabled(false)
    end, function(index)
        if index then window:Dock(index) else window:Float() end
        settings.viewMode = addon.View.Multi
        inspected, clickRows, inspectionNotice = nil, {}, nil
        window:ResetScroll()
        SetEnabled(true)
    end)
end

local function HandleCommand(message)
    local command = string.lower(string.match(message or "", "^%s*(.-)%s*$"))
    if command == "" or command == "toggle" then
        SetEnabled(not settings.enabled)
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
    elseif command == "single" or command == "multi" then
        SetView(command == "multi" and addon.View.Multi or addon.View.Single)
    elseif command == "personal" or command == "control" then
        settings.overviewRole = command == "control" and addon.OverviewRole.Tank or addon.OverviewRole.Personal
        SetView(addon.View.Multi)
        pcall(addon.RefreshSettings, Settings)
    elseif command == "pets" then
        settings.showPets = not settings.showPets
        window:ResetScroll()
        ApplyVisibility()
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Pets: " .. (settings.showPets and "shown" or "hidden") .. ".")
    elseif command:match("^warning%s+%d+$") or command:match("^danger%s+%d+$") then
        local kind, number = command:match("^(%a+)%s+(%d+)$")
        addon.SetThreshold(settings, kind == "warning" and "warningAt" or "dangerAt", tonumber(number))
        ApplyVisibility()
        pcall(addon.RefreshSettings, Settings)
        PrintMessage("Warning " .. settings.warningAt .. "%; danger " .. settings.dangerAt .. "%.")
    elseif command == "float" then
        window:Float()
        SetEnabled(true)
    elseif command == "reset" then
        window:ResetPosition()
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
            .. "; dock: " .. (settings.dockIndex and tostring(settings.dockIndex) or "floating")
            .. "; view: " .. (settings.viewMode == addon.View.Multi and "multiple" or "single")
            .. "; tracking: " .. addon.SourceNames[settings.sourceMode]
            .. "; pets: " .. (settings.showPets and "shown" or "hidden")
            .. "; warning/danger: " .. settings.warningAt .. "%/" .. settings.dangerAt .. "%.")
    else
        PrintMessage("Commands: /threatmeter show | hide | toggle | float | reset | options | status | target | focus | tank | single | multi | personal | control | pets | warning <percent> | danger <percent>")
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
        window = addon.CreateWindow(settings, function() SetEnabled(false) end, SetView, InspectEnemy)
        window:SetScript("OnUpdate", function(self, elapsed)
            elapsedSinceUpdate = elapsedSinceUpdate + elapsed
            if elapsedSinceUpdate >= 0.5 then Refresh() end
        end)
        SLASH_CWTHREATMETER1 = "/threatmeter"
        SlashCmdList.CWTHREATMETER = HandleCommand
        local success, registered = pcall(addon.RegisterSettings, Settings, settings, ApplyVisibility)
        if not success or not registered then
            PrintMessage("Settings page unavailable. Use /threatmeter show or hide.")
        end
        TryRegisterMenu()
        if menuRegistered then self:UnregisterEvent("ADDON_LOADED") end
    elseif event == "ADDON_LOADED" then
        TryRegisterMenu()
        if menuRegistered then self:UnregisterEvent("ADDON_LOADED") end
    elseif window then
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
        if event == "PLAYER_ENTERING_WORLD" and not menuRegistered then
            TryRegisterMenu()
            if menuRegistered then self:UnregisterEvent("ADDON_LOADED") end
        end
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
