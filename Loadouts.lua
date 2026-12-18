-- Per-specialization equipment loadouts. A dropdown next to the talent window's
-- search box picks an equipment set for the spec being viewed; when the active
-- spec changes (Activate), that spec's set is equipped.
local ADDON, UIH = ...

local PFX = "|cff33ff99UIHelper:|r "
local viewed
local dropdown
local pending

local function DB()
    UIHelperDB = UIHelperDB or {}
    UIHelperDB.loadouts = UIHelperDB.loadouts or {}
    return UIHelperDB.loadouts
end

local function ActiveGroup()
    if C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup then
        return C_SpecializationInfo.GetActiveSpecGroup() or 1
    end
    return GetActiveTalentGroup and GetActiveTalentGroup() or 1
end

local function SetNames()
    local list = { { name = "None" } }
    local names, seen = {}, {}
    local function add(n)
        if type(n) == "string" and n ~= "" and not seen[n] then
            seen[n] = true
            names[#names + 1] = n
        end
    end
    if C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs then
        local ok, ids = pcall(C_EquipmentSet.GetEquipmentSetIDs)
        for _, id in ipairs(ok and ids or {}) do
            local ok2, n = pcall(C_EquipmentSet.GetEquipmentSetInfo, id)
            if ok2 then add(n) end
        end
    end
    if GetNumEquipmentSets then
        for i = 1, GetNumEquipmentSets() do
            local ok, n = pcall(GetEquipmentSetInfo, i)
            if ok then add(n) end
        end
    end
    table.sort(names)
    for _, n in ipairs(names) do list[#list + 1] = { name = n } end
    return list
end
local function GroupLabel(g)
    return g == 2 and (SECONDARY or "Secondary") or (PRIMARY or "Primary")
end

local function ShowCurrent()
    if not dropdown then return end
    local g = viewed or ActiveGroup()
    local name = DB()[g]
    local exists = false
    if name and C_EquipmentSet and C_EquipmentSet.GetEquipmentSetID then
        exists = C_EquipmentSet.GetEquipmentSetID(name) ~= nil
    end
    if not exists then name = "None" end
    dropdown:SetText(name)
    dropdown.button:SetText("Gear: " .. name)
end

local function Equip(g)
    local name = DB()[g]
    if not name or not C_EquipmentSet then return end
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if not id then return end
    local _, _, _, equipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    if equipped then return end
    if InCombatLockdown() then
        pending = g
        return
    end
    C_EquipmentSet.UseEquipmentSet(id)
    print(PFX .. "equipped " .. name .. " for " .. GroupLabel(g) .. " spec.")
end

local function Build()
    local psf = _G.PlayerSpellsFrame
    local tf = psf and psf.TalentsFrame
    if dropdown or not (tf and tf.SearchBox and UIH.MakeDropdown) then return dropdown ~= nil end

    dropdown = UIH.MakeDropdown(tf, 0, 0, 170, SetNames, function(i)
        local name = SetNames()[i].name
        DB()[viewed or ActiveGroup()] = (name ~= "None") and name or nil
        ShowCurrent()
    end)
    local btn = dropdown.button
    btn:ClearAllPoints()
    btn:SetPoint("RIGHT", tf.SearchBox, "LEFT", -8, 0)
    btn:SetHeight(22)
    btn:SetFrameStrata("DIALOG")
    btn:SetFrameLevel(tf:GetFrameLevel() + 100)
    btn:EnableMouse(true)
    btn:RegisterForClicks("LeftButtonUp")
    btn:HookScript("OnClick", function()
        local n = #SetNames() - 1
        if n == 0 then print(PFX .. "no equipment sets found. Create one in the character panel Equipment Manager.") end
    end)
    btn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Equipment loadout")
        GameTooltip:AddLine("Equipped when you activate the " .. GroupLabel(viewed or ActiveGroup()) .. " spec.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:HookScript("OnLeave", GameTooltip_Hide)

    -- Follow the Primary / Secondary tab being viewed.
    if tf.TabSystem then
        for idx, tab in ipairs({ tf.TabSystem:GetChildren() }) do
            if tab.HookScript then
                tab:HookScript("OnClick", function(self)
                    local text = self.GetText and self:GetText()
                    viewed = (text == SECONDARY and 2) or (text == PRIMARY and 1) or idx
                    ShowCurrent()
                end)
            end
        end
    end
    tf:HookScript("OnShow", function()
        viewed = ActiveGroup()
        ShowCurrent()
    end)
    viewed = ActiveGroup()
    ShowCurrent()
    return true
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(self, event, name)
    if event == "ADDON_LOADED" then
        if name ~= "Blizzard_PlayerSpells" then return end
        C_Timer.After(0, function()
            if not pcall(Build) then return end
            if not dropdown and _G.PlayerSpellsFrame then
                _G.PlayerSpellsFrame:HookScript("OnShow", function() pcall(Build) end)
            end
        end)
    elseif event == "PLAYER_LOGIN" then
        if pcall(Build) and not dropdown and _G.PlayerSpellsFrame then
            _G.PlayerSpellsFrame:HookScript("OnShow", function() pcall(Build) end)
        end
    elseif event == "ACTIVE_TALENT_GROUP_CHANGED" then
        pending = nil
        C_Timer.After(0.5, function()
            Equip(ActiveGroup())
            ShowCurrent()
        end)
    elseif event == "PLAYER_REGEN_ENABLED" and pending then
        local g = pending
        pending = nil
        if g == ActiveGroup() then Equip(g) end
    end
end)