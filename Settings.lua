-- UIHelper settings window (/uih).
local ADDON, UIH = ...

local frame

local function Header(parent, text, x, y)
    local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetText(text)
    return fs
end

local function Check(parent, text, x, y)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", x, y)
    cb:SetSize(26, 26)
    local label = cb.text or cb.Text
    if not label then
        label = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
    end
    label:SetText(text)
    return cb
end

local function OpenColorPicker(db, swatch)
    local prev = { r = db.r, g = db.g, b = db.b }
    local function Apply(r, g, b)
        db.r, db.g, db.b = r, g, b
        swatch.tex:SetColorTexture(r, g, b)
        UIH.TabFlashApply()
    end
    local function OnChange()
        Apply(ColorPickerFrame:GetColorRGB())
    end
    local function OnCancel()
        Apply(prev.r, prev.g, prev.b)
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = prev.r, g = prev.g, b = prev.b, hasOpacity = false,
            swatchFunc = OnChange, cancelFunc = OnCancel,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = OnChange
        ColorPickerFrame.cancelFunc = OnCancel
        ColorPickerFrame.previousValues = prev
        ColorPickerFrame:SetColorRGB(prev.r, prev.g, prev.b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()
    end
end

-- Self-contained dropdown (button + scrollable list) so it doesn't depend on
-- UIDropDownMenu. getList() returns { {name=...}, ... }; onSelect(index).
local function MakeDropdown(parent, x, y, width, getList, onSelect)
    local ROW, MAXROWS = 20, 10
    local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    btn:SetSize(width, 24)
    btn:SetPoint("TOPLEFT", x, y)

    local list = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    list:SetFrameStrata("TOOLTIP")
    list:SetToplevel(true)
    list:SetClampedToScreen(true)
    list:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
    list:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    list:SetBackdropColor(0.08, 0.08, 0.08, 0.97)
    list:SetBackdropBorderColor(0.6, 0.5, 0.2, 1)
    list:EnableMouse(true)
    list:EnableMouseWheel(true)
    list:Hide()

    local rows, offset, current = {}, 0, 1
    for i = 1, MAXROWS do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(ROW)
        r:SetPoint("TOPLEFT", 3, -3 - (i - 1) * ROW)
        r:SetPoint("TOPRIGHT", list, "TOPRIGHT", -3, -3 - (i - 1) * ROW)
        r.text = r:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        r.text:SetPoint("LEFT", 6, 0)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.15)
        r:SetScript("OnClick", function(self)
            current = self.index
            btn:SetText(getList()[current].name)
            list:Hide()
            onSelect(current)
        end)
        rows[i] = r
    end

    local bar = CreateFrame("Slider", nil, list)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(10)
    bar:SetPoint("TOPRIGHT", -3, -3)
    bar:SetPoint("BOTTOMRIGHT", -3, 3)
    bar:SetObeyStepOnDrag(true)
    bar:SetValueStep(1)
    local track = bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.08)
    bar:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    local thumb = bar:GetThumbTexture()
    thumb:SetSize(10, 24)
    thumb:SetVertexColor(0.8, 0.65, 0.2, 0.9)
    local Refresh
    local syncing
    bar:SetScript("OnValueChanged", function(_, v)
        if syncing then return end
        offset = floor(v + 0.5)
        Refresh()
    end)

    function Refresh()
        local items = getList()
        local shown = math.min(#items, MAXROWS)
        list:SetSize(width, shown * ROW + 6)
        offset = math.max(0, math.min(offset, #items - shown))
        local scrolls = #items > MAXROWS
        bar:SetShown(scrolls)
        if scrolls then
            syncing = true
            bar:SetMinMaxValues(0, #items - shown)
            bar:SetValue(offset)
            syncing = false
        end
        for i = 1, MAXROWS do
            rows[i]:SetPoint("TOPRIGHT", list, "TOPRIGHT", scrolls and -15 or -3, -3 - (i - 1) * ROW)
        end
        for i = 1, MAXROWS do
            local idx = offset + i
            local r = rows[i]
            if i <= shown and items[idx] then
                r.index = idx
                local mark = idx == current and "|cffffd100" or ""
                r.text:SetText(mark .. items[idx].name)
                r:Show()
            else
                r:Hide()
            end
        end
    end
    list:SetScript("OnMouseWheel", function(_, d)
        offset = offset - d
        Refresh()
    end)
    list:SetScript("OnShow", function(self)
        self:SetScript("OnUpdate", function(s)
            -- Close when clicking elsewhere.
            if IsMouseButtonDown("LeftButton") and not s:IsMouseOver() and not btn:IsMouseOver() then
                s:Hide()
            end
        end)
    end)
    list:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    parent:HookScript("OnHide", function() list:Hide() end)

    btn:SetScript("OnClick", function()
        if list:IsShown() then
            list:Hide()
        else
            offset = math.max(0, current - math.floor(MAXROWS / 2) - 1)
            Refresh()
            list:Show()
        end
    end)

    local obj = { button = btn }
    function obj:SetText(text)
        btn:SetText(text)
        for i, it in ipairs(getList()) do
            if it.name == text then current = i break end
        end
    end
    return obj
end

UIH.MakeDropdown = MakeDropdown

local function Build()
    local db = UIH.tabDB
    local f = CreateFrame("Frame", "UIHelperSettings", UIParent, "BackdropTemplate")
    f:SetSize(340, 400)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()
    tinsert(UISpecialFrames, "UIHelperSettings")

    local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -18)
    title:SetText("UIHelper")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -6, -6)

    -- Which chat tabs may flash
    Header(f, "Flash these chat tabs", 24, -48)
    local y = -70
    f.tabChecks = {}
    for i = 1, (NUM_CHAT_WINDOWS or 10) do
        local cf = _G["ChatFrame" .. i]
        local name = GetChatWindowInfo and GetChatWindowInfo(i)
        if cf and name and name ~= "" then
            local cb = Check(f, name, 24, y)
            cb:SetScript("OnClick", function(self)
                db.tabs[i] = self:GetChecked() and true or false
            end)
            f.tabChecks[i] = { cb = cb, cf = cf }
            y = y - 24
        end
    end

    y = y - 10
    Header(f, "Flash color", 24, y)
    local sw = CreateFrame("Button", nil, f)
    sw:SetSize(26, 26)
    sw:SetPoint("TOPLEFT", 130, y + 6)
    local border = sw:CreateTexture(nil, "BACKGROUND")
    border:SetAllPoints()
    border:SetColorTexture(1, 1, 1)
    sw.tex = sw:CreateTexture(nil, "ARTWORK")
    sw.tex:SetPoint("TOPLEFT", 2, -2)
    sw.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    sw:SetScript("OnClick", function() OpenColorPicker(db, sw) end)
    f.swatch = sw

    y = y - 34
    Header(f, "Flash style", 24, y)
    local sdd2 = MakeDropdown(f, 98, y + 4, 220,
        function()
            local t = {}
            for i, n in ipairs(UIH.tabStyles) do t[i] = { name = n } end
            return t
        end,
        function(i)
            db.style = i
            UIH.TabFlashApply()
        end)
    f.styleName = sdd2

    y = y - 40
    Header(f, "Flash speed", 24, y)
    local sl = CreateFrame("Slider", "UIHelperSpeedSlider", f, "OptionsSliderTemplate")
    sl:SetPoint("TOPLEFT", 24, y - 24)
    sl:SetWidth(290)
    sl:SetMinMaxValues(0.2, 2.0)
    sl:SetValueStep(0.1)
    if sl.SetObeyStepOnDrag then sl:SetObeyStepOnDrag(true) end
    _G[sl:GetName() .. "Low"]:SetText("Fast")
    _G[sl:GetName() .. "High"]:SetText("Slow")
    sl:SetScript("OnValueChanged", function(self, v)
        v = floor(v * 10 + 0.5) / 10
        db.duration = v
        _G[self:GetName() .. "Text"]:SetText(format("%.1fs per pulse", v))
        UIH.TabFlashApply()
    end)
    f.slider = sl

    y = y - 56
    local ping = Check(f, "Play a ping on whispers", 24, y)
    ping:SetScript("OnClick", function(self)
        UIH.pingDB.enabled = self:GetChecked() and true or false
    end)
    f.ping = ping

    y = y - 26
    local mm = Check(f, "Show minimap button", 24, y)
    mm:SetScript("OnClick", function(self)
        UIHelperDB.minimap.hide = not self:GetChecked()
        UIH.UpdateMinimapButton()
    end)
    f.minimap = mm

    y = y - 26
    local ct = Check(f, "Show combat target list", 24, y)
    ct:SetScript("OnClick", function(self)
        UIH.CombatTargetsShow(self:GetChecked() and true or false)
    end)
    f.targets = ct

    y = y - 26
    local np = Check(f, "Extend enemy nameplate range", 24, y)
    np:SetScript("OnClick", function(self)
        UIH.NameplateRangeSet(self:GetChecked() and true or false)
    end)
    f.nameplate = np

    y = y - 40
    local ns = CreateFrame("Slider", "UIHelperNameplateSlider", f, "OptionsSliderTemplate")
    ns:SetPoint("TOPLEFT", 24, y)
    ns:SetWidth(290)
    ns:SetMinMaxValues(UIH.NAMEPLATE_MIN, UIH.NAMEPLATE_MAX)
    ns:SetValueStep(5)
    if ns.SetObeyStepOnDrag then ns:SetObeyStepOnDrag(true) end
    _G[ns:GetName() .. "Low"]:SetText(UIH.NAMEPLATE_MIN)
    _G[ns:GetName() .. "High"]:SetText(UIH.NAMEPLATE_MAX)
    ns:SetScript("OnValueChanged", function(self, v)
        v = floor(v / 5 + 0.5) * 5
        _G[self:GetName() .. "Text"]:SetText(format("%d yards", v))
        if self.syncing then return end
        UIH.NameplateRangeSet(nil, v)
    end)
    f.nameplateRange = ns

    y = y - 22
    Header(f, "Ping sound", 24, y)
    local sdd = MakeDropdown(f, 98, y + 4, 220,
        function() return UIH.pingSounds end,
        function(i)
            UIH.pingDB.sound = i
            UIH.PingTest()
        end)
    f.soundName = sdd

    y = y - 34
    Header(f, "Ping volume", 24, y)
    local vs = CreateFrame("Slider", "UIHelperVolumeSlider", f, "OptionsSliderTemplate")
    vs:SetPoint("TOPLEFT", 24, y - 24)
    vs:SetWidth(290)
    vs:SetMinMaxValues(0, 1)
    vs:SetValueStep(0.05)
    if vs.SetObeyStepOnDrag then vs:SetObeyStepOnDrag(true) end
    _G[vs:GetName() .. "Low"]:SetText("0%")
    _G[vs:GetName() .. "High"]:SetText("100%")
    vs:SetScript("OnValueChanged", function(self, v)
        v = floor(v * 20 + 0.5) / 20
        if UIH.pingDB then UIH.pingDB.volume = v end
        _G[self:GetName() .. "Text"]:SetText(format("%d%%", v * 100))
    end)
    f.volume = vs
    y = y - 40

    local pt = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    pt:SetSize(120, 24)
    pt:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 20)
    pt:SetText("Test ping")
    pt:SetScript("OnClick", UIH.PingTest)

    local test = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    test:SetSize(120, 24)
    test:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 20)
    test:SetText("Test flash")
    test:SetScript("OnClick", UIH.TabFlashTest)

    f:SetHeight(-y + 80)

    f:SetScript("OnShow", function(self)
        for i, t in pairs(self.tabChecks) do
            t.cb:SetChecked(UIH.TabAllowed(t.cf))
        end
        self.styleName:SetText(UIH.tabStyles[db.style])
        self.swatch.tex:SetColorTexture(db.r, db.g, db.b)
        self.slider:SetValue(db.duration)
        self.ping:SetChecked(UIH.pingDB and UIH.pingDB.enabled)
        self.minimap:SetChecked(not UIHelperDB.minimap.hide)
        self.targets:SetChecked(UIH.targetsDB and UIH.targetsDB.shown)
        local npdb = UIH.nameplateDB or {}
        self.nameplate:SetChecked(npdb.enabled)
        self.nameplateRange.syncing = true
        self.nameplateRange:SetValue(npdb.distance or 60)
        self.nameplateRange.syncing = nil
        self.soundName:SetText(UIH.pingSounds[UIH.pingDB.sound].name)
        self.volume:SetValue(UIH.pingDB.volume)
    end)
    return f
end

function UIH.ToggleSettings()
    if not UIH.tabDB then return end
    frame = frame or Build()
    if frame:IsShown() then frame:Hide() else frame:Show() end
end
