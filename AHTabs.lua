-- Auction House tab manager (merged from AHTabManager): wraps extra addon tabs onto a second row and matches skinned tabs.
local ADDON, UIH = ...
local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
if isLoaded and isLoaded("AHTabManager") then return end -- standalone copy is active; avoid double layout
local BLIZZARD_TABS = 3
local SKIN_BG_TEXTURE = "Interface\\AddOns\\EllesmereUI\\media\\modern_blizz.png"

local frame = CreateFrame("Frame")
local ah, lastSig, elapsed = nil, nil, 0
local strips = {}
local styled = setmetatable({}, { __mode = "k" })
local skin = { checked = false }

local function isBlizzardTab(tab, index)
  if tab.displayMode ~= nil then return true end
  return index <= BLIZZARD_TABS
end

local function defaultGap()
  if WOW_PROJECT_ID == WOW_PROJECT_MAINLINE or (WOW_PROJECT_CAMELOT and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT) then
    return 3
  end
  return -14
end

local function isBlank(tex)
  if not tex then return true end
  local t = tex:GetTexture()
  return t == nil or t == "" or t == 0
end

-- Detects whether Blizzard's own tabs have been reskinned (flat tabs with no stock art) and reads their look.
local function probeSkin()
  local ref = ah.Tabs and ah.Tabs[1]
  if not ref then return end
  local flat = isBlank(ref.Left) and isBlank(ref.Middle) and isBlank(ref.Right)
  if not flat then
    skin.flat, skin.checked = false, true
    return
  end
  skin.flat, skin.checked = true, true
  skin.height = ref:GetHeight()
  for _, r in ipairs({ ref:GetRegions() }) do
    local ot = r:GetObjectType()
    if ot == "FontString" and not skin.font then
      local text = r:GetText()
      local _, _, _, a = r:GetTextColor()
      if text and text ~= "" and (a or 0) > 0.01 then
        local path, size, flags = r:GetFont()
        if path then skin.font, skin.fontSize, skin.fontFlags = path, size, flags end
      end
    elseif ot == "Texture" and not skin.accent and r:GetHeight() <= 2.5 and r:GetNumPoints() == 2 then
      local cr, cg, cb = r:GetVertexColor()
      if cr then skin.accent = { cr, cg, cb } end
    end
  end
  if skin.height and skin.height < 1 then skin.height = nil end
end

local function styleTab(tab)
  if styled[tab] then return end
  local s = {}
  styled[tab] = s
  for _, k in ipairs({ "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled" }) do
    if tab[k] and tab[k].SetTexture then
      tab[k]:SetTexture("")
      if tab[k].SetAtlas then tab[k]:SetAtlas("") end
    end
  end
  local hl = tab.GetHighlightTexture and tab:GetHighlightTexture()
  if hl then hl:SetTexture("") end

  s.bg = tab:CreateTexture(nil, "BACKGROUND")
  s.bg:SetAllPoints()
  s.bg:SetColorTexture(0.068, 0.056, 0.052, 1)

  s.wash = tab:CreateTexture(nil, "ARTWORK", nil, -6)
  s.wash:SetAllPoints()
  s.wash:SetColorTexture(1, 1, 1, 0.02)
  s.wash:SetBlendMode("ADD")
  s.wash:Hide()

  s.underline = tab:CreateTexture(nil, "OVERLAY", nil, 6)
  s.underline:SetHeight(1)
  s.underline:SetPoint("BOTTOMLEFT")
  s.underline:SetPoint("BOTTOMRIGHT")
  local a = skin.accent or { 1, 1, 1 }
  s.underline:SetColorTexture(a[1], a[2], a[3], 1)
  s.underline:Hide()

  s.blizLabel = tab.Text or (tab.GetFontString and tab:GetFontString())
  s.label = tab:CreateFontString(nil, "OVERLAY")
  s.label:SetFont(skin.font or "Fonts\\FRIZQT__.TTF", skin.fontSize or 11, skin.fontFlags or "")
  s.label:SetPoint("CENTER")
  if tab.SetPushedTextOffset then tab:SetPushedTextOffset(0, 0) end

  tab:HookScript("OnEnter", function() s.hover = true end)
  tab:HookScript("OnLeave", function() s.hover = false end)
