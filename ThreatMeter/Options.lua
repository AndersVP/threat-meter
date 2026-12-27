-- Register native AddOns settings for the companion window.
local addonName, addon = ...
local category
local enabledID = "CWThreatMeter_Enabled"
local combatID = "CWThreatMeter_CombatOnly"

function addon.RegisterSettings(api, saved, onChanged)
    if type(api) ~= "table" or type(api.RegisterVerticalLayoutCategory) ~= "function"
        or type(api.RegisterProxySetting) ~= "function" or type(api.CreateCheckbox) ~= "function"
        or type(api.RegisterAddOnCategory) ~= "function" or not api.VarType then
        return false
    end
    local newCategory = api.RegisterVerticalLayoutCategory("Threat Meter")
    local function AddCheckbox(id, key, label, defaultValue, tooltip)
        local setting = api.RegisterProxySetting(newCategory, id, api.VarType.Boolean,
            label, defaultValue, function() return saved[key] end,
            function(value)
                saved[key] = value == true
                onChanged()
            end)
        api.CreateCheckbox(newCategory, setting, tooltip)
    end
    AddCheckbox(enabledID, "enabled", "Show threat meter", true, "Show or hide the Threat Meter window.")
    AddCheckbox(combatID, "combatOnly", "Only show during combat", false, "Hide the window outside combat.")
    api.RegisterAddOnCategory(newCategory)
    category = newCategory
    return true
end

function addon.RefreshSettings(api)
    if category and api and type(api.NotifyUpdate) == "function" then
        api.NotifyUpdate(enabledID)
        api.NotifyUpdate(combatID)
    end
end

function addon.OpenSettings(api)
    if category and api and type(api.OpenToCategory) == "function" then
        api.OpenToCategory(category:GetID())
        return true
    end
    return false
end
