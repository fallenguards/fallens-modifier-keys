local _, ns = ...
-- luacheck: globals SLASH_FALLENSMODIFIERKEYS1 SLASH_FALLENSMODIFIERKEYS2 SlashCmdList
-- luacheck: globals FallensModifierKeys_OnAddonCompartmentClick
-- luacheck: read globals CreateFrame UIParent InCombatLockdown C_Timer GetTime GameTooltip GetBindingText
-- luacheck: read globals CreateKeyChordStringUsingMetaKeyState NineSliceUtil
-- luacheck: read globals GRAY_FONT_COLOR NOT_BOUND KEY_BOUND SETTINGS_BIND_KEY_TO_COMMAND_OR_CANCEL
-- luacheck: read globals CreateColor SetOverrideBindingClick ClearOverrideBindings

-- The setup: the action keys, the modifier keys, each on a line. It stands
-- in a window of its own (/fmk, the minimap button; by itself the first
-- time the addon is loaded) or on the addon's page in the game's options:
-- one set of controls, moved to whichever is looked at.
local UI = {}
ns.Window = UI
local Model, Bars, Profiles, Casts = ns.Model, ns.Bars, ns.Profiles, ns.Casts

local NAME, TITLE = "FallensModifierKeysWindow", ns.TITLE
local ESCAPE = NAME .. "Escape"
local WIDTH, EDGE, TOP, GAP, LINE = 580, 18, 44, 8, 24
local INSIDE = WIDTH - EDGE * 2
-- one line of a modifier key: key, how it works, what changes, the bar, minus, plus
local KEY_W, MODE_W, WHAT_W, TO_W, SMALL_W, KEYS_W, ROW_GAP = 104, 84, 150, 136, 24, 230, 4
-- a cast key: its label over its key button, the next one this far on
local CAST_W, CAST_GAP = 120, 24
-- the window's sections, in order; each under a header as high as the game's own
local SECTIONS, HEAD_H = { "bars", "casts", "profile" }, 30
-- taller than the screen less this, the window is drawn smaller, down to this scale
local SCREEN_EDGE, SMALLEST = 40, 0.65
-- a header in the bronze of the window's border: its edge, and its fill from bottom to top
local BRONZE, BRONZE_LOW, BRONZE_TOP = { 0.80, 0.56, 0.32 }, { 0.16, 0.10, 0.05 }, { 0.38, 0.25, 0.13 }
local HEAD_BORDER = { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }
local SIGN = { [true] = "Interface\\Buttons\\UI-MinusButton-Up", [false] = "Interface\\Buttons\\UI-PlusButton-Up" }
-- the profile section's drop downs start this far in, past their labels
local LABEL_W = 90
-- a key's button is the game's own key binding button, at that page's height
local KEY_TEMPLATE, KEY_H = "KeyBindingFrameBindingButtonTemplate", 22
-- the line at the window's foot that says what is waited for: its room is kept when it is empty
local OUTPUT_H = 14
-- that line is bright blue under a rule of its own, so it reads as no part of the section over it
local OUTPUT_COLOR, RULE_H = { 0.3, 0.8, 1 }, 2
-- the twelve key boxes: as wide as the window lets twelve be
local BOX_GAP, NUMBER_H = 3, 14
local BOX_W = math.floor((INSIDE - BOX_GAP * (Model.SPOTS - 1)) / Model.SPOTS)
-- floors: a button grows to its text
local BUTTON_FLOOR, CHROME = 80, 24
-- a fixed-width button's text keeps this far from its sides
local CLIP_PAD = 6

