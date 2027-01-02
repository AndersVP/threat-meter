-- Read and interpret only threat values the client makes available to addons.
local addonName, addon = ...

local function IsSecret(api, value)
    if type(api.issecretvalue) == "function" then
        local success, secret = pcall(api.issecretvalue, value)
        return not success or secret == true
    end
    return false
end

local function Readable(api, value, expectedType)
    return not IsSecret(api, value) and type(value) == expectedType
end

local function SafeCall(api, key, ...)
    if type(api[key]) ~= "function" then
        return nil
    end
    local success, result = pcall(api[key], ...)
    if success and not IsSecret(api, result) then
        return result
    end
    return nil
end

local function IsNumber(api, value)
    return Readable(api, value, "number") and value == value
        and value >= 0 and value < math.huge
end

local function IsEnemyNPC(api, unit)
    return SafeCall(api, "UnitExists", unit) == true
        and SafeCall(api, "UnitCanAttack", "player", unit) == true
        and SafeCall(api, "UnitIsPlayer", unit) ~= true
        and SafeCall(api, "UnitIsDeadOrGhost", unit) ~= true
end

addon.Source = { Target = 1, Focus = 2, Tank = 3 }
addon.SourceNames = { "Target", "Focus", "Tank" }

local function ResolveEnemy(api, unit)
    if IsEnemyNPC(api, unit) then return unit end
    if SafeCall(api, "UnitExists", unit) == true
        and SafeCall(api, "UnitIsFriend", "player", unit) == true
        and IsEnemyNPC(api, unit .. "target") then
        return unit .. "target"
    end
    return nil
end

local function ReadClass(api, unit)
    if type(api.UnitClass) ~= "function" then return nil end
    local success, _, classToken = pcall(api.UnitClass, unit)
    if success and Readable(api, classToken, "string") then
        return classToken
    end
    return nil
end

local function AddUnit(api, units, unit, isPet)
    if SafeCall(api, "UnitExists", unit) == true then
        -- Party and raid roster tokens are unique apart from the local
        -- player/pet aliases. Avoid pairwise comparisons over the whole raid.
        if unit ~= "player" and unit ~= "pet"
            and (SafeCall(api, "UnitIsUnit", unit, "player") == true
                or SafeCall(api, "UnitIsUnit", unit, "pet") == true) then
            return
        end
        local name = SafeCall(api, "UnitName", unit)
        if type(name) ~= "string" or name == "" then
            name = unit
        end
        if unit == "player" then
            name = name .. " (you)"
        elseif isPet then
            name = name .. " (pet)"
        end
        units[#units + 1] = {
            token = unit,
            name = name,
            isPlayer = unit == "player",
            isPet = isPet == true,
            classToken = not isPet and ReadClass(api, unit) or nil
        }
    end
end

-- Only query known unit tokens for the player, group members and their pets.
function addon.CollectGroupUnits(api)
    local units = {}
    AddUnit(api, units, "player", false)
    AddUnit(api, units, "pet", true)
    if SafeCall(api, "IsInRaid") == true then
        local count = SafeCall(api, "GetNumGroupMembers")
        if type(count) ~= "number" then count = 0 end
        for index = 1, math.min(40, math.max(0, math.floor(count))) do
            AddUnit(api, units, "raid" .. index, false)
            AddUnit(api, units, "raidpet" .. index, true)
        end
    else
        local count = SafeCall(api, "GetNumSubgroupMembers")
        if type(count) ~= "number" then count = 0 end
        for index = 1, math.min(4, math.max(0, math.floor(count))) do
            AddUnit(api, units, "party" .. index, false)
            AddUnit(api, units, "partypet" .. index, true)
        end
    end
    return units
end

