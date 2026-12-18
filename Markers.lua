-- Raid target markers as draggable macros. Each marker is a global macro that
-- sets the mark on your target; drag its icon from the settings window to a bar.
local ADDON, UIH = ...

local NAMES = { "Star", "Circle", "Diamond", "Triangle", "Moon", "Square", "Cross", "Skull" }
UIH.markerNames = NAMES

local function MacroName(i) return "UIH " .. NAMES[i] end
local function Icon(i) return 137000 + i end
local function Body(i)
    if i == 0 then return "/tm 0" end
    return "/tm " .. i
end

local function Ensure(i)
    local name = i == 0 and "UIH Clear Mark" or MacroName(i)
    local icon = i == 0 and 134400 or Icon(i)
    local idx = GetMacroIndexByName(name)
    if idx and idx > 0 then
        local ok, err = pcall(EditMacro, idx, name, icon, Body(i))
        if not ok then print("|cff33ff99UIHelper:|r " .. tostring(err)) end
        return idx
    end
    local ok, res = pcall(CreateMacro, name, icon, Body(i), false)
    if not ok then
        print("|cff33ff99UIHelper:|r couldn't create macro: " .. tostring(res))
        return
    end
    return res
end

-- Creates all marker macros so they also show up in the macro window (/m).
function UIH.CreateMarkerMacros()
    if InCombatLockdown() then
        print("|cff33ff99UIHelper:|r can't create macros in combat.")
        return
    end
    for i = 0, 8 do Ensure(i) end
    print("|cff33ff99UIHelper:|r marker macros created - find them in /macro (General tab) named 'UIH ...'.")
end

-- Picks the marker's macro up onto the cursor, ready to drop on an action slot.
function UIH.PickupMarker(i)
    if InCombatLockdown() then
        print("|cff33ff99UIHelper:|r can't create macros in combat.")
        return
    end
    ClearCursor()
    local idx = Ensure(i)
    if idx then PickupMacro(idx) end
end

-- Marker strip shown with the Raid tab of the social window. Drag an icon to a bar.
local function BuildBar()
    local raid = _G.RaidFrame
    if UIH.markerBar or not raid then return end
    local anchor = _G.FriendsFrame or raid
    local bar = CreateFrame("Frame", nil, raid)
    UIH.markerBar = bar
    bar:SetSize(9 * 34 + 12, 44)
    bar:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 10, 0)
    local bg = bar:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.7)
    local lbl = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("BOTTOM", 0, 2)
    lbl:SetText("UIHelper markers - drag to your action bar")
    for i = 0, 8 do
        local b = CreateFrame("Button", nil, bar)
        b:SetSize(26, 26)
        b:SetPoint("TOPLEFT", 8 + i * 34, -4)
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        if i == 0 then
            t:SetTexture(134400)
        else
            t:SetTexture(Icon(i))
        end
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.25)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function() UIH.PickupMarker(i) end)
        b:SetScript("OnClick", function() UIH.PickupMarker(i) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(i == 0 and "Clear marker" or NAMES[i])
            GameTooltip:AddLine("Drag to an action slot. Marks your target.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", BuildBar)