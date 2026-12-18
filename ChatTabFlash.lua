-- Chat Tab Flash: flashes the tab of any docked chat window that is not
-- currently shown when a line is added to it. The flash is our own overlay
-- anchored to the tab, so it needs no Blizzard FCF_* hooks (which taint the
-- chat dock) and shows over both stock tabs and EllesmereUI's ghost tabs.

local ADDON, UIH = ...
local DEFAULTS = { r = 1, g = 0.82, b = 0.1, duration = 0.6, style = 1, tabs = {} }
local db
UIH.modules = UIH.modules or {}

local hooked = {}     -- [chatFrame] = true
local overlays = {}   -- [chatFrame] = overlay frame
local flashing = {}   -- [chatFrame] = true while flashing
local ready = false   -- false while login history is being replayed
local ticker

UIH.tabStyles = { "Glow", "Full tab", "Gradient", "Underline", "Outline", "Top bar", "Top gradient", "Fill + outline", "Side bars", "Soft fill" }

local function SetVGradient(t, r, g, b, a1, a2)
    if CreateColor and pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, a1), CreateColor(r, g, b, a2)) then
        return
    end
    t:SetGradientAlpha("VERTICAL", r, g, b, a1, r, g, b, a2)
end

-- Shows only the textures for the chosen style and tints them.
local function ApplyStyle(o)
    local s, r, g, b = db.style, db.r, db.g, db.b
    o.glow:SetShown(s == 1)
    o.fill:SetShown(s == 2 or s == 8 or s == 10)
    o.grad:SetShown(s == 3 or s == 7)
    o.line:SetShown(s == 4)
    local e = o.edges
    e[1]:SetShown(s == 5 or s == 6 or s == 8)
    e[2]:SetShown(s == 5 or s == 8)
    e[3]:SetShown(s == 5 or s == 8 or s == 9)
    e[4]:SetShown(s == 5 or s == 8 or s == 9)
    e[1]:SetHeight(s == 6 and 4 or 2)
    e[3]:SetWidth(s == 9 and 4 or 2)
    e[4]:SetWidth(s == 9 and 4 or 2)
    o.glow:SetVertexColor(r, g, b)
    o.fill:SetColorTexture(r, g, b, s == 10 and 0.35 or 0.8)
    if s == 7 then
        SetVGradient(o.grad, r, g, b, 0, 0.95)
    else
        SetVGradient(o.grad, r, g, b, 0.95, 0)
    end
    o.line:SetColorTexture(r, g, b, 1)
    for _, e in ipairs(o.edges) do e:SetColorTexture(r, g, b, 1) end
end

-- EllesmereUI draws its own "ghost" tab over the invisible Blizzard tab, and the
-- ghost's size differs from the tab's. Its frames are private, so find the ghost
-- by its fields and anchor to it; fall back to the Blizzard tab if there is none.
local ghostCache = {}
local lastScan = 0
local function IsGhost(g)
    return type(g) == "table" and g._glow and g._fs and g.state
end
local function FindGhost(cf)
    for g in pairs(ghostCache) do
        if g.state and g.state.cf == cf and g:IsVisible() then return g end
    end
    local now = GetTime()
    if now - lastScan < 1 then return end
    lastScan = now
    local f = EnumerateFrames()
    while f do
        if IsGhost(f) then ghostCache[f] = true end
        f = EnumerateFrames(f)
    end
    for g in pairs(ghostCache) do
        if g.state and g.state.cf == cf and g:IsVisible() then return g end
    end
end

local function Anchor(o, cf)
    local tab = _G[cf:GetName() .. "Tab"]
    local g = FindGhost(cf)
    local target = g or tab
    if o.target == target then return end
    o.target = target
    o:ClearAllPoints()
    o.glow:ClearAllPoints()
    if g then
        o:SetAllPoints(g)
        o.glow:SetPoint("TOPLEFT", 8, -11)
        o.glow:SetPoint("BOTTOMRIGHT", -8, 0)
    else
        o:SetPoint("TOPLEFT", tab, "TOPLEFT", 8, -11)
        o:SetPoint("BOTTOMRIGHT", tab, "BOTTOMRIGHT", -8, 0)
        o.glow:SetAllPoints()
    end
end

