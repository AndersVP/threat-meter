-- Independently styled, resizable companion. The native meter is not modified.
local addonName, addon = ...
local ROW_HEIGHT, BASE_HEIGHT, EMPTY_HEIGHT = 25, 108, 130
local GAP, SCROLL_WIDTH = 12, 16

local function SetColor(texture, color)
    texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
end

local function MakeLabel(parent, font, width)
    local label = parent:CreateFontString(nil, "OVERLAY", font)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    if label.SetWordWrap then label:SetWordWrap(false) end
    return label
end

local function ClassColor(row)
    local color = row.classToken and RAID_CLASS_COLORS and RAID_CLASS_COLORS[row.classToken]
    if color and type(color.r) == "number" and type(color.g) == "number" and type(color.b) == "number" then
        return { color.r * 0.62, color.g * 0.62, color.b * 0.62, 1 }
    end
    if row.isPet then return {0.27, 0.38, 0.28, 1} end
    return {0.17, 0.30, 0.37, 1}
end

local function SetClassIcon(icon, row)
    -- Class icons are existing textures in the local client, not bundled assets.
    local coordinates = row.classToken and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[row.classToken]
    if coordinates then
        icon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES")
        icon:SetTexCoord(coordinates[1], coordinates[2], coordinates[3], coordinates[4])
        icon:Show()
        return true
    end
    icon:Hide()
    return false
end

