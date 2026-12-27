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

-- Healers can keep a party member selected and watch that member's enemy.
function addon.SelectEnemy(api)
    if IsEnemyNPC(api, "target") then
        return "target"
    end
    if SafeCall(api, "UnitExists", "target") == true
        and SafeCall(api, "UnitIsFriend", "player", "target") == true
        and IsEnemyNPC(api, "targettarget") then
        return "targettarget"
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
function addon.BuildSnapshot(api)
    local enemy = addon.SelectEnemy(api)
    if not enemy then
        return { rows = {}, message = "Select an enemy or a friendly player fighting one." }
    end
    local enemyName = SafeCall(api, "UnitName", enemy)
    if type(enemyName) ~= "string" or enemyName == "" then
        enemyName = "Selected enemy"
    end

    local ranked, restrictedCount, unavailableCount = {}, 0, 0
    local ownRow, aggroHolder = nil, nil
    for _, unit in ipairs(addon.CollectGroupUnits(api)) do
        local row, reason = addon.ReadThreat(api, unit, enemy)
        if row then
            ranked[#ranked + 1] = row
            if row.partial then restrictedCount = restrictedCount + 1 end
            if row.isPlayer then ownRow = row end
            if row.isTanking == true then aggroHolder = row.name end
        elseif reason == "restricted" then
            restrictedCount = restrictedCount + 1
        elseif reason == "unavailable" then
            unavailableCount = unavailableCount + 1
        end
    end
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
        else
            message = "No threat data yet. Engage the enemy."
        end
    end
    return {
        rows = ranked,
        enemyName = enemyName,
        enemyToken = enemy,
        aggroHolder = aggroHolder,
        total = #ranked,
        restrictedCount = restrictedCount,
        unavailableCount = unavailableCount,
        ownRow = ownRow,
        message = message
    }
end

-- Keep the full sorted snapshot. Only the visible slice is limited. When
-- scrolling is needed, reserve one row for the player, excluding that row
-- from the scrolling list so every other participant is reachable.
function addon.VisibleRows(snapshot, capacity, offset)
    local ranked = snapshot.rows or {}
    capacity = math.max(1, math.floor(capacity))
    if #ranked <= capacity then return ranked, 0, 0 end
    local pin = snapshot.ownRow
    if capacity < 2 then pin = nil end
    local slots = capacity - (pin and 1 or 0)
    local scrollable = #ranked - (pin and 1 or 0)
    local maximum = math.max(0, scrollable - slots)
    offset = math.max(0, math.min(maximum, math.floor(offset or 0)))
    local rows, position = {}, 0
    for _, row in ipairs(ranked) do
        if row ~= pin then
            if position >= offset and #rows < slots then
                rows[#rows + 1] = row
            end
            position = position + 1
        end
    end
    if pin then rows[#rows + 1] = pin end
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

function addon.FormatPullPercent(row)
    if row.isTanking == true then return "AGGRO" end
    if row.pullPercent == nil then return "—" end
    return string.format("%.0f%%", row.pullPercent)
end

function addon.NormalizeSettings(saved)
    if type(saved) ~= "table" then saved = {} end
    if type(saved.enabled) ~= "boolean" then saved.enabled = true end
    if type(saved.combatOnly) ~= "boolean" then saved.combatOnly = false end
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