local TEXT = {
    intro = "Hold a key and your action keys press another bar. Let go and they are your own again.",
    keysHead = "1. Your action keys",
    keysNote = "The keys your bars will show when your modifier is held. Click a box and press its key.",
    spotName = "Action key %d",
    holdName = "Modifier key %d",
    keysOf = "The keys of %s",
    ownKeys = "Custom key list",
    holdsHead = "2. Your modifier (keys you'll hold) keys",
    holdsWarn = "Warning: this key will now only serve to activate the action bar you set here.",
    colKey = "Key",
    colMode = "Hold or tap",
    colWhat = "What it does",
    colTo = "Which bar",
    hold = "Hold",
    tap = "Tap",
    toggle = "Toggle",
    modeTip = "Hold: its bar is in use while the key is down. Tap: after a tap, for the next key you press. "
        .. "Toggle: a tap turns it on, the next tap turns it off.",
    -- each way's own entry in that menu, said against the other two
    modeTips = {
        hold = "On while you hold the key down. Let go and it turns off. Tap and Toggle stay on after you let go.",
        tap = "Tap the key and it stays on for your next action key, then turns off. Tap it again or press Escape "
            .. "to turn it off sooner. A key that only switches a bar in place stays on until you tap it again, "
            .. "as Toggle does.",
        toggle = "Tap the key to turn it on, and tap it again to turn it off. Unlike Tap, it stays on however many "
            .. "action keys you press.",
    },
    addHold = "Add a modifier key",
    keysPress = "Action keys press",
    shows = "%s shows",
    hidden = "%s (hidden)",
    tryHead = "3. Try it",
    -- each section's header
    heads = {
        bars = "Modifier keys for your action bars",
        casts = "Self cast and focus cast keys",
        profile = "Profiles",
    },
    tryNote = "Hold or tap a modifier key now: the bar it uses lights up and shows your keys.",
    barProfile = "Action bars",
    castProfile = "Cast keys",
    own = "%s (this character)",
    class = "%s (this class)",
    all = "%s (every character)",
    fight = "The window opens out of a fight.",
    welcome = "Type /fmk to set up your modifier keys.",
    later = "You can modify this at any time later via \"/fmk\", the minimap icon, or the addon settings window.",
    moreTip = "Switch one more bar with this key.",
    lessTip = "Take this line off.",
}
UI.TEXT = TEXT
-- mouse buttons a hold key can be, by the name a click gives them
local MOUSE = { MiddleButton = "BUTTON3" }
for n = 4, 31 do MOUSE["Button" .. n] = "BUTTON" .. n end
-- typed characters whose key has another name
local NAMED = { [" "] = "SPACE" }
-- keys that only go with another: never a key by themselves
local ALONE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true,
    RMETA = true }
-- these empty a box
local CLEAR = { BACKSPACE = true, DELETE = true }

local shell, window, catcher, capture
-- the section new pieces are made on; none: the window itself
local home
-- the page of the game's options the controls sit on; none: the window
local seat
-- the line at the window's foot, as the game's key binding page words it
local said
local rows = {}
local keyAt = 0

local function Warn(why) if why then ns.Warn(why) end end

local function Tip(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.tip, 1, 1, 1, 1, true)
    GameTooltip:Show()
end
local function NoTip() GameTooltip:Hide() end

local function BarLabel(bar)
    if bar.shown then return bar.title end
    return TEXT.hidden:format(bar.title)
end

-- a key as the bars write it: short
local function Short(key)
    local text = GetBindingText(key, 1)
    if type(text) ~= "string" or text == "" then return key end
    return text
end

-- an action key with the modifiers held, in the game's own order
local function Chord(key)
    if CreateKeyChordStringUsingMetaKeyState then return CreateKeyChordStringUsingMetaKeyState(key) end
    return key
end

-- a key is being waited for: fn(key) takes it; `name`: what the key is for
local function Capture(fn, name)
    capture = { fn = fn }
    said = SETTINGS_BIND_KEY_TO_COMMAND_OR_CANCEL:format(name, GetBindingText("ESCAPE"))
    catcher:Show()
    catcher:SetFocus()
    UI.Refresh()
end

-- bound: a key was taken, and the line at the foot says so
function UI.EndCapture(bound)
    local was = capture
    if capture then
        capture = nil
        -- the box losing the focus ends the wait once more: by then there is none
        catcher:ClearFocus()
        catcher:Hide()
    end
    local text = bound and KEY_BOUND or nil
    if not was and said == text then return end
    said = text
    UI.Refresh()
end

-- a key or mouse button came in while one was waited for
function UI.Pressed(key)
    if not capture or ALONE[key] then return end
    if key == "ESCAPE" then return UI.EndCapture() end
    local ok, why, emptied = capture.fn(key)
    if ok then return UI.EndCapture(not emptied) end
    Warn(why)
end

