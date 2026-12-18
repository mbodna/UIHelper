-- Keeps a list of every enemy you (or your group) engaged this combat and shows
-- it in a small movable window. Built from unit scans (target, focus, mouseover,
-- nameplates, boss and group targets) rather than the combat log, because
-- combat log and unit data can be secret values in combat.
local ADDON, UIH = ...

local db
local entries, order = {}, {}
local frame, rows
local MAXROWS = 12
local ROW = 16

local function Safe(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Consider(unit)
    if not UnitExists(unit) then return end
    local ok, hostile = pcall(UnitCanAttack, "player", unit)
    if not ok or not Safe(hostile) then return end
    local ok2, fighting = pcall(UnitAffectingCombat, unit)
    if not ok2 or not Safe(fighting) then return end
    local ok3, key = pcall(UnitGUID, unit)
    key = ok3 and Safe(key) or nil
    if type(key) ~= "string" then return end
    local e = entries[key]
    if not e then
        local name = Safe(UnitName(unit))
        if type(name) ~= "string" then return end
        e = { name = name }
        entries[key] = e
        order[#order + 1] = key
    end
    e.dead = Safe(UnitIsDead(unit)) and true or false
    e.mark = Safe(GetRaidTargetIndex(unit)) or e.mark
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    local alive = 0
    for _, key in ipairs(order) do
        if not entries[key].dead then alive = alive + 1 end
    end
    frame.title:SetText(format("Combat targets (%d/%d)", alive, #order))
    for i = 1, MAXROWS do
        local key = order[i]
        local r = rows[i]
        if key then
            local e = entries[key]
            local icon = e.mark and format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:14|t ", e.mark) or ""
            if e.dead then
                r:SetText("|cff808080" .. icon .. e.name .. " (dead)|r")
            else
                r:SetText(icon .. e.name)
            end
            r:Show()
        else
            r:Hide()
        end
    end
    if #order > MAXROWS then
        rows[MAXROWS]:SetText(format("|cffaaaaaa+%d more|r", #order - MAXROWS + 1))
    end
    frame:SetHeight(40 + math.max(1, math.min(#order, MAXROWS)) * ROW)
    frame.empty:SetShown(#order == 0)
end

local function Scan()
    Consider("target")
    Consider("focus")
    Consider("mouseover")
    Consider("targettarget")
    Consider("pettarget")
    for i = 1, 8 do Consider("boss" .. i) end
    for i = 1, 40 do Consider("nameplate" .. i) end
    local prefix, n
    if IsInRaid() then
        prefix, n = "raid", GetNumGroupMembers()
    elseif IsInGroup() then
        prefix, n = "party", GetNumSubgroupMembers()
    end
    if prefix then
        for i = 1, n do Consider(prefix .. i .. "target") end
    end
    Refresh()
end

function UIH.CombatTargetsClear()
    wipe(entries)
    wipe(order)
    Refresh()
end

local function Build()
    local f = CreateFrame("Frame", "UIHelperCombatTargets", UIParent, "BackdropTemplate")
    f:SetSize(190, 60)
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
        local r = f:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        r:SetPoint("TOPLEFT", 8, -26 - (i - 1) * ROW)
        r:SetPoint("RIGHT", f, "RIGHT", -8, 0)
        r:SetJustifyH("LEFT")
        rows[i] = r
    end
    return f
end

function UIH.CombatTargetsShow(show)
    if not db then return end
    if show == nil then show = not db.shown end
    db.shown = show and true or false
    frame = frame or Build()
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
        if #order == 0 then
            print("|cffffd100UIHelper:|r no combat targets")
        end
        for i, key in ipairs(order) do
            print(format("  %d. %s%s", i, entries[key].name, entries[key].dead and " (dead)" or ""))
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
            "PLAYER_REGEN_DISABLED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED",
            "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED", "UNIT_THREAT_LIST_UPDATE",
            "UNIT_TARGET", "RAID_TARGET_UPDATE",
        }) do
            pcall(self.RegisterEvent, self, e)
        end
        if db.shown then UIH.CombatTargetsShow(true) end
    elseif event == "PLAYER_REGEN_DISABLED" then
        -- New combat: start a fresh list (the old one stays visible until now).
        UIH.CombatTargetsClear()
        Scan()
    elseif UnitAffectingCombat("player") then
        Scan()
    end
end)

-- Catch targets we get no event for (e.g. units dying out of view).
C_Timer.NewTicker(1, function()
    if db and db.shown and UnitAffectingCombat("player") then Scan() end
end)