local function GetOverlay(cf)    local o = overlays[cf]
    if o then return o end
    local tab = _G[cf:GetName() .. "Tab"]
    if not tab then return end
    o = CreateFrame("Frame", nil, UIParent)
    o:SetFrameStrata("HIGH")
    o:SetFrameLevel(tab:GetFrameLevel() + 50)
    o:EnableMouse(false)
    local t = o:CreateTexture(nil, "OVERLAY")
    t:SetTexture("Interface\\ChatFrame\\ChatFrameTab-NewMessage")
    t:SetBlendMode("ADD")
    t:SetDesaturated(true)
    o.glow = t
    o.fill = o:CreateTexture(nil, "OVERLAY")
    o.fill:SetAllPoints()
    o.grad = o:CreateTexture(nil, "OVERLAY")
    o.grad:SetAllPoints()
    o.grad:SetColorTexture(1, 1, 1, 1)
    o.line = o:CreateTexture(nil, "OVERLAY")
    o.line:SetPoint("BOTTOMLEFT")
    o.line:SetPoint("BOTTOMRIGHT")
    o.line:SetHeight(3)
    local top = o:CreateTexture(nil, "OVERLAY")
    top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(2)
    local bot = o:CreateTexture(nil, "OVERLAY")
    bot:SetPoint("BOTTOMLEFT") bot:SetPoint("BOTTOMRIGHT") bot:SetHeight(2)
    local lft = o:CreateTexture(nil, "OVERLAY")
    lft:SetPoint("TOPLEFT") lft:SetPoint("BOTTOMLEFT") lft:SetWidth(2)
    local rgt = o:CreateTexture(nil, "OVERLAY")
    rgt:SetPoint("TOPRIGHT") rgt:SetPoint("BOTTOMRIGHT") rgt:SetWidth(2)
    o.edges = { top, bot, lft, rgt }
    local ag = o:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.15)
    a:SetToAlpha(1)
    a:SetDuration(db.duration)
    o.alpha = a
    o.anim = ag
    o:Hide()
    overlays[cf] = o
    return o
end

local function Stop(cf)
    flashing[cf] = nil
    local o = overlays[cf]
    if o then
        o.anim:Stop()
        o:Hide()
    end
end

local function Start(cf)
    local o = GetOverlay(cf)
    if not o then return end
    ApplyStyle(o)
    Anchor(o, cf)
    o.alpha:SetDuration(db.duration)
    flashing[cf] = true
    if not o.anim:IsPlaying() then o.anim:Play() end
    o:SetShown(_G[cf:GetName() .. "Tab"]:IsVisible())
end

-- Overlays follow their tab's visibility (scrolled out, dock hidden, etc.).
local function Sync()
    for cf in pairs(flashing) do
        local tab = _G[cf:GetName() .. "Tab"]
        local o = overlays[cf]
        if cf:IsShown() or not (tab and tab:IsVisible()) then
            if cf:IsShown() then Stop(cf) elseif o then o:Hide() end
        elseif o then
            Anchor(o, cf)
            o:Show()
        end
    end
end

-- Per-window opt-in/out by chat window id; the combat log defaults to off.
local function TabAllowed(cf)
    local v = db.tabs[cf:GetID()]
    if v ~= nil then return v end
    return cf ~= _G.COMBATLOG
end
UIH.TabAllowed = TabAllowed

local function OnAddMessage(cf)
    if not ready or cf:IsShown() then return end
    if not cf.isDocked then return end
    if not TabAllowed(cf) then return end
    Start(cf)
end

local function HookFrame(cf)
    if hooked[cf] then return end
    hooked[cf] = true
    hooksecurefunc(cf, "AddMessage", OnAddMessage)
    cf:HookScript("OnShow", Stop)
end

local function Scan()
    local n = _G.NUM_CHAT_WINDOWS or 10
    for i = 1, n do
        local cf = _G["ChatFrame" .. i]
        if cf then HookFrame(cf) end
    end
    local frames = _G.CHAT_FRAMES
    if type(frames) == "table" then
        for i = 1, #frames do
            local cf = _G[frames[i]]
            if cf and cf.AddMessage then HookFrame(cf) end
        end
    end
    Sync()
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("UPDATE_CHAT_WINDOWS")
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        UIHelperDB = UIHelperDB or {}
        UIHelperDB.tabFlash = UIHelperDB.tabFlash or {}
        db = UIHelperDB.tabFlash
        UIH.tabDB = db
        for k, v in pairs(DEFAULTS) do
            if db[k] == nil then db[k] = v end
        end
        db.tabs = db.tabs or {}
        Scan()
        ticker = C_Timer.NewTicker(0.5, Scan)
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- Ignore history replayed by chat-history addons right after login.
        ready = false
        C_Timer.After(5, function() ready = true end)
        Scan()
    else
        Scan()
    end
end)

-- Re-applies color/speed to overlays that are already flashing.
function UIH.TabFlashApply()
    for cf, o in pairs(overlays) do
        ApplyStyle(o)
        o.alpha:SetDuration(db.duration)
        if flashing[cf] then o.anim:Stop() o.anim:Play() end
    end
end

function UIH.TabFlashTest()
    local target
    for i = 1, #(_G.CHAT_FRAMES or {}) do
        local c = _G[_G.CHAT_FRAMES[i]]
        if c and c.isDocked and not c:IsShown() and TabAllowed(c) then target = c break end
    end
    if not target then
        print("|cffffd100UIHelper:|r no hidden docked tab to flash. Select another tab first.")
        return
    end
    Start(target)
end
