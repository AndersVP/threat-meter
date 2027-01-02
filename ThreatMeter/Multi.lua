-- Compact multi-enemy overview using only visible, currently available public
-- unit tokens. No target changes, combat logs, secret identity reconstruction,
-- or world-wide enemy enumeration. Full rankings are read only on inspection.
local addonName, addon = ...
local SafeCall, Readable, IsSecret = addon.SafeCall, addon.Readable, addon.IsSecret
local IsNumber, IsEnemyNPC, ResolveEnemy = addon.IsNumber, addon.IsEnemyNPC, addon.ResolveEnemy
addon.MaxOverviewEnemies = 40

function addon.IsNameplateToken(api, token)
    return Readable(api, token, "string") and token:match("^nameplate%d+$") ~= nil
end

function addon.VisibleNameplateTokens(api)
    local plates = SafeCall(api, "GetNamePlates")
    local tokens, seen = {}, {}
    if type(plates) ~= "table" then return tokens end
    for _, plate in ipairs(plates) do
        if not IsSecret(api, plate) then
            -- GetUnit is the public NamePlateBaseMixin getter. Never inspect
            -- forbidden plates, their UnitFrames or other private fields.
            local ok, token = pcall(function() return plate:GetUnit() end)
            if ok and addon.IsNameplateToken(api, token) and not seen[token] then
                seen[token] = true
                tokens[#tokens + 1] = token
            end
        end
    end
    table.sort(tokens)
    return tokens
end

local function Identity(api, token)
    local guid = SafeCall(api, "UnitGUID", token)
    if type(guid) == "string" and guid ~= "" then return guid end
    return nil
end

-- Nameplate tokens are distinct live slots provided by the game. Other
-- aliases may refer to a nameplate or each other. Only add an alias when
-- its distinctness is readable; never deduplicate by name or threat.
function addon.DiscoverEnemies(api, units)
    local enemies, seenTokens, byGUID, ambiguous, limited = {}, {}, {}, 0, 0
    local function MergeAlias(existing, token, explicit)
        existing.explicit = existing.explicit or explicit
        -- Selected target often exposes more threat data than a nameplate.
        -- Use it only when native identity proves it is this same enemy.
        if token == "target" then existing.queryToken = token end
    end
    local function Add(token, explicit)
        if not token or seenTokens[token] or not IsEnemyNPC(api, token) then return end
        seenTokens[token] = true
        local guid = Identity(api, token)
        local plate = addon.IsNameplateToken(api, token)
        if guid and byGUID[guid] then
            local existing = byGUID[guid]
            MergeAlias(existing, token, explicit)
            return
        end
        -- Only compare mixed token aliases when GUIDs cannot resolve them.
        -- Most aliases stop at the first unreadable comparison. For the
        -- selected enemy only, finish the bounded scan: another slot can
        -- still positively identify it even when some comparisons fail.
        local uncertain = false
        for _, other in ipairs(enemies) do
            if not (guid and other.guid) and not (plate and other.plate) then
                local equal = SafeCall(api, "UnitIsUnit", token, other.token)
                if equal == true then
                    MergeAlias(other, token, explicit)
                    return
                elseif equal ~= false then
                    uncertain = true
                    if token ~= "target" then break end
                end
            end
        end
        if uncertain then ambiguous = ambiguous + 1 return end
        if #enemies >= addon.MaxOverviewEnemies then limited = limited + 1 return end
        enemies[#enemies + 1] = {
            token = token, queryToken = token, guid = guid, plate = plate, explicit = explicit,
            key = guid and ("guid:" .. guid) or ("slot:" .. token),
            inspectable = guid ~= nil or plate
        }
        if guid then byGUID[guid] = enemies[#enemies] end
    end
    -- Prefer distinct public nameplate slots when identity is restricted.
    for _, token in ipairs(addon.VisibleNameplateTokens(api)) do Add(token, false) end
    Add(ResolveEnemy(api, "target"), true)
    Add(ResolveEnemy(api, "focus"), true)
    for _, unit in ipairs(units or addon.CollectGroupUnits(api)) do
        Add(ResolveEnemy(api, unit.token), true)
    end
    for _, enemy in ipairs(enemies) do
        local presentation = addon.EnemyPresentation(api, enemy.queryToken)
        enemy.name = presentation.name
        enemy.nativeName = presentation.nativeName
        enemy.marker = presentation.marker
        enemy.nativeMarker = presentation.nativeMarker
    end
    return enemies, ambiguous, limited
end

-- Overview needs only the readable scaled value and explicit tank state,
-- not the raw threat number required to sort a full ranking.
local function ValidStatus(api, value)
    return IsNumber(api, value) and value <= 3 and value % 1 == 0
end

function addon.ReadThreatState(api, unit, enemy)
    local state = {partial = true}
    if type(api.UnitDetailedThreatSituation) == "function" then
        local ok, tanking, status, scaled, rawPercentage, rawThreat =
            pcall(api.UnitDetailedThreatSituation, unit, enemy)
        if ok then
            state.partial = IsSecret(api, tanking) or IsSecret(api, status) or IsSecret(api, scaled)
            state.pullPercent = IsNumber(api, scaled) and scaled or nil
            state.status = ValidStatus(api, status) and status or nil
            if Readable(api, tanking, "boolean") then state.isTanking = tanking end
            state.hasRawThreat = IsNumber(api, rawThreat) and rawThreat > 0
        end
    end
    -- The public state-only API can be readable when detailed numbers are
    -- restricted. Do not query or infer any numeric threat from that state.
    if state.status == nil then
        local status = SafeCall(api, "UnitThreatSituation", unit, enemy)
        if ValidStatus(api, status) then state.status = status end
    end
    if state.isTanking == nil and state.status ~= nil then
        state.isTanking = state.status >= 2
    end
    state.hasData = state.isTanking == true or state.status ~= nil
        or state.pullPercent ~= nil or state.hasRawThreat == true
    if state.pullPercent == nil then state.partial = true end
    return state
end

local function ConfirmHolder(api, enemy, mine)
    if mine.isTanking == true then return "You" end
    -- A mob's selected target is not necessarily its aggro holder. Show a
    -- name only after the native threat API explicitly confirms tanking.
    local target = enemy .. "target"
    if SafeCall(api, "UnitExists", target) == true
        and SafeCall(api, "UnitIsFriend", "player", target) == true then
        if SafeCall(api, "UnitIsUnit", target, "player") == true then return nil end
        local state = addon.ReadThreatState(api, target, enemy)
        if state.isTanking == true then
            local name = SafeCall(api, "UnitName", target)
            if type(name) == "string" and name ~= "" then return name end
            return "Name unavailable"
        end
    end
    return nil
end

function addon.OverviewPresentation(mine, settings)
    local percent = mine.pullPercent
    local bar = percent and math.min(1, percent / 100) or nil
    if settings.overviewRole == addon.OverviewRole.Tank then
        if mine.isTanking == false and mine.hasData then
            return "NOT YOURS", "danger", 3, bar
        elseif mine.isTanking == true and mine.status == 2 then
            return "AT RISK", "warning", 2, bar or 1
        elseif mine.isTanking == true then
            return "AGGRO", mine.status == 3 and "holding" or "normal", 1, bar or 1
        end
        return "NO DATA", "unknown", 0, nil
    end
    if mine.isTanking == true then return "AGGRO", "danger", 5, 1 end
    if percent ~= nil then
        local level = addon.WarningLevel(mine, settings)
        local marker = level == "danger" and " !!" or level == "warning" and " !" or ""
        return string.format("%.0f%%", percent) .. marker, level, level == "danger" and 4 or 2, bar
    end
    if mine.status == 1 then return "HIGH", "warning", 3, nil end
    if mine.status == 0 then return "LOW", "normal", 1, nil end
    return "NO DATA", "unknown", 0, nil
end

-- The optional enemy argument has an important meaning: when omitted,
-- the native API supplies an overall personal threat *state*. It does not
-- identify an enemy or supply a percentage. Never convert it to a number.
function addon.ReadOverallThreat(api)
    if type(api.UnitThreatSituation) ~= "function" then return nil, false end
    local ok, status = pcall(api.UnitThreatSituation, "player")
    if not ok or IsSecret(api, status) then return nil, false end
    if status == nil then return nil, true end
    if ValidStatus(api, status) then return status, true end
    return nil, false
end

-- Use only current readable personal values, irrespective of optional
-- tank-control ordering. An unidentified aggro state always wins.
function addon.PersonalThreatSummary(states, overall, overallReadable, partial, settings)
    local maximum, aggro, high, unknownHigh, low = nil, false, false, false, false
    for _, mine in ipairs(states) do
        if mine.isTanking == true then aggro = true end
        if mine.status == 1 then
            high = true
            if mine.pullPercent == nil then unknownHigh = true end
        end
        if mine.status == 0 then low = true end
        if mine.pullPercent ~= nil and (maximum == nil or mine.pullPercent > maximum) then
            maximum = mine.pullPercent
        end
    end
    local summary = {
        maxPercent = maximum,
        unidentifiedAggro = overall ~= nil and overall >= 2 and not aggro,
        unidentifiedHigh = overall == 1 and not high and not aggro,
        partial = partial or not overallReadable
    }
    if aggro or (overall ~= nil and overall >= 2) then
        summary.display, summary.level, summary.barFraction = "AGGRO", "danger", 1
    elseif (unknownHigh or summary.unidentifiedHigh)
        and (maximum == nil or maximum < (settings.dangerAt or addon.DefaultDanger)) then
        summary.display, summary.level = "HIGH", "warning"
    elseif maximum ~= nil then
        summary.display = string.format("%.0f%%", maximum)
        summary.level = addon.WarningLevel({pullPercent = maximum}, settings)
        summary.barFraction = math.min(1, maximum / 100)
    elseif high or overall == 1 then
        summary.display, summary.level = "HIGH", "warning"
    elseif low or overall == 0 then
        summary.display, summary.level = "LOW", "normal"
    else
        summary.display, summary.level = "—", "unavailable"
    end
    return summary
end

function addon.BuildOverview(api, settings, units, candidates, ambiguous, limited)
    settings = settings or {}
    if not candidates then
        units = units or addon.CollectGroupUnits(api)
        candidates, ambiguous, limited = addon.DiscoverEnemies(api, units)
    end
    local rows, states, partialCount = {}, {}, 0
    for _, candidate in ipairs(candidates) do
        local queryToken = candidate.queryToken or candidate.token
        local mine = addon.ReadThreatState(api, "player", queryToken)
        local holder = ConfirmHolder(api, queryToken, mine)
        -- Only positive native data can contribute to the personal summary.
        -- Do not infer safety from absent tokens or missing values.
        if mine.hasData then states[#states + 1] = mine end
        -- Do not list every idle creature in view. Include known targets,
        -- readable threat, confirmed holders, or readable combat state.
        if candidate.explicit or mine.hasData or holder
            or SafeCall(api, "UnitAffectingCombat", candidate.token) == true then
            local display, level, priority, fraction = addon.OverviewPresentation(mine, settings)
            if mine.partial or not mine.hasData or not holder or not candidate.inspectable then partialCount = partialCount + 1 end
            rows[#rows + 1] = {
                name = candidate.name, nativeName = candidate.nativeName,
                marker = candidate.marker, nativeMarker = candidate.nativeMarker,
                key = candidate.key, token = candidate.token,
                guid = candidate.guid, plate = candidate.plate,
                inspectable = candidate.inspectable, holder = holder,
                display = display, level = level, priority = priority,
                pullPercent = mine.pullPercent, barFraction = fraction,
                partial = mine.partial or not mine.hasData
            }
        elseif mine.partial then
            partialCount = partialCount + 1
        end
    end
    table.sort(rows, function(a, b)
        if a.priority ~= b.priority then return a.priority > b.priority end
        local left, right = a.pullPercent or -1, b.pullPercent or -1
        if left ~= right then return left > right end
        return a.key < b.key
    end)
    local overall, overallReadable = addon.ReadOverallThreat(api)
    local partial = partialCount > 0 or (ambiguous or 0) > 0 or (limited or 0) > 0
    local personal = addon.PersonalThreatSummary(states, overall, overallReadable, partial, settings)
    local message = "No readable engaged enemies. Enemy nameplates may improve coverage."
    return {
        multi = true, rows = rows, total = #rows, partialCount = partialCount,
        ambiguous = ambiguous or 0, limited = limited or 0, message = message,
        personal = personal, overviewRole = settings.overviewRole or addon.OverviewRole.Personal
    }
end

function addon.FindInspectedEnemy(candidates, selection)
    if not selection then return nil end
    for _, candidate in ipairs(candidates) do
        if selection.guid and candidate.guid == selection.guid then return candidate end
        -- Token-only inspection is limited to the public nameplate slot's
        -- visible lifetime. The runtime invalidates on adds/removes.
        if not selection.guid and selection.plate and candidate.plate
            and candidate.token == selection.token then return candidate end
    end
end

function addon.InspectionInvalidated(api, selection, token)
    if not selection or selection.guid or not selection.plate then return false end
    return not addon.IsNameplateToken(api, token) or token == selection.token
end