function addon.CreateWindow(saved, onClose)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(saved.width, EMPTY_HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:EnableMouseWheel(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(addon.MinWidth, BASE_HEIGHT + addon.MinRows * ROW_HEIGHT,
        addon.MaxWidth, BASE_HEIGHT + addon.MaxRows * ROW_HEIGHT)
    frame:RegisterForDrag("LeftButton")

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.055, 0.08, 0.10, 0.94)
    local stripe = frame:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("TOPRIGHT")
    stripe:SetHeight(3)
    stripe:SetColorTexture(0.22, 0.73, 0.69, 1)

    local title = MakeLabel(frame, "GameFontNormal", saved.width - 54)
    title:SetPoint("TOPLEFT", GAP, -10)
    title:SetText("Threat Meter")
    title:SetTextColor(0.86, 0.95, 0.94)
    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -7, -6)
    local closeText = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeText:SetAllPoints()
    closeText:SetText("×")
    close:SetScript("OnClick", onClose)

    local enemy = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 24)
    enemy:SetPoint("TOPLEFT", GAP, -30)
    enemy:SetTextColor(0.77, 0.82, 0.87)
    local holder = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 24)
    holder:SetPoint("TOPLEFT", GAP, -46)
    holder:SetTextColor(0.37, 0.84, 0.76)
    local nameHeader = MakeLabel(frame, "GameFontNormalSmall", saved.width - 100)
    nameHeader:SetPoint("TOPLEFT", GAP, -67)
    nameHeader:SetText("Threat ranking")
    local percentHeader = MakeLabel(frame, "GameFontNormalSmall", 86)
    percentHeader:SetPoint("TOPRIGHT", -GAP, -67)
    percentHeader:SetJustifyH("RIGHT")
    percentHeader:SetText("To pull")
    local empty = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 24)
    empty:SetPoint("TOPLEFT", GAP, -70)
    if empty.SetWordWrap then empty:SetWordWrap(true) end
    empty:SetTextColor(0.75, 0.80, 0.84)

    local rows = {}
    local function EnsureRows(count)
        -- Allocate only enough row widgets for the viewport; reuse on scroll.
        for index = #rows + 1, count do
            local line = CreateFrame("Frame", nil, frame)
            line:SetSize(saved.width - 24, ROW_HEIGHT - 3)
            line:SetPoint("TOPLEFT", GAP, -83 - (index - 1) * ROW_HEIGHT)
            local track = line:CreateTexture(nil, "BACKGROUND")
            track:SetAllPoints()
            track:SetColorTexture(0.13, 0.17, 0.20, 1)
            local fill = line:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT")
            fill:SetPoint("BOTTOMLEFT")
            fill:SetWidth(1)
            local icon = line:CreateTexture(nil, "OVERLAY")
            icon:SetSize(16, 16)
            icon:SetPoint("LEFT", 5, 0)
            local member = MakeLabel(line, "GameFontHighlightSmall", saved.width - 116)
            local percent = MakeLabel(line, "GameFontHighlightSmall", 76)
            percent:SetPoint("RIGHT", -6, 0)
            percent:SetJustifyH("RIGHT")
            rows[index] = { frame = line, fill = fill, icon = icon, member = member, percent = percent }
            line:Hide()
        end
    end

    local footer = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 42)
    footer:SetPoint("BOTTOMLEFT", GAP, 9)
    footer:SetTextColor(0.61, 0.68, 0.73)
    local resize = CreateFrame("Button", nil, frame)
    resize:SetSize(16, 16)
    resize:SetPoint("BOTTOMRIGHT", -3, 3)
    local grip = resize:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    grip:SetAllPoints()
    grip:SetText("///")
    grip:SetTextColor(0.61, 0.68, 0.73)

    local scroll = CreateFrame("Slider", nil, frame)
    scroll:SetOrientation("VERTICAL")
    scroll:EnableMouse(true)
    scroll:SetWidth(12)
    scroll:SetPoint("TOPRIGHT", -GAP, -83)
    scroll:SetValueStep(1)
    if scroll.SetObeyStepOnDrag then scroll:SetObeyStepOnDrag(true) end
    local rail = scroll:CreateTexture(nil, "BACKGROUND")
    rail:SetPoint("TOP")
    rail:SetPoint("BOTTOM")
    rail:SetWidth(4)
    rail:SetColorTexture(0.14, 0.20, 0.23, 1)
    local thumb = scroll:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(10, 18)
    thumb:SetColorTexture(0.37, 0.60, 0.61, 1)
    scroll:SetThumbTexture(thumb)
    scroll:Hide()

    local snapshot, offset, maximum = nil, 0, 0
    local rendering, moving, sizing = false, false, false
    local dockX, dockY, dockActive

    function frame:RestoreFloating()
        dockX, dockY, dockActive = nil, nil, false
        self:ClearAllPoints()
        if saved.x and saved.y then
            self:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
        else
            self:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -34, 190)
        end
    end

    function frame:RefreshDock()
        if moving or sizing or not saved.dockIndex then return end
        local x, y = addon.GetDockPosition(saved.dockIndex, self:GetWidth(), self:GetHeight())
        if x and y then
            -- Anchor only to UIParent; never link addon geometry to native frames.
            if not dockActive or x ~= dockX or y ~= dockY then
                self:ClearAllPoints()
                self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
                dockX, dockY, dockActive = x, y, true
            end
        elseif dockActive then
            self:RestoreFloating()
        end
    end

    function frame:Dock(index)
        saved.dockIndex = index
        dockActive = false
        self:RestoreFloating()
        self:RefreshDock()
    end

    function frame:Float()
        saved.dockIndex = nil
        self:RestoreFloating()
    end

    function frame:ResetPosition()
        saved.x, saved.y, saved.dockIndex = nil, nil, nil
        self:RestoreFloating()
    end

    function frame:ResetScroll()
        offset = 0
    end

    local function SaveFloatingPosition()
        local x, y = frame:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if x and y and parentX and parentY then
            saved.x, saved.y = x - parentX, y - parentY
            frame:RestoreFloating()
        end
    end

    frame:RestoreFloating()
    frame:SetScript("OnDragStart", function(self)
        -- Dragging undocks explicitly; keep the current onscreen location.
        saved.dockIndex = nil
        moving = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        moving = false
        SaveFloatingPosition()
    end)

    function frame:Render(nextSnapshot)
        if rendering then return end
        rendering = true
        if nextSnapshot then snapshot = nextSnapshot end
        if not snapshot then rendering = false return end
        local width, capacity = saved.width, saved.visibleRows
        if sizing then
            width = math.max(addon.MinWidth, math.min(addon.MaxWidth, self:GetWidth()))
            capacity = math.max(addon.MinRows, math.min(addon.MaxRows,
                math.floor((self:GetHeight() - BASE_HEIGHT) / ROW_HEIGHT + 0.5)))
        end
        local visible
        visible, offset, maximum = addon.VisibleRows(snapshot, capacity, offset)
        local hasRows, overflow = #visible > 0, maximum > 0
        local rowWidth = width - 2 * GAP - (overflow and SCROLL_WIDTH or 0)
        title:SetWidth(width - 54)
        enemy:SetWidth(width - 24)
        holder:SetWidth(width - 24)
        nameHeader:SetWidth(width - 100)
        empty:SetWidth(width - 24)
        footer:SetWidth(width - 42)
        percentHeader:ClearAllPoints()
        percentHeader:SetPoint("TOPRIGHT", -GAP - (overflow and SCROLL_WIDTH or 0), -67)

        title:SetText(snapshot.sourceName and ("Threat Meter · " .. snapshot.sourceName) or "Threat Meter")
        local source = snapshot.sourceLabel or "Target"
        enemy:SetText(source .. ": " .. (snapshot.enemyName or "No enemy"))
        if snapshot.multipleHolders then
            holder:SetText("Aggro: multiple reported")
        else
            holder:SetText(snapshot.aggroHolder and ("Aggro: " .. snapshot.aggroHolder) or "Aggro: unknown")
        end
        if hasRows then
            nameHeader:Show()
            percentHeader:Show()
            empty:Hide()
        else
            nameHeader:Hide()
            percentHeader:Hide()
            empty:SetText(snapshot.message or "No threat data.")
            empty:Show()
        end

        EnsureRows(#visible)
        for index, view in ipairs(rows) do
            local row = visible[index]
            if row then
                view.frame:SetWidth(rowWidth)
                local hasIcon = SetClassIcon(view.icon, row)
                local inset = hasIcon and 25 or 6
                view.member:ClearAllPoints()
                view.member:SetPoint("LEFT", inset, 0)
                view.member:SetWidth(rowWidth - inset - 82)
                view.member:SetText(tostring(row.rank) .. ". " .. row.name)
                view.member:SetTextColor(0.94, 0.95, 0.96)
                if row.isPlayer then view.member:SetTextColor(0.52, 0.94, 0.92) end
                local level = addon.WarningLevel(row, saved)
                local text = addon.FormatPullPercent(row)
                if level == "danger" then text = text .. " !!" end
                if level == "warning" then text = text .. " !" end
                view.percent:SetText(text)
                view.percent:SetTextColor(0.94, 0.95, 0.96)
                if level == "aggro" then
                    view.percent:SetTextColor(0.45, 1, 0.68)
                    if not row.isPlayer then view.member:SetTextColor(0.45, 1, 0.68) end
                elseif level == "danger" then
                    view.percent:SetTextColor(1, 0.35, 0.30)
                elseif level == "warning" then
                    view.percent:SetTextColor(1, 0.76, 0.33)
                end
                SetColor(view.fill, ClassColor(row))
                if row.barFraction > 0 then
                    view.fill:SetWidth(rowWidth * math.min(1, row.barFraction))
                    view.fill:Show()
                else
                    view.fill:Hide()
                end
                view.frame:Show()
            else
                view.frame:Hide()
            end
        end

        if overflow then
            scroll:SetHeight(math.max(18, #visible * ROW_HEIGHT - 3))
            scroll:SetMinMaxValues(0, maximum)
            scroll:SetValue(offset)
            scroll:Show()
        else
            scroll:Hide()
        end
        if hasRows then
            local count = tostring(snapshot.total or #snapshot.rows) .. " readable"
            if snapshot.restrictedCount > 0 or snapshot.unavailableCount > 0 then
                count = count .. " · partial data"
            end
            if not snapshot.ownRow and snapshot.restrictedCount == 0 and snapshot.unavailableCount == 0 then
                count = count .. " · you: —"
            end
            footer:SetText(count)
        else
            footer:SetText("")
        end
        if not sizing then
            self:SetSize(width, hasRows and (BASE_HEIGHT + #visible * ROW_HEIGHT) or EMPTY_HEIGHT)
        end
        rendering = false
        self:RefreshDock()
    end

    local function ScrollTo(value)
        if rendering or maximum == 0 then return end
        offset = math.max(0, math.min(maximum, math.floor(value + 0.5)))
        frame:Render()
    end
    frame:SetScript("OnMouseWheel", function(_, delta) ScrollTo(offset - delta) end)
    scroll:SetScript("OnValueChanged", function(_, value) ScrollTo(value) end)

    resize:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        sizing = true
        frame:StartSizing("BOTTOMRIGHT")
    end)
    resize:SetScript("OnMouseUp", function()
        if not sizing then return end
        frame:StopMovingOrSizing()
        saved.width = math.max(addon.MinWidth, math.min(addon.MaxWidth, math.floor(frame:GetWidth() + 0.5)))
        saved.visibleRows = math.max(addon.MinRows, math.min(addon.MaxRows,
            math.floor((frame:GetHeight() - BASE_HEIGHT) / ROW_HEIGHT + 0.5)))
        sizing = false
        frame:Render()
        if not saved.dockIndex then SaveFloatingPosition() end
    end)
    frame:SetScript("OnSizeChanged", function()
        if sizing then frame:Render() end
    end)

    frame:Hide()
    return frame
end
