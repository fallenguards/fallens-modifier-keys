-- The addon's drop downs. In gamepad mode each opens a list of the addon's own in place of the game's menu.
-- luacheck: read globals CreateFrame UIParent InputUtil MenuInputContext ScrollUtil PlaySound SOUNDKIT
-- luacheck: read globals GameTooltip C_Texture
local _, ns = ...
local L = {}
ns.List = L

-- The game's menu, opened by an addon in gamepad mode, leaves the controller's keys marked as the addon's, and the
-- game then refuses its own bars in a fight (FrameControlsManager.lua, at MenuProxy.OnShow and OnClose).
function L.Pad()
    return InputUtil ~= nil and InputUtil.IsGamepadUIEnabled ~= nil and InputUtil.IsGamepadUIEnabled() == true
end

-- the game's menu: its art, insets and rows (Mainline/MenuTemplates.lua, MenuVariants.lua)
local ART_BG = "common-dropdown-bg"
local RING, DOT = "common-dropdown-tickradial", "common-dropdown-icon-radialtick-yellow"
local RING_X, WORDS_X = -3, 1
local LEFT, TOP, RIGHT, BOTTOM = 8, 8, 8, 15
local BG_X, BG_Y, BG_ALPHA = 10, 3, 0.925
local ROW_H, PAD_W, TICK_W = 20, 20, 24
local TALLEST, BAR_ROOM, BAR_GAP = 320, 18, 5

local panel
local hooked = setmetatable({}, { __mode = "k" })

function L.Close()
    if panel then panel:Hide() end
end
function L.Owner() return panel and panel:IsShown() and panel.owner or nil end

local function RowClick(button)
    local row = button.row
    if not row then return end
    if row.sound and PlaySound then PlaySound(row.sound) end
    L.Close()
    row.pick()
end

local function Row(i)
    local button = panel.rows[i]
    if button then return button end
    button = CreateFrame("Button", nil, panel.content)
    button.light = button:CreateTexture(nil, "BACKGROUND")
    button.light:SetAllPoints()
    button.light:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    button.light:SetBlendMode("ADD")
    button.light:Hide()
    button.tick = button:CreateTexture(nil, "ARTWORK", nil, 0)
    button.ticked = button:CreateTexture(nil, "ARTWORK", nil, 1)
    button.words = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    button.words:SetHeight(ROW_H)
    button.words:SetJustifyH("LEFT")
    button.tick:SetAtlas(RING, true)
    button.tick:SetPoint("LEFT", RING_X, 0)
    button.ticked:SetAtlas(DOT, true)
    button.ticked:SetPoint("CENTER", button.tick, "CENTER")
    button.words:SetPoint("LEFT", button.tick, "RIGHT", WORDS_X, 0)
    button:SetScript("OnEnter", function(self)
        if self.row then self.light:Show() end
        -- a choice that says what it does (L.Tip)
        local tip = self.row and L.tips[self.row.text]
        if tip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.row.text)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        self.light:Hide()
        GameTooltip:Hide()
    end)
    button:SetScript("OnClick", RowClick)
    panel.rows[i] = button
    return button
end

local function Build()
    panel = CreateFrame("Frame", nil, UIParent)
    panel:Hide()
    panel:SetFrameStrata("FULLSCREEN_DIALOG")
    panel:SetToplevel(true)
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    local back = panel:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", -BG_X, BG_Y)
    back:SetPoint("BOTTOMRIGHT", BG_X, -BG_Y)
    if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ART_BG) then
        back:SetAtlas(ART_BG)
    else
        back:SetColorTexture(0, 0, 0)
    end
    back:SetAlpha(BG_ALPHA)
    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", LEFT, -TOP)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(1, 1)
    scroll:SetScrollChild(content)
    if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
        local bar = CreateFrame("EventFrame", nil, panel, "MinimalScrollBar")
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", BAR_GAP, 0)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", BAR_GAP, 0)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        bar:SetHideIfUnscrollable(true)
        panel.bar = bar
    end
    panel.scroll, panel.content, panel.rows = scroll, content, {}
    -- a press anywhere else shuts it, as the game's menu
    panel:SetScript("OnEvent", function(self)
        if self:IsMouseOver() or (self.owner and self.owner:IsMouseOver()) then return end
        L.Close()
    end)
    panel:SetScript("OnShow", function(self) self:RegisterEvent("GLOBAL_MOUSE_DOWN") end)
    panel:SetScript("OnHide", function(self)
        self:UnregisterEvent("GLOBAL_MOUSE_DOWN")
        self.owner = nil
    end)