-- Resolve only explicit, readable assignments. Do not guess the tank from
-- class, current threat, or the first raid member. A focused assigned tank
-- can disambiguate a raid with multiple tanks.
local function FindAssignedTank(api, units)
    local mainTanks, tanks = {}, {}
    for _, unit in ipairs(units) do
        if not unit.isPet then
            local main = SafeCall(api, "GetPartyAssignment", "MAINTANK", unit.token, true) == true
            local role = SafeCall(api, "UnitGroupRolesAssigned", unit.token)
            if main then mainTanks[#mainTanks + 1] = unit end
            if main or role == "TANK" then tanks[#tanks + 1] = unit end
        end
    end
    if #mainTanks == 1 then return mainTanks[1] end
    if #tanks == 1 then return tanks[1] end
    if #tanks > 1 then
        for _, tank in ipairs(tanks) do
            if SafeCall(api, "UnitIsUnit", tank.token, "focus") == true then return tank end
        end
        return nil, "Multiple tanks assigned. Focus a tank or use Focus tracking."
    end
    return nil, "No readable tank assignment. Set a focus or assign a tank."
end

-- The selected source is intentional: never silently switch to another
-- enemy when a focus or tank disappears.
function addon.SelectEnemy(api, mode, units)
    mode = mode or addon.Source.Target
    if mode == addon.Source.Focus then
        return ResolveEnemy(api, "focus"), "Focus",
            "Set focus to an enemy or a friendly player fighting one."
    elseif mode == addon.Source.Tank then
        local tank, reason = FindAssignedTank(api, units or addon.CollectGroupUnits(api))
        if not tank then return nil, "Tank", reason end
        local enemy = ResolveEnemy(api, tank.token)
        return enemy, "Tank", "Assigned tank has no readable enemy target.", tank.name
    end
    return ResolveEnemy(api, "target"), "Target",
        "Select an enemy or a friendly player fighting one."
end

-- Shared guarded readers for the multi-enemy overview.
addon.IsSecret, addon.Readable, addon.SafeCall = IsSecret, Readable, SafeCall
addon.IsNumber, addon.IsEnemyNPC, addon.ResolveEnemy = IsNumber, IsEnemyNPC, ResolveEnemy

-- Separate readable identity from opaque, display-only client values.
-- The latter are forwarded unchanged to supported native widgets. They
-- never participate in identity checks, comparisons, sorting or settings.
function addon.EnemyPresentation(api, token)
    local result = {name = "Unknown enemy"}
    if type(api.UnitName) == "function" then
        local ok, name = pcall(api.UnitName, token)
        if ok and type(name) ~= "nil" then
            if IsSecret(api, name) then
                result.nativeName = {value = name}
            elseif type(name) == "string" and name ~= "" then
                result.name = name
            end
        end
    end
    if type(api.GetRaidTargetIndex) == "function" then
        local ok, marker = pcall(api.GetRaidTargetIndex, token)
        if ok and type(marker) ~= "nil" then
            if IsSecret(api, marker) then
                result.nativeMarker = {value = marker}
            elseif IsNumber(api, marker) and marker >= 1 and marker <= 8 and marker % 1 == 0 then
                result.marker = marker
            end
        end
    end
    return result
end

addon.View = { Single = 1, Multi = 2 }
addon.OverviewRole = { Personal = 1, Tank = 2 }

function addon.ReadThreat(api, unit, enemy)
    if type(api.UnitDetailedThreatSituation) ~= "function" then
        return nil, "unavailable"
    end
    local success, tanking, status, scaled, rawPercentage, rawThreat =
        pcall(api.UnitDetailedThreatSituation, unit.token, enemy)
    if not success then
        return nil, "unavailable"
    end

    -- A restricted value cannot be compared, sorted, or formatted.
    if IsSecret(api, rawThreat) then
        return nil, "restricted"
    end
    if not IsNumber(api, rawThreat) then
        if IsSecret(api, tanking) or IsSecret(api, status) or IsSecret(api, scaled) then
            return nil, "restricted"
        end
        return nil, "missing"
    end
    local isTanking = nil
    if Readable(api, tanking, "boolean") then
        isTanking = tanking
    end
    local threatStatus = nil
    if IsNumber(api, status) then
        threatStatus = status
    end
    if rawThreat == 0 and threatStatus == nil and isTanking ~= true then
        return nil, "missing"
    end
    local pullPercent = nil
    if IsNumber(api, scaled) then
        pullPercent = scaled
    end
    return {
        token = unit.token,
        name = unit.name,
        isPlayer = unit.isPlayer,
        isPet = unit.isPet,
        classToken = unit.classToken,
        isTanking = isTanking,
        status = threatStatus,
        pullPercent = pullPercent,
        rawThreat = rawThreat,
        partial = IsSecret(api, tanking) or IsSecret(api, status) or IsSecret(api, scaled)
    }, nil
end

-- Rank by actual readable threat. The tank may not have the largest value.
-- Scaled percentages indicate the client-defined aggro threshold, not raw share.
function addon.BuildSnapshot(api, settings)
    -- Accept an omitted settings table for pure core fixtures and safe defaults.
    settings = type(settings) == "table" and settings or {}
    local mode = settings.sourceMode or addon.Source.Target
    local units
    if mode == addon.Source.Tank then units = addon.CollectGroupUnits(api) end
    local enemy, sourceLabel, selectionMessage, sourceName = addon.SelectEnemy(api, mode, units)
    if not enemy then
        return { rows = {}, sourceLabel = sourceLabel, sourceName = sourceName, message = selectionMessage }
    end
    return addon.BuildEnemySnapshot(api, settings, enemy, sourceLabel, sourceName, units)
end

-- The inspector passes a validated current enemy token; no target action.
function addon.BuildEnemySnapshot(api, settings, enemy, sourceLabel, sourceName, units)
    settings = type(settings) == "table" and settings or {}
    if not enemy or not IsEnemyNPC(api, enemy) then
        return {rows = {}, sourceLabel = sourceLabel, message = "Enemy is no longer available."}
    end
    local presentation = addon.EnemyPresentation(api, enemy)
    local enemyName = presentation.name
    local enemyGUID = SafeCall(api, "UnitGUID", enemy)
    if type(enemyGUID) ~= "string" then enemyGUID = nil end

    local ranked, restrictedCount, unavailableCount = {}, 0, 0
    local ownRow, aggroRow, confirmedHolders = nil, nil, 0
    for _, unit in ipairs(units or addon.CollectGroupUnits(api)) do
        local row, reason = addon.ReadThreat(api, unit, enemy)
        if row then
            -- A hidden pet can still hold aggro. Inspect its readable status
            -- for the header, but leave it out of the visible player ranking.
            if row.isTanking == true then
                confirmedHolders = confirmedHolders + 1
                aggroRow = row
            end
            if not row.isPet or settings.showPets ~= false then
                ranked[#ranked + 1] = row
                if row.partial then restrictedCount = restrictedCount + 1 end
                if row.isPlayer then ownRow = row end
            end
        elseif not unit.isPet or settings.showPets ~= false then
            if reason == "restricted" then
                restrictedCount = restrictedCount + 1
            elseif reason == "unavailable" then
                unavailableCount = unavailableCount + 1
            end
        end
    end
    if confirmedHolders ~= 1 then aggroRow = nil end
    table.sort(ranked, function(left, right)
        if left.rawThreat == right.rawThreat then
            return left.token < right.token
        end
        return left.rawThreat > right.rawThreat
    end)

    local largest = ranked[1] and ranked[1].rawThreat or 0
    for index, row in ipairs(ranked) do
        row.rank = index
        row.barFraction = largest > 0 and row.rawThreat / largest or 0
    end

    local message
    if #ranked == 0 then
        if restrictedCount > 0 then
            message = "Threat values are restricted by the game."
        elseif unavailableCount > 0 then
            message = "Threat API is unavailable."
        elseif aggroRow and aggroRow.isPet and settings.showPets == false then
            message = "Only a pet has confirmed aggro; pets are hidden."
        else
            message = "No threat data yet. Engage the enemy."
        end
    end
    local visibleAggroRow = aggroRow
    if visibleAggroRow and visibleAggroRow.isPet and settings.showPets == false then
        visibleAggroRow = nil
    end
    return {
        rows = ranked,
        enemyName = enemyName,
        nativeName = presentation.nativeName,
        marker = presentation.marker,
        nativeMarker = presentation.nativeMarker,
        enemyToken = enemy,
        enemyKey = enemyGUID or (enemy .. ":" .. enemyName),
        sourceLabel = sourceLabel,
        sourceName = sourceName,
        aggroHolder = aggroRow and aggroRow.name,
        multipleHolders = confirmedHolders > 1,
        aggroRow = visibleAggroRow,
        total = #ranked,
        restrictedCount = restrictedCount,
        unavailableCount = unavailableCount,
        ownRow = ownRow,
        message = message
    }
end

-- When scrolling is needed keep both self and the confirmed aggro holder
-- reachable. Pinned rows are excluded from the scrolling slice, preserving
-- the rank numbers and preventing duplication or inaccessible entries.
function addon.VisibleRows(snapshot, capacity, offset)
    local ranked = snapshot.rows or {}
    capacity = math.max(1, math.floor(capacity))
    if #ranked <= capacity then return ranked, 0, 0 end
    local own = capacity >= 2 and snapshot.ownRow or nil
    local aggro = capacity >= 3 and snapshot.aggroRow or nil
    if aggro == own then aggro = nil end
    local slots = capacity - (own and 1 or 0) - (aggro and 1 or 0)
    local scrollable = #ranked - (own and 1 or 0) - (aggro and 1 or 0)
    local maximum = math.max(0, scrollable - slots)
    offset = math.max(0, math.min(maximum, math.floor(offset or 0)))
    local rows, position = {}, 0
    for _, row in ipairs(ranked) do
        if row ~= own and row ~= aggro then
            if position >= offset and #rows < slots then
                rows[#rows + 1] = row
            end
            position = position + 1
        end
    end
    if aggro then rows[#rows + 1] = aggro end
    if own then rows[#rows + 1] = own end
    -- Pinning controls inclusion, never visual order. A confirmed holder
    -- and our own row must retain their true position in the ranking.
    if own or aggro then
        table.sort(rows, function(left, right) return left.rank < right.rank end)
    end
    return rows, offset, maximum
end

addon.MinWidth, addon.MaxWidth = 250, 650
addon.MinRows, addon.MaxRows = 3, 20
addon.DefaultWidth, addon.DefaultRows = 325, 7

local function Bounded(value, fallback, minimum, maximum)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
        return fallback
    end
    return math.max(minimum, math.min(maximum, math.floor(value + 0.5)))
end

addon.DefaultWarning, addon.DefaultDanger = 80, 95

local function Threshold(value, fallback, minimum, maximum)
    if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
        return fallback
    end
    return math.max(minimum, math.min(maximum, math.floor(value / 5 + 0.5) * 5))
end

-- Keep a five-point gap. Honor the requested slider value; if it crosses
-- the other threshold, move the other one so the native UI stays truthful.
function addon.SetThreshold(saved, key, value)
    if key == "warningAt" then
        saved.warningAt = Threshold(value, saved.warningAt, 5, 95)
        if saved.warningAt >= saved.dangerAt then
            saved.dangerAt = saved.warningAt + 5
            return "dangerAt"
        end
    elseif key == "dangerAt" then
        saved.dangerAt = Threshold(value, saved.dangerAt, 10, 100)
        if saved.dangerAt <= saved.warningAt then
            saved.warningAt = saved.dangerAt - 5
            return "warningAt"
        end
    end
end

function addon.WarningLevel(row, saved)
    if row.isTanking == true then return "aggro" end
    if row.pullPercent == nil then return "unavailable" end
    if row.pullPercent >= (saved.dangerAt or addon.DefaultDanger) then return "danger" end
    if row.pullPercent >= (saved.warningAt or addon.DefaultWarning) then return "warning" end
    return "normal"
end

function addon.FormatPullPercent(row)
    if row.isTanking == true then return "AGGRO" end
    if row.pullPercent == nil then return "—" end
    return string.format("%.0f%%", row.pullPercent)
end

function addon.NormalizeSettings(saved)
    if type(saved) ~= "table" then saved = {} end
    if type(saved.enabled) ~= "boolean" then saved.enabled = true end
    if type(saved.combatOnly) ~= "boolean" then saved.combatOnly = false end
    if type(saved.showPets) ~= "boolean" then saved.showPets = true end
    if type(saved.targetThreatBar) ~= "boolean" then saved.targetThreatBar = true end
    if type(saved.targetFrameThreat) ~= "boolean" then saved.targetFrameThreat = true end
    if type(saved.playerFrameThreat) ~= "boolean" then saved.playerFrameThreat = true end
    if saved.viewMode ~= addon.View.Multi then saved.viewMode = addon.View.Single end
    if saved.overviewRole ~= addon.OverviewRole.Tank then saved.overviewRole = addon.OverviewRole.Personal end
    if type(saved.sourceMode) ~= "number" or not addon.SourceNames[saved.sourceMode] then saved.sourceMode = addon.Source.Target end
    saved.warningAt = Threshold(saved.warningAt, addon.DefaultWarning, 5, 95)
    saved.dangerAt = Threshold(saved.dangerAt, addon.DefaultDanger, 10, 100)
    if saved.warningAt >= saved.dangerAt then saved.warningAt = saved.dangerAt - 5 end
    saved.width = Bounded(saved.width, addon.DefaultWidth, addon.MinWidth, addon.MaxWidth)
    saved.visibleRows = Bounded(saved.visibleRows, addon.DefaultRows, addon.MinRows, addon.MaxRows)
    if type(saved.dockIndex) ~= "number" or saved.dockIndex ~= math.floor(saved.dockIndex)
        or saved.dockIndex < 1 or saved.dockIndex > 10 then
        saved.dockIndex = nil
    end
    -- Positions are bounded, portable offsets rather than frame references.
    if type(saved.x) ~= "number" or saved.x ~= saved.x or math.abs(saved.x) > 4000 then saved.x = nil end
    if type(saved.y) ~= "number" or saved.y ~= saved.y or math.abs(saved.y) > 4000 then saved.y = nil end
    return saved
end
