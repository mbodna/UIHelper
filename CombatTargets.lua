-- Shows a live list of the enemies currently engaged with you or your group, each
-- with its health bar and your threat percentage, in a small movable window. Built from unit scans (target, focus, mouseover,
-- nameplates, boss and group targets) rather than the combat log, because
-- combat log and unit data can be secret values in combat.
-- Clicking a row targets it. Each unit token gets its own pre-built secure button
-- (type=target, unit=<token>) whose attributes are set once out of combat; the
-- unprotected row frame it is parented to is what moves and shows/hides in combat.
local ADDON, UIH = ...

local db
local list = {}
local frame, rows, slots
local pendingBuild
local MAXROWS = 10
local ROW = 20

local TOKENS = { "target", "focus", "targettarget", "pettarget" }
for i = 1, 8 do TOKENS[#TOKENS + 1] = "boss" .. i end
for i = 1, 40 do TOKENS[#TOKENS + 1] = "nameplate" .. i end
for i = 1, 40 do TOKENS[#TOKENS + 1] = "nameplate" .. i .. "target" end
for i = 1, 4 do TOKENS[#TOKENS + 1] = "party" .. i .. "target" end
for i = 1, 40 do TOKENS[#TOKENS + 1] = "raid" .. i .. "target" end

local function Safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- Returns the unit's GUID if it is a living hostile unit in combat, else nil.
local function Engaged(unit)
    if not UnitExists(unit) then return end
    local ok, hostile = pcall(UnitCanAttack, "player", unit)
    if not ok or not Safe(hostile) then return end
    local ok2, fighting = pcall(UnitAffectingCombat, unit)
    if not ok2 or not Safe(fighting) then return end
    if Safe(UnitIsDead(unit)) then return end
    local ok3, guid = pcall(UnitGUID, unit)
    guid = ok3 and Safe(guid) or nil
    if type(guid) == "string" then return guid end
end

local function Threat(unit)
    local ok, _, _, pct = pcall(UnitDetailedThreatSituation, "player", unit)
    if not ok then return end
    return Safe(pct)
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    frame.title:SetText(format("Combat targets (%d)", #list))
    for _, r in pairs(slots) do r:Hide() end
    for i = 1, min(#list, MAXROWS) do
        local e = list[i]
        local r = slots[e.unit]
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -26 - (i - 1) * ROW)
        r:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -26 - (i - 1) * ROW)
        local icon = e.mark and format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:12|t", e.mark) or ""
        r.name:SetText(icon .. e.name)
        pcall(function()
            r.bar:SetMinMaxValues(0, UnitHealthMax(e.unit))
            r.bar:SetValue(UnitHealth(e.unit))
        end)
        if e.threat then
            r.threat:SetText(format("%d%%", e.threat))
            local t = min(e.threat, 100) / 100
            r.threat:SetTextColor(t, 1 - t * 0.8, 0.1)
        else
            r.threat:SetText("--")
            r.threat:SetTextColor(0.6, 0.6, 0.6)
        end
        r:Show()
    end
    frame:SetHeight(36 + math.max(1, math.min(#list, MAXROWS)) * ROW)
    frame.empty:SetShown(#list == 0)
end
-- Rebuilds the list from the units that are engaged right now, so entries
-- disappear as soon as a unit dies or drops out of combat.
local function Scan()
    wipe(list)
    local seen = {}
    local function Add(unit)
        local guid = Engaged(unit)
        if not guid or seen[guid] then return end
        local name = Safe(UnitName(unit))
        if type(name) ~= "string" then return end
        seen[guid] = true
        list[#list + 1] = {
            unit = unit, name = name,
            mark = Safe(GetRaidTargetIndex(unit)), threat = Threat(unit),
        }
    end
    for _, token in ipairs(TOKENS) do Add(token) end
    Refresh()
end

function UIH.CombatTargetsClear()
    wipe(list)
    Refresh()
end

local function Build()
    local f = CreateFrame("Frame", "UIHelperCombatTargets", UIParent, "BackdropTemplate")
    f:SetSize(230, 60)
    f:SetPoint(db.point or "RIGHT", UIParent, db.point or "RIGHT", db.x or -40, db.y or 0)
    f:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    f:SetBackdropColor(0.08, 0.08, 0.08, 0.85)
    f:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, _, x, y = self:GetPoint()
        db.point, db.x, db.y = point, x, y
    end)
    f.title = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 8, -8)
    f.empty = f:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    f.empty:SetPoint("TOPLEFT", 8, -26)
    f.empty:SetText("No targets in combat")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetSize(20, 20)
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() UIH.CombatTargetsShow(false) end)
    slots = {}
    for _, token in ipairs(TOKENS) do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(ROW - 2)
        r:SetPoint("TOPLEFT", 8, -26)
        r:SetPoint("TOPRIGHT", -8, -26)
        r:Hide()
        r.bar = CreateFrame("StatusBar", nil, r)
        r.bar:SetAllPoints()
        r.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        r.bar:SetStatusBarColor(0.75, 0.15, 0.15, 0.9)
        r.bar:SetMinMaxValues(0, 1)
        r.bar:SetValue(1)
        local bg = r.bar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.6)
        r.name = r.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", 4, 0)
        r.name:SetPoint("RIGHT", -36, 0)
        r.name:SetJustifyH("LEFT")
        r.threat = r.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.threat:SetPoint("RIGHT", -4, 0)
        r.click = CreateFrame("Button", nil, r, "SecureActionButtonTemplate")
        r.click:SetAllPoints()
        r.click:RegisterForClicks("AnyUp")
        r.click:SetAttribute("type1", "target")
        r.click:SetAttribute("unit", token)
        r.click:SetHighlightTexture("Interface\\Buttons\\WHITE8X8")
        r.click:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.15)
        slots[token] = r
    end    return f
end

function UIH.CombatTargetsShow(show)
    if not db then return end
    if show == nil then show = not db.shown end
    db.shown = show and true or false
    if not frame then
        -- secure buttons can only be created and configured out of combat
        if InCombatLockdown() then pendingBuild = true return end
        frame = Build()
    end
    frame:SetShown(db.shown)
    if db.shown then Scan() end
    local s = _G.UIHelperSettings
    if s and s:IsShown() and s.targets then s.targets:SetChecked(db.shown) end
end

function UIH.CombatTargetsCommand(arg)
    if arg == "show" or arg == "hide" then
        UIH.CombatTargetsShow(arg == "show")
    elseif arg == "clear" then
        UIH.CombatTargetsClear()
        print("|cffffd100UIHelper:|r combat target list cleared")
    elseif arg == "print" then
        if #list == 0 then print("|cffffd100UIHelper:|r no combat targets") end
        for i, e in ipairs(list) do
            print(format("  %d. %s%s", i, e.name, e.threat and format(" - threat %d%%", e.threat) or ""))
        end
    else
        UIH.CombatTargetsShow()
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        UIHelperDB = UIHelperDB or {}
        UIHelperDB.targets = UIHelperDB.targets or {}
        db = UIHelperDB.targets
        UIH.targetsDB = db
        self:UnregisterEvent("ADDON_LOADED")
        for _, e in ipairs({
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
            "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
            "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "UNIT_THREAT_LIST_UPDATE",
            "UNIT_TARGET", "RAID_TARGET_UPDATE",
        }) do
            pcall(self.RegisterEvent, self, e)
        end
        if db.shown then UIH.CombatTargetsShow(true) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingBuild then
            pendingBuild = nil
            UIH.CombatTargetsShow(db.shown)
        end
        UIH.CombatTargetsClear()
    else
        Scan()
    end
end)

-- Poll so units dying or leaving combat drop off promptly and bars/threat stay fresh.
C_Timer.NewTicker(0.5, function()
    if db and db.shown then Scan() end
end)
