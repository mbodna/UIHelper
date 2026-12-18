-- Extends how far away hostile enemy nameplates are shown by setting the
-- nameplateMaxDistance CVar. The CVar is only changed out of combat (it can be
-- protected in combat); a change requested in combat is applied when combat ends.
local ADDON, UIH = ...

local db
local MIN, MAX, DEFAULT = 20, 100, 60
local pending

local function Apply()
    if not db or not db.enabled then return end
    if InCombatLockdown() then
        pending = true
        return
    end
    pending = nil
    pcall(SetCVar, "nameplateMaxDistance", tostring(db.distance))
end

-- Returns the distance the client actually accepted (it may clamp the value).
function UIH.NameplateRangeActual()
    local ok, v = pcall(GetCVar, "nameplateMaxDistance")
    return ok and tonumber(v) or nil
end

function UIH.NameplateRangeSet(enabled, distance)
    if not db then return end
    if enabled ~= nil then db.enabled = enabled and true or false end
    if distance then db.distance = math.max(MIN, math.min(MAX, floor(distance + 0.5))) end
    if db.enabled then
        Apply()
    elseif not InCombatLockdown() then
        pcall(SetCVar, "nameplateMaxDistance", tostring(DEFAULT))
    end
end

UIH.NAMEPLATE_MIN, UIH.NAMEPLATE_MAX = MIN, MAX

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        UIHelperDB = UIHelperDB or {}
        UIHelperDB.nameplate = UIHelperDB.nameplate or {}
        db = UIHelperDB.nameplate
        if db.distance == nil then db.distance = 60 end
        UIH.nameplateDB = db
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then Apply() end
    else
        Apply()
    end
end)
