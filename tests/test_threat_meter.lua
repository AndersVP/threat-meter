-- Run from project root: lua tests/test_threat_meter.lua
local addon = {}
assert(loadfile("ThreatMeter/Core.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Integration.lua"))("ThreatMeter", addon)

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
    UnitClass = function(token) return "Priest", token == "player" and "PRIEST" or "WARRIOR" end,
    IsInRaid = function() return inRaid end,
    GetNumGroupMembers = function() return groupSize end,
    GetNumSubgroupMembers = function() return partySize end,
    UnitDetailedThreatSituation = function(unit, enemy)
        threatQueries = threatQueries + 1
        assert(enemy == "target" or enemy == "targettarget", "enemy token")
        if threats[unit] then return table.unpack(threats[unit], 1, 5) end
    end
}
local snapshot = addon.BuildSnapshot(api)
local visible, offset, maximum = addon.VisibleRows(snapshot, 4, 0)
assert(snapshot.enemyToken == "target" and snapshot.enemyName == "Enemy")
assert(snapshot.aggroHolder == "Tank", "actual holder, not highest raw threat")
assert(snapshot.rows[1].token == "party2" and snapshot.rows[1].barFraction == 1)
assert(visible[4].token == "player" and visible[4].rank == 6, "own row pinned with actual rank")
assert(snapshot.rows[6].classToken == "PRIEST", "readable class token")
assert(visible[1].token == "party2" and offset == 0 and maximum == 2)
local last = addon.VisibleRows(snapshot, 4, 99)
assert(last[4].token == "player" and last[3].token == "partypet4", "last readable participant reachable")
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
assert(settings.width == 325 and settings.visibleRows == 7 and settings.dockIndex == nil, "old saved settings migrate")
local bounded = addon.NormalizeSettings({width = 900, visibleRows = -4, dockIndex = 99})
assert(bounded.width == 650 and bounded.visibleRows == 3 and bounded.dockIndex == nil)
assert(addon.NormalizeSettings({dockIndex = 2}).dockIndex == 2)

-- A complete 40-player raid plus 40 pets is retained and can be scrolled.
groupSize = 40
for index = 1, 40 do
    units["raid" .. index] = index == 1 and units.player or {name = "Raider " .. index}
    units["raidpet" .. index] = index == 1 and units.pet or {name = "Pet " .. index}
    threats["raid" .. index] = {false, 0, index, 100, 10000 + index}
    threats["raidpet" .. index] = {false, 0, index, 100, 1000 + index}
end
threats.player = {false, 0, 40, 100, 42}
threats.pet = {false, 0, 40, 100, 43}
snapshot = addon.BuildSnapshot(api)
assert(snapshot.total == 80 and #snapshot.rows == 80, "full 40-player raid with pets")
local seen = {}
for position = 0, 80 do
    local page, _, maximum = addon.VisibleRows(snapshot, 7, position)
    assert(#page == 7 and page[7].token == "player", "self pinned while scrolling")
    for _, row in ipairs(page) do seen[row.token] = true end
    if position == maximum then break end
end
local seenCount = 0
for _ in pairs(seen) do seenCount = seenCount + 1 end
assert(seenCount == 80, "every readable participant reachable")
-- With no readable player data the whole viewport remains scrollable.
threats.player = {secret, secret, secret, secret, secret}
snapshot = addon.BuildSnapshot(api)
local page, _, maxOffset = addon.VisibleRows(snapshot, 7, 100)
assert(#page == 7 and maxOffset == 72 and page[7].rank == 79)
groupSize = 3
for index = 1, 40 do
    threats["raid" .. index] = nil
    threats["raidpet" .. index] = nil
    units["raidpet" .. index] = nil
end
threats.player, threats.pet = nil, nil

-- Dock placement fits below/above or to the side and stays onscreen.
local x,y = addon.DockPosition(100, 400, 400, 600, 300, 200, 1200, 800)
assert(x == 100 and y == 396)
x,y = addon.DockPosition(100, 40, 400, 600, 300, 150, 1200, 800)
assert(x == 100 and y == 754)
x,y = addon.DockPosition(10, 40, 400, 700, 300, 400, 1200, 800)
assert(x == 404 and y == 700)

-- Mock frame methods so the actual runtime files are parsed and exercised
-- without pretending to test Blizzard's live widget or threat behavior.
local frames = {}
local function MakeRegion(kind, parent)
    local region = { shown = true, scripts = {}, events = {}, text = "", kind = kind, parent = parent, width = 300, height = 100 }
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
        GetHeight = function(self) return self.height end,
        GetWidth = function(self) return self.width end,
        GetParent = function(self) return self.parent end,
        SetSize = function(self, width, height)
            local changed = width ~= self.width or height ~= self.height
            self.width, self.height = width, height
            if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, width, height) end
        end,
        SetPoint = function(self, ...) self.point = {...} end,
        ClearAllPoints = function(self) self.point = nil end,
        SetValue = function(self, value)
            self.value = value
            if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, value) end
        end,
        SetMinMaxValues = function(self, minimum, maximum)
            self.minimum, self.maximum = minimum, maximum
        end,
        GetEffectiveScale = function() return 1 end,
        GetLeft = function() return 0 end,
        GetBottom = function() return 0 end,
        SetWidth = function(self, width) self.width = width end,
        CreateTexture = function() return MakeRegion() end,
        CreateFontString = function() return MakeRegion() end,
    }
    return setmetatable(region, {__index = function(_, key)
        return methods[key] or function() end
    end})
