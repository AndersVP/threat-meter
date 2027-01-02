-- Run from project root: lua tests/test_target_bar.lua
local addon = {}
assert(loadfile("ThreatMeter/Core.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/Multi.lua"))("ThreatMeter", addon)
assert(loadfile("ThreatMeter/TargetBar.lua"))("ThreatMeter", addon)

local secret = setmetatable({}, {
    __tostring = function() error("secret formatting") end,
    __lt = function() error("secret math") end,
    __eq = function() error("secret comparison") end
})
local function IsSecret(value) return rawequal(value, secret) end

local function Region(parent)
    local region = {parent = parent, shown = true, scripts = {}, children = {}}
    function region:SetSize(width, height) self.width, self.height = width, height end
    function region:SetWidth(width) self.width = width end
    function region:GetWidth() return self.width end
    function region:GetEffectiveScale() return self.effectiveScale or 1 end
    function region:GetTop() return self.top end
    function region:SetScale(scale) self.scale = scale end
    function region:SetPoint(...) self.point = {...} end
    function region:ClearAllPoints() self.point = nil end
    function region:SetAllPoints() end
    function region:SetColorTexture(...) self.color = {...} end
    function region:SetTextColor(...) self.textColor = {...} end
    function region:SetShadowColor(...) end
    function region:SetShadowOffset(...) end
    function region:SetText(text) self.text = text end
    function region:SetParent(nextParent)
        if nextParent and nextParent.reject then error("attachment refused") end
        self.parent = nextParent
    end
    function region:SetFrameLevel(level) self.level = level end
    function region:SetFrameStrata(strata) self.strata = strata end
    function region:EnableMouse(value) self.mouse = value end
    function region:Show() self.shown = true end
    function region:Hide() self.shown = false end
    function region:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
    function region:SetScript(event, callback) self.scripts[event] = callback end
    function region:CreateTexture()
        local child = Region(self)
        self.children[#self.children+1] = child
        return child
    end
    function region:CreateFontString() return self:CreateTexture() end
    return region
end
UIParent = Region()
local frames = {}
CreateFrame = function(_, _, parent)
    local frame = Region(parent)
    frames[#frames + 1] = frame
    return frame
end
local driver = Region()
local function Plate(token)
    local plate = Region(UIParent)
    function plate:IsForbidden() return self.forbidden == true end
    function plate:GetFrameLevel() return 7 end
    function plate:GetFrameStrata() return "LOW" end
    function plate:GetUnit() return token end
    return plate
end

local first, second = Plate("nameplate1"), Plate("nameplate2")
local nativeTarget = Plate("target")
local nameStrip = Region(nativeTarget)
nameStrip:SetSize(136, 14)
nameStrip.top = 200
nameStrip.effectiveScale = 1.2
local health = Region(nativeTarget)
health:SetSize(126, 20)
health.top = 184
health.effectiveScale = 1.2
UIParent.effectiveScale = 0.8
nativeTarget.TargetFrameContent = {TargetFrameContentMain={ReputationColor=nameStrip, HealthBarsContainer=health}}
local selected, currentPlate = true, first
local combat, hostile, dead, player = false, true, false, false
local value, status, tanking = 40, 0, false
local detailCalls, plateCalls = 0, 0
local api = {
    issecretvalue=IsSecret,
    UnitExists=function(unit) return unit == "target" and selected end,
    UnitCanAttack=function(_, unit) return unit == "target" and hostile end,
    UnitIsPlayer=function() return player end,
    UnitIsDeadOrGhost=function() return dead end,
    UnitAffectingCombat=function() return combat end,
    InCombatLockdown=function() return combat end,
    GetTargetFrame=function() return nativeTarget end,
    GetNamePlateForUnit=function(unit, includeForbidden)
        assert(unit == "target" and includeForbidden == false)
        plateCalls = plateCalls + 1
        return currentPlate
    end,
    UnitDetailedThreatSituation=function(unit, enemy)
        assert(unit == "player" and enemy == "target")
        detailCalls = detailCalls + 1
        return tanking, status, value, secret, secret
    end,
    UnitThreatSituation=function() return status end
}

local settings = addon.NormalizeSettings(nil)
assert(settings.targetThreatBar == true and settings.targetFrameThreat == true)
assert(not addon.NormalizeSettings({targetFrameThreat=false}).targetFrameThreat)
assert(not addon.NormalizeSettings({targetThreatBar=false}).targetThreatBar)
local controller = addon.CreateTargetBar(api, settings, driver)
local bar, targetText = frames[1], frames[2]
local border, background, fill, label = table.unpack(bar.children)
local unitBorder, unitBackground, unitFill, unitLabel = table.unpack(targetText.children)
assert(targetText.parent == UIParent and targetText.point[2] == health and not targetText.mouse)
assert(targetText.width == 126 and math.abs(targetText.scale - 1.5) < 0.0001)
assert(math.abs(targetText.point[5] - 18) < 0.0001, "height from actual name-strip edge")
local function Tick(delta)
    local update = driver.scripts.OnUpdate
    if update then update(driver, delta or 0.25) end
end

controller:Sync(true)
assert(not bar.shown and not targetText.shown and not driver.scripts.OnUpdate and detailCalls == 0 and plateCalls == 0)
combat = true
-- Geometry must not be read at all when the client enters combat.
local oldGetTop, oldGetWidth = health.GetTop, health.GetWidth
local combatGeometryReads = 0
health.GetTop = function() combatGeometryReads = combatGeometryReads + 1; return secret end
health.GetWidth = function() combatGeometryReads = combatGeometryReads + 1; return secret end
controller:Sync(true)
assert(combatGeometryReads == 0)
health.GetTop, health.GetWidth = oldGetTop, oldGetWidth
assert(bar:IsVisible() and bar.parent == first and not bar.mouse)
assert(bar.point[1] == "BOTTOM" and bar.point[2] == first and bar.point[3] == "TOP")
assert(label.text == "40%" and math.abs(fill.width - (104-2)*0.4) < 0.001)
assert(bar.height == 11 and bar.point[5] == 3, "slim close-fitting bar")
assert(targetText:IsVisible() and unitLabel.text == "40%" and targetText.width == 126 and targetText.height == 12 and math.abs(unitFill.width-124*0.4) < 0.001 and detailCalls == 1, "both displays share a query")
assert(fill.color[2] > fill.color[1], "normal green")
assert(bar.level == 12 and first.level == nil, "only addon frame level changed")
value = 82
Tick(0.1)
assert(label.text == "40%", "throttled")
Tick(0.15)
assert(label.text == "82%" and fill.color[1] > fill.color[2] and unitLabel.text == "82%", "warning threshold")
value = 96
Tick()
assert(label.text == "96%" and fill.color[1] > fill.color[2], "danger threshold")
settings.warningAt, settings.dangerAt = 50, 70
value = 62
Tick()
assert(label.text == "62%" and fill.color[1] > fill.color[2], "shared configurable thresholds")
-- No numeric reconstruction when raw or percentage is secret.
value, status, tanking = secret, 1, secret
Tick()
assert(label.text == "HIGH" and not fill.shown)
status = secret
Tick()
assert(label.text == "NO DATA" and not fill.shown)
status, tanking = 3, true
Tick()
assert(label.text == "AGGRO" and fill.width == 102 and fill.shown and unitLabel.text == "AGGRO")
value = 100
Tick()
assert(unitLabel.text == "100%" and unitFill.width == 124, "readable percentage, even when tanking")
value = secret


-- Switching uses actual selected plate immediately; no stale old labels.
currentPlate, tanking, status, value = second, false, 0, 20
controller:Sync(true)
assert(bar.parent == second and label.text == "20%")
controller:NameplateChanged("NAME_PLATE_UNIT_REMOVED", "nameplate1")
assert(bar:IsVisible(), "unrelated plate removal ignored")
controller:NameplateChanged("NAME_PLATE_UNIT_REMOVED", "nameplate2")
assert(not bar.shown and bar.parent == UIParent, "selected slot detached immediately")
currentPlate = nil
local before = detailCalls
Tick()
assert(not bar.shown and targetText:IsVisible() and unitLabel.text == "20%" and before + 1 == detailCalls, "unit text works without a nameplate")
currentPlate = second
controller:NameplateChanged("NAME_PLATE_UNIT_ADDED", "nameplate2")
Tick()
assert(bar:IsVisible() and bar.parent == second)

-- Nameplate toggle does not disable target-frame text (nor vice versa).
settings.targetThreatBar = false
controller:Sync(true)
assert(not bar.shown and targetText:IsVisible())
settings.targetThreatBar = true
settings.targetFrameThreat = false
controller:Sync(true)
assert(bar:IsVisible() and not targetText.shown)
-- Forbidden, hidden, and unsupported attachments fail closed when no second display is enabled.
second.forbidden = true
before = detailCalls
Tick()
assert(not bar.shown and before == detailCalls)
second.forbidden = false
second:Hide()
Tick()
assert(not bar.shown and before == detailCalls)
second:Show()
second.reject = true
Tick()
assert(not bar.shown and before == detailCalls)
second.reject = false
controller:Sync(true)
assert(bar:IsVisible())

selected = false
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
selected, hostile = true, false
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
hostile, player = true, true
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
player, dead = false, true
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
dead = false
controller:Sync(true)
assert(bar:IsVisible())
settings.targetThreatBar = false
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
settings.targetThreatBar = true
settings.targetFrameThreat = true
combat = false
controller:Sync(true)
assert(not bar.shown and not driver.scripts.OnUpdate)
assert(addon.TargetBarPresentation({status=0}, settings) == "LOW")
-- No missing-frame query, stale label, or native geometry changes in combat.
nativeTarget:Hide()
currentPlate = nil
combat = true
before = detailCalls
controller:Sync(true)
assert(not targetText.shown and not bar.shown and before == detailCalls)
nativeTarget:Show()
Tick()
assert(targetText:IsVisible() and unitLabel.text == "20%" and not bar.shown)
selected = false
controller:Sync(true)
assert(not targetText.shown and not driver.scripts.OnUpdate)
-- A blocked geometry read retains an already measured anchor.
combat = false
health.top = secret
controller:Sync(true)
assert(targetText.point[2] == health and targetText.width == 126)
-- Recalculate on a readable layout/scale change outside combat.
health.top, nameStrip.top = 180, 195
health.effectiveScale, nameStrip.effectiveScale = 0.9, 0.9
health:SetSize(118, 20)
controller:Sync(true)
assert(targetText.point[2] == health and targetText.width == 118)
assert(math.abs(targetText.scale - 1.125) < 0.0001)
assert(math.abs(targetText.point[5] - 17) < 0.0001)
-- An unfamiliar or unavailable health container uses the conservative
-- name-strip fallback instead of performing arithmetic on secret values.
nativeTarget.TargetFrameContent.TargetFrameContentMain.HealthBarsContainer = nil
controller:Sync(true)
assert(targetText.point[2] == nameStrip and targetText.width == 128 and targetText.point[5] == 2)
nameStrip.width, nameStrip.effectiveScale = secret, secret
controller:Sync(true)
assert(targetText.point[2] == nameStrip and targetText.width == 104 and targetText.scale == 1)
-- Separate controller with the optional personal bar: no hostile target
-- or visible nameplate is needed. It consumes only the shared snapshot.
local nativePlayer = Plate("player")
local playerName, playerHealth = Region(nativePlayer), Region(nativePlayer)
playerName:SetSize(96, 12); playerHealth:SetSize(124, 20)
playerName.top, playerHealth.top = 200, 187
nativePlayer.PlayerFrameContent = {PlayerFrameContentMain={HealthBarsContainer=playerHealth}}
api.GetPlayerFrame = function() return nativePlayer end
api.GetPlayerName = function() return playerName end
local personalCalls = 0
local summary = {display="94%",level="warning",barFraction=0.94,partial=true}
local personalController = addon.CreateTargetBar(api, settings, driver, function()
    personalCalls = personalCalls + 1
    return {personal=summary}
end)
local playerBar = frames[#frames]
local _, _, playerFill, playerLabel = table.unpack(playerBar.children)
assert(playerBar.point[2] == playerHealth and playerBar.width == 124 and playerBar.point[5] == 15)
assert(not playerBar.mouse and not playerBar.shown)
assert(not addon.NormalizeSettings({playerFrameThreat=false}).playerFrameThreat)
settings.targetThreatBar, settings.targetFrameThreat = false, false
selected, hostile, combat = true, false, true
before = detailCalls
personalController:Sync(true)
assert(playerBar:IsVisible() and playerLabel.text == "Threat 94%*" and math.abs(playerFill.width - 122*0.94) < 0.001)
assert(personalCalls == 1 and detailCalls == before and not nativePlayer.scale, "independent personal bar, no target query or native writes")
summary = {display="AGGRO",level="danger",barFraction=1}
Tick()
assert(playerLabel.text == "Threat AGGRO" and playerFill.shown)
summary = {display="HIGH",level="warning"}
Tick()
assert(playerLabel.text == "Threat HIGH" and not playerFill.shown)
nativePlayer:Hide()
local beforePersonal = personalCalls
Tick()
assert(not playerBar.shown and personalCalls == beforePersonal, "hidden personal display does not scan")
nativePlayer:Show()
Tick()
assert(playerBar:IsVisible())
settings.playerFrameThreat = false
personalController:Sync(true)
assert(not playerBar.shown and not driver.scripts.OnUpdate)
settings.playerFrameThreat = true
personalController:Sync(true)
assert(playerBar:IsVisible())
combat = false
personalController:Sync(true)
assert(not playerBar.shown and not driver.scripts.OnUpdate)
print("PASS: compact target and personal bars, alignment at different scales, no hostile selection, guarded geometry and fallback, independent toggles and combat lifecycle")
