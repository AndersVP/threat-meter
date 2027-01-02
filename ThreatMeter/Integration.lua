-- Independent selector plus a presentation-only view attached to the
-- existing native session window. No enum, provider or native handler is
-- replaced. The native window remains in its original category underneath.
local addonName, addon = ...
local hooks = setmetatable({}, {__mode = "k"})

local function Readable(value, expectedType)
    return addon.Readable({issecretvalue=issecretvalue}, value, expectedType)
end

local function Call(frame, method)
    if not frame or type(frame[method]) ~= "function" then return nil end
    local ok, value = pcall(frame[method], frame)
    if ok and not addon.IsSecret({issecretvalue=issecretvalue}, value) then return value end
end

-- Validate the actual Forever session-window interface before attaching.
-- Do not create native windows: only Blizzard's existing Create New Window
-- action can do that. On unsupported clients, leave native UI untouched.
function addon.GetNativeMeter(index, allowHidden)
    if type(index) ~= "number" then return nil end
    local native = _G["DamageMeterSessionWindow" .. index]
    if not native or (not allowHidden and (Call(native, "IsShown") ~= true or Call(native, "IsVisible") ~= true)) then return nil end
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

-- Forever's native menu renderer has been observed comparing secret region
-- geometry after our Menu.ModifyMenu callback taints its execution. Do not
-- register that callback, patch its layout, or try to read its coordinates.
-- Our two small mode controls never enter Blizzard_Menu.
function addon.CreateMeterSelectors(onAction, getActiveView, observe)
    local selectors = {}
    local controller = {}
    local observedOwner

    local function CreateModeButton(record, view, text, x)
        local button = CreateFrame("Button", nil, record.native)
        button:SetSize(62, 18)
        button:EnableMouse(true)
        button:Hide()
        local border = button:CreateTexture(nil, "BACKGROUND")
        border:SetAllPoints()
        border:SetColorTexture(0.60, 0.46, 0.25, 1)
        local background = button:CreateTexture(nil, "BORDER")
        background:SetPoint("TOPLEFT", 1, -1)
        background:SetPoint("BOTTOMRIGHT", -1, 1)
        local accent = button:CreateTexture(nil, "ARTWORK")
        accent:SetPoint("TOPLEFT", 2, -2)
        accent:SetPoint("TOPRIGHT", -2, -2)
        accent:SetHeight(1)
        accent:SetColorTexture(0.78, 0.62, 0.33, 0.8)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetAllPoints()
        label:SetText(text)
        local highlight = button:CreateTexture(nil, "HIGHLIGHT")
        highlight:SetAllPoints()
        highlight:SetColorTexture(0.72, 0.57, 0.26, 0.25)
        local ok = pcall(function()
            button:SetPoint("BOTTOMLEFT", record.header, "TOPLEFT", x, 1)
            local strata = Call(record.native, "GetFrameStrata")
            if Readable(strata, "string") then button:SetFrameStrata(strata) end
            local level = Call(record.native, "GetFrameLevel")
            if Readable(level, "number") then button:SetFrameLevel(level + 4) end
        end)
        if not ok then return nil end
        button:SetScript("OnClick", function() onAction(record.index, view) end)
        return {button=button, label=label, background=background, border=border, view=view}
    end

    function controller:Refresh(index)
        local first, last = index or 1, index or 10
        for slot = first, last do
            local item = selectors[slot]
            if not item and not (InCombatLockdown and InCombatLockdown()) then
                local record = addon.GetNativeMeter(slot, true)
                if record and observe(record) then
                    local single = CreateModeButton(record, addon.View.Single, "Threat", 1)
                    local multi = CreateModeButton(record, addon.View.Multi, "Watch", 65)
                    if single and multi then
                        item = {record=record, buttons={single, multi}}
                        selectors[slot] = item
                    end
                end
            end
            if item then
                local active = getActiveView(slot)
                local visible = addon.NativeMeterVisible(item.record) and addon.NativeMeterInteractive(item.record)
                for _, mode in ipairs(item.buttons) do
                    local selected = active == mode.view
                    if selected then
                        mode.background:SetColorTexture(0.35, 0.25, 0.11, 0.98)
                        mode.border:SetColorTexture(0.88, 0.70, 0.35, 1)
                        mode.label:SetTextColor(1, 0.89, 0.58)
                    else
                        mode.background:SetColorTexture(0.09, 0.075, 0.045, 0.96)
                        mode.border:SetColorTexture(0.55, 0.42, 0.24, 1)
                        mode.label:SetTextColor(0.87, 0.77, 0.50)
                    end
                    if visible then mode.button:Show() else mode.button:Hide() end
                end
            end
        end
    end

    function controller:ObserveOwner()
        -- A native session window can be created later from Blizzard's
        -- Create New Window command. Observe the completed setup, not its menu.
        local owner = _G.DamageMeter
        if not owner or observedOwner == owner or type(owner.SetupSessionWindow) ~= "function"
            or type(hooksecurefunc) ~= "function" or (InCombatLockdown and InCombatLockdown()) then return end
        local ok = pcall(hooksecurefunc, owner, "SetupSessionWindow", function(_, index)
            if Readable(index, "number") and index >= 1 and index <= 10 then
                controller:Refresh(index)
            end
        end)
        if ok then observedOwner = owner end
    end
    return controller
end
