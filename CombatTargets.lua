-- Shows a live list of the enemies currently engaged with you or your group, each
-- with its health bar and your threat percentage, in a small movable window. Built from unit scans (target, focus, mouseover,
-- nameplates, boss and group targets) rather than the combat log, because
-- combat log and unit data can be secret values in combat. Rows are click-to-target\n-- through secure overlay buttons (see the notes above "plates").
local ADDON, UIH = ...

local db
local list = {}
local frame, rows, pendingBuild
local MAXROWS = 10
local ROW = 20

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

-- Click-to-target. Each row slot owns one SecureActionButtonTemplate overlay.
-- Protected attributes cannot change in combat, so we prepare before combat:
-- `plates` is a continuously maintained map of hostile nameplate unit token ->
-- GUID (NAME_PLATE_UNIT_ADDED/REMOVED plus a periodic rescan, in and out of
-- combat). Out of combat, every slot is bound (type1=target, unit=nameplateN) to
-- one hostile plate token. When combat starts the bindings are frozen. A nameplate
-- token always points at the same unit while its plate exists, so the bound button
-- keeps targeting the right enemy; in combat a row is placed in the slot whose
-- token currently resolves to that enemy's GUID.
-- Updatable in combat: row/text/bar/cover frames (unprotected), the plates map.
-- NOT updatable in combat: creating buttons, button attributes, button Show/Hide/
-- SetPoint. Buttons are created once, never hidden. An unprotected cover frame
-- above the button blocks clicks on any row that is not backed by its slot token.
local plates = {}

local function PlateGuid(token)
    if not token then return end
    return plates[token]
end

local function ScanPlates()
    for i = 1, 40 do
        local token = "nameplate" .. i
        local guid
        if UnitExists(token) then
            local ok, hostile = pcall(UnitCanAttack, "player", token)
            if ok and Safe(hostile) then
                local ok2, g = pcall(UnitGUID, token)
                g = ok2 and Safe(g) or nil
                if type(g) == "string" then guid = g end
            end
        end
        plates[token] = guid
    end
end

