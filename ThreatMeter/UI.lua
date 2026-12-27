-- A compact, independently styled companion window. No hooks into the built-in meter.
local addonName, addon = ...
local WIDTH, ROW_HEIGHT, MAX_ROWS = 325, 25, 7
addon.MaxRows = MAX_ROWS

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

function addon.CreateWindow(saved, onClose)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame:SetSize(WIDTH, 130)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")

    local background = frame:CreateTexture(nil, "BACKGROUND")
    background:SetAllPoints()
    background:SetColorTexture(0.055, 0.08, 0.10, 0.94)
    local stripe = frame:CreateTexture(nil, "ARTWORK")
    stripe:SetPoint("TOPLEFT")
    stripe:SetPoint("TOPRIGHT")
    stripe:SetHeight(3)
    stripe:SetColorTexture(0.22, 0.73, 0.69, 1)

    local title = MakeLabel(frame, "GameFontNormal", WIDTH - 54)
    title:SetPoint("TOPLEFT", 12, -10)
    title:SetText("Threat Meter")
    title:SetTextColor(0.86, 0.95, 0.94)

    local close = CreateFrame("Button", nil, frame)
    close:SetSize(22, 22)
    close:SetPoint("TOPRIGHT", -7, -6)
    local closeText = close:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    closeText:SetAllPoints()
    closeText:SetText("×")
    close:SetScript("OnClick", onClose)

    local enemy = MakeLabel(frame, "GameFontHighlightSmall", WIDTH - 24)
    enemy:SetPoint("TOPLEFT", 12, -30)
    enemy:SetTextColor(0.77, 0.82, 0.87)
    local holder = MakeLabel(frame, "GameFontHighlightSmall", WIDTH - 24)
    holder:SetPoint("TOPLEFT", 12, -46)
    holder:SetTextColor(0.37, 0.84, 0.76)
    local nameHeader = MakeLabel(frame, "GameFontNormalSmall", WIDTH - 100)
    nameHeader:SetPoint("TOPLEFT", 12, -67)
    nameHeader:SetText("Threat ranking")
    local percentHeader = MakeLabel(frame, "GameFontNormalSmall", 86)
    percentHeader:SetPoint("TOPRIGHT", -12, -67)
    percentHeader:SetJustifyH("RIGHT")
    percentHeader:SetText("To pull")
    local empty = MakeLabel(frame, "GameFontHighlightSmall", WIDTH - 24)
    empty:SetPoint("TOPLEFT", 12, -70)
    if empty.SetWordWrap then empty:SetWordWrap(true) end
    empty:SetTextColor(0.75, 0.80, 0.84)

    local rows = {}
    for index = 1, MAX_ROWS do
        local line = CreateFrame("Frame", nil, frame)
        line:SetSize(WIDTH - 24, ROW_HEIGHT - 3)
        line:SetPoint("TOPLEFT", 12, -83 - (index - 1) * ROW_HEIGHT)

        local track = line:CreateTexture(nil, "BACKGROUND")
        track:SetAllPoints()
        track:SetColorTexture(0.13, 0.17, 0.20, 1)
        local fill = line:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("TOPLEFT")
        fill:SetPoint("BOTTOMLEFT")
        fill:SetWidth(1)

        local member = MakeLabel(line, "GameFontHighlightSmall", WIDTH - 116)
        member:SetPoint("LEFT", 6, 0)
        local percent = MakeLabel(line, "GameFontHighlightSmall", 76)
        percent:SetPoint("RIGHT", -6, 0)
        percent:SetJustifyH("RIGHT")

        rows[index] = { frame = line, fill = fill, member = member, percent = percent }
        line:Hide()
    end
    local footer = MakeLabel(frame, "GameFontHighlightSmall", WIDTH - 24)
    footer:SetPoint("BOTTOMLEFT", 12, 9)
    footer:SetTextColor(0.61, 0.68, 0.73)

    local colors = {
        neutral = {0.17, 0.30, 0.37, 0.92},
        player = {0.12, 0.37, 0.45, 1},
        aggro = {0.12, 0.48, 0.42, 1},
        warning = {0.66, 0.39, 0.12, 0.95},
        danger = {0.66, 0.20, 0.20, 0.98},
    }

    function frame:ResetPosition()
        saved.x, saved.y = nil, nil
        self:ClearAllPoints()
        self:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -34, 190)
    end
    if saved.x and saved.y then
        frame:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
    else
        frame:ResetPosition()
    end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        local parentX, parentY = UIParent:GetCenter()
        if x and y and parentX and parentY then
            saved.x, saved.y = x - parentX, y - parentY
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "CENTER", saved.x, saved.y)
        end
    end)

    function frame:Render(snapshot)
        enemy:SetText(snapshot.enemyName or "No enemy selected")
        holder:SetText(snapshot.aggroHolder and ("Aggro: " .. snapshot.aggroHolder) or "Aggro: unknown")
        local hasRows = #snapshot.rows > 0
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
        for index, view in ipairs(rows) do
            local row = snapshot.rows[index]
            if row then
                view.member:SetText(tostring(row.rank) .. ". " .. row.name)
                view.percent:SetText(addon.FormatPullPercent(row))
                local color = colors.neutral
                if row.isTanking == true then
                    color = colors.aggro
                elseif row.pullPercent and row.pullPercent >= 95 then
                    color = colors.danger
                elseif row.pullPercent and row.pullPercent >= 80 then
                    color = colors.warning
                elseif row.isPlayer then
                    color = colors.player
                end
                SetColor(view.fill, color)
                if row.barFraction > 0 then
                    view.fill:SetWidth((WIDTH - 24) * math.min(1, row.barFraction))
                    view.fill:Show()
                else
                    view.fill:Hide()
                end
                view.frame:Show()
            else
                view.frame:Hide()
            end
        end
        if hasRows then
            if snapshot.restrictedCount > 0 or snapshot.unavailableCount > 0 then
                footer:SetText("Partial data · % is proximity to pulling aggro")
            elseif not snapshot.ownRow then
                footer:SetText("You: no readable threat · % is pull proximity")
            elseif snapshot.total > MAX_ROWS then
                footer:SetText("Top threat + your row · % is pull proximity")
            else
                footer:SetText("Bars: relative threat · %: pull proximity")
            end
            self:SetHeight(108 + #snapshot.rows * ROW_HEIGHT)
        else
            footer:SetText("")
            self:SetHeight(130)
        end
    end
    frame:Hide()
    return frame
end
