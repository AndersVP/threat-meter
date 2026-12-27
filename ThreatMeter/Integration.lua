-- Only use Blizzard's supported menu extension API. The threat panel remains
-- addon-owned. No native session type, frame, data provider or handler is changed.
local addonName, addon = ...
local MENU_TAG = "MENU_DAMAGE_METER_WINDOW_TRACKED_TYPE"

local function Readable(value, expectedType)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret then return false end
    end
    return type(value) == expectedType
end

local function Call(frame, method)
    if not frame or type(frame[method]) ~= "function" then return nil end
    local success, value = pcall(frame[method], frame)
    if success then return value end
end

function addon.FindMeterIndex(owner)
    -- The category dropdown is a child of a named native session window.
    -- Limit traversal and validate the name rather than relying on mixins.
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

function addon.RegisterMeterMenu(menu, onDock, onFloat, onHide, onMulti)
    if type(menu) ~= "table" or type(menu.ModifyMenu) ~= "function" then return false end
    local success = pcall(menu.ModifyMenu, MENU_TAG, function(owner, root)
        local index = addon.FindMeterIndex(owner)
        local threat = root:CreateButton("Threat")
        if index then
            threat:CreateButton("Show docked", function() onDock(index) end)
        end
        if onMulti then threat:CreateButton("Show multiple targets", function() onMulti(index) end) end
        threat:CreateButton("Show floating", onFloat)
        threat:CreateButton("Hide", onHide)
    end)
    return success
end

local function Number(frame, method)
    local value = Call(frame, method)
    if Readable(value, "number") and value == value and math.abs(value) < math.huge then
        return value
    end
end

-- Coordinates are in UIParent units. Prefer below the native meter, then
-- above, then an adjacent side. Keep the companion within the screen.
function addon.DockPosition(left, bottom, right, top, width, height, screenWidth, screenHeight)
    local gap = 4
    local x, y = left, bottom - gap
    if y - height < 0 then
        if top + gap + height <= screenHeight then
            y = top + gap + height
        elseif right + gap + width <= screenWidth then
            x, y = right + gap, top
        elseif left - gap - width >= 0 then
            x, y = left - gap - width, top
        else
            y = top + gap + height
        end
    end
    return math.min(math.max(0, x), math.max(0, screenWidth - width)),
        math.min(math.max(height, y), screenHeight)
end

function addon.GetDockPosition(index, width, height)
    if not index or not UIParent then return nil end
    local native = _G["DamageMeterSessionWindow" .. index]
    local shown = Call(native, "IsVisible")
    if not Readable(shown, "boolean") or not shown then return nil end
    local left, bottom, right, top = Number(native, "GetLeft"), Number(native, "GetBottom"),
        Number(native, "GetRight"), Number(native, "GetTop")
    local nativeScale, uiScale = Number(native, "GetEffectiveScale"), Number(UIParent, "GetEffectiveScale")
    local screenWidth, screenHeight = Number(UIParent, "GetWidth"), Number(UIParent, "GetHeight")
    local originX, originY = Number(UIParent, "GetLeft"), Number(UIParent, "GetBottom")
    if not (left and bottom and right and top and nativeScale and uiScale and uiScale > 0
        and screenWidth and screenHeight and originX and originY) then return nil end
    local ratio = nativeScale / uiScale
    return addon.DockPosition(left * ratio - originX, bottom * ratio - originY,
        right * ratio - originX, top * ratio - originY, width, height, screenWidth, screenHeight)
end
