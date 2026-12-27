-- Run from project root: lua tests/test_threat_meter.lua
local addon = {}
assert(loadfile("ThreatMeter/Core.lua"))("ThreatMeter", addon)

-- A mock secret is recognized by the client predicate, and never formatted
-- or used for numerical operations by the addon.
local secret = setmetatable({}, {
    __tostring = function() error("secret formatting") end,
    __lt = function() error("secret arithmetic") end,
    __eq = function() error("secret comparison") end
})
local function IsSecret(value) return rawequal(value, secret) end

local units = {
    player = {name = "Healer"}, party1 = {name = "Tank"},
    party2 = {name = "Mage"}, party3 = {name = "Rogue"},
    party4 = {name = "Hunter"}, partypet4 = {name = "Wolf"},
    target = {name = "Enemy", hostile = true}, targettarget = {name = "Other enemy", hostile = true}
}
local threats = {
    player = {false, 0, 40, 45, 400},
    party1 = {true, 2, 100, 100, 1000},
    party2 = {false, 1, 94, 122, 1220},
    party3 = {false, 0, 75, 82, 820},
    party4 = {false, 0, 60, 78, 780},
    partypet4 = {false, 0, 38, 42, 420}
}
local inRaid, groupSize, partySize = false, 5, 4
local threatQueries = 0
local api = {
    issecretvalue = IsSecret,
    UnitExists = function(token) return units[token] ~= nil end,
    UnitCanAttack = function(_, token) return units[token] and units[token].hostile == true end,
    UnitIsPlayer = function(token) return units[token] and units[token].player == true end,
    UnitIsDeadOrGhost = function(token) return units[token] and units[token].dead == true end,
    UnitIsFriend = function(_, token) return units[token] and units[token].friendly == true end,
    UnitIsUnit = function(a,b) return a == b or (units[a] and units[b] and rawequal(units[a], units[b])) end,
    UnitName = function(token) return units[token] and units[token].name end,
    IsInRaid = function() return inRaid end,
    GetNumGroupMembers = function() return groupSize end,
    GetNumSubgroupMembers = function() return partySize end,
    UnitDetailedThreatSituation = function(unit, enemy)
        threatQueries = threatQueries + 1
        assert(enemy == "target" or enemy == "targettarget", "enemy token")
        if threats[unit] then return table.unpack(threats[unit], 1, 5) end
    end
}
local snapshot = addon.BuildSnapshot(api, 4)
assert(snapshot.enemyToken == "target" and snapshot.enemyName == "Enemy")
assert(snapshot.aggroHolder == "Tank", "actual holder, not highest raw threat")
assert(snapshot.rows[1].token == "party2" and snapshot.rows[1].barFraction == 1)
assert(snapshot.rows[4].token == "player" and snapshot.rows[4].rank == 6, "own row pinned with actual rank")
assert(addon.FormatPullPercent(snapshot.rows[1]) == "94%")
assert(addon.FormatPullPercent(snapshot.rows[2]) == "AGGRO")
assert(snapshot.total == 6, "includes accessible pet")

units.target = {name = "Friendly tank", friendly = true, player = true}
snapshot = addon.BuildSnapshot(api, 7)
assert(snapshot.enemyToken == "targettarget", "healer target-of-target")
units.target = {name = "Enemy player", hostile = true, player = true}
assert(addon.SelectEnemy(api) == nil, "no PvP enemy threat assumption")
units.target = {name = "Dead enemy", hostile = true, dead = true}
assert(addon.SelectEnemy(api) == nil, "dead enemy ignored")
units.target = nil
assert(addon.BuildSnapshot(api, 7).message:find("Select an enemy", 1, true))
units.target = {name = secret, hostile = true}
assert(addon.BuildSnapshot(api, 7).enemyName == "Selected enemy", "secret name guarded")

