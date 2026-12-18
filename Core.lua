-- UIHelper core: slash command dispatch shared by all modules.
local ADDON, UIH = ...

SLASH_UIHELPER1 = "/uih"
SLASH_UIHELPER2 = "/ctf"
SlashCmdList.UIHELPER = function(msg)
    msg = strlower(strtrim(msg or ""))
    local cmd, rest = msg:match("^(%S+)%s*(.-)$")
    if cmd == nil or cmd == "config" then
        UIH.ToggleSettings()
    elseif cmd == "test" then
        UIH.TabFlashTest()
    elseif cmd == "minimap" then
        UIHelperDB.minimap.hide = not UIHelperDB.minimap.hide
        UIH.UpdateMinimapButton()
    elseif cmd == "ping" then
        UIH.PingCommand(rest)
    elseif cmd == "targets" then
        UIH.CombatTargetsCommand(rest)
    else
        print("|cffffd100UIHelper:|r")
        print("  /uih - open settings")
        print("  /uih test - test the tab flash")
        print("  /uih ping [on|off|test] - whisper ping sound")
        print("  /uih targets [show|hide|clear|print] - combat target list")
        print("  /uih minimap - show/hide the minimap button")
    end
end


-- Minimap button (LibDataBroker + LibDBIcon, so minimap skins can collect it).
local LDB = LibStub and LibStub:GetLibrary("LibDataBroker-1.1", true)
local LDBIcon = LibStub and LibStub:GetLibrary("LibDBIcon-1.0", true)

local launcher = LDB and LDB:NewDataObject("UIHelper", {
    type = "launcher",
    text = "UIHelper",
    icon = "Interface\\Icons\\INV_Letter_15",
    OnClick = function() UIH.ToggleSettings() end,
    OnTooltipShow = function(tip)
        tip:AddLine("UIHelper")
        tip:AddLine("|cffffffffClick:|r Settings")
        tip:AddLine("|cffffffffDrag:|r Move button")
    end,
})

function UIH.UpdateMinimapButton()
    if not LDBIcon or not UIHelperDB then return end
    if UIHelperDB.minimap.hide then
        LDBIcon:Hide("UIHelper")
    else
        LDBIcon:Show("UIHelper")
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterEvent("ADDON_LOADED")
    UIHelperDB = UIHelperDB or {}
    UIHelperDB.minimap = UIHelperDB.minimap or {}
    if LDBIcon and launcher and not LDBIcon:IsRegistered("UIHelper") then
        LDBIcon:Register("UIHelper", launcher, UIHelperDB.minimap)
    end
end)
