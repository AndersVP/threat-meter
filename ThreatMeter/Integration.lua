-- Supported menu extension plus a presentation-only view attached to the
-- existing native session window. No enum, provider or native handler is
-- replaced. The native window remains in its original category underneath.
local addonName, addon = ...
local MENU_TAG = "MENU_DAMAGE_METER_WINDOW_TRACKED_TYPE"
local hooks = setmetatable({}, {__mode = "k"})

local function Readable(value, expectedType)
    return addon.Readable({issecretvalue=issecretvalue}, value, expectedType)
end

local function Call(frame, method)
    if not frame or type(frame[method]) ~= "function" then return nil end
    local ok, value = pcall(frame[method], frame)
    if ok and not addon.IsSecret({issecretvalue=issecretvalue}, value) then return value end
end

function addon.FindMeterIndex(owner)
    for depth = 1, 6 do
        if not owner then return nil end
        local name = Call(owner, "GetName")
        if Readable(name, "string") then
            local index = tonumber(name:match("^DamageMeterSessionWindow(%d+)$"))
            if index and index >= 1 and index <= 10 then return index end
        end
        owner = Call(owner, "GetParent")
    end
end

function addon.RegisterMeterMenu(menu, onSelect)
    if type(menu) ~= "table" or type(menu.ModifyMenu) ~= "function" then return false end
    local ok = pcall(menu.ModifyMenu, MENU_TAG, function(owner, root)
        local index = addon.FindMeterIndex(owner)
        if not index then return end
        local threat = root:CreateButton("Threat")
        threat:CreateButton("Single target", function() onSelect(index, addon.View.Single) end)
        threat:CreateButton("Multiple targets", function() onSelect(index, addon.View.Multi) end)
    end)
    return ok
end

-- Validate the actual Forever session-window interface before attaching.
-- Do not create native windows: only Blizzard's existing Create New Window
-- action can do that. On unsupported clients, leave native UI untouched.
function addon.GetNativeMeter(index)
    if type(index) ~= "number" then return nil end
    local native = _G["DamageMeterSessionWindow" .. index]
    if not native or Call(native, "IsShown") ~= true or Call(native, "IsVisible") ~= true then return nil end
    local container, header = Call(native, "GetMinimizeContainer"), Call(native, "GetHeader")
    local dropdown, typeName = Call(native, "GetDamageMeterTypeDropdown"), Call(native, "GetDamageMeterTypeName")
    if not container or not header or not dropdown or not typeName then return nil end
    if type(native.SetDamageMeterType) ~= "function" or type(hooksecurefunc) ~= "function"
        or type(native.HookScript) ~= "function" or not Readable(Call(container, "GetFrameLevel"), "number")
        or not Readable(Call(typeName, "GetText"), "string")
        or type(typeName.SetText) ~= "function" then return nil end
    for _, method in ipairs({"SetIsEditing", "SetMinimized", "SetNonInteractive",
        "IsEditing", "IsMinimized", "IsNonInteractive", "GetFrameStrata"}) do
        if type(native[method]) ~= "function" then return nil end
    end
    return {native=native, container=container, header=header, dropdown=dropdown, typeName=typeName, index=index}
end

-- Only secure post-hooks: observe when Blizzard has already changed type
-- or lifecycle. Never call SetDamageMeterType ourselves or replace it.
function addon.ObserveNativeMeter(record, onNativeCategory, onLayout)
    local native = record.native
    if hooks[native] ~= nil then return hooks[native] end
    local ok = pcall(function()
        hooksecurefunc(native, "SetDamageMeterType", function() onNativeCategory(native) end)
        for _, name in ipairs({"SetIsEditing", "SetMinimized", "SetNonInteractive"}) do
            if type(native[name]) == "function" then
                hooksecurefunc(native, name, function() onLayout(native) end)
            end
        end
        native:HookScript("OnHide", function()
            if Call(native, "IsShown") == false then onNativeCategory(native)
            else onLayout(native) end
        end)
        native:HookScript("OnShow", function() onLayout(native) end)
    end)
    hooks[native] = ok == true
    return ok
end

function addon.NativeMeterVisible(record)
    return record and Call(record.native, "IsShown") == true
        and Call(record.native, "IsEditing") ~= true
end

function addon.NativeMeterInteractive(record)
    return record and Call(record.native, "IsNonInteractive") ~= true
end

function addon.NativeMeterBodyVisible(record)
    return addon.NativeMeterVisible(record)
        and Call(record.native, "IsVisible") == true
        and Call(record.native, "IsMinimized") ~= true
        and Call(record.container, "IsVisible") == true
end