-- Keys are read from a typing box that holds the focus while one is waited
-- for, never from a frame that takes the keyboard.
local function Catcher()
    local box = CreateFrame("EditBox", nil, UIParent)
    box:Hide()
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontNormal")
    box:SetSize(1, 1)
    box:SetAlpha(0)
    box:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
    box:SetScript("OnKeyDown", function(self, key)
        keyAt = GetTime()
        self:SetText("")
        UI.Pressed(key)
    end)
    -- a client that gives the box only what was typed: the character names the key
    box:SetScript("OnChar", function(self, char)
        self:SetText("")
        if GetTime() ~= keyAt then UI.Pressed(NAMED[char] or char:upper()) end
    end)
    box:SetScript("OnEscapePressed", function() UI.EndCapture() end)
    box:SetScript("OnEditFocusLost", function() UI.EndCapture() end)
    return box
end

local function Text(font, text)
    local line = (home or window):CreateFontString(nil, "ARTWORK", font)
    line:SetJustifyH("LEFT")
    line:SetJustifyV("TOP")
    line:SetWidth(INSIDE)
    line:SetWordWrap(true)
    if text then line:SetText(text) end
    return line
end

local function Fit(button)
    button:SetSize(math.max(BUTTON_FLOOR, (button:GetTextWidth() or 0) + CHROME), LINE)
end

local function Push(label, run, tip)
    local button = CreateFrame("Button", nil, home or window, "UIPanelButtonTemplate")
    button:SetText(label)
    Fit(button)
    button.tip = tip
    button:SetScript("OnClick", run)
    button:SetScript("OnEnter", Tip)
    button:SetScript("OnLeave", NoTip)
    return button
end

-- A key's button: the game's own from its key binding page. Text too long for it ends in dots, and
-- hovering shows all of it.
local function KeyButton(width, run)
    local button = CreateFrame("Button", nil, home or window, KEY_TEMPLATE)
    button:SetSize(width, KEY_H)
    button.SelectedHighlight:SetWidth(width)
    local text = button:GetFontString()
    text:ClearAllPoints()
    text:SetPoint("LEFT", button, "LEFT", CLIP_PAD, -1)
    text:SetPoint("RIGHT", button, "RIGHT", -CLIP_PAD, -1)
    text:SetWordWrap(false)
    button:SetScript("OnClick", run)
    button:SetScript("OnEnter", function(self)
        self.tip = text:IsTruncated() and self.full or nil
        Tip(self)
    end)
    button:SetScript("OnLeave", NoTip)
    return button
end

-- a key button as that page fills it: the key, or a gray Not Bound
local function ShowKey(button, text, full, waiting)
    button.full = full
    button:SetText(text or GRAY_FONT_COLOR:WrapTextInColorCode(NOT_BOUND))
    button:SetAlpha(full and 1 or 0.8)
    button:SetSelected(waiting)
end

local function Drop(width, fill)
    local drop = ns.List.Drop(home or window)
    drop:SetWidth(width)
    drop:SetupMenu(fill)
    return drop
end

-- the action keys' own drop down: each bar's keys, or the player's own
local function FillKeys(_, root)
    local keys = Profiles.Data().keys
    for _, bar in ipairs(Bars.List()) do
        root:CreateRadio(TEXT.keysOf:format(BarLabel(bar)),
            function(id) return not keys.list and keys.bar == id end,
            function(id) Warn(select(2, Model.UseBar(id))) end, bar.id)
    end
    root:CreateRadio(TEXT.ownKeys, function() return keys.list ~= nil end,
        function() Warn(select(2, Model.UseList())) end, "own")
end

-- one list of profiles; the bars and the cast keys each pick from it
local function FillProfiles(active, use)
    return function(_, root)
        local shape = { own = TEXT.own, class = TEXT.class, all = TEXT.all }
        for _, entry in ipairs(Profiles.Names()) do
            local label = entry.kind and shape[entry.kind]:format(entry.name) or entry.name
            root:CreateRadio(label, function(name) return active() == name end, function(name)
                local ok, why = use(name)
                if not ok then Warn(why) end
            end, entry.name)
        end
    end
end

-- a row's key button waits for its key
function UI.WaitFor(row)
    local index = row.i
    Capture(function(key) return Model.SetHoldKey(index, key) end, TEXT.holdName:format(index))
    capture.row = row
    UI.Refresh()
end

