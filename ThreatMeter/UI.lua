-- Addon-owned, clipped content in a selected native session window.
local addonName, addon = ...
local ROW_HEIGHT, MAX_VISIBLE = 17, 10
local GAP, SCROLL_WIDTH = 5, 12
local geometryAPI = {issecretvalue=issecretvalue}

local function ReadNumber(region, method)
    if not region or type(region[method]) ~= "function" then return nil end
    local ok, value = pcall(region[method], region)
    if ok and addon.IsNumber(geometryAPI, value) then return value end
end

-- Keep the stock body's footprint covered, but grow only our own body
-- below the header. If the screen edge is readable, stop at it.
function addon.ThreatBodyLayout(nativeHeight, count, context, partial, screenSpace)
    local startY = GAP + (context and 15 or 0)
    local desiredRows = math.min(MAX_VISIBLE, count)
    local footer = partial or count > MAX_VISIBLE
    local desired = startY + math.max(1, desiredRows) * ROW_HEIGHT + (footer and 15 or GAP)
    local space = screenSpace and math.max(nativeHeight, screenSpace) or math.huge
    if screenSpace and desired > space and count > 0 then
        footer = true
        desired = startY + desiredRows * ROW_HEIGHT + 15
    end
    local height = math.max(nativeHeight, math.min(desired, space))
    local capacity = math.min(MAX_VISIBLE, math.max(0,
        math.floor((height - startY - (footer and 15 or GAP)) / ROW_HEIGHT)))
    return height, capacity, startY, footer
end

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

-- Only the native text and texture sinks receive opaque presentation
-- values. Never read back their text/coordinates, concatenate the names,
-- index a marker table with a restricted value, or use them for sorting.
local function SetEnemyName(label, name, nativeName, prefix)
    if nativeName and pcall(label.SetText, label, nativeName.value) then return end
    label:SetText((prefix or "") .. (name or "Unknown enemy"))
end

local function SetMarkerIcon(icon, marker, nativeMarker)
    icon:Hide()
    if not marker and not nativeMarker then return false end
    icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    if nativeMarker then
        -- Documented on Forever: SetSpriteSheetCell accepts opaque cell
        -- values. If unavailable, leave the marker blank rather than guess.
        if type(icon.SetSpriteSheetCell) ~= "function"
            or not pcall(icon.SetSpriteSheetCell, icon, nativeMarker.value, 4, 4) then
            return false
        end
    else
        local column = (marker - 1) % 4
        local row = math.floor((marker - 1) / 4)
        icon:SetTexCoord(column / 4, (column + 1) / 4, row / 4, (row + 1) / 4)
    end
    icon:Show()
    return true
end