end

-- The list under `owner`, its rows from fill(): { text, on, pick }. Asked for again, it shuts.
function L.Open(owner, fill)
    if not panel then Build() end
    if L.Owner() == owner then return L.Close() end
    local rows = fill()
    if #rows == 0 then return L.Close() end
    panel.owner = owner
    if not hooked[owner] then
        hooked[owner] = true
        owner:HookScript("OnHide", function() if L.Owner() == owner then L.Close() end end)
    end
    local wide, tall = 0, #rows * ROW_H
    for i, row in ipairs(rows) do
        local button = Row(i)
        button.row = row
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel.content, "TOPLEFT", 0, -(i - 1) * ROW_H)
        button:SetPoint("RIGHT", panel.content, "RIGHT", 0, 0)
        button:SetHeight(ROW_H)
        button.light:Hide()
        button.ticked:SetShown(row.on == true)
        button.words:SetText(row.text or "")
        button:Show()
        wide = math.max(wide, (button.words:GetStringWidth() or 0) + TICK_W + WORDS_X)
    end
    for i = #rows + 1, #panel.rows do
        panel.rows[i].row = nil
        panel.rows[i]:Hide()
    end
    local seen = math.min(tall, TALLEST)
    local room = tall > TALLEST and BAR_ROOM or 0
    wide = math.max(wide + PAD_W, (owner:GetWidth() or 0) - LEFT - RIGHT - room)
    panel.content:SetSize(wide, tall)
    panel.scroll:SetSize(wide, seen)
    if panel.scroll.UpdateScrollChildRect then panel.scroll:UpdateScrollChildRect() end
    panel:SetSize(wide + LEFT + RIGHT + room, seen + TOP + BOTTOM)
    panel.scroll:SetVerticalScroll(0)
    panel:SetScale((owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1))
    panel:ClearAllPoints()
    -- over the owner where there is no room under it
    if (owner:GetBottom() or 0) < seen + TOP + BOTTOM and (owner:GetBottom() or 0) > 0 then
        panel:SetPoint("BOTTOMLEFT", owner, "TOPLEFT", 0, 0)
    else
        panel:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, 0)
    end
    panel:Show()
    panel:Raise()
end
L.Row = function(i) return panel and panel.rows[i] end

-- a drop down's choices as rows, from the menu it would have the game show
local function RowsOf(drop)
    drop:GenerateMenu()
    local menu, out = drop:GetMenuDescription(), {}
    if not menu then return out end
    for _, one in menu:EnumerateElementDescriptions() do
        out[#out + 1] = { text = one.text, on = one:IsSelected() == true,
            sound = SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON,
            pick = function() drop:Pick(one, MenuInputContext and MenuInputContext.MouseButton or 2, "LeftButton") end }
    end
    return out
end

-- A choice says what it does where the mouse is on it: by the game's own tooltip in the game's menu, and in the
-- list of our own by the choice's words.
L.tips = {}
function L.Tip(choice, name, text)
    L.tips[name] = text
    choice:SetTooltip(function(tooltip)
        tooltip:SetText(name)
        tooltip:AddLine(text, 1, 1, 1, true)
    end)
end

-- Every drop down of the addon's is made here. Its own opening goes to the list in gamepad mode; every other way
-- it is the game's.
local drops = {}
function L.Drop(parent)
    local drop = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    drops[#drops + 1] = drop
    local open = drop.OpenMenu
    drop.OpenMenu = function(self, ...)
        if not L.Pad() then return open(self, ...) end
        if self:IsEnabled() then L.Open(self, function() return RowsOf(self) end) end
    end
    return drop
end

-- shuts whichever is open, the list or the game's menu at a drop down; whether one was
function L.Shut()
    if L.Owner() then
        L.Close()
        return true
    end
    for _, drop in ipairs(drops) do
        if drop:IsMenuOpen() then
            drop:CloseMenu()
            return true
        end
    end
    return false
end
