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
function addon.DockPosition(left, bottom, right, top, width, height, screenWidth, screenHeight, otherMeters)
    local gap = 4
    local meters = {{left = left, bottom = bottom, right = right, top = top}}
    for _, meter in ipairs(otherMeters or {}) do meters[#meters + 1] = meter end
    local bestX, bestY, bestOverlap
    local function Try(x, y)
        -- Clamp to the screen before evaluating overlap.
        x = math.min(math.max(0, x), math.max(0, screenWidth - width))
        y = math.min(math.max(height, y), screenHeight)
        local overlap = 0
        for _, meter in ipairs(meters) do
            overlap = overlap + math.max(0, math.min(x + width, meter.right) - math.max(x, meter.left))
                * math.max(0, math.min(y, meter.top) - math.max(y - height, meter.bottom))
        end
        if not bestOverlap or overlap < bestOverlap then
            bestX, bestY, bestOverlap = x, y, overlap
        end
        return overlap == 0
    end
    -- Prefer the selected window, then try the edges of other visible
    -- native meters. Never move or resize them to create space.
    for _, meter in ipairs(meters) do
        if Try(meter.left, meter.bottom - gap)
            or Try(meter.left, meter.top + gap + height)
            or Try(meter.right + gap, meter.top)
            or Try(meter.left - gap - width, meter.top) then break end
    end
    return bestX, bestY
end

function addon.GetDockPosition(index, width, height)
    if not index or not UIParent then return nil end
    local uiScale = Number(UIParent, "GetEffectiveScale")
    local screenWidth, screenHeight = Number(UIParent, "GetWidth"), Number(UIParent, "GetHeight")
    local originX, originY = Number(UIParent, "GetLeft"), Number(UIParent, "GetBottom")
    if not (uiScale and uiScale > 0 and screenWidth and screenHeight and originX and originY) then return nil end

    local function MeterGeometry(window)
        local shown = Call(window, "IsVisible")
        if not Readable(shown, "boolean") or not shown then return nil end
        local left, bottom, right, top = Number(window, "GetLeft"), Number(window, "GetBottom"),
            Number(window, "GetRight"), Number(window, "GetTop")
        local scale = Number(window, "GetEffectiveScale")
        if not (left and bottom and right and top and scale and scale > 0) then return nil end
        local ratio = scale / uiScale
        return {left = left * ratio - originX, bottom = bottom * ratio - originY,
            right = right * ratio - originX, top = top * ratio - originY}
    end
    local native = MeterGeometry(_G["DamageMeterSessionWindow" .. index])
    if not native then return nil end
    local others = {}
    for meterIndex = 1, 10 do
        if meterIndex ~= index then
            local geometry = MeterGeometry(_G["DamageMeterSessionWindow" .. meterIndex])
            if geometry then others[#others + 1] = geometry end
        end
    end
    return addon.DockPosition(native.left, native.bottom, native.right, native.top,
        width, height, screenWidth, screenHeight, others)
end