-- one line of a hold key: its key (on its first line), what changes, the bar it goes to
local function Row(n, i, j)
    if rows[n] then
        rows[n].i, rows[n].j = i, j
        return rows[n]
    end
    -- a drop down fills itself as it is made: its line is known by then
    local row = { i = i, j = j }
    home = window.parts.bars
    local function Line()
        local hold = Profiles.Data().holds[row.i]
        return hold and hold.lines[row.j]
    end
    -- while it waits, a mouse button clicked on it is the key; a right-click empties it, waiting or not
    row.key = KeyButton(KEY_W, function(_, mouse)
        if mouse == "RightButton" then
            UI.EndCapture()
            return Warn(select(2, Model.SetHoldKey(row.i, nil)))
        end
        local taken = MOUSE[mouse]
        if capture and capture.row == row then
            if taken then UI.Pressed(taken) else UI.EndCapture() end
            return
        end
        if taken then return end
        UI.WaitFor(row)
    end)
    row.mode = Drop(MODE_W, function(_, root)
        ns.List.Tip(root:CreateRadio(TEXT.hold, function() return not Model.Tap(row.i) and not Model.Toggle(row.i) end,
            function() Warn(select(2, Model.SetTap(row.i, false))) end, "hold"), TEXT.hold, TEXT.modeTips.hold)
        ns.List.Tip(root:CreateRadio(TEXT.tap, function() return Model.Tap(row.i) end,
            function() Warn(select(2, Model.SetTap(row.i, true))) end, "tap"), TEXT.tap, TEXT.modeTips.tap)
        ns.List.Tip(root:CreateRadio(TEXT.toggle, function() return Model.Toggle(row.i) end,
            function() Warn(select(2, Model.SetToggle(row.i, true))) end, "toggle"), TEXT.toggle, TEXT.modeTips.toggle)
    end)
    row.mode.tip = TEXT.modeTip
    row.mode:HookScript("OnEnter", Tip)
    row.mode:HookScript("OnLeave", NoTip)
    row.what = Drop(WHAT_W, function(_, root)
        local line = Line()
        if not line then return end
        local function On(what) return line.what == what end
        local function Pick(what) Warn(select(2, Model.SetLine(row.i, row.j, what, nil))) end
        root:CreateRadio(TEXT.keysPress, On, Pick, "keys")
        for _, bar in ipairs(Bars.List()) do
            root:CreateRadio(TEXT.shows:format(BarLabel(bar)), On, Pick, bar.id)
        end
    end)
    row.to = Drop(TO_W, function(_, root)
        local line = Line()
        if not line then return end
        for _, bar in ipairs(Bars.List()) do
            root:CreateRadio(BarLabel(bar), function(id) return line.to == id end,
                function(id) Warn(select(2, Model.SetLine(row.i, row.j, nil, id))) end, bar.id)
        end
    end)
    row.less = Push("-", function()
        local hold = Profiles.Data().holds[row.i]
        if #hold.lines > 1 then
            Warn(select(2, Model.RemoveLine(row.i, row.j)))
        else
            Warn(select(2, Model.RemoveHold(row.i)))
        end
    end, TEXT.lessTip)
    row.less:SetSize(SMALL_W, LINE)
    row.more = Push("+", function() Warn(select(2, Model.AddLine(row.i))) end, TEXT.moreTip)
    row.more:SetSize(SMALL_W, LINE)
    row.note = Text("GameFontDisableSmall")
    home = nil
    rows[n] = row
    return row
end

-- a cast key: its name over its key's button
local function CastKey(id)
    local cast = { id = id }
    cast.label = home:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    cast.label:SetJustifyH("LEFT")
    cast.label:SetWordWrap(false)
    cast.label:SetText(Casts.TEXT[id])
    cast.key = KeyButton(CAST_W, function(_, mouse)
        if mouse == "RightButton" then
            UI.EndCapture()
            return Warn(select(2, Model.SetCastKey(id, nil)))
        end
        local taken = MOUSE[mouse]
        if capture and capture.cast == id then
            if taken then UI.Pressed(taken) else UI.EndCapture() end
            return
        end
        if taken then return end
        Capture(function(key)
            if CLEAR[key] then
                local ok, why = Model.SetCastKey(id, nil)
                return ok, why, true
            end
            return Model.SetCastKey(id, key)
        end, Casts.TEXT[id])
        capture.cast = id
        UI.Refresh()
    end)
    return cast
