-- Run from project root: lua tests/test_multi_target.lua
local addon = {}
assert(loadfile("ThreatMeter/Core.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Multi.lua"))("ThreatMeter", addon)
local secret = setmetatable({}, {
    __tostring = function() error("secret formatting") end,
    __lt = function() error("secret ordering") end,
    __eq = function() error("secret equality") end
})
local function IsSecret(value) return rawequal(value, secret) end
local units = {
    player = {name = "Healer", friendly = true, player = true},
    party1 = {name = "Tank", friendly = true, player = true},
    nameplate1 = {name = "Guard", guid = "a", hostile = true, combat = true, marker = 8},
    nameplate2 = {name = "Guard", guid = "b", hostile = true, combat = true},
    nameplate3 = {name = secret, guid = secret, hostile = true, combat = true, marker = secret},
    nameplate4 = {name = "Idle creature", guid = "d", hostile = true},
    nameplate5 = {name = "Dead", guid = "e", hostile = true, dead = true},
    nameplate6 = {name = "Friendly", friendly = true},
    nameplate7 = {name = "Enemy player", hostile = true, player = true},
}
units.target, units.focus, units.party1target = units.nameplate1, units.nameplate3, units.nameplate2
units.nameplate1target, units.nameplate2target, units.nameplate3target, units.targettarget = units.party1, units.player, units.party1, units.party1
local nameplates = {"nameplate1","nameplate2","nameplate3","nameplate4","nameplate5","nameplate6","nameplate7","nameplate1",secret,"party1"}
local queries, aliasChecks, stateQueries = 0, 0, 0
local fallbackStatus, overallStatus = secret, nil
local values = {
    nameplate1 = {player={false,1,94,122,secret}, nameplate1target={true,3,100,100,1000}},
    nameplate2 = {player={true,2,100,100,1000}},
    nameplate3 = {player={secret,secret,secret,secret,secret}, nameplate3target={false,1,90,110,1100}},
}
local api = {
    issecretvalue = IsSecret,
    GetNamePlates = function()
        local result = {}
        for _, token in ipairs(nameplates) do
            result[#result + 1] = {GetUnit=function() return token end}
        end
        result[#result + 1] = {GetUnit=function() error("unavailable plate") end}
        return result
    end,
    UnitExists = function(token) return units[token] ~= nil end,
    UnitCanAttack = function(_,token) return units[token] and units[token].hostile == true end,
    UnitIsPlayer = function(token) return units[token] and units[token].player == true end,
    UnitIsDeadOrGhost = function(token) return units[token] and units[token].dead == true end,
    UnitIsFriend = function(_,token) return units[token] and units[token].friendly == true end,
    UnitGUID = function(token) return units[token] and units[token].guid end,
    UnitName = function(token) return units[token] and units[token].name end,
    GetRaidTargetIndex = function(token) return units[token] and units[token].marker end,
    UnitThreatSituation = function(unit, enemy)
        stateQueries = stateQueries + 1
        if unit == "player" and enemy == nil then return overallStatus end
        if unit == "player" and enemy == "nameplate3" then return fallbackStatus end
    end,
    UnitAffectingCombat = function(token) return units[token] and units[token].combat == true end,
    UnitIsUnit = function(a,b)
        aliasChecks = aliasChecks + 1
        if a == b then return true end
        if a == "focus" or b == "focus" then return secret end
        return units[a] ~= nil and units[b] ~= nil and rawequal(units[a], units[b])
    end,
    IsInRaid = function() return false end,
    GetNumSubgroupMembers = function() return 1 end,
    UnitDetailedThreatSituation = function(unit,enemy)
        queries = queries + 1
        local state = values[enemy] and values[enemy][unit]
        -- The same selected enemy is readable through its target alias.
        if enemy == "target" then
            state = values.nameplate1[unit == "targettarget" and "nameplate1target" or unit]
        end
        if state then return table.unpack(state, 1, 5) end
    end,
}
local settings = addon.NormalizeSettings(nil)
assert(settings.viewMode == addon.View.Single and settings.overviewRole == addon.OverviewRole.Personal)
local roster = addon.CollectGroupUnits(api)
local candidates, ambiguous, limited = addon.DiscoverEnemies(api, roster)
assert(#candidates == 4 and ambiguous == 1 and limited == 0, "dedupe, no dead/friendly/PvP, skip ambiguous alias")
assert(candidates[1].guid == "a" and candidates[2].guid == "b", "same-name enemies remain distinct")
assert(candidates[1].queryToken == "target" and candidates[1].marker == 8, "selected proven alias preferred")
assert(candidates[3].guid == nil and candidates[3].name == "Unknown enemy" and candidates[3].inspectable)
assert(rawequal(candidates[3].nativeName.value, secret) and rawequal(candidates[3].nativeMarker.value, secret), "opaque presentation only")
local overview = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(#overview.rows == 3 and overview.rows[1].token == "nameplate2", "own aggro first, idle omitted")
assert(overview.rows[1].display == "AGGRO" and overview.rows[1].holder == "You")
assert(overview.rows[2].display == "94% !" and overview.rows[2].holder == "Tank", "readable scaled without raw")
assert(overview.rows[3].display == "NO DATA" and overview.rows[3].holder == nil, "no invented data nor target-as-aggro")
assert(overview.partialCount > 0 and overview.ambiguous == 1)
assert(queries <= #candidates * 2, "overview queries at most player and one verified holder per enemy")
-- Even with restricted detailed threat, a readable native state may be
-- available. It must not be presented as a numeric bar or percentage.
fallbackStatus = 1
local stateOnly = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(stateOnly.rows[2].display == "HIGH" and not stateOnly.rows[2].barFraction)
assert(stateOnly.rows[2].pullPercent == nil and stateOnly.rows[2].level == "warning")
fallbackStatus = 0
stateOnly = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(stateOnly.rows[3].display == "LOW" and stateOnly.rows[3].pullPercent == nil)
fallbackStatus = 2
stateOnly = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(stateOnly.rows[1].display == "AGGRO" and stateOnly.rows[2].display == "AGGRO")
fallbackStatus = secret
settings.overviewRole = addon.OverviewRole.Tank
overview = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(overview.rows[1].display == "NOT YOURS" and overview.rows[2].display == "AT RISK")
assert(overview.rows[3].display == "NO DATA", "restricted tank state stays unknown")

-- Healer keeps a friendly selection, including with nameplates off.
-- The tank's target is an accessible alias; no target action is needed.
settings.overviewRole = addon.OverviewRole.Personal
local oldPlates, oldTarget, oldFocus, oldTargetTarget = nameplates, units.target, units.focus, units.targettarget
nameplates, units.target, units.focus, units.targettarget = {}, units.party1, nil, units.party1target
values.targettarget = {player={false,1,92,115,secret}}
overallStatus = 1
local healer = addon.BuildOverview(api, settings)
assert(#healer.rows == 1 and healer.rows[1].pullPercent == 92 and healer.personal.display == "92%")
assert(healer.personal.level == "warning" and healer.personal.barFraction == 0.92)
assert(units.target == units.party1, "friendly target remains selected")
-- The aggregate status knows about a threatening NPC not exposed by our
-- accessible tokens, without guessing a name or percentage.
overallStatus = 3
local unknown = addon.BuildOverview(api, settings)
assert(unknown.personal.display == "AGGRO" and unknown.personal.unidentifiedAggro)
assert(unknown.rows[1].display == "92% !", "overall aggro must not be attributed to an arbitrary row")
units.party1target, units.targettarget = nil, nil
unknown = addon.BuildOverview(api, settings)
assert(#unknown.rows == 0 and unknown.personal.display == "AGGRO" and unknown.personal.unidentifiedAggro)
overallStatus = 1
unknown = addon.BuildOverview(api, settings)
assert(unknown.personal.display == "HIGH" and unknown.personal.unidentifiedHigh and not unknown.personal.barFraction)
overallStatus = secret
unknown = addon.BuildOverview(api, settings)
assert(unknown.personal.display == "—" and unknown.personal.partial and not unknown.personal.barFraction)
overallStatus = nil
unknown = addon.BuildOverview(api, settings)
assert(unknown.personal.display == "—", "no data is not zero percent")
nameplates, units.target, units.focus, units.targettarget = oldPlates, oldTarget, oldFocus, oldTargetTarget
units.party1target = units.nameplate2
values.targettarget = nil
-- Independently test numerical maximum, full red confirmed aggro, and
-- state-only risk. No average or made-up estimate can fill the bar.
local summary = addon.PersonalThreatSummary({{pullPercent=34,status=0},{pullPercent=96,status=1}}, 1, true, false, settings)
assert(summary.display == "96%" and summary.level == "danger" and summary.barFraction == 0.96)
summary = addon.PersonalThreatSummary({{pullPercent=34,status=0},{status=1}}, 1, true, true, settings)
assert(summary.display == "HIGH" and not summary.barFraction)
summary = addon.PersonalThreatSummary({{isTanking=true}}, nil, false, true, settings)
assert(summary.display == "AGGRO" and not summary.unidentifiedAggro)
settings.overviewRole = addon.OverviewRole.Tank

-- GUID selection survives a token move but cannot silently follow reused
-- slots. A restricted-GUID selection is lease-limited to its nameplate.
local chosen = addon.FindInspectedEnemy(candidates, {guid = "b", token = "nameplate2", plate = true})
assert(chosen.token == "nameplate2")
assert(addon.FindInspectedEnemy({{guid="b",token="nameplate9",plate=true}}, {guid="b",token="nameplate2"}).token == "nameplate9")
assert(not addon.FindInspectedEnemy({{guid="different",token="nameplate2",plate=true}}, {guid="b",token="nameplate2"}))
assert(addon.FindInspectedEnemy(candidates,{token="nameplate3",plate=true}).token == "nameplate3")
assert(addon.InspectionInvalidated(api,{token="nameplate3",plate=true},"nameplate3"))
assert(not addon.InspectionInvalidated(api,{token="nameplate3",plate=true},"nameplate2"))
assert(addon.InspectionInvalidated(api,{token="nameplate3",plate=true},secret))
assert(not addon.InspectionInvalidated(api,{guid="b",token="nameplate2",plate=true},"nameplate2"))

-- Full ranking uses only the explicitly inspected enemy, not all enemies.
values.nameplate2.party1 = {false,0,50,100,100}
local before = queries
local detail = addon.BuildEnemySnapshot(api, settings, "nameplate2", "Inspect", nil, roster)
assert(detail.total == 2 and detail.ownRow.isTanking == true and detail.enemyName == "Guard")
assert(queries - before == #roster)
local alpha = addon.BuildEnemySnapshot(api, settings, "nameplate1", "Inspect", nil, roster)
assert(not alpha.ownRow and alpha.restrictedCount == 1, "raw secret cannot be used to rank")

-- Cap the overview and make the omission visible, including large pulls.
nameplates = {}
for i=1,45 do
    local token = "nameplate" .. i
    nameplates[#nameplates+1] = token
    units[token] = {name = "Guard", guid = "cap-" .. i, hostile = true, combat = true}
end
units.target, units.focus, units.party1target = nil, nil, nil
candidates, ambiguous, limited = addon.DiscoverEnemies(api, roster)
assert(#candidates == addon.MaxOverviewEnemies and limited == 5)
before = queries
overview = addon.BuildOverview(api, settings, roster, candidates, ambiguous, limited)
assert(#overview.rows == 40 and overview.limited == 5 and queries-before <= 80)
local seen = {}
for offset=0,33 do
    local page = addon.VisibleRows(overview,7,offset)
    for _, row in ipairs(page) do seen[row.key] = true end
end
local seenCount=0
for _ in pairs(seen) do seenCount=seenCount+1 end
assert(seenCount == 40, "all admitted entries reachable")
print("PASS: Threat Watch discovery, healer friendly/no-nameplates, overall unidentified aggro, readable maximum, guarded fallback, sorting, inspection, cap and scroll")