threats.party2 = {false, 0, secret, secret, secret}
snapshot = addon.BuildSnapshot(api, 7)
assert(snapshot.restrictedCount == 1 and snapshot.total == 5, "secret raw threat omitted")
threats.party2 = {secret, secret, secret, 100, 200}
snapshot = addon.BuildSnapshot(api, 7)
assert(snapshot.restrictedCount == 1 and snapshot.total == 6, "partial data retained")
assert(addon.FormatPullPercent(snapshot.rows[#snapshot.rows]) == "—", "restricted scaled value not invented")
threats.party1, threats.party2, threats.party3, threats.party4, threats.partypet4 = nil,nil,nil,nil,nil
threats.player = {secret, secret, secret, secret, secret}
snapshot = addon.BuildSnapshot(api, 7)
assert(#snapshot.rows == 0 and snapshot.message:find("restricted", 1, true))
threats.player = nil
snapshot = addon.BuildSnapshot(api, 7)
assert(#snapshot.rows == 0 and snapshot.message:find("No threat data", 1, true))

-- Raid aliases for the local player/pet are not counted twice.
inRaid, groupSize = true, 3
units.raid1 = units.player
units.pet = {name = "Own pet"}
units.raidpet1 = units.pet
units.raid2 = units.party1
units.raid3 = units.party2
local roster = addon.CollectGroupUnits(api)
assert(#roster == 4, "player and pet deduplicated against raid aliases")
local settings = addon.NormalizeSettings({enabled = false, combatOnly = true, x = math.huge, y = 10})
assert(not settings.enabled and settings.combatOnly and settings.x == nil and settings.y == 10)
assert(addon.NormalizeSettings(nil).enabled, "enabled by default")

-- Mock frame methods so the actual runtime files are parsed and exercised
-- without pretending to test Blizzard's live widget or threat behavior.
local frames = {}
local function MakeRegion()
    local region = { shown = true, scripts = {}, events = {}, text = "" }
    local methods = {
        SetScript = function(self, event, callback) self.scripts[event] = callback end,
        RegisterEvent = function(self, event) self.events[event] = true end,
        UnregisterEvent = function(self, event) self.events[event] = nil end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        SetText = function(self, text) self.text = text end,
        GetCenter = function() return 500, 300 end,
        SetHeight = function(self, height) self.height = height end,
        SetWidth = function(self, width) self.width = width end,
        CreateTexture = function() return MakeRegion() end,
        CreateFontString = function() return MakeRegion() end,
    }
    return setmetatable(region, {__index = function(_, key)
        return methods[key] or function() end
    end})
end
UIParent = MakeRegion()
CreateFrame = function()
    local region = MakeRegion()
    frames[#frames + 1] = region
    return region
end
local live = {}
for key, value in pairs(api) do _G[key] = value end
local combat = false
UnitAffectingCombat = function() return combat end
InCombatLockdown = function() return combat end
SlashCmdList = {}
CWThreatMeterSettings = nil
local getters, setters = {}, {}
Settings = {
    VarType = {Boolean = "boolean"},
    RegisterVerticalLayoutCategory = function(name)
        assert(name == "Threat Meter")
        return { GetID = function() return 111 end }
    end,
    RegisterProxySetting = function(category, id, type, name, default, getter, setter)
        getters[id], setters[id] = getter, setter
        return {id = id}
    end,
    CreateCheckbox = function() end,
    RegisterAddOnCategory = function() live.category = true end,
    NotifyUpdate = function() end,
    OpenToCategory = function(id) live.opened = id end,
}
assert(loadfile("ThreatMeter/UI.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Options.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Main.lua"))("ThreatMeter", addon)
local eventFrame = frames[1]
local function Fire(event, argument)
    assert(eventFrame.events[event], "registered event")
    eventFrame.scripts.OnEvent(eventFrame, event, argument)
end
Fire("ADDON_LOADED", "ThreatMeter")
assert(live.category and SLASH_CWTHREATMETER1 == "/threatmeter")
Fire("PLAYER_ENTERING_WORLD")
local window = frames[2]
assert(window:IsShown())
threats.player = {false, 0, 40, 45, 400}
threats.raid2 = {true, 3, 100, 100, 1000}
Fire("PLAYER_TARGET_CHANGED")
assert(window.height == 108 + 2 * 25, "populated rows rendered")
local command = SlashCmdList.CWTHREATMETER
command("hide")
assert(not window:IsShown() and not getters.CWThreatMeter_Enabled())
local priorQueryCount = threatQueries
window.scripts.OnUpdate(window, 0.6)
assert(threatQueries == priorQueryCount, "hidden window performs no threat queries")
command("show")
assert(window:IsShown() and getters.CWThreatMeter_Enabled())
setters.CWThreatMeter_CombatOnly(true)
assert(not window:IsShown(), "combat-only hides")
combat = true
Fire("PLAYER_REGEN_DISABLED")
assert(window:IsShown(), "combat-only shows in combat")
window.scripts.OnUpdate(window, 0.6)
combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(not window:IsShown(), "combat-only hides after combat")
command("options")
assert(live.opened == 111)
command("reset")
assert(CWThreatMeterSettings.x == nil and CWThreatMeterSettings.y == nil)
print("PASS: core threat, restricted values, roster, UI frame mock, settings and visibility fixtures")