end

local function Place(piece, x, y) piece:SetPoint("TOPLEFT", window, "TOPLEFT", EDGE + x, -y) end

-- shut sections are remembered for the account
local function Open(id) return not (ns.db.shut and ns.db.shut[id]) end

-- A section's header: a bronze bar with the game's own plus or minus at its end.
local function Head(id)
    local head = CreateFrame("Button", nil, window, "BackdropTemplate")
    head:SetHeight(HEAD_H)
    head:SetBackdrop(HEAD_BORDER)
    head:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3])
    head.fill = head:CreateTexture(nil, "BACKGROUND")
    head.fill:SetPoint("TOPLEFT", 3, -3)
    head.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    head.fill:SetColorTexture(1, 1, 1, 1)
    head.fill:SetGradient("VERTICAL", CreateColor(BRONZE_LOW[1], BRONZE_LOW[2], BRONZE_LOW[3], 1),
        CreateColor(BRONZE_TOP[1], BRONZE_TOP[2], BRONZE_TOP[3], 1))
    -- lit under the mouse
    head.glow = head:CreateTexture(nil, "HIGHLIGHT")
    head.glow:SetAllPoints(head.fill)
    head.glow:SetColorTexture(BRONZE[1], BRONZE[2], BRONZE[3], 0.25)
    head.sign = head:CreateTexture(nil, "ARTWORK")
    head.sign:SetSize(16, 16)
    head.sign:SetPoint("RIGHT", head, "RIGHT", -8, 0)
    head.text = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    head.text:SetPoint("LEFT", head, "LEFT", 12, 0)
    head.text:SetText(TEXT.heads[id])
    head:SetScript("OnClick", function()
        UI.EndCapture()
        ns.db.shut = ns.db.shut or {}
        ns.db.shut[id] = Open(id) and true or nil
        UI.Refresh()
    end)
    return head
end

-- the header at y, its section shown or not; the y under the header, and whether it is open
local function Section(id, y)
    local head, open = window.heads[id], Open(id)
    head:ClearAllPoints()
    Place(head, 0, y)
    head:SetPoint("TOPRIGHT", window, "TOPRIGHT", -EDGE, -y)
    head.sign:SetTexture(SIGN[open])
    window.parts[id]:SetShown(open)
    return y + HEAD_H + GAP, open
end

-- a line of text at y, as wide as the window lets it be; the y under it
local function Line(piece, y, gap)
    piece:ClearAllPoints()
    Place(piece, 0, y)
    piece:SetPoint("TOPRIGHT", window, "TOPRIGHT", -EDGE, -y)
    piece:Show()
    return y + piece:GetStringHeight() + (gap or GAP)
end

-- Escape shuts what is open in the window, then the window. The key itself is lent to a button of the window's
-- while it is up: no other key is touched, and the window is in none of the game's own lists of what Escape shuts.
-- A fight shuts the window before the game locks its keys, so Escape is always given back.
local function Escape()
    local button = CreateFrame("Button", ESCAPE, shell)
    button:RegisterForClicks("AnyDown")
    button:SetScript("OnClick", function()
        if not ns.List.Shut() then UI.Close() end
    end)
    shell:SetScript("OnShow", function() SetOverrideBindingClick(shell, true, "ESCAPE", ESCAPE) end)
    shell:SetScript("OnHide", function() ClearOverrideBindings(shell) end)
end

