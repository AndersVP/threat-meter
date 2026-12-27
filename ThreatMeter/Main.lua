-- Coalesce updates while visible; no polling or threat collection while hidden.
local addonName, addon = ...
local frame = CreateFrame("Frame")
local window, settings
local menuRegistered = false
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
    local snapshot = addon.BuildSnapshot(api)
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
            .. "; dock: " .. (settings.dockIndex and tostring(settings.dockIndex) or "floating") .. ".")
    else
        PrintMessage("Commands: /threatmeter show | hide | toggle | float | reset | options | status")
    end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("GROUP_ROSTER_UPDATE")
frame:RegisterEvent("PLAYER_REGEN_DISABLED")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:SetScript("OnEvent", function(self, event, loadedAddonName)
    if event == "ADDON_LOADED" and loadedAddonName == addonName then
        CWThreatMeterSettings = addon.NormalizeSettings(CWThreatMeterSettings)
        settings = CWThreatMeterSettings
        window = addon.CreateWindow(settings, function() SetEnabled(false) end)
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
        if event == "PLAYER_ENTERING_WORLD" and not menuRegistered then
            TryRegisterMenu()
            if menuRegistered then self:UnregisterEvent("ADDON_LOADED") end
        end
        if event == "PLAYER_TARGET_CHANGED" then window:ResetScroll() end
        ApplyVisibility()
    end
end)