function addon.CreateWindow(saved, onBack, onInspect, onFailure)
    -- Not a user-facing standalone window. Hidden until a native meter
    -- is selected; its bounds and visibility are inherited from that meter.
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:Hide()
    if type(frame.SetClipsChildren) == "function" then frame:SetClipsChildren(true) end
    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.055, 0.047, 0.038, 1)
    if frame.SetIgnoreParentAlpha then frame:SetIgnoreParentAlpha(true) end

    local back = CreateFrame("Button", nil, frame)
    back:SetSize(43, 17)
    back:SetPoint("TOPRIGHT", -GAP, -3)
    local backText = back:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    backText:SetAllPoints()
    backText:SetText("Back")
    back:SetScript("OnClick", onBack)
    back:Hide()

    local enemy = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 24)
    enemy:SetPoint("TOPLEFT", GAP, -5)
    enemy:SetTextColor(0.77, 0.82, 0.87)
    local enemyMarker = frame:CreateTexture(nil, "OVERLAY")
    enemyMarker:SetSize(14, 14)
    enemyMarker:SetPoint("TOPLEFT", GAP, -4)
    enemyMarker:Hide()
    local contextText = enemy
    local empty = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 24)
    empty:SetPoint("TOPLEFT", GAP, -GAP)
    if empty.SetWordWrap then empty:SetWordWrap(true) end
    empty:SetTextColor(0.75, 0.80, 0.84)

    local rows = {}
    local scrollAction
    local function EnsureRows(count)
        -- Allocate only enough row widgets for the viewport; reuse on scroll.
        for index = #rows + 1, count do
            local line = CreateFrame("Button", nil, frame)
            line:SetSize(200, ROW_HEIGHT - 2)
            local track = line:CreateTexture(nil, "BACKGROUND")
            track:SetAllPoints()
            track:SetColorTexture(0.13, 0.115, 0.09, 0.96)
            local fill = line:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT")
            fill:SetPoint("BOTTOMLEFT")
            fill:SetWidth(1)
            local icon = line:CreateTexture(nil, "OVERLAY")
            icon:SetSize(13, 13)
            icon:SetPoint("LEFT", 3, 0)
            local member = MakeLabel(line, "GameFontHighlightSmall", saved.width - 116)
            local sub = MakeLabel(line, "GameFontHighlightSmall", saved.width - 116)
            sub:SetTextColor(0.80, 0.74, 0.60)
            sub:Hide()
            local percent = MakeLabel(line, "GameFontHighlightSmall", 66)
            percent:SetPoint("RIGHT", -4, 0)
            percent:SetJustifyH("RIGHT")
            local view = { frame = line, fill = fill, icon = icon, member = member, sub = sub, percent = percent }
            rows[index] = view
            line:SetScript("OnMouseDown", function()
                view.pressedKey = view.key
            end)
            line:SetScript("OnClick", function()
                local pressed = view.pressedKey
                view.pressedKey = nil
                -- Risk sorting can move rows during a click. Ignore that
                -- click rather than inspecting a different visible enemy.
                if view.key and (not pressed or pressed == view.key) then onInspect(view.key) end
            end)
            line:SetScript("OnMouseWheel", function(_, delta)
                if view.key and scrollAction then scrollAction(delta) end
            end)
            line:EnableMouse(false)
            line:Hide()
        end
    end

    local footer = MakeLabel(frame, "GameFontHighlightSmall", saved.width - 42)
    footer:SetPoint("BOTTOMLEFT", GAP, 3)
    footer:SetTextColor(0.61, 0.68, 0.73)
    local scroll = CreateFrame("Slider", nil, frame)
    scroll:SetOrientation("VERTICAL")
    scroll:EnableMouse(true)
    scroll:SetWidth(10)
    scroll:SetPoint("TOPRIGHT", -GAP, -GAP)
    scroll:SetValueStep(1)
    if scroll.SetObeyStepOnDrag then scroll:SetObeyStepOnDrag(true) end
    local rail = scroll:CreateTexture(nil, "BACKGROUND")
    rail:SetPoint("TOP")
    rail:SetPoint("BOTTOM")
    rail:SetWidth(4)
    rail:SetColorTexture(0.20, 0.17, 0.12, 1)
    local thumb = scroll:CreateTexture(nil, "ARTWORK")
    thumb:SetSize(8, 15)
    thumb:SetColorTexture(0.63, 0.49, 0.26, 1)
    scroll:SetThumbTexture(thumb)
    scroll:Hide()

    local snapshot, offset, maximum = nil, 0, 0
    local rendering, record = false, nil
    local nativeBodyHeight, bodyWidth
    local originalTitle, displayedTitle
    local titleAPI = geometryAPI

    local function ReadNativeTitle()
        if not record or type(record.typeName.GetText) ~= "function" then return nil end
        local ok, value = pcall(record.typeName.GetText, record.typeName)
        if ok and addon.Readable(titleAPI, value, "string") then return value end
    end

    local function RestoreNativeTitle()
        -- A native category change has already written its own new title
        -- when the secure post-hook fires. Never replace that newer text.
        if record and displayedTitle and originalTitle
            and ReadNativeTitle() == displayedTitle then
            local ok = pcall(record.typeName.SetText, record.typeName, originalTitle)
            if not ok then return false end
        end
        originalTitle, displayedTitle = nil, nil
        return true
    end

    function frame:Attach(nextRecord)
        -- Only addon-owned widgets are reparented and anchored. The
        -- opaque body masks the existing native list; no native frame's
        -- visibility, position, scripts, or data are modified.
        self:Hide()
        record = nextRecord
        originalTitle, displayedTitle = nil, nil
        self:SetParent(record.container)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", record.header, "BOTTOMLEFT", 0, 0)
        self:SetPoint("TOPRIGHT", record.header, "BOTTOMRIGHT", 0, 0)
        local containerHeight, headerHeight = ReadNumber(record.container, "GetHeight"), ReadNumber(record.header, "GetHeight")
        if not containerHeight or not headerHeight or containerHeight < headerHeight then error("Native body height unavailable") end
        nativeBodyHeight = math.max(1, containerHeight - headerHeight)
        bodyWidth = ReadNumber(self, "GetWidth") or ReadNumber(record.header, "GetWidth")
        self:SetHeight(nativeBodyHeight)
        -- Above the native list, but still on this native window's strata.
        self:SetFrameStrata(record.native:GetFrameStrata())
        self:SetFrameLevel(record.container:GetFrameLevel() + 40)
        offset, snapshot, rendering = 0, nil, false
    end

    function frame:Detach()
        self:Hide()
        RestoreNativeTitle()
        record, snapshot, offset, rendering = nil, nil, 0, false
        nativeBodyHeight, bodyWidth = nil, nil
    end

    function frame:SetThreatVisible(visible)
        if not record then return end
        if visible then
            self:EnableMouse(addon.NativeMeterInteractive(record))
            self:EnableMouseWheel(addon.NativeMeterInteractive(record))
            self:Show()
        else
            RestoreNativeTitle()
            self:Hide()
        end
    end

    function frame:ResetScroll()
        offset = 0
    end

    local function ShortTitle(text, limit)
        -- Count complete UTF-8 code points; never cut a name mid-character.
        local chars = {}
        for char in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            chars[#chars + 1] = char
            if #chars > limit then
                chars[limit] = "…"
                return table.concat(chars, "", 1, limit)
            end
        end
        return text
    end

    function frame:UpdateHeader(view, nextSnapshot)
        -- The stock category FontString retains its own style and anchors.
        -- Never feed an opaque enemy name into this native title: the
        -- conditional restore depends on readable text. Such names are
        -- displayed in our compact body context instead.
        local current = ReadNativeTitle()
        if not current or not record or type(record.typeName.SetText) ~= "function" then return false end
        local wanted = view == addon.View.Multi and "Threat Watch" or "Threat"
        local details = nextSnapshot or snapshot
        if details and not details.multi and (view == addon.View.Single or details.inspected)
            and not details.nativeName and addon.Readable(titleAPI, details.enemyName, "string") then
            local width = ReadNumber(record.typeName, "GetWidth")
            local maxChars = width and math.max(8, math.min(48, math.floor(width / 7))) or 40
            local full = "Threat: " .. details.enemyName
            -- Keep the enemy readable rather than spending scarce header space on a prefix.
            wanted = ShortTitle(full, maxChars) == full and full or ShortTitle(details.enemyName, maxChars)
        end
        if current == displayedTitle and current == wanted then return true end
        if current ~= displayedTitle then originalTitle = current end
        local ok = pcall(record.typeName.SetText, record.typeName, wanted)
        if ok then displayedTitle = wanted end
        return ok
    end

    local function ScreenSpace(self)
        local top = ReadNumber(self, "GetTop")
        local bottom = ReadNumber(UIParent, "GetBottom")
        local scale = ReadNumber(self, "GetEffectiveScale")
        local uiScale = ReadNumber(UIParent, "GetEffectiveScale")
        if top and bottom and scale and scale > 0 and uiScale then
            return math.max(0, top - bottom * uiScale / scale - 2)
        end
    end

    local function Context(snapshot)
        if snapshot.multi then
            -- An overall native warning may refer to an enemy we cannot
            -- identify. Never attribute that warning to an arbitrary row.
            if snapshot.overviewRole ~= addon.OverviewRole.Tank and snapshot.personal then
                if snapshot.personal.unidentifiedAggro then return "AGGRO · enemy unknown" end
                if snapshot.personal.unidentifiedHigh then return "HIGH · enemy unknown" end
            end
            if snapshot.notice then return snapshot.notice end
            if snapshot.overviewRole == addon.OverviewRole.Tank then return "Tank control" end
            return nil
        end
        local parts = {}
        if snapshot.sourceLabel == "Focus" or snapshot.sourceLabel == "Tank" then
            parts[#parts + 1] = snapshot.sourceLabel .. (snapshot.sourceName and ": " .. snapshot.sourceName or "")
        end
        if snapshot.multipleHolders then parts[#parts + 1] = "Multiple aggro holders"
        elseif snapshot.aggroHolder and not snapshot.aggroRow then
            parts[#parts + 1] = "Aggro: " .. snapshot.aggroHolder
        end
        return #parts > 0 and table.concat(parts, " · ") or nil
    end

    local function EmptyText(snapshot, capacity)
        if capacity == 0 and #snapshot.rows > 0 then return "Not enough space" end
        if snapshot.multi then
            -- No accessible token/data is not proof the party is safe.
            return "No readable engaged enemies"
        end
        if not snapshot.enemyToken then
            if snapshot.sourceLabel == "Focus" then return "Set focus to an enemy or tank" end
            if snapshot.sourceLabel == "Tank" then return "No readable tank target" end
            return "Select an enemy"
        end
        if (snapshot.restrictedCount or 0) > 0 then return "Threat restricted" end
        if (snapshot.unavailableCount or 0) > 0 then return "Threat unavailable" end
        if snapshot.aggroHolder and not snapshot.aggroRow then return "Pet has aggro; pets hidden" end
        return "No threat yet"
    end

    local function Render(self, nextSnapshot)
        if rendering then return end
        rendering = true
        if nextSnapshot then snapshot = nextSnapshot end
        if not snapshot then rendering = false return end
        if not record then rendering = false return end
        -- Use only an actually read layout dimension. If the client
        -- withholds geometry in combat, retain our last known static
        -- viewport instead of accessing any restricted value.
        bodyWidth = ReadNumber(self, "GetWidth") or bodyWidth
        local containerHeight, headerHeight = ReadNumber(record.container, "GetHeight"), ReadNumber(record.header, "GetHeight")
        if containerHeight and headerHeight and containerHeight >= headerHeight then
            nativeBodyHeight = math.max(1, containerHeight - headerHeight)
        end
        local width = bodyWidth
        if not width or width < 100 or not nativeBodyHeight then
            rendering = false
            return
        end
        if not self:UpdateHeader(saved.viewMode, snapshot) then error("Native title unavailable") end
        local context = Context(snapshot)
        local hasMarker = not snapshot.multi and SetMarkerIcon(enemyMarker, snapshot.marker, snapshot.nativeMarker)
        local opaqueName = not snapshot.multi and snapshot.nativeName
        local hasContext = context or hasMarker or opaqueName or snapshot.inspected
        local partial = snapshot.multi and ((snapshot.partialCount or 0) > 0 or (snapshot.ambiguous or 0) > 0 or (snapshot.limited or 0) > 0
            or (snapshot.personal and snapshot.personal.partial))
            or not snapshot.multi and ((snapshot.restrictedCount or 0) > 0 or (snapshot.unavailableCount or 0) > 0)
        local height, capacity, startY, hasFooter = addon.ThreatBodyLayout(
            nativeBodyHeight, #snapshot.rows, hasContext, partial, ScreenSpace(self))
        if ReadNumber(self, "GetHeight") ~= height then self:SetHeight(height) end
        local visible = {}
        if capacity > 0 then visible, offset, maximum = addon.VisibleRows(snapshot, capacity, offset)
        else offset, maximum = 0, 0 end
        local hasRows, overflow = #visible > 0, maximum > 0
        local rowWidth = width - 2 * GAP - (overflow and SCROLL_WIDTH or 0)
        local interactive = addon.NativeMeterInteractive(record)
        self:EnableMouse(interactive)
        self:EnableMouseWheel(interactive)
        scroll:EnableMouse(interactive)
        back:EnableMouse(interactive)
        if snapshot.inspected then back:Show() else back:Hide() end
        if not hasMarker then enemyMarker:Hide() end
        contextText:ClearAllPoints()
        local inset = hasMarker and GAP + 16 or GAP
        contextText:SetPoint("TOPLEFT", inset, -3)
        contextText:SetWidth(math.max(30, width - inset - GAP - (snapshot.inspected and 48 or 0)))
        contextText:SetTextColor(0.80, 0.74, 0.60)
        if opaqueName then
            SetEnemyName(contextText, snapshot.enemyName, snapshot.nativeName)
            contextText:Show()
        elseif context then
            contextText:SetText(context)
            local personal = snapshot.multi and snapshot.overviewRole ~= addon.OverviewRole.Tank and snapshot.personal
            if personal and personal.unidentifiedAggro then contextText:SetTextColor(1, 0.35, 0.30)
            elseif personal and personal.unidentifiedHigh then contextText:SetTextColor(1, 0.76, 0.33)
            else contextText:SetTextColor(0.80, 0.74, 0.60) end
            contextText:Show()
        else
            contextText:Hide()
        end
        empty:SetWidth(width - 2 * GAP)
        empty:ClearAllPoints()
        empty:SetPoint("TOPLEFT", GAP, -startY)
        if hasRows then empty:Hide()
        else
            empty:SetText(EmptyText(snapshot, capacity))
            empty:Show()
        end
        footer:SetWidth(width - 2 * GAP)
        -- Footer follows the actual rows, not the bottom of a large stock
        -- viewport. Usually there is no footer at all.
        footer:ClearAllPoints()
        footer:SetPoint("TOPLEFT", GAP, -startY - #visible * ROW_HEIGHT - 1)

        EnsureRows(#visible)
        for index, view in ipairs(rows) do
            local row = visible[index]
            if row then
                view.frame:SetSize(rowWidth, ROW_HEIGHT - 2)
                view.frame:ClearAllPoints()
                view.frame:SetPoint("TOPLEFT", GAP, -startY - (index - 1) * ROW_HEIGHT)
                local text, level, color
                view.member:ClearAllPoints()
                view.member:SetTextColor(0.94, 0.95, 0.96)
                if snapshot.multi then
                    view.key = row.key
                    view.frame:EnableMouse(interactive)
                    view.frame:EnableMouseWheel(interactive)
                    local hasMarker = SetMarkerIcon(view.icon, row.marker, row.nativeMarker)
                    local inset = hasMarker and 20 or 5
                    -- One row per enemy. A confirmed non-self holder gets
                    -- a short, muted secondary column only when there is room.
                    local holderWidth = snapshot.overviewRole == addon.OverviewRole.Tank and row.holder and row.holder ~= "You" and row.holder ~= "Name unavailable"
                        and rowWidth >= 245 and math.min(92, math.floor(rowWidth * 0.24)) or 0
                    view.member:SetWidth(math.max(15, rowWidth - inset - 70 - holderWidth))
                    SetEnemyName(view.member, row.name, row.nativeName)
                    view.member:SetPoint("LEFT", inset, 0)
                    if holderWidth > 0 then
                        view.sub:ClearAllPoints()
                        view.sub:SetPoint("RIGHT", -70, 0)
                        view.sub:SetWidth(holderWidth - 4)
                        view.sub:SetJustifyH("RIGHT")
                        view.sub:SetText(row.holder)
                        view.sub:Show()
                    else
                        view.sub:Hide()
                    end
                    text, level = row.display, row.level
                    color = level == "danger" and {0.50, 0.15, 0.12, 0.95}
                        or level == "warning" and {0.51, 0.32, 0.12, 0.95}
                        or level == "holding" and {0.16, 0.35, 0.23, 0.95}
                        or {0.22, 0.40, 0.27, 0.95}
                else
                    view.key = nil
                    view.frame:EnableMouse(false)
                    view.frame:EnableMouseWheel(false)
                    view.sub:Hide()
                    local hasIcon = SetClassIcon(view.icon, row)
                    local inset = hasIcon and 20 or 5
                    view.member:SetPoint("LEFT", inset, 0)
                    view.member:SetWidth(math.max(15, rowWidth - inset - 70))
                    view.member:SetText(tostring(row.rank) .. ". " .. row.name)
                    if row.isPlayer then view.member:SetTextColor(0.52, 0.94, 0.92) end
                    level = addon.WarningLevel(row, saved)
                    text = addon.FormatPullPercent(row)
                    if level == "danger" then text = text .. " !!" end
                    if level == "warning" then text = text .. " !" end
                    color = ClassColor(row)
                end
                view.percent:SetText(text)
                view.percent:SetTextColor(0.94, 0.95, 0.96)
                if level == "aggro" or level == "holding" then
                    view.percent:SetTextColor(0.45, 1, 0.68)
                    if not snapshot.multi and not row.isPlayer then view.member:SetTextColor(0.45, 1, 0.68) end
                elseif level == "danger" then
                    view.percent:SetTextColor(1, 0.35, 0.30)
                elseif level == "warning" then
                    view.percent:SetTextColor(1, 0.76, 0.33)
                elseif level == "unknown" or level == "unavailable" then
                    view.percent:SetTextColor(0.61, 0.68, 0.73)
                end
                SetColor(view.fill, color)
                if row.barFraction and row.barFraction > 0 then
                    view.fill:SetWidth(rowWidth * math.min(1, row.barFraction))
                    view.fill:Show()
                else
                    view.fill:Hide()
                end
                view.frame:Show()
            else
                view.key = nil
                view.frame:Hide()
            end
        end

        if overflow then
            scroll:ClearAllPoints()
            scroll:SetPoint("TOPRIGHT", -GAP, -startY)
            scroll:SetHeight(math.max(18, #visible * ROW_HEIGHT - 2))
            scroll:SetMinMaxValues(0, maximum)
            scroll:SetValue(offset)
            scroll:Show()
        else
            scroll:Hide()
        end
        if hasRows and hasFooter then
            local pieces = {}
            if overflow then pieces[#pieces + 1] = tostring(#visible) .. "/" .. tostring(#snapshot.rows) end
            if partial then pieces[#pieces + 1] = "Partial" end
            if snapshot.multi and (snapshot.limited or 0) > 0 then pieces[#pieces + 1] = "Capped" end
            footer:SetText(table.concat(pieces, " · "))
            footer:Show()
        else
            footer:Hide()
        end
        rendering = false
    end

    function frame:Render(nextSnapshot)
        local ok = pcall(Render, self, nextSnapshot)
        if not ok then
            self:Detach()
            onFailure()
        end
    end

    local function ScrollTo(value)
        if rendering or maximum == 0 then return end
        offset = math.max(0, math.min(maximum, math.floor(value + 0.5)))
        frame:Render()
    end
    scrollAction = function(delta) ScrollTo(offset - delta) end
    frame:SetScript("OnMouseWheel", function(_, delta)
        if addon.NativeMeterInteractive(record) then scrollAction(delta) end
    end)
    scroll:SetScript("OnValueChanged", function(_, value) ScrollTo(value) end)

    frame:SetScript("OnSizeChanged", function()
        if record and frame:IsVisible() then frame:Render() end
    end)

    frame:Hide()
    return frame
end