local function Build()
    -- starts shown: hidden before its OnShow is set
    shell = CreateFrame("Frame", NAME, UIParent)
    shell:Hide()
    -- the game's own dialog border over a dark backing, as its own windows wear it
    local back = shell:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", shell, "TOPLEFT", 4, -4)
    back:SetPoint("BOTTOMRIGHT", shell, "BOTTOMRIGHT", -4, 4)
    back:SetColorTexture(0.03, 0.03, 0.04, 0.92)
    if NineSliceUtil and NineSliceUtil.ApplyLayoutByName then NineSliceUtil.ApplyLayoutByName(shell, "Dialog") end
    local title = shell:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", shell, "TOP", 0, -16)
    title:SetText(TITLE)
    local close = CreateFrame("Button", nil, shell, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", shell, "TOPRIGHT", -4, -4)
    shell:SetWidth(WIDTH)
    shell:SetPoint("LEFT", UIParent, "LEFT", 80, 80)
    shell:SetFrameStrata("DIALOG")
    shell:SetToplevel(true)
    shell:SetClampedToScreen(true)
    shell:SetMovable(true)
    shell:EnableMouse(true)
    shell:RegisterForDrag("LeftButton")
    shell:SetScript("OnDragStart", shell.StartMoving)
    shell:SetScript("OnDragStop", shell.StopMovingOrSizing)
    Escape()
    -- every control sits on this: in the window, or on the page in the game's options
    window = CreateFrame("Frame", nil, shell)
    window:SetWidth(WIDTH)
    window:SetPoint("TOPLEFT", shell, "TOPLEFT")
    window:SetScript("OnHide", function() UI.EndCapture() end)
    catcher = Catcher()

    window.parts, window.heads = {}, {}
    for _, id in ipairs(SECTIONS) do
        local part = CreateFrame("Frame", nil, window)
        part:SetAllPoints(window)
        window.parts[id] = part
        window.heads[id] = Head(id)
    end

    home = window.parts.bars
    window.intro = Text("GameFontHighlight", TEXT.intro)
    window.keysHead = Text("GameFontNormalLarge", TEXT.keysHead)
    window.keysNote = Text("GameFontHighlight", TEXT.keysNote)
    window.keysDrop = Drop(KEYS_W, FillKeys)
    -- One box per button of a bar. A click waits for its key; a right-click
    -- empties it. A bar's own keys become the player's at the first change.
    window.boxes = {}
    for i = 1, Model.SPOTS do
        local box = KeyButton(BOX_W, function(_, mouse)
            local taken = MOUSE[mouse]
            if capture and capture.box == i then
                if taken then UI.Pressed(taken) else UI.EndCapture() end
                return
            end
            if taken then return end
            if mouse == "RightButton" then return Warn(select(2, Model.SetKey(i, nil))) end
            Capture(function(key)
                if CLEAR[key] then
                    local ok, why = Model.SetKey(i, nil)
                    return ok, why, true
                end
                return Model.SetKey(i, MOUSE[key] and key or Chord(key))
            end, TEXT.spotName:format(i))
            capture.box = i
            UI.Refresh()
        end)
        box.number = home:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        box.number:SetPoint("TOP", box, "BOTTOM", 0, -2)
        box.number:SetText(tostring(i))
        window.boxes[i] = box
    end
    window.holdsHead = Text("GameFontNormalLarge", TEXT.holdsHead)
    window.holdsWarn = Text("GameFontRed", TEXT.holdsWarn)
    -- what each control of a modifier key's line is
    window.cols = {}
    for n, text in ipairs({ TEXT.colKey, TEXT.colMode, TEXT.colWhat, TEXT.colTo }) do
        local label = home:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        label:SetText(text)
        window.cols[n] = label
    end
    -- the new key's line stands at once; it waits for a key only when its key button is clicked
    window.addHold = Push(TEXT.addHold, function()
        UI.EndCapture()
        Warn(select(2, Model.AddHold()))
    end)
    window.tryHead = Text("GameFontNormalLarge", TEXT.tryHead)
    window.tryNote = Text("GameFontHighlight", TEXT.tryNote)
    home = window.parts.casts
    window.castNote = Text("GameFontHighlight", Casts.TEXT.help)
    window.casts = {}
    for n, kind in ipairs(Casts.KINDS) do window.casts[n] = CastKey(kind.id) end
    window.castBlocked = Text("GameFontRed")
    home = window.parts.profile
    window.profileLabel = Text("GameFontNormal", TEXT.barProfile)
    window.profileLabel:SetWidth(LABEL_W)
    window.profiles = Drop(KEYS_W, FillProfiles(Profiles.Active, Profiles.Use))
    window.castProfileLabel = Text("GameFontNormal", TEXT.castProfile)
    window.castProfileLabel:SetWidth(LABEL_W)
    window.castProfiles = Drop(KEYS_W, FillProfiles(Profiles.CastActive, Profiles.UseCasts))
    home = nil
    window.later = Text("GameFontHighlight", TEXT.later)
    window.output = Text("GameFontWhite")
    window.output:SetJustifyH("CENTER")
    window.output:SetTextColor(OUTPUT_COLOR[1], OUTPUT_COLOR[2], OUTPUT_COLOR[3])
    window.rule = window:CreateTexture(nil, "ARTWORK")
    window.rule:SetColorTexture(OUTPUT_COLOR[1], OUTPUT_COLOR[2], OUTPUT_COLOR[3], 0.6)
    window.rule:SetHeight(RULE_H)

    Model.OnChange(UI.Refresh)
end

-- Taller than its room (the screen, or the page it sits on), it is drawn smaller: nothing is cut off.
local function FitRoom(height)
    local room = seat and seat:GetHeight() or (UIParent:GetHeight() - SCREEN_EDGE)
    local scale = 1
    if type(room) == "number" and room > 0 and height > room then scale = math.max(SMALLEST, room / height) end
    if seat then
        window:SetScale(scale)
    else
        window:SetScale(1)
        shell:SetScale(scale)
    end
end

-- lays every piece out again from the profile in use
function UI.Refresh()
    if not (window and window:IsVisible()) then return end
    local data = Profiles.Data()
    local y, open = Section("bars", TOP)
    if open then
        y = Line(window.intro, y, GAP * 2)

        y = Line(window.keysHead, y)
        y = Line(window.keysNote, y)
        window.keysDrop:ClearAllPoints()
        Place(window.keysDrop, 0, y)
        window.keysDrop:GenerateMenu()
        y = y + LINE + GAP
        local spots = Model.Spots()
        for i, box in ipairs(window.boxes) do
            box:ClearAllPoints()
            Place(box, (i - 1) * (BOX_W + BOX_GAP), y)
            -- too narrow for Not Bound: an empty box is blank
            ShowKey(box, spots[i] and Short(spots[i]) or "", spots[i] and Model.Label(spots[i]) or nil,
                capture ~= nil and capture.box == i)
        end
        y = y + KEY_H + NUMBER_H + GAP * 2

        y = Line(window.holdsHead, y)
        y = Line(window.holdsWarn, y)
        local x = 0
        for n, width in ipairs({ KEY_W, MODE_W, WHAT_W, TO_W }) do
            local label = window.cols[n]
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", window, "TOPLEFT", EDGE + x + 2, -y)
            label:SetPoint("TOPRIGHT", window, "TOPLEFT", EDGE + x + width, -y)
            label:SetShown(#data.holds > 0)
            x = x + width + ROW_GAP
        end
        if #data.holds > 0 then y = y + window.cols[1]:GetStringHeight() + 3 end
        local used = 0
        for i, hold in ipairs(data.holds) do
            for j in ipairs(hold.lines) do
                used = used + 1
                local row = Row(used, i, j)
                local first = j == 1
                row.key:SetShown(first)
                local name = hold.key and Model.Label(hold.key) or nil
                ShowKey(row.key, name, name, capture ~= nil and capture.row == row)
                row.key:ClearAllPoints()
                Place(row.key, 0, y + (LINE - KEY_H) / 2)
                row.mode:SetShown(first)
                row.mode:ClearAllPoints()
                Place(row.mode, KEY_W + ROW_GAP, y)
                row.mode:GenerateMenu()
                row.what:ClearAllPoints()
                Place(row.what, KEY_W + MODE_W + ROW_GAP * 2, y)
                row.what:Show()
                row.what:GenerateMenu()
                row.to:ClearAllPoints()
                row.to:SetPoint("LEFT", row.what, "RIGHT", ROW_GAP, 0)
                row.to:Show()
                row.to:GenerateMenu()
                row.less:ClearAllPoints()
                row.less:SetPoint("LEFT", row.to, "RIGHT", ROW_GAP, 0)
                row.less:Show()
                row.more:ClearAllPoints()
                row.more:SetPoint("LEFT", row.less, "RIGHT", 2, 0)
                row.more:SetShown(j == #hold.lines)
                y = y + LINE + GAP / 2
                if j == #hold.lines then
                    row.note:SetText(Model.Sentence(i))
                    y = Line(row.note, y, GAP * 1.5)
                else
                    row.note:Hide()
                end
            end
        end
        for n = used + 1, #rows do
            local row = rows[n]
            row.key:Hide(); row.mode:Hide(); row.what:Hide(); row.to:Hide(); row.less:Hide(); row.more:Hide()
            row.note:Hide()
        end
        window.addHold:ClearAllPoints()
        Place(window.addHold, 0, y)
        y = y + LINE + GAP * 2

        y = Line(window.tryHead, y)
        y = Line(window.tryNote, y, GAP * 2)
    end

    y, open = Section("casts", y)
    if open then
        y = Line(window.castNote, y)
        for n, cast in ipairs(window.casts) do
            local left = (n - 1) * (CAST_W + CAST_GAP)
            cast.label:ClearAllPoints()
            cast.label:SetPoint("TOPLEFT", window, "TOPLEFT", EDGE + left + 2, -y)
            cast.label:SetPoint("TOPRIGHT", window, "TOPLEFT", EDGE + left + CAST_W, -y)
            local name = Model.CastKey(cast.id)
            name = name and Model.Label(name) or nil
            ShowKey(cast.key, name, name, capture ~= nil and capture.cast == cast.id)
            cast.key:ClearAllPoints()
            Place(cast.key, left, y + cast.label:GetStringHeight() + 3)
        end
        y = y + window.casts[1].label:GetStringHeight() + 3 + KEY_H + GAP * 2
        local notes = {}
        for _, cast in ipairs(window.casts) do notes[#notes + 1] = Model.CastNote(cast.id) end
        window.castBlocked:SetText(table.concat(notes, "\n"))
        if #notes > 0 then y = Line(window.castBlocked, y - GAP, GAP * 2) else window.castBlocked:Hide() end
    end

    y, open = Section("profile", y)
    if open then
        for _, pair in ipairs({ { window.profileLabel, window.profiles },
            { window.castProfileLabel, window.castProfiles } }) do
            local label, drop = pair[1], pair[2]
            label:ClearAllPoints()
            Place(label, 0, y + 6)
            drop:ClearAllPoints()
            Place(drop, LABEL_W, y)
            drop:GenerateMenu()
            y = y + LINE + GAP
        end
        y = y + GAP
    end

    y = Line(window.later, y, GAP)
    window.rule:ClearAllPoints()
    Place(window.rule, 0, y)
    window.rule:SetPoint("TOPRIGHT", window, "TOPRIGHT", -EDGE, -y)
    window.rule:SetShown(said ~= nil)
    y = y + RULE_H + GAP
    window.output:SetText(said or "")
    y = math.max(Line(window.output, y, 0), y + OUTPUT_H)
    window:SetHeight(y + EDGE)
    shell:SetHeight(y + EDGE)
    FitRoom(y + EDGE)
end

-- the controls go where they are looked at: the window (no parent named) or a page
local function Seat(page)
    ns.Start()
    if not window then Build() end
    -- the bars are looked for anew: one may have come or gone
    ns.Layers.Apply(false, true)
    Casts.Apply(true)
    local parent = page or shell
    seat = page
    window:SetParent(parent)
    window:ClearAllPoints()
    window:SetPoint("TOPLEFT", parent, "TOPLEFT")
    window:Show()
end

function UI.Open()
    if InCombatLockdown() then return ns.Say(TEXT.fight) end
    Seat()
    shell:Show()
    UI.Refresh()
end

-- on the addon's page in the game's options
function UI.Dock(page)
    Seat(page)
    shell:Hide()
    UI.Refresh()
end

function UI.Shown() return shell ~= nil and shell:IsShown() end

function UI.Close()
    UI.EndCapture()
    if shell then shell:Hide() end
end

function UI.Toggle()
    if UI.Shown() then return UI.Close() end
    UI.Open()
end

-- for the tests and the dev addon: the window and its rows
function UI.Parts() return window, rows end

ns.OnStart(function()
    Profiles.OnChange(function() UI.Refresh() end)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", UI.Close)
    -- once per account: the window is where everything starts
    if not ns.db.welcomed then
        C_Timer.After(2, function()
            if ns.db.welcomed then return end
            if InCombatLockdown() then return ns.Say(TEXT.welcome) end
            ns.db.welcomed = true
            UI.Open()
        end)
    end
end)

function FallensModifierKeys_OnAddonCompartmentClick() UI.Toggle() end

SLASH_FALLENSMODIFIERKEYS1 = "/fmk"
SLASH_FALLENSMODIFIERKEYS2 = "/modkeys"
SlashCmdList.FALLENSMODIFIERKEYS = function() UI.Toggle() end