end
UIParent = MakeRegion()
UIParent:SetSize(1200, 800)
CreateFrame = function(kind, _, parent)
    local region = MakeRegion(kind, parent)
    frames[#frames + 1] = region
    return region
end
local live = {}
RAID_CLASS_COLORS = {PRIEST={r=1,g=1,b=1}, WARRIOR={r=0.78,g=0.61,b=0.43}}
CLASS_ICON_TCOORDS = {PRIEST={0,0.25,0,0.25}, WARRIOR={0.25,0.5,0,0.25}}
Menu = nil
local registrationCount, menuCallback = 0, nil
local nativeVisible, nativeBottom = true, 400
DamageMeterSessionWindow1 = {
    GetName = function() return "DamageMeterSessionWindow1" end,
    IsVisible = function() return nativeVisible end,
    GetLeft = function() return 100 end,
    GetBottom = function() return nativeBottom end,
    GetRight = function() return 410 end,
    GetTop = function() return nativeBottom + 200 end,
    GetEffectiveScale = function() return 1 end,
}
local owner = {GetParent = function() return DamageMeterSessionWindow1 end}
local function MenuNode()
    local node = { children = {} }
    function node:CreateButton(label, callback)
        local child = MenuNode()
        child.callback = callback
        self.children[label] = child
        return child
    end
    return node
end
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
assert(eventFrame.events.ADDON_LOADED, "waits for the menu API")
Menu = {ModifyMenu = function(tag, callback)
    assert(tag == "MENU_DAMAGE_METER_WINDOW_TRACKED_TYPE")
    registrationCount = registrationCount + 1
    menuCallback = callback
end}
Fire("ADDON_LOADED", "Blizzard_Menu")
assert(registrationCount == 1 and not eventFrame.events.ADDON_LOADED)
local root = MenuNode()
menuCallback(owner, root)
local submenu = root.children.Threat
assert(submenu and submenu.children["Show docked"] and submenu.children["Show floating"] and submenu.children.Hide)
local unknownRoot = MenuNode()
menuCallback({}, unknownRoot)
assert(not unknownRoot.children.Threat.children["Show docked"] and unknownRoot.children.Threat.children["Show floating"])
Fire("PLAYER_ENTERING_WORLD")
local window = frames[2]
assert(window:IsShown())
threats.player = {false, 0, 40, 45, 400}
threats.raid2 = {true, 3, 100, 100, 1000}
Fire("PLAYER_TARGET_CHANGED")
assert(window.height == 108 + 2 * 25, "populated rows rendered")
local command = SlashCmdList.CWTHREATMETER
submenu.children["Show docked"].callback()
assert(CWThreatMeterSettings.dockIndex == 1 and window.point[1] == "TOPLEFT" and window.point[5] == 396)
nativeBottom = 420
window.scripts.OnUpdate(window, 0.6)
assert(window.point[5] == 416, "dock follows the native meter")
nativeVisible = false
window.scripts.OnUpdate(window, 0.6)
assert(window.point[1] == "BOTTOMRIGHT", "floating fallback when native window is absent")
nativeVisible = true
window.scripts.OnUpdate(window, 0.6)
assert(window.point[1] == "TOPLEFT", "reattaches when native window returns")
submenu.children["Show floating"].callback()
assert(not CWThreatMeterSettings.dockIndex and window.point[1] == "BOTTOMRIGHT")
-- Simulate resizing, then a group larger than the chosen viewport.
local resize, slider
for _, frame in ipairs(frames) do
    if frame.scripts.OnMouseDown and frame.scripts.OnMouseUp then resize = frame end
    if frame.kind == "Slider" then slider = frame end
end
assert(resize and slider and not slider:IsShown())
resize.scripts.OnMouseDown(resize, "LeftButton")
window:SetSize(400, 108 + 3 * 25)
resize.scripts.OnMouseUp(resize, "LeftButton")
assert(CWThreatMeterSettings.width == 400 and CWThreatMeterSettings.visibleRows == 3)
groupSize = 10
for index = 2, 10 do threats["raid" .. index] = {false,0,50,100,10000+index} end
Fire("GROUP_ROSTER_UPDATE")
assert(slider:IsShown() and slider.maximum == 7, "scrollbar appears only when necessary")
local beforeScrollQueries = threatQueries
window.scripts.OnMouseWheel(window, -1)
assert(slider.value == 1 and threatQueries == beforeScrollQueries, "scrolling reuses snapshot")
slider:SetValue(7)
assert(slider.value == 7)
Fire("PLAYER_TARGET_CHANGED")
assert(slider.value == 0, "target change resets scroll")
groupSize = 3
Fire("GROUP_ROSTER_UPDATE")
assert(not slider:IsShown(), "scrollbar disappears when no longer needed")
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
print("PASS: core, 40-player raid + pets, scroll/pin, menu/docking, resizing, settings, visibility and secret-value fixtures")