-- Out of combat only: keep each slot on a hostile plate token that still exists and
-- give free slots the remaining hostile plate tokens.
local function BindSlots()
    if InCombatLockdown() or not rows then return end
    local used = {}
    for i = 1, MAXROWS do
        local r = rows[i]
        if r.token and plates[r.token] and not used[r.token] then
            used[r.token] = true
        else
            r.token = nil
        end
    end
    local n = 0
    for i = 1, MAXROWS do
        local r = rows[i]
        if not r.token then
            while n < 40 do
                n = n + 1
                local token = "nameplate" .. n
                if plates[token] and not used[token] then
                    used[token] = true
                    r.token = token
                    break
                end
            end
        end
        local want = r.token
        if r.bound ~= want then
            r.btn:SetAttribute("type1", want and "target" or nil)
            r.btn:SetAttribute("unit", want)
            r.bound = want
        end
    end
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    BindSlots()
    -- Place each entry in the slot whose token resolves to it; the rest go to free slots.
    local placed, pending = {}, {}
    for _, e in ipairs(list) do
        local put
        for i = 1, MAXROWS do
            if not placed[i] and rows[i].bound and PlateGuid(rows[i].bound) == e.guid then
                placed[i] = e; put = true; break
            end
        end
        if not put then pending[#pending + 1] = e end
    end
    local n = 0
    for i = 1, MAXROWS do
        if not placed[i] and pending[n + 1] then n = n + 1; placed[i] = pending[n] end
    end
    wipe(list)
    for i = 1, MAXROWS do list[i] = placed[i] end    for i = 1, MAXROWS do
        local e = list[i]
        local r = rows[i]
        if e then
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
        else
            r:Hide()
        end
        r.cover:SetShown(not (e and r.bound and PlateGuid(r.bound) == e.guid))
    end
    frame:SetHeight(36 + MAXROWS * ROW)
    frame.empty:SetShown(#list == 0)
end

-- Rebuilds the list from the units that are engaged right now, so entries
-- disappear as soon as a unit dies or drops out of combat.
local function Scan()
    ScanPlates()
    wipe(list)
    local seen = {}
    local function Add(unit)
        local guid = Engaged(unit)
        if not guid or seen[guid] then return end
        local name = Safe(UnitName(unit))
        if type(name) ~= "string" then return end
        seen[guid] = true
        list[#list + 1] = {
            unit = unit, name = name, guid = guid,
            mark = Safe(GetRaidTargetIndex(unit)), threat = Threat(unit),
        }
    end
    Add("target")
    Add("focus")
    Add("mouseover")
    Add("targettarget")
    Add("pettarget")
    for i = 1, 8 do Add("boss" .. i) end
    for i = 1, 40 do Add("nameplate" .. i) end
    local prefix, n
    if IsInRaid() then
        prefix, n = "raid", GetNumGroupMembers()
    elseif IsInGroup() then
        prefix, n = "party", GetNumSubgroupMembers()
    end
    if prefix then
        for i = 1, n do Add(prefix .. i .. "target") end
    end
    if frame then frame.count = #list end
    Refresh()
end

function UIH.CombatTargetsClear()
    wipe(list)
    if frame then frame.count = 0 end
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
    rows = {}
    for i = 1, MAXROWS do
        local r = CreateFrame("Frame", nil, f)
        r:SetHeight(ROW - 2)
        r:SetPoint("TOPLEFT", 8, -26 - (i - 1) * ROW)
        r:SetPoint("TOPRIGHT", -8, -26 - (i - 1) * ROW)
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
        -- Secure overlay: created once (out of combat only), never shown/hidden.
        local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
        b:SetPoint("TOPLEFT", r, "TOPLEFT")
        b:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT")
        b:SetFrameLevel(f:GetFrameLevel() + 10)
        b:EnableMouse(true)
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() f:StartMoving() end)
        b:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        r.btn = b
        -- Unprotected click blocker, toggled freely in combat.
        local c = CreateFrame("Frame", nil, f)
        c:SetPoint("TOPLEFT", r, "TOPLEFT")
        c:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT")
        c:SetFrameLevel(f:GetFrameLevel() + 20)
        c:EnableMouse(true)
        r.cover = c
        rows[i] = r    end
    return f
end

function UIH.CombatTargetsShow(show)
    if not db then return end
    if show == nil then show = not db.shown end
    db.shown = show and true or false
    if not frame then
        if InCombatLockdown() then
            pendingBuild = show
            print("|cffffd100UIHelper:|r combat target list will open when combat ends")
            return
        end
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
        if not (frame and frame.count and frame.count > 0) then print("|cffffd100UIHelper:|r no combat targets") end
        for i = 1, MAXROWS do
            local e = list[i]
            if e then
            print(format("  %d. %s%s", i, e.name, e.threat and format(" - threat %d%%", e.threat) or ""))
            end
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
            "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_THREAT_LIST_UPDATE",
            "UNIT_TARGET", "RAID_TARGET_UPDATE",
        }) do
            pcall(self.RegisterEvent, self, e)
        end
        if db.shown then UIH.CombatTargetsShow(true) end
    elseif event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED" then
        ScanPlates()
        if event == "NAME_PLATE_UNIT_REMOVED" then plates[arg1] = nil end
        BindSlots()
        if event == "NAME_PLATE_UNIT_ADDED" then Scan() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pendingBuild and db then pendingBuild = nil; UIH.CombatTargetsShow(true) end
        UIH.CombatTargetsClear()
    else
        Scan()
    end
end)

-- Poll so units dying or leaving combat drop off promptly and bars/threat stay fresh.
C_Timer.NewTicker(0.5, function()
    if db and db.shown then Scan() end
end)
