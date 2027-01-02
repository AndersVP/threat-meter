-- Register native AddOns settings for the threat view.
local addonName, addon = ...
local category
local settingIDs = {
    enabled = "CWThreatMeter_Enabled",
    combatOnly = "CWThreatMeter_CombatOnly",
    showPets = "CWThreatMeter_ShowPets",
    targetThreatBar = "CWThreatMeter_TargetThreatBar",
    targetFrameThreat = "CWThreatMeter_TargetFrameThreat",
    playerFrameThreat = "CWThreatMeter_PlayerFrameThreat",
    sourceMode = "CWThreatMeter_SourceMode",
    warningAt = "CWThreatMeter_WarningAt",
    dangerAt = "CWThreatMeter_DangerAt",
    overviewRole = "CWThreatMeter_OverviewRole"
}
local registeredIDs = {}

function addon.RegisterSettings(api, saved, onChanged)
    if type(api) ~= "table" or type(api.RegisterVerticalLayoutCategory) ~= "function"
        or type(api.RegisterProxySetting) ~= "function" or type(api.CreateCheckbox) ~= "function"
        or type(api.RegisterAddOnCategory) ~= "function" or not api.VarType then
        return false
    end
    local newCategory = api.RegisterVerticalLayoutCategory("Threat Meter")
    registeredIDs = {}

    local function Proxy(key, valueType, label, defaultValue, setter)
        local id = settingIDs[key]
        local setting = api.RegisterProxySetting(newCategory, id, valueType,
            label, defaultValue, function() return saved[key] end,
            function(value)
                setter(value)
                onChanged()
            end)
        registeredIDs[#registeredIDs + 1] = id
        return setting
    end

    local function AddCheckbox(key, label, defaultValue, tooltip)
        local setting = Proxy(key, api.VarType.Boolean, label, defaultValue, function(value)
            saved[key] = value == true
        end)
        api.CreateCheckbox(newCategory, setting, tooltip)
    end
    AddCheckbox("enabled", "Enable threat view", true, "Allow Threat in an existing native damage meter. Select Threat or Watch above the meter; click the active mode again to return.")
    AddCheckbox("combatOnly", "Only show during combat", false, "Temporarily return to the native category outside combat.")
    AddCheckbox("targetThreatBar", "Target nameplate threat bar", true,
        "Show your own threat above the selected hostile creature during combat. Works independently of the native meter view. Enemy nameplates must be visible.")
    AddCheckbox("targetFrameThreat", "Target frame threat bar", true,
        "Show your own threat above the primary target unit frame during combat, including when enemy nameplates are off.")
    AddCheckbox("playerFrameThreat", "Personal threat bar", true,
        "Show your highest readable personal threat above your own unit frame during combat, even while healing a friendly target. AGGRO/HIGH may be state-only; * marks partial numerical coverage.")
    AddCheckbox("showPets", "Show pets", true, "Include pets in the ranking. A confirmed pet aggro holder can still appear in the header.")

    -- The modern Forever settings API supports dropdowns and sliders. If
    -- an optional widget is missing, the slash commands remain available.
    if api.VarType.Number and type(api.CreateDropdown) == "function"
        and type(api.CreateControlTextContainer) == "function" then
        local source = Proxy("sourceMode", api.VarType.Number, "Single target source", addon.Source.Target,
            function(value)
                if type(value) == "number" and addon.SourceNames[value] then saved.sourceMode = value end
            end)
        api.CreateDropdown(newCategory, source, function()
            local choices = api.CreateControlTextContainer()
            choices:Add(addon.Source.Target, "Selected target", "Your hostile target or the enemy of a friendly selected unit.")
            choices:Add(addon.Source.Focus, "Focus", "Your hostile focus or a friendly focus unit's enemy.")
            choices:Add(addon.Source.Tank, "Assigned tank", "A readable assigned tank's enemy; focus an assigned tank if multiple tanks are present.")
            return choices:GetData()
        end, "Choose which enemy the single-target meter monitors. Does not change your actual target or focus.")
        local role = Proxy("overviewRole", api.VarType.Number, "Threat Watch priority", addon.OverviewRole.Personal,
            function(value)
                if value == addon.OverviewRole.Personal or value == addon.OverviewRole.Tank then
                    saved.overviewRole = value
                end
            end)
        api.CreateDropdown(newCategory, role, function()
            local choices = api.CreateControlTextContainer()
            choices:Add(addon.OverviewRole.Personal, "Healer / DPS", "Prioritize enemies attacking you or near your own pull threshold.")
            choices:Add(addon.OverviewRole.Tank, "Tank control", "Prioritize enemies not controlled by you, then insecure tanking.")
            return choices:GetData()
        end, "Changes Threat Watch ordering only, not the personal bar. An enemy controlled by another tank may be intentional.")
    end

    if api.VarType.Number and type(api.CreateSliderOptions) == "function" and type(api.CreateSlider) == "function" then
        local function AddThreshold(key, label, defaultValue, minimum, maximum, tooltip)
            local setting = Proxy(key, api.VarType.Number, label, defaultValue, function(value)
                local adjusted = addon.SetThreshold(saved, key, value)
                if adjusted and type(api.NotifyUpdate) == "function" then
                    api.NotifyUpdate(settingIDs[adjusted])
                end
            end)
            local options = api.CreateSliderOptions(minimum, maximum, 5)
            if options.SetLabelFormatter and MinimalSliderWithSteppersMixin and MinimalSliderWithSteppersMixin.Label then
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
            end
            api.CreateSlider(newCategory, setting, options, tooltip)
        end
        AddThreshold("warningAt", "Warning threshold (%)", addon.DefaultWarning, 5, 95,
            "Orange warning at this percentage of the aggro pull threshold. If crossed, danger is moved up.")
        AddThreshold("dangerAt", "Danger threshold (%)", addon.DefaultDanger, 10, 100,
            "Red danger at this percentage of the aggro pull threshold. If crossed, warning is moved down.")
    end

    api.RegisterAddOnCategory(newCategory)
    category = newCategory
    return true
end

function addon.RefreshSettings(api)
    if category and api and type(api.NotifyUpdate) == "function" then
        for _, id in ipairs(registeredIDs) do api.NotifyUpdate(id) end
    end
end

function addon.OpenSettings(api)
    if category and api and type(api.OpenToCategory) == "function" then
        api.OpenToCategory(category:GetID())
        return true
    end
    return false
end
