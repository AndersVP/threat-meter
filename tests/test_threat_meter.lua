-- Run from project root: lua tests/test_threat_meter.lua
local addon = {}
assert(loadfile("ThreatMeter/Core.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Multi.lua"))("ThreatMeter", addon)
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
    player = {name = "Healer", friendly = true, player = true}, party1 = {name = "Tank", friendly = true, player = true, role = "TANK"},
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
local lastQueriedEnemy
local multiThreats, plateTokens = {}, {}
local api = {
    issecretvalue = IsSecret,
    GetNamePlates = function()
        local plates = {}
        for _, token in ipairs(plateTokens) do
            plates[#plates+1] = {GetUnit=function() return token end}
        end
        return plates
    end,
    UnitExists = function(token) return units[token] ~= nil end,
    UnitCanAttack = function(_, token) return units[token] and units[token].hostile == true end,
    UnitIsPlayer = function(token) return units[token] and units[token].player == true end,
    UnitIsDeadOrGhost = function(token) return units[token] and units[token].dead == true end,
    UnitIsFriend = function(_, token) return units[token] and units[token].friendly == true end,
    UnitIsUnit = function(a,b) return a == b or (units[a] and units[b] and rawequal(units[a], units[b])) end,
    UnitName = function(token) return units[token] and units[token].name end,
    GetRaidTargetIndex = function(token) return units[token] and units[token].marker end,
    UnitGUID = function(token) return units[token] and units[token].guid end,
    UnitGroupRolesAssigned = function(token) return units[token] and units[token].role end,
    GetPartyAssignment = function(role, token) return role == "MAINTANK" and units[token] and units[token].mainTank == true end,
    UnitClass = function(token) return "Priest", token == "player" and "PRIEST" or "WARRIOR" end,
    IsInRaid = function() return inRaid end,
    GetNumGroupMembers = function() return groupSize end,
    GetNumSubgroupMembers = function() return partySize end,
    UnitDetailedThreatSituation = function(unit, enemy)
        threatQueries = threatQueries + 1
        assert(units[enemy] and units[enemy].hostile, "enemy token")
        lastQueriedEnemy = enemy
        local states = multiThreats[enemy]
        if enemy == "target" and not states then
            for token, candidate in pairs(multiThreats) do
                if rawequal(units.target, units[token]) then states = candidate break end
            end
        end
        local state = states and states[unit] or threats[unit]
        if state then return table.unpack(state, 1, 5) end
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
assert(last[4].token == "player" and last[1].token == "party1" and last[3].token == "partypet4", "tank and self retained, sorted by true rank")
for _, page in ipairs({visible, last}) do
    for i = 2, #page do assert(page[i - 1].rank < page[i].rank, "descending threat order on each page") end
end
assert(addon.FormatPullPercent(snapshot.rows[1]) == "94%")
assert(addon.FormatPullPercent(snapshot.rows[2]) == "AGGRO")
assert(snapshot.total == 6, "includes accessible pet")

-- Hide pets from ranking, but preserve confirmed pet aggro in the header.
threats.party1[1], threats.partypet4[1] = false, true
local playersOnly = addon.BuildSnapshot(api, {showPets = false})
assert(playersOnly.total == 5 and playersOnly.aggroHolder == "Wolf (pet)" and not playersOnly.aggroRow)
for _, row in ipairs(playersOnly.rows) do assert(not row.isPet) end
threats.party1[1] = true
assert(addon.BuildSnapshot(api).multipleHolders, "multiple reported holders are not arbitrarily selected")
threats.partypet4[1] = false
assert(addon.BuildSnapshot(api).aggroRow.token == "party1")

-- Healer focus and assigned-tank tracking. Neither mode falls back to the
-- selected target when its own target is unavailable or ambiguous.
local focusMode, tankMode = {sourceMode = addon.Source.Focus}, {sourceMode = addon.Source.Tank}
units.focus = units.party1
units.focustarget = {name = "Focus enemy", hostile = true, guid = "focus-1"}
units.party1target = {name = "Tank enemy", hostile = true, guid = "tank-1"}
snapshot = addon.BuildSnapshot(api, focusMode)
assert(snapshot.enemyToken == "focustarget" and snapshot.enemyKey == "focus-1" and snapshot.sourceLabel == "Focus")
units.focus = {name = "Focused enemy", hostile = true, guid = secret}
assert(addon.BuildSnapshot(api, focusMode).enemyToken == "focus", "direct hostile focus")
units.focus = nil
local beforeInvalid = threatQueries
assert(addon.BuildSnapshot(api, focusMode).message:find("Set focus", 1, true))
assert(threatQueries == beforeInvalid, "no fallback threat queries")
snapshot = addon.BuildSnapshot(api, tankMode)
assert(snapshot.enemyToken == "party1target" and snapshot.enemyName == "Tank enemy")
units.party2.friendly, units.party2.role = true, "TANK"
units.party2target = {name = "Second tank enemy", hostile = true}
beforeInvalid = threatQueries
assert(addon.BuildSnapshot(api, tankMode).message:find("Multiple tanks", 1, true))
assert(threatQueries == beforeInvalid)
units.focus = units.party2
assert(addon.BuildSnapshot(api, tankMode).enemyToken == "party2target", "focus disambiguates assigned tanks")
units.party1.mainTank = true
assert(addon.BuildSnapshot(api, tankMode).enemyToken == "party1target", "explicit main tank takes precedence")
units.party1.mainTank, units.party1.role, units.party2.role = nil, secret, nil
beforeInvalid = threatQueries
assert(addon.BuildSnapshot(api, tankMode).message:find("No readable tank", 1, true))
assert(threatQueries == beforeInvalid, "restricted role is not guessed")
units.party1.role = "TANK"
units.party1target = nil
assert(addon.BuildSnapshot(api, tankMode).message:find("no readable enemy", 1, true))
units.focus, units.focustarget, units.party2target = nil, nil, nil

-- Warning levels use only the readable scaled percent and explicit aggro.
local warningSettings = addon.NormalizeSettings(nil)
assert(warningSettings.warningAt == 80 and warningSettings.dangerAt == 95)
assert(addon.WarningLevel({pullPercent = 79}, warningSettings) == "normal")
assert(addon.WarningLevel({pullPercent = 80}, warningSettings) == "warning")
assert(addon.WarningLevel({pullPercent = 95}, warningSettings) == "danger")
assert(addon.WarningLevel({isTanking = true, pullPercent = 100}, warningSettings) == "aggro")
assert(addon.WarningLevel({}, warningSettings) == "unavailable")
addon.SetThreshold(warningSettings, "warningAt", 70)
addon.SetThreshold(warningSettings, "dangerAt", 85)
assert(addon.WarningLevel({pullPercent = 72}, warningSettings) == "warning")
assert(addon.WarningLevel({pullPercent = 88}, warningSettings) == "danger")
addon.SetThreshold(warningSettings, "warningAt", 100)
assert(warningSettings.warningAt == 95 and warningSettings.dangerAt == 100, "warning adjusts danger")
addon.SetThreshold(warningSettings, "dangerAt", 10)
assert(warningSettings.warningAt == 5 and warningSettings.dangerAt == 10, "danger adjusts warning")
local invalid = addon.NormalizeSettings({sourceMode = 99, showPets = 1, warningAt = 98, dangerAt = 50})
assert(invalid.sourceMode == addon.Source.Target and invalid.showPets and invalid.warningAt == 45 and invalid.dangerAt == 50)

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
local hiddenName = addon.BuildSnapshot(api, 7)
assert(hiddenName.enemyName == "Unknown enemy" and rawequal(hiddenName.nativeName.value, secret), "secret name guarded and opaque for display")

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
assert(settings.sourceMode == addon.Source.Target and settings.showPets and settings.warningAt == 80 and settings.dangerAt == 95, "new settings defaults")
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
threats.raid40[1] = true
threats.pet = {false, 0, 40, 100, 43}
snapshot = addon.BuildSnapshot(api)
assert(snapshot.total == 80 and #snapshot.rows == 80, "full 40-player raid with pets")
local seen = {}
for position = 0, 80 do
    local page, _, maximum = addon.VisibleRows(snapshot, 7, position)
    assert(#page == 7 and page[7].token == "player" and page[1].token == "raid40", "self and aggro holder retained while scrolling")
    for i = 2, #page do assert(page[i - 1].rank < page[i].rank, "viewport is always sorted") end
    for _, row in ipairs(page) do seen[row.token] = true end
    if position == maximum then break end
end
local seenCount = 0
for _ in pairs(seen) do seenCount = seenCount + 1 end
assert(seenCount == 80, "every readable participant reachable")
local filteredRaid = addon.BuildSnapshot(api, {showPets = false})
assert(filteredRaid.total == 40 and #filteredRaid.rows == 40 and filteredRaid.aggroRow.token == "raid40")
-- With no readable player data the whole viewport remains scrollable.
threats.player = {secret, secret, secret, secret, secret}
snapshot = addon.BuildSnapshot(api)
local page, _, maxOffset = addon.VisibleRows(snapshot, 7, 100)
assert(#page == 7 and maxOffset == 72 and page[7].rank == 79 and page[1].token == "raid40")
groupSize = 3
for index = 1, 40 do
    threats["raid" .. index] = nil
    threats["raidpet" .. index] = nil
    units["raidpet" .. index] = nil
end
threats.player, threats.pet = nil, nil

-- Mock frame methods so the actual runtime files are parsed and exercised
-- without pretending to test Blizzard's live widget or threat behavior.
local frames, regions = {}, {}
local rejectNativePresentation = false
local function MakeRegion(kind, parent)
    local region = { shown = true, scripts = {}, events = {}, text = "", kind = kind, parent = parent, width = 300, height = 100 }
    local methods = {
        SetScript = function(self, event, callback) self.scripts[event] = callback end,
        RegisterEvent = function(self, event) self.events[event] = true end,
        UnregisterEvent = function(self, event) self.events[event] = nil end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
        IsShown = function(self) return self.shown end,
        IsVisible = function(self)
            local p = rawget(self, "parent")
            return self.shown and (not p or p:IsVisible())
        end,
        SetParent = function(self, parent) self.parent = parent end,
        GetFrameStrata = function() return "MEDIUM" end,
        GetFrameLevel = function() return 5 end,
        SetAllPoints = function(self, relative) self.allPoints = relative end,
        HookScript = function(self, event, callback) self.scripts[event] = callback end,
        GetText = function(self) return self.text end,
        SetText = function(self, text)
            if rejectNativePresentation and IsSecret(text) then error("native text rejected") end
            self.text = text
        end,
        SetTexture = function(self, file) self.texture = file end,
        SetTexCoord = function(self, ...) self.coords = {...}; self.cell = nil end,
        SetSpriteSheetCell = function(self, cell, rows, columns)
            if rejectNativePresentation and IsSecret(cell) then error("native marker rejected") end
            self.cell, self.sheetRows, self.sheetColumns = cell, rows, columns
        end,
        EnableMouse = function(self, value) self.mouseEnabled = value end,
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
        SetPoint = function(self, ...)
            self.point = {...}
            if self.point[1] == "TOPRIGHT" and type(self.point[2]) == "table" and self.kind == "Frame" then
                self:SetSize(self.point[2]:GetWidth(), self:GetHeight())
            end
        end,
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
        GetTop = function(self) return rawget(self, "top") or 600 end,
        SetWidth = function(self, width) self.width = width end,
        CreateTexture = function(self)
            local region = MakeRegion("Texture", self)
            regions[#regions+1] = region
            return region
        end,
        CreateFontString = function(self)
            local region = MakeRegion("FontString", self)
            regions[#regions+1] = region
            return region
        end,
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
local menuMutations = 0
Menu = {ModifyMenu = function() menuMutations = menuMutations + 1; error("native menu must never be extended") end}
local function NativeMeter(index)
    local native = MakeRegion("Native", UIParent)
    native.name = "DamageMeterSessionWindow" .. index
    native.nativeType = "Healing"
    native.editing, native.minimized, native.nonInteractive = false, false, false
    native.container = MakeRegion("Container", native)
    native.container:SetSize(400, 232)
    native.header = MakeRegion("Header", native)
    native.header:SetSize(400, 32)
    native.dropdown = MakeRegion("Dropdown", native)
    native.typeName = MakeRegion("FontString", native.dropdown)
    native.typeName:SetText("Healing Done")
    native.typeName.font, native.typeName.color = "GameFontNormalMed1", {1, 0.82, 0}
    native.GetName = function(self) return self.name end
    native.GetMinimizeContainer = function(self) return self.container end
    native.GetHeader = function(self) return self.header end
    native.GetDamageMeterTypeDropdown = function(self) return self.dropdown end
    native.GetDamageMeterTypeName = function(self) return self.typeName end
    native.IsEditing = function(self) return self.editing end
    native.IsMinimized = function(self) return self.minimized end
    native.IsNonInteractive = function(self) return self.nonInteractive end
    native.SetDamageMeterType = function(self, kind) self.nativeType = kind; self.typeName:SetText(kind) end
    native.SetIsEditing = function(self, value) self.editing = value end
    native.SetMinimized = function(self, value)
        self.minimized = value
        self.container.shown = not value
    end
    native.SetNonInteractive = function(self, value) self.nonInteractive = value end
    return native
end
-- Emulate Blizzard's post-hook behavior in the fixture; production code
-- invokes the real hooksecurefunc without replacing any method.
local hookCount = 0
hooksecurefunc = function(object, method, callback)
    local original = object[method]
    assert(type(original) == "function")
    hookCount = hookCount + 1
    object[method] = function(...)
        original(...)
        callback(...)
    end
end
DamageMeterSessionWindow1 = NativeMeter(1)
local native = DamageMeterSessionWindow1
-- Simulated owner-driven native creation. No addon creates a native session.
DamageMeter = {SetupSessionWindow=function(_, index) _G["DamageMeterSessionWindow" .. index] = NativeMeter(index) end}
TargetFrame = MakeRegion("TargetFrame", UIParent)
TargetFrame.IsForbidden = function() return false end
for key, value in pairs(api) do _G[key] = value end
local targetPlate
C_NamePlate = {GetNamePlates = api.GetNamePlates, GetNamePlateForUnit = function(unit, forbidden)
    assert(unit == "target" and forbidden == false)
    return targetPlate
end}
local combat = false
local clock, overallThreat
GetTime = function() return clock end
UnitThreatSituation = function(unit, enemy)
    if unit == "player" and enemy == nil then return overallThreat end
end
UnitAffectingCombat = function() return combat end
InCombatLockdown = function() return combat end
SlashCmdList = {}
CWThreatMeterSettings = nil
local getters, setters, controls, notifications = {}, {}, {}, {}
Settings = {
    VarType = {Boolean = "boolean", Number = "number"},
    RegisterVerticalLayoutCategory = function(name)
        assert(name == "Threat Meter")
        return { GetID = function() return 111 end }
    end,
    RegisterProxySetting = function(category, id, type, name, default, getter, setter)
        getters[id], setters[id] = getter, setter
        return {id = id}
    end,
    CreateCheckbox = function(_,setting) controls[setting.id] = "checkbox" end,
    CreateControlTextContainer = function()
        local options = {}
        return {Add = function(_, value, label) options[value] = label end, GetData = function() return options end}
    end,
    CreateDropdown = function(_,setting,getOptions)
        controls[setting.id] = getOptions()
    end,
    CreateSliderOptions = function(minimum, maximum, step) return {minimum = minimum, maximum = maximum, step = step} end,
    CreateSlider = function(_,setting,options) controls[setting.id] = options end,
    RegisterAddOnCategory = function() live.category = true end,
    NotifyUpdate = function(id) notifications[id] = true end,
    OpenToCategory = function(id) live.opened = id end,
}
assert(loadfile("ThreatMeter/TargetBar.lua"))("ThreatMeter", addon)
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
assert(controls.CWThreatMeter_ShowPets == "checkbox")
assert(controls.CWThreatMeter_TargetThreatBar == "checkbox" and getters.CWThreatMeter_TargetThreatBar())
setters.CWThreatMeter_TargetThreatBar(false)
assert(not getters.CWThreatMeter_TargetThreatBar())
setters.CWThreatMeter_TargetThreatBar(true)
assert(controls.CWThreatMeter_SourceMode[addon.Source.Focus] == "Focus")
assert(controls.CWThreatMeter_OverviewRole[addon.OverviewRole.Tank] == "Tank control")
assert(controls.CWThreatMeter_WarningAt.step == 5 and controls.CWThreatMeter_DangerAt.maximum == 100)
setters.CWThreatMeter_WarningAt(65)
setters.CWThreatMeter_DangerAt(85)
assert(getters.CWThreatMeter_WarningAt() == 65 and getters.CWThreatMeter_DangerAt() == 85)
setters.CWThreatMeter_WarningAt(95)
assert(getters.CWThreatMeter_DangerAt() == 100 and notifications.CWThreatMeter_DangerAt)
setters.CWThreatMeter_DangerAt(75)
assert(getters.CWThreatMeter_WarningAt() == 70 and notifications.CWThreatMeter_WarningAt)
setters.CWThreatMeter_ShowPets(false)
assert(not getters.CWThreatMeter_ShowPets())
setters.CWThreatMeter_ShowPets(true)
assert(controls.CWThreatMeter_TargetFrameThreat == "checkbox" and getters.CWThreatMeter_TargetFrameThreat())
assert(controls.CWThreatMeter_PlayerFrameThreat == "checkbox" and getters.CWThreatMeter_PlayerFrameThreat())
local function SelectorFor(nativeWindow, view)
    local mode = 0
    for _, item in ipairs(frames) do
        if item.kind == "Button" and item.parent == nativeWindow and item.scripts.OnClick then
            mode = mode + 1
            if mode == (view or addon.View.Single) then return item end
        end
    end
end
local function ClickSelector(nativeWindow, view)
    local button = assert(SelectorFor(nativeWindow, view), "independent selector exists")
    button.scripts.OnClick(button)
end
assert(SelectorFor(native) and SelectorFor(native, addon.View.Multi), "mode buttons on the existing meter, without modifying its dropdown")
assert(menuMutations == 0)
Fire("PLAYER_ENTERING_WORLD")
local window = frames[2]
assert(not window:IsShown(), "never opens on login")
assert(native.typeName.text == "Healing Done", "native label unchanged on login")
local stockFont, stockColor = native.typeName.font, native.typeName.color
units.target.name = "Enemy"
local selectedTitle = "Threat: " .. units.target.name
native.shown = false
local frameCount = #frames
SlashCmdList.CWTHREATMETER("show")
assert(not window:IsShown() and #frames == frameCount, "unavailable native window never opens a fallback")
native.shown = true
ClickSelector(native)
assert(window:IsShown() and native.typeName.text == selectedTitle, "native fontstring displays enemy")
assert(window.parent == native.container)
combat = true
Fire("PLAYER_REGEN_DISABLED")
ClickSelector(native)
assert(CWThreatMeterSettings.viewMode == addon.View.Single and native.typeName.text == selectedTitle)
combat = false
Fire("PLAYER_REGEN_ENABLED")
ClickSelector(native, addon.View.Multi)
assert(CWThreatMeterSettings.viewMode == addon.View.Multi and native.typeName.text == "Threat Watch")
ClickSelector(native, addon.View.Multi)
assert(not window:IsShown() and native.typeName.text == "Healing Done")
ClickSelector(native)
assert(window:IsShown() and native.typeName.text == selectedTitle)
assert(native.nativeType == "Healing" and native.typeName.font == stockFont and native.typeName.color == stockColor,
    "only actual native title text changes; font/color/category intact")
threats.player = {false, 0, 40, 45, 400}
threats.raid2 = {true, 3, 100, 100, 1000}
Fire("PLAYER_TARGET_CHANGED")
assert(window.height == 200 and lastQueriedEnemy == "target", "native footprint is covered")
units.target.name = "New enemy"
Fire("PLAYER_TARGET_CHANGED")
assert(native.typeName.text == "Threat: New enemy")
units.target.name = selectedTitle:sub(9)
Fire("PLAYER_TARGET_CHANGED")
assert(native.typeName.text == selectedTitle)
units.target.name = secret
Fire("PLAYER_TARGET_CHANGED")
assert(native.typeName.text == "Threat", "opaque name is never written to native title")
units.target.name = selectedTitle:sub(9)
Fire("PLAYER_TARGET_CHANGED")
-- Settings/commands drive the live query source. Selected target changes do
-- not change the enemy while following focus.
units.focus = {name = "Focus mob", hostile = true, guid = "focus-live"}
setters.CWThreatMeter_SourceMode(addon.Source.Focus)
assert(lastQueriedEnemy == "focus" and native.typeName.text == "Threat: Focus mob")
Fire("PLAYER_TARGET_CHANGED")
assert(lastQueriedEnemy == "focus")
units.focus = nil
local beforeNoFocus = threatQueries
Fire("PLAYER_FOCUS_CHANGED")
assert(threatQueries == beforeNoFocus)
setters.CWThreatMeter_SourceMode(addon.Source.Target)
assert(lastQueriedEnemy == "target")
units.raid2.friendly, units.raid2.role = true, "TANK"
units.raid2target = {name = "Raid tank enemy", hostile = true}
setters.CWThreatMeter_SourceMode(addon.Source.Tank)
assert(lastQueriedEnemy == "raid2target")
setters.CWThreatMeter_SourceMode(addon.Source.Target)

local command = SlashCmdList.CWTHREATMETER
command("tank")
assert(lastQueriedEnemy == "raid2target")
command("target")
assert(lastQueriedEnemy == "target")
command("pets")
assert(not CWThreatMeterSettings.showPets)
command("pets")
assert(CWThreatMeterSettings.showPets)
command("warning 60")
command("danger 80")
assert(CWThreatMeterSettings.warningAt == 60 and CWThreatMeterSettings.dangerAt == 80)
-- Native category selection restores the original meter, even for
-- the same category, and no threat queries are made until reselected.
native:SetDamageMeterType("Damage")
assert(not window:IsShown() and native.typeName.text == "Damage" and native.nativeType == "Damage",
    "never restore the previous title over a new native category")
local inactiveQueries = threatQueries
window.scripts.OnUpdate(window, 0.6)
assert(inactiveQueries == threatQueries)
ClickSelector(native)
native:SetMinimized(true)
local minimizedQueries = threatQueries
window.scripts.OnUpdate(window, 0.6)
assert(not window:IsVisible() and native.typeName.text == selectedTitle and threatQueries == minimizedQueries)
native:SetMinimized(false)
assert(window:IsVisible())
native:SetIsEditing(true)
assert(not window:IsShown() and native.typeName.text == "Damage" and not SelectorFor(native):IsShown(), "native Edit Mode restored title and hid the selector")
native:SetIsEditing(false)
assert(window:IsShown() and native.typeName.text == selectedTitle)
native:SetNonInteractive(true)
assert(not window.mouseEnabled and not SelectorFor(native):IsShown())
native:SetNonInteractive(false)
assert(window.mouseEnabled and SelectorFor(native):IsShown())
-- A second native window is created by the game, only then can its
-- own menu choose threat. No new addon window or hook duplication.
DamageMeter:SetupSessionWindow(2)
local secondary = DamageMeterSessionWindow2
ClickSelector(secondary)
assert(window.parent == secondary.container and native.typeName.text == "Damage"
    and secondary.typeName.text == selectedTitle and native.nativeType == "Damage" and secondary.nativeType == "Healing")
local repeatHooks = hookCount
ClickSelector(secondary)
assert(hookCount == repeatHooks, "one post-hook set per native window")
secondary.shown = false
secondary.scripts.OnHide(secondary)
assert(not window:IsShown() and secondary.typeName.text == "Healing Done", "deleted window restores native view; no float")
ClickSelector(native)
assert(window.parent == native.container)
local slider
for _, item in ipairs(frames) do
    if item.kind == "Slider" then slider = item end
end
assert(slider and not slider:IsShown())
local nativeOriginalHeight = native.container.height
native.container:SetSize(400, 138)
local nativeSmallHeight = native.container.height
groupSize = 10
for index = 2, 10 do threats["raid" .. index] = {false,0,50,100,10000+index} end
Fire("GROUP_ROSTER_UPDATE")
assert(not slider:IsShown() and window.height >= 180 and native.container.height == nativeSmallHeight,
    "auto-expands addon body for ten readable players without resizing native container")
local function CountVisibleRows()
    local count = 0
    for _, item in ipairs(frames) do
        if item.parent == window and item.kind == "Button" and item.scripts.OnMouseWheel and item:IsVisible() then
            assert(item.height == 15, "compact row height")
            count = count + 1
        end
    end
    return count
end
assert(CountVisibleRows() == 10)
groupSize = 12
for index = 11, 12 do threats["raid" .. index] = {false,0,50,100,10000+index} end
Fire("GROUP_ROSTER_UPDATE")
assert(slider:IsShown() and slider.maximum == 2 and CountVisibleRows() == 10, "scroll after ten")
local beforeScrollQueries = threatQueries
window.scripts.OnMouseWheel(window, -1)
assert(slider.value == 1 and threatQueries == beforeScrollQueries, "scrolling reuses snapshot")
slider:SetValue(2)
assert(slider.value == 2)
Fire("PLAYER_TARGET_CHANGED")
assert(slider.value == 0, "target change resets scroll")
window.top = 130
Fire("GROUP_ROSTER_UPDATE")
assert(CountVisibleRows() < 10 and slider:IsShown(), "screen-edge fallback scrolls sooner")
window.top = 600
Fire("GROUP_ROSTER_UPDATE")
assert(CountVisibleRows() == 10)
native.container.height = secret
window.top = secret
Fire("GROUP_ROSTER_UPDATE")
assert(CountVisibleRows() == 10 and slider:IsShown(), "restricted geometry uses only last readable footprint")
native.container.height = nativeSmallHeight
window.top = 600
groupSize = 3
Fire("GROUP_ROSTER_UPDATE")
assert(not slider:IsShown() and window.height == nativeSmallHeight - 32, "shrinks back to native body footprint")
native.container:SetSize(400, nativeOriginalHeight)
Fire("GROUP_ROSTER_UPDATE")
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
assert(not window:IsShown(), "legacy command never opens floating panel")
-- Native menu opens multi view and keeps the selected dock. Click the
-- first overview row to inspect without any actual target change.
setters.CWThreatMeter_CombatOnly(false)
units.nameplate1 = {name="First mob", guid="mob-1", hostile=true, marker=8}
units.nameplate2 = {name=secret, guid=secret, hostile=true, marker=secret}
units.nameplate1target = units.player
units.target = units.nameplate1
units.targettarget = units.player
units.raid2target = nil
plateTokens = {"nameplate1","nameplate2"}
multiThreats.nameplate1 = {player={true,3,100,100,1000}}
multiThreats.nameplate2 = {player={false,1,90,100,900}}
command("multi")
assert(CWThreatMeterSettings.viewMode == addon.View.Multi and window.parent == native.container
    and native.typeName.text == "Threat Watch")
assert(window.height == 200 and CountVisibleRows() == 2, "compact overview uses existing native bounds")
local function VisibleRegion(predicate)
    for _, region in ipairs(regions) do
        if region:IsVisible() and predicate(region) then return region end
    end
end
assert(VisibleRegion(function(item) return item.kind == "FontString" and rawequal(item.text, secret) end),
    "restricted name is passed directly to native text display")
assert(VisibleRegion(function(item) return item.kind == "Texture" and rawequal(item.cell, secret)
    and item.sheetRows == 4 and item.sheetColumns == 4 end), "opaque raid marker goes directly to native widget")
assert(VisibleRegion(function(item) return item.kind == "Texture" and rawget(item, "texture") and item.texture:find("RaidTargetingIcons",1,true)
    and rawget(item, "coords") and item.coords[1] == 0.75 and item.coords[3] == 0.25 end), "readable skull icon")
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "First mob" end),
    "readable enemy name displayed")
rejectNativePresentation = true
window.scripts.OnUpdate(window, 0.6)
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "Unknown enemy" end),
    "unsupported native secret text degrades without error")
assert(not VisibleRegion(function(item) return item.kind == "Texture" and rawequal(item.cell, secret) end),
    "unsupported native secret marker hidden")
rejectNativePresentation = false
window.scripts.OnUpdate(window, 0.6)
units.nameplate1.marker = nil
Fire("RAID_TARGET_UPDATE")
window.scripts.OnUpdate(window, 0.6)
assert(not VisibleRegion(function(item) return item.kind == "Texture" and rawget(item, "coords") and item.coords[1] == 0.75 end),
    "removed marker no longer shown")
local function FirstClickableEnemy()
    for _, item in ipairs(frames) do
        if item.kind == "Button" and item.shown and item.mouseEnabled and item.scripts.OnMouseWheel and item.scripts.OnClick then
            return item
        end
    end
end
local first = FirstClickableEnemy()
assert(first, "overview click enabled")
first.scripts.OnClick(first)
assert(lastQueriedEnemy == "target" and units.target == units.nameplate1 and not FirstClickableEnemy(), "inspector uses confirmed selected alias and does not select enemy")
units.target = units.nameplate2
Fire("PLAYER_TARGET_CHANGED")
window.scripts.OnUpdate(window, 0.6)
assert(lastQueriedEnemy == "nameplate1", "selected target switch leaves GUID inspector on same enemy")
units.nameplate1 = nil
plateTokens = {"nameplate2"}
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
window.scripts.OnUpdate(window, 0.6)
assert(FirstClickableEnemy() and window.height == 200, "lost GUID returns to overview without resizing native window")
first = FirstClickableEnemy()
first.scripts.OnClick(first)
assert(not FirstClickableEnemy() and lastQueriedEnemy == "target", "visible token-only inspector uses confirmed selected alias")
Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
window.scripts.OnUpdate(window, 0.6)
assert(FirstClickableEnemy() and window.height == 200, "reused nameplate invalidates old inspection")
-- Multi also grows to ten compact enemies, and never modifies Blizzard's size.
native.container:SetSize(400, 138)
local expandedTokens = {"nameplate2"}
for index = 3, 11 do
    local token = "nameplate" .. index
    units[token] = {name="Mob " .. index, guid="multi-" .. index, hostile=true}
    multiThreats[token] = {player={false, 0, 40, 100, 400}}
    expandedTokens[#expandedTokens+1] = token
end
plateTokens = expandedTokens
window.scripts.OnUpdate(window, 0.6)
assert(CountVisibleRows() == 10 and not slider:IsShown() and window.height >= 180 and native.container.height == 138)
units.nameplate12 = {name="Mob 12", guid="multi-12", hostile=true}
multiThreats.nameplate12 = {player={false, 0, 40, 100, 400}}
plateTokens[#plateTokens+1] = "nameplate12"
window.scripts.OnUpdate(window, 0.6)
assert(CountVisibleRows() == 10 and slider:IsShown() and slider.maximum == 1, "multi scrolls only beyond ten")
plateTokens = {"nameplate2"}
for index = 3, 12 do units["nameplate" .. index], multiThreats["nameplate" .. index] = nil, nil end
window.scripts.OnUpdate(window, 0.6)
assert(not slider:IsShown() and window.height == 106, "multi shrinks to native footprint")
native.container:SetSize(400, 232)
window.scripts.OnUpdate(window, 0.6)
command("control")
assert(CWThreatMeterSettings.viewMode == addon.View.Multi and CWThreatMeterSettings.overviewRole == addon.OverviewRole.Tank)
command("hide")
local hidden = threatQueries
Fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
window.scripts.OnUpdate(window, 0.6)
assert(hidden == threatQueries, "hidden multi view performs no threat collection")
command("show")
command("single")
assert(CWThreatMeterSettings.viewMode == addon.View.Single and not FirstClickableEnemy())
-- A new nameplate feature never opens an independent meter, and can
-- operate while the native threat view is closed.
command("hide")
assert(not window:IsShown() and native.typeName.text == "Damage")
targetPlate = MakeRegion("Nameplate", UIParent)
targetPlate.IsForbidden = function() return false end
targetPlate.GetUnit = function() return "nameplate2" end
combat = true
Fire("PLAYER_REGEN_DISABLED")
assert(eventFrame.scripts.OnUpdate, "target bar ticker independent of meter")
local bar
for _, item in ipairs(frames) do
    if item.parent == targetPlate then bar = item end
end
assert(bar and bar:IsVisible() and not window:IsShown() and bar.mouseEnabled == false,
    "target bar is attached and noninteractive while native threat view is inactive")
command("bar")
assert(not getters.CWThreatMeter_TargetThreatBar() and not bar:IsShown() and eventFrame.scripts.OnUpdate)
local targetText
for _, item in ipairs(frames) do
    if item.kind == "Frame" and type(rawget(item, "point")) == "table" and item.point[2] == TargetFrame then targetText = item end
end
assert(targetText and targetText:IsVisible() and not targetText.mouseEnabled)
targetPlate = nil
eventFrame.scripts.OnUpdate(eventFrame, 0.25)
assert(targetText:IsVisible(), "target frame bar works without nameplates")
command("targetframe")
assert(not getters.CWThreatMeter_TargetFrameThreat() and not targetText:IsShown() and not eventFrame.scripts.OnUpdate)
combat = false
Fire("PLAYER_REGEN_ENABLED")
ClickSelector(native)
combat = true
Fire("PLAYER_REGEN_DISABLED")
native:SetDamageMeterType("Healing Done")
assert(not window:IsShown() and native.typeName.text == "Healing Done" and menuMutations == 0,
    "stock category can restore the native view during combat; no menu extension")
combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(menuMutations == 0)
-- End-to-end healer case: Watch + portrait, while the actual target
-- stays friendly and enemy nameplates are disabled. The two consumers
-- share the same half-second scan, including the native overall status.
PlayerFrame = MakeRegion("PlayerFrame", UIParent)
PlayerFrame.IsForbidden = function() return false end
PlayerName = MakeRegion("FontString", PlayerFrame)
PlayerName:SetSize(96, 12); PlayerName.top = 550
local personalHealth = MakeRegion("Health", PlayerFrame)
personalHealth:SetSize(124, 20); personalHealth.top = 537
PlayerFrame.PlayerFrameContent = {PlayerFrameContentMain={HealthBarsContainer=personalHealth}}
units.target, units.targettarget = units.player, nil
units.raid2target = {name="Tank's enemy",guid="healer-mob",hostile=true}
multiThreats.raid2target = {player={false,1,96,124,secret}}
plateTokens = {}
clock, overallThreat = 10, 1
Fire("PLAYER_ENTERING_WORLD")
command("watch")
assert(native.typeName.text == "Threat Watch" and CWThreatMeterSettings.overviewRole == addon.OverviewRole.Personal)
combat = true
clock = 11
local queriesBeforeCombat = threatQueries
Fire("PLAYER_REGEN_DISABLED")
assert(VisibleRegion(function(item) return item.kind == "FontString" and type(item.text) == "string" and item.text:find("Threat 96%%") ~= nil end),
    "personal bar shows the highest readable threat with friendly target")
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "96% !!" end))
assert(threatQueries - queriesBeforeCombat == 1, "both visible consumers use one per-enemy scan")
local shared = threatQueries
clock = 11.25
eventFrame.scripts.OnUpdate(eventFrame, 0.25)
window.scripts.OnUpdate(window, 0.6)
assert(shared == threatQueries, "cached scan shared by both displays")
clock, overallThreat = 11.5, 3
eventFrame.scripts.OnUpdate(eventFrame, 0.25)
window.scripts.OnUpdate(window, 0.6)
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "Threat AGGRO" end))
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "AGGRO · enemy unknown" end))
assert(units.target == units.player, "watch never changes selection")
assert(threatQueries == shared + 1, "next shared scan refreshed once")
command("hide")
assert(VisibleRegion(function(item) return item.kind == "FontString" and item.text == "Threat AGGRO" end),
    "personal bar remains independent of meter")
command("playerframe")
assert(not getters.CWThreatMeter_PlayerFrameThreat() and not eventFrame.scripts.OnUpdate)
assert(not VisibleRegion(function(item) return item.kind == "FontString" and item.text == "Threat AGGRO" end))
command("playerframe")
assert(eventFrame.scripts.OnUpdate)
combat = false
Fire("PLAYER_REGEN_ENABLED")
assert(not eventFrame.scripts.OnUpdate and menuMutations == 0)
print("PASS: Threat Watch title/compact layout, ten-row auto-expansion, 40-player raid, native lifecycle, restriction handling, personal portrait and shared no-target scan")
