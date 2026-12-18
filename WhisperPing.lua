-- Plays a ping sound when you receive a whisper or Battle.net whisper.
-- Message arguments are never read (they can be secret values).
local ADDON, UIH = ...

local db
local lastPlay = 0

-- { label, SOUNDKIT key, fallback sound id }
local CANDIDATES = {
    { "Whisper (default)", "TELL_MESSAGE", 3081 },
    { "Raid Warning", "RAID_WARNING", 8959 },
    { "Ready Check", "READY_CHECK", 8960 },
    { "Map Ping", "MAP_PING", 3175 },
    { "Alarm Clock", "ALARM_CLOCK_WARNING_3", 12867 },
    { "Battle.net Toast", "UI_BNET_TOAST", 18019 },
    { "Level Up", "LEVELUP", 888 },
    { "Group Invite", "IG_PLAYER_INVITE", 880 },
    { "Quest Log Open", "IG_QUEST_LIST_OPEN", 875 },
    { "Auction Window", "AUCTION_WINDOW_OPEN", 5274 },
    { "Boss Whisper", "UI_RAID_BOSS_WHISPER_WARNING", 37666 },
    { "Quest Complete", "IG_QUEST_LOG_COMPLETE", 878 },
    { "Quest Accepted", "IG_QUEST_LIST_SELECT", 877 },
    { "Achievement", "UI_ACHIEVEMENT_AWARDED", 12891 },
    { "Loot Coin", "LOOT_WINDOW_COIN_SOUND", 120 },
    { "Mail Received", "UI_MAIL_RECEIVED", 3332 },
    { "PvP Flag Taken", "PVP_THROUGH_QUEUE", 8212 },
    { "Bell Toll", "ALARM_CLOCK_WARNING_2", 12868 },
    { "Gong", "IG_MAINMENU_OPEN", 850 },
    { "Chime", "IG_MAINMENU_OPTION_CHECKBOX_ON", 856 },
    { "Click", "IG_MAINMENU_OPTION_CHECKBOX_OFF", 857 },
    { "Drum Hit", "UI_GARRISON_COMMAND_TABLE_NAV_NEXT", 2036 }
}
local SOUNDS = {}
for _, c in ipairs(CANDIDATES) do
    SOUNDS[#SOUNDS + 1] = { name = c[1], id = (SOUNDKIT and SOUNDKIT[c[2]]) or c[3] }
end
UIH.pingSounds = SOUNDS

local savedVolume
local function Play()
    local s = SOUNDS[db.sound] or SOUNDS[1]
    -- PlaySound has no volume argument, so scale the SFX channel briefly.
    if not savedVolume then savedVolume = GetCVar("Sound_SFXVolume") end
    SetCVar("Sound_SFXVolume", db.volume)
    PlaySound(s.id, "SFX")
    C_Timer.After(1.5, function()
        if savedVolume then
            SetCVar("Sound_SFXVolume", savedVolume)
            savedVolume = nil
        end
    end)
end

local function Ping()
    local now = GetTime()
    if now - lastPlay < 0.5 then return end
    lastPlay = now
    Play()
end

function UIH.PingTest() if db then Play() end end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        UIHelperDB = UIHelperDB or {}
        UIHelperDB.ping = UIHelperDB.ping or {}
        db = UIHelperDB.ping
        UIH.pingDB = db
        if db.enabled == nil then db.enabled = true end
        if not SOUNDS[db.sound or 0] then db.sound = 1 end
        db.volume = db.volume or 1
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("CHAT_MSG_WHISPER")
        self:RegisterEvent("CHAT_MSG_BN_WHISPER")
    elseif db and db.enabled then
        Ping()
    end
end)

function UIH.PingCommand(arg)
    if arg == "on" or arg == "off" then
        db.enabled = arg == "on"
    elseif arg == "test" then
        UIH.PingTest()
        return
    else
        db.enabled = not db.enabled
    end
    print("|cffffd100UIHelper:|r whisper ping " .. (db.enabled and "ON" or "OFF"))
end