end

local function isSelected(tab)
  if tab.frameRef then return tab.frameRef:IsShown() end
  return not tab:IsEnabled()
end

local function refreshTab(tab)
  local s = styled[tab]
  if not s then return end
  if s.blizLabel then
    s.blizLabel:SetTextColor(0, 0, 0, 0)
    s.label:SetText(s.blizLabel:GetText() or "")
  end
  for _, k in ipairs({ "Left", "Middle", "Right", "LeftDisabled", "MiddleDisabled", "RightDisabled", "LeftActive", "MiddleActive", "RightActive", "Highlight", "HighlightTexture", "Selected", "SelectedTexture" }) do
    local r = tab[k]
    if r and r.SetAlpha then r:SetAlpha(0) end
  end
  local hl = tab.GetHighlightTexture and tab:GetHighlightTexture()
  if hl then hl:SetAlpha(0) end
  local sel = isSelected(tab)
  s.label:SetTextColor(1, 1, 1, (sel or s.hover) and 1 or 0.5)
  s.underline:SetShown(sel)
  s.wash:SetShown(sel)
  if skin.height and math.abs(tab:GetHeight() - skin.height) > 0.5 then
    tab:SetHeight(skin.height)
  end
end

-- Returns Blizzard's last tab and the ordered list of addon tabs.
local function collect()
  local extras, seen, lastBlizz = {}, {}, nil
  for i, tab in ipairs(ah.Tabs or {}) do
    if isBlizzardTab(tab, i) then
      lastBlizz = tab
    elseif not seen[tab] then
      seen[tab] = true
      extras[#extras + 1] = tab
    end
  end
  local lib = LibStub and LibStub("LibAHTab-1-0", true)
  local state = lib and lib.internalState
  if state and state.Tabs then
    for _, tab in ipairs(state.Tabs) do
      if not seen[tab] then
        seen[tab] = true
        extras[#extras + 1] = tab
      end
    end
  end
  return lastBlizz, extras
end

local function getStrip(row)
  local strip = strips[row]
  if strip then return strip end
  strip = CreateFrame("Frame", nil, ah)
  strip:SetFrameLevel(ah:GetFrameLevel())
  strip:EnableMouse(false)
  strip.bg = strip:CreateTexture(nil, "BACKGROUND", nil, -8)
  strip.bg:SetAllPoints()
  strip.overlay = strip:CreateTexture(nil, "BACKGROUND", nil, -7)
  strip.overlay:SetAllPoints()
  strips[row] = strip
  return strip
end

local function paintStrip(strip)
  strip.bg:SetColorTexture(0, 0, 0, 0)
  strip.overlay:Hide()
end

local borders = setmetatable({}, { __mode = "k" })

local function borderThickness()
  local scale = ah:GetEffectiveScale()
  local _, physH = GetPhysicalScreenSize()
  if scale and scale > 0 and physH and physH > 0 then
    return 2 * UIParent:GetHeight() * UIParent:GetEffectiveScale() / (physH * scale)
  end
  return 2
end

local function titleColor()
  local title = (ah.TitleContainer and ah.TitleContainer.TitleText) or ah.TitleText
  if title and title.GetTextColor then
    local r, g, b = title:GetTextColor()
    if r then return r, g, b end
  end
  return 1, 1, 1
end

local function drawBorder(tab, th, r, g, b)
  local edges = borders[tab]
  if not edges then
    edges = {}
    for i = 2, 4 do
      edges[i] = tab:CreateTexture(nil, "OVERLAY", nil, 7)
    end
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT")
    edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT")
    edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT")
    borders[tab] = edges
  end
  edges[2]:SetHeight(th)
  edges[3]:SetWidth(th); edges[4]:SetWidth(th)
  for i = 2, 4 do edges[i]:SetColorTexture(r, g, b, 1) end
end
local function layout()
  if not (ah and ah:IsShown()) then return end
  local lastBlizz, extras = collect()
  if not lastBlizz then return end
  if not skin.checked or (skin.flat and not (skin.font and skin.accent)) then probeSkin() end

  local visible = {}
  for _, tab in ipairs(extras) do
    if tab:IsShown() then visible[#visible + 1] = tab end
  end
  for _, tab in ipairs(visible) do
    if skin.flat then styleTab(tab) end
    refreshTab(tab)
  end

  local th, br, bg, bb = borderThickness(), titleColor()
  for i, tab in ipairs(ah.Tabs or {}) do
    if isBlizzardTab(tab, i) and tab:IsShown() then drawBorder(tab, th, br, bg, bb) end
  end
  for _, tab in ipairs(visible) do drawBorder(tab, th, br, bg, bb) end

  local sig = #visible .. ":" .. math.floor(ah:GetWidth())
  for _, tab in ipairs(visible) do sig = sig .. ":" .. math.floor(tab:GetWidth()) end
  if sig == lastSig then return end

  local left, bottom, right = ah:GetLeft(), ah:GetBottom(), ah:GetRight()
  local bRight, bBottom, bTop = lastBlizz:GetRight(), lastBlizz:GetBottom(), lastBlizz:GetTop()
  if not (left and bottom and right and bRight and bBottom and bTop) then return end
  lastSig = sig

  local startX = bRight - left
  local topY = bTop - bottom
  local maxX = right - left

  local g = defaultGap()
  local t1, t2 = ah.Tabs[1], ah.Tabs[2]
  if t1 and t2 and t1:GetRight() and t2:GetLeft() and isBlizzardTab(t2, 2) then
    g = t2:GetLeft() - t1:GetRight()
  end

  local step = bTop - bBottom
  for _, tab in ipairs(visible) do step = math.max(step, tab:GetHeight()) end
  local baseLevel = lastBlizz:GetFrameLevel()
  local indentX = (t1 and t1:GetLeft() or left) - left
  local x, row, rowsUsed = startX, 0, 0
  for _, tab in ipairs(visible) do
    local w = tab:GetWidth()
    if x + w > maxX and x > (row == 0 and startX or indentX - g) then
      row = row + 1
      x = indentX - g
    end
    tab:ClearAllPoints()
    tab:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", x + g, topY - row * step)
    tab:SetFrameLevel(math.max(ah:GetFrameLevel() + 1, baseLevel - row))
    x = x + w + g
    rowsUsed = row + 1
  end
  if rowsUsed < 1 then rowsUsed = 1 end

  for r, strip in pairs(strips) do
    if r >= rowsUsed then strip:Hide() end
  end
  for r = 0, rowsUsed - 1 do
    local strip = getStrip(r)
    paintStrip(strip)
    strip:ClearAllPoints()
    strip:SetPoint("TOPLEFT", ah, "BOTTOMLEFT", 0, topY - r * step)
    strip:SetPoint("TOPRIGHT", ah, "BOTTOMRIGHT", 0, topY - r * step)
    strip:SetHeight(step)
    strip:Show()
  end
end

local function onUpdate(_, dt)
  elapsed = elapsed + dt
  if elapsed < 0.25 then return end
  elapsed = 0
  layout()
end

local function hookAH()
  if ah or not AuctionHouseFrame then return end
  ah = AuctionHouseFrame
  ah:HookScript("OnShow", function()
    lastSig = nil
    frame:SetScript("OnUpdate", onUpdate)
    C_Timer.After(0, layout)
  end)
  ah:HookScript("OnHide", function() frame:SetScript("OnUpdate", nil) end)
  ah:HookScript("OnSizeChanged", function() lastSig = nil end)
  if ah:IsShown() then
    frame:SetScript("OnUpdate", onUpdate)
  end
end

frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("AUCTION_HOUSE_SHOW")
frame:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name ~= "Blizzard_AuctionHouseUI" and name ~= ADDON then return end
  hookAH()
end)







