-- The setup window in the fake client: lua tools/tests/run.lua tools/tests/window_test.lua
-- luacheck: ignore
local function parts() return NS.Window.Parts() end
local function clickOn(button, mouse) button.scripts.OnClick(button, mouse or "LeftButton") end
local function typeKey(key) W.focus.scripts.OnKeyDown(W.focus, key) end
local function pick(drop, label)
    for _, row in ipairs(drop.rows) do
        if row.label == label then row.pick() return true end
    end
    return false
end
local function has(drop, label)
    for _, row in ipairs(drop.rows) do
        if row.label == label then return true end
    end
    return false
end

print("== the first login")
boot()
check(parts() == nil, "nothing is built at login")
flush(3)
local window, rows = parts()
check(window ~= nil and NS.Window.Shown(), "the window opens by itself")
check(FallensModifierKeysDB.welcomed == true, "and that is remembered")
check(window.keysDrop.Text:GetText() == "The keys of Action Bar 1", "the action keys read: " .. tostring(window.keysDrop.Text:GetText()))
check(#window.boxes == 12 and window.boxes[1]:GetText() == "1" and window.boxes[7]:GetText() == "SHIFT-1"
    and window.boxes[8]:GetText() == "", "twelve boxes show its keys, one per button: box 7 reads " .. tostring(window.boxes[7]:GetText()))
check(has(window.keysDrop, "The keys of Action Bar 5 (hidden)"), "a bar that is off is marked hidden")
check(window.h and window.h > 200, "the window has a height")

local PROMPT = SETTINGS_BIND_KEY_TO_COMMAND_OR_CANCEL
local function waits(button) return button.selected == true and W.focus ~= nil end
print("== a modifier key: its line stands at once")
clickOn(window.addHold)
local holds = NS.Profiles.Data().holds
check(#holds == 1 and holds[1].key == false, "Add a modifier key adds its line right away, the key still to be set")
check(rows[1].key:IsShown() and rows[1].key:GetText() == NOT_BOUND and W.focus == nil and not rows[1].key.selected,
    "its key button reads Not Bound and waits for nothing: " .. tostring(rows[1].key:GetText()))
check(rows[1].key.template == "KeyBindingFrameBindingButtonTemplate" and window.boxes[1].template == rows[1].key.template,
    "the key button and the twelve boxes are the game's own key binding button")
check(window.output:GetText() == "" and not window.rule:IsShown(), "the line at the foot is empty, no rule over it")
clickOn(rows[1].key)
check(waits(rows[1].key) and rows[1].key:GetText() == NOT_BOUND, "clicked, the key button is lit and waits; its text stays")
check(window.output:GetText() == PROMPT:format("Modifier key 1", "ESCAPE") and window.rule:IsShown(),
    "the line at the foot: " .. tostring(window.output:GetText()))
check(rows[1].mode:IsShown() and rows[1].what:IsShown() and rows[1].to.Text:GetText() == "Action Bar 2",
    "the rest of the line is there already: Hold or Tap, what changes, the bar")
check(window.holdsWarn:IsShown(), "the warning under the heading stays")
typeKey("LSHIFT")
check(holds[1].key == false and W.focus ~= nil, "Shift alone is nothing and it still waits")
typeKey("Z")
check(#holds == 1 and holds[1].key == "Z", "Z is the modifier key")
check(W.focus == nil and not rows[1].key.selected and window.output:GetText() == KEY_BOUND,
    "the wait is over, the button is no longer lit, the foot says: " .. tostring(window.output:GetText()))
local row = rows[1]
check(row.key:IsShown() and row.key:GetText() == "Z", "its row shows the key")
check(row.what.Text:GetText() == "Action keys press", "what changes: " .. tostring(row.what.Text:GetText()))
check(row.to.Text:GetText() == "Action Bar 2", "the bar: " .. tostring(row.to.Text:GetText()))
check(row.note:GetText() == "1 2 3 4 5 6 SHIFT-1 press Action Bar 2.", "the line under it: " .. tostring(row.note:GetText()))
check(window.holdsWarn:IsShown() and window.holdsWarn:GetText() == NS.Window.TEXT.holdsWarn,
    "the warning stands under the heading again")
press("Z")
press("2")
check(cast() == 62, "and the key works with the window open")
release("2")
release("Z")

print("== a mouse button as a modifier key")
clickOn(window.addHold)
check(#holds == 2 and rows[2].key:GetText() == NOT_BOUND and W.focus == nil, "a second line stands, its key to be set")
clickOn(rows[2].key, "Button4")
check(holds[2].key == false, "a mouse button on a key button that is not waiting sets nothing")
clickOn(rows[2].key)
check(waits(rows[2].key) and not rows[1].key.selected, "clicked, it waits, and only it is lit")
clickOn(rows[2].key, "Button4")
check(holds[2].key == "BUTTON4" and rows[2].key:GetText() == "BUTTON4", "mouse button 4, clicked on the waiting button, is its key")
-- the game's name for it is wider than the button
local named = GetBindingText
GetBindingText = function(key, ...)
    if key == "BUTTON4" then return "Mouse Button 4" end
    return named and named(key, ...) or key
end
NS.Window.Refresh()
GameTooltip.text = nil
rows[2].key.scripts.OnEnter(rows[2].key)
check(rows[2].key:GetFontString():IsTruncated() and GameTooltip.text == "Mouse Button 4",
    "a key name wider than its button is cut short, and hovering shows all of it: " .. tostring(GameTooltip.text))
GameTooltip.text = nil
rows[1].key.scripts.OnEnter(rows[1].key)
check(GameTooltip.text == nil, "a name that fits has no hover text")
GetBindingText = named
NS.Window.Refresh()
check(window.cols[1]:IsShown() and window.cols[1]:GetText() == "Key" and window.cols[2]:GetText() == "Hold or tap"
    and window.cols[3]:GetText() == "What it does" and window.cols[4]:GetText() == "Which bar",
    "each control of a modifier key's line has a label over it")
clickOn(window.addHold)
clickOn(rows[3].key)
typeKey("ESCAPE")
check(#holds == 3 and holds[3].key == false and W.focus == nil and rows[3].key:GetText() == NOT_BOUND
    and window.output:GetText() == "",
    "Escape ends the wait; the line stays, its key to be set, the foot is empty")
press("Z")
check(GetBindingAction("3", true) == "MULTIACTIONBAR1BUTTON3", "a line with no key yet changes nothing for the others")
release("Z")
clickOn(window.addHold)
check(#holds == 3 and rows[3].key:GetText() == NOT_BOUND and W.focus == nil,
    "Add again, a line still without a key: no other line is added, nothing waits")
clickOn(rows[3].less)
check(#holds == 2 and not rows[3].key:IsShown(), "its minus takes the line off")

print("== the drop downs")
check(pick(rows[2].to, "Action Bar 4"), "the second key is pointed at Action Bar 4")
check(NS.Profiles.Data().holds[2].lines[1].to == "MultiBarRightButton" and rows[2].to.Text:GetText() == "Action Bar 4",
    "and it is")
check(pick(rows[1].what, "Action Bar 1 shows"), "the first key is set to switch the main bar in place")
check(NS.Profiles.Data().holds[1].lines[1].what == "ActionButton", "and it is")
check(rows[1].note:GetText():find("Action Bar 1 shows Action Bar 2.", 1, true) == 1, "its line reads: " .. rows[1].note:GetText())
press("Z")
check(_G.ActionButton4.action == 64, "held: the main bar shows the second bar")
release("Z")
clickOn(rows[1].more)
check(#NS.Profiles.Data().holds[1].lines == 2 and rows[2].i == 1 and rows[2].j == 2 and not rows[2].key:IsShown(),
    "plus gives the key a second line, with no key button of its own")
check(rows[3].i == 2 and rows[3].key:GetText() == "BUTTON4", "the second key moved down a row")
clickOn(rows[2].less)
check(#NS.Profiles.Data().holds[1].lines == 1 and rows[2].i == 2, "minus takes the line off")
clickOn(rows[2].less)
check(#NS.Profiles.Data().holds == 1 and not rows[2].key:IsShown(), "minus on a key's only line takes the key off")

print("== a key changed in place")
clickOn(rows[1].key)
check(waits(rows[1].key) and rows[1].key:GetText() == "Z", "a click on the key waits for a new one, the old one still shown")
clickOn(rows[1].key)
check(W.focus == nil and not rows[1].key.selected and NS.Profiles.Data().holds[1].key == "Z" and window.output:GetText() == "",
    "a second click on the lit button ends the wait, the key as it was")
clickOn(rows[1].key)
typeKey("X")
check(NS.Profiles.Data().holds[1].key == "X" and rows[1].key:GetText() == "X", "X it is")
check(GetBindingAction("Z", true) == "TOGGLESHEATH", "Z does what it did before")

print("== a right-click on the key button")
local before = GetBindingAction("X", true)
clickOn(rows[1].key)
check(waits(rows[1].key), "it waits")
clickOn(rows[1].key, "RightButton")
check(W.focus == nil and NS.Profiles.Data().holds[1].key == false and rows[1].key:GetText() == NOT_BOUND
    and not rows[1].key.selected and window.output:GetText() == "",
    "a right-click while it waits: the wait is over and the key is emptied: " .. tostring(rows[1].key:GetText()))
check(#NS.Profiles.Data().holds == 1 and before:find("FallensModifierKeysHold", 1, true) ~= nil
    and not GetBindingAction("X", true):find("FallensModifierKeysHold", 1, true),
    "the line stays, and X is no modifier key: " .. GetBindingAction("X", true))
clickOn(rows[1].key)
typeKey("X")
check(NS.Profiles.Data().holds[1].key == "X", "X is set again")
clickOn(rows[1].key, "RightButton")
check(NS.Profiles.Data().holds[1].key == false and W.focus == nil and rows[1].key:GetText() == NOT_BOUND,
    "a right-click on a set key empties it, and nothing waits")
clickOn(rows[1].key)
typeKey("X")
check(NS.Profiles.Data().holds[1].key == "X" and rows[1].key:GetText() == "X", "and X once more, for what follows")

print("== a key box")
local list
clickOn(window.boxes[8])
check(waits(window.boxes[8]) and not window.boxes[7].selected, "a click on box 8: it is lit and waits for its key")
check(window.output:GetText() == PROMPT:format("Action key 8", "ESCAPE") and window.keysNote:GetText() == NS.Window.TEXT.keysNote,
    "the line at the foot says what to press: " .. tostring(window.output:GetText()))
typeKey("LSHIFT")
check(W.focus ~= nil and list == nil, "Shift alone is nothing and it still waits; the bar's keys are still in use")
typeKey("Q")
list = NS.Profiles.Data().keys.list
check(list ~= nil and window.keysDrop.Text:GetText() == "Custom key list", "a key set: the bar's keys became a custom list")
check(list[8] == "Q" and window.boxes[8]:GetText() == "Q" and W.focus == nil and not window.boxes[8].selected
    and window.output:GetText() == KEY_BOUND, "Q is the key of box 8, and the wait is over")
check(window.keysNote:GetText() == NS.Window.TEXT.keysNote, "the note reads as before")
check(window.boxes[1]:GetText() == "1" and window.boxes[9]:GetText() == "", "the other boxes are as they were")
clickOn(window.boxes[2])
typeKey("Q")
check(list[2] == "Q" and list[8] == false and window.boxes[8]:GetText() == "", "Q given to box 2 leaves box 8")
clickOn(window.boxes[2], "RightButton")
check(list[2] == false and window.boxes[2]:GetText() == "", "a right-click empties a box")
clickOn(window.boxes[5])
typeKey("BACKSPACE")
check(list[5] == false and W.focus == nil, "Backspace empties the waiting box")
clickOn(window.boxes[5])
clickOn(window.boxes[5], "Button5")
check(list[5] == "BUTTON5", "a mouse button clicked on the waiting box is its key")
clickOn(window.boxes[6])
typeKey("ESCAPE")
check(list[6] == "6" and W.focus == nil, "Escape leaves a box as it was")
clickOn(window.boxes[3])
typeKey("X")
check(list[3] == "3" and W.focus ~= nil and W.errors[#W.errors] == NS.Model.TEXT.isHold:format("X"),
    "a hold key is refused, in red, and it still waits")
typeKey("ESCAPE")

print("== held or tapped, for each key")
check(rows[1].mode:IsShown() and rows[1].mode.Text:GetText() == "Hold", "a key starts as held")
check(pick(rows[1].mode, "Tap") and NS.Model.Tap(1) == true and rows[1].mode.Text:GetText() == "Tap", "its drop down sets it to a tap")
clickOn(window.boxes[3])
typeKey("X")
check(list[3] == "X", "a tapped key can be an action key too")
check(pick(rows[1].mode, "Toggle") and NS.Model.Toggle(1) == true and NS.Model.Tap(1) == false
    and rows[1].mode.Text:GetText() == "Toggle", "its drop down sets it to toggle, no longer a tap")
check(pick(rows[1].mode, "Hold") and NS.Model.Tap(1) == false and NS.Model.Toggle(1) == false, "and back to held")
-- each way's entry has a tooltip of its own, its name first, said against the other two
local function tipOf(drop, label)
    for _, row in ipairs(drop.rows) do
        if row.label == label and row.tooltip then
            local lines = {}
            local function add(_, text) lines[#lines + 1] = text end
            row.tooltip({ SetText = add, AddLine = add })
            return lines
        end
    end
    return {}
end
local tips = { Hold = tipOf(rows[1].mode, "Hold"), Tap = tipOf(rows[1].mode, "Tap"),
    Toggle = tipOf(rows[1].mode, "Toggle") }
for name, lines in pairs(tips) do
    local others = {}
    for other in pairs(tips) do
        if other ~= name and not (lines[2] or ""):find(other, 1, true) then others[#others + 1] = other end
    end
    check(lines[1] == name and #others <= (name == "Hold" and 0 or 1),
        name .. "'s entry has its own tooltip: " .. tostring(lines[2]))
end
check(tips.Tap[2]:find("Toggle", 1, true) and tips.Toggle[2]:find("Tap", 1, true), "Tap and Toggle each name the other")
W.errors = {}

print("== a fight")
W.combat = true
fire("PLAYER_REGEN_DISABLED")
check(not NS.Window.Shown(), "the window shuts")
NS.Window.Open()
check(not NS.Window.Shown() and W.chat[#W.chat]:find(NS.Window.TEXT.fight, 1, true), "and says why it will not open")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
SlashCmdList.FALLENSMODIFIERKEYS("")
check(NS.Window.Shown(), "/fmk opens it after the fight")

print("== the other ways in")
check(window.later:GetText() == NS.Window.TEXT.later and window.later:IsShown(), "the last line says where to change it later")
local pin = _G.FallensModifierKeysMinimapButton
check(pin ~= nil and pin.parent == Minimap and pin.point[2] == Minimap, "a button stands on the minimap")
NS.Window.Close()
clickOn(pin)
check(NS.Window.Shown(), "a click on it opens the window")
clickOn(pin)
check(not NS.Window.Shown(), "and a second one shuts it")
local was = { pin.point[4], pin.point[5] }
W.mouseX, W.mouseY = 1000, 1100
pin.scripts.OnDragStart(pin)
pin.scripts.OnUpdate(pin)
pin.scripts.OnDragStop(pin)
check(math.abs(pin.point[4]) < 1 and pin.point[5] > 70 and pin.scripts.OnUpdate == nil
    and math.abs(FallensModifierKeysDB.minimap - 90) < 1, "dragged above the minimap, it sits at its top, and that is kept")
local listed = Settings.listed
check(listed ~= nil and listed.title == "Fallen's Modifier Keys and Action Bar Pages", "the addon has a page in the game's options")
listed.page:Show()
check(window:GetParent() == listed.page and window:IsVisible() and not NS.Window.Shown(),
    "its page shows the same setup, in place of the window")
check(pick(rows[1].to, "Action Bar 4") and rows[1].to.Text:GetText() == "Action Bar 4", "and it works there")
listed.page:Hide()
SlashCmdList.FALLENSMODIFIERKEYS("")
check(NS.Window.Shown() and window:GetParent() ~= listed.page and rows[1].to.Text:GetText() == "Action Bar 4",
    "/fmk brings it back to its own window, with what was set on the page")

print("== the next login")
boot()
flush(3)
check(parts() == nil, "it does not open by itself again")
SlashCmdList.FALLENSMODIFIERKEYS("")
window, rows = parts()
check(NS.Window.Shown() and rows[1].key:GetText() == "X", "/fmk opens it with the hold key in it")
check(#W.errors == 0, "no error line was shown")

print("== cast keys: a section of their own, holding the same keys as the game's key menu")
boot()
flush(3)
NS.Window.Open()
window, rows = parts()
local function kept(id) return NS.Profiles.Casts()[id] end
local selfKey, focusKey = window.casts[1], window.casts[2]
print("== three sections, each under a header that opens and shuts it")
local heads, sections = window.heads, window.parts
-- how far down the window a piece stands
local function top(piece) return -piece.point[5] end
check(heads.bars.text:GetText() == "Modifier keys for your action bars" and heads.casts.text:GetText() == "Self cast and focus cast keys"
    and heads.profile.text:GetText() == "Profiles", "the three headers: " .. tostring(heads.bars.text:GetText()))
check(top(heads.bars) < top(heads.casts) and top(heads.casts) < top(heads.profile), "in that order, the profile last")
check(window.tryHead:GetText() == "3. Try it" and top(window.tryHead) > top(heads.bars) and top(window.tryHead) < top(heads.casts),
    "the numbered steps are the first section's, Try it its third")
check(top(window.profiles) > top(heads.profile) and top(window.castProfiles) > top(window.profiles)
    and top(window.later) > top(window.castProfiles),
    "the profile's drop down is under its own header, and the line on changing things later under that")
check(heads.casts.sign.texture:find("Minus") and sections.casts:IsShown() and selfKey.key:IsVisible(),
    "open: the header is the game's own, drawn as open")
local tall = window.h
clickOn(selfKey.key)
check(W.focus ~= nil, "a cast key waits for its key")
clickOn(heads.casts)
check(W.focus == nil and not sections.casts:IsShown() and not selfKey.key:IsVisible()
    and heads.casts.sign.texture:find("Plus") and window.h < tall,
    "a click on the header shuts the section: the wait ends, its pieces are gone, the window is shorter")
check(top(heads.profile) == top(heads.casts) + 38, "the next header moves up under it")
check(FallensModifierKeysDB.shut.casts == true, "a shut section is remembered for the account")
clickOn(heads.bars)
clickOn(heads.profile)
check(not sections.bars:IsShown() and not sections.profile:IsShown() and not window.addHold:IsVisible()
    and window.later:IsShown() and window.h < tall / 2,
    "all three shut: only the headers and the line on changing things later: " .. window.h .. " high, " .. tall .. " before")
boot()
flush(3)
NS.Window.Open()
window, rows = parts()
heads, sections = window.heads, window.parts
selfKey, focusKey = window.casts[1], window.casts[2]
check(not sections.bars:IsShown() and not sections.casts:IsShown() and not sections.profile:IsShown(),
    "a new session: the shut sections are still shut")
clickOn(heads.bars)
clickOn(heads.casts)
clickOn(heads.profile)
check(sections.bars:IsShown() and sections.casts:IsShown() and sections.profile:IsShown() and window.addHold:IsVisible()
    and FallensModifierKeysDB.shut.casts == nil, "clicked again, each opens")

print("== a window taller than the screen is drawn smaller, and whole")
local shellFrame = _G.FallensModifierKeysWindow
check(window.h <= 728 and shellFrame:GetScale() == 1, "as it stands it fits the screen at its full size: " .. window.h .. " high")
local added = {}
for _, key in ipairs({ "F1", "F2", "F3", "F4" }) do added[#added + 1] = NS.Model.AddHold(key) end
check(window.h > 728 and shellFrame:GetScale() < 1 and window.h * shellFrame:GetScale() <= 728.5,
    "four more modifier keys make it taller than the screen: drawn at " .. tostring(shellFrame:GetScale()) .. ", it fits")
clickOn(heads.bars)
check(shellFrame:GetScale() == 1 and window.h <= 728, "the long section shut: it fits at its full size again")
clickOn(heads.bars)
for n = #added, 1, -1 do NS.Model.RemoveHold(added[n]) end
check(shellFrame:GetScale() == 1 and sections.casts:IsShown() and sections.profile:IsShown(), "the keys taken off, the sections open: full size")

print("== the cast keys' own section")
check(window.castNote:GetText() == "Hold one and your action bars cast on yourself or on your focus, not limited to "
    .. "Shift/Ctrl/Alt like the defaults are."
    , "its sentence: " .. tostring(window.castNote:GetText()))
check(selfKey.label:GetText() == "Self Cast Key" and focusKey.label:GetText() == "Focus Cast Key",
    "each is named as the game names its own")
check(selfKey.key.template == "KeyBindingFrameBindingButtonTemplate" and selfKey.key:GetText() == NOT_BOUND
    and focusKey.key:GetText() == NOT_BOUND, "each key button is the game's own, and reads Not Bound")
clickOn(selfKey.key)
check(waits(selfKey.key) and window.output:GetText() == PROMPT:format("Self Cast Key", "ESCAPE"),
    "clicked, it is lit and waits: " .. tostring(window.output:GetText()))
typeKey("LSHIFT")
check(kept("self") == nil and W.focus ~= nil, "Shift alone is nothing and it still waits")
typeKey("F6")
check(kept("self") == "F6" and W.saved == 0 and W.base.F6 == nil, "F6 is kept in the addon's setup, the game's saved keys untouched")
check(selfKey.key:GetText() == "F6" and not selfKey.key.selected and W.focus == nil and window.output:GetText() == KEY_BOUND,
    "the button shows it, the wait is over, the foot says: " .. tostring(window.output:GetText()))
check(GetBindingAction("F6", true) == "CLICK FallensModifierKeysSelfCast:LeftButton", "and it is bound at once")

print("== a key that did something else")
clickOn(focusKey.key)
typeKey("3")
check(kept("focus") == "3" and window.output:GetText() == KEY_BOUND and W.base["3"] == "ACTIONBUTTON3",
    "3 becomes the focus cast key, and the foot says what it no longer does, as the game's key menu does: "
    .. tostring(window.output:GetText()))
check(window.boxes[3]:GetText() == "", "the action key box of the bar's third is empty: 3 is no key of that bar any more")

print("== profiles: the cast keys pick theirs apart from the bars")
check(window.castProfiles.Text:GetText() == "Default (every character)" and NS.Profiles.Active() ~= "Default",
    "the cast keys start on everyone's profile, the bars on this character's own")
local barsOn = NS.Profiles.Active()
NS.Profiles.UseCasts(NS.Profiles.Own())
check(kept("self") == "F6" and NS.Profiles.Active() == barsOn, "another picked for the cast keys starts with those in use; the bars stay")
NS.Model.SetCastKey("self", "F7")
check(selfKey.key:GetText() == "F7" and GetBindingAction("F6", true) == "", "changed there: F7 shows and is bound, F6 is let go")
NS.Profiles.UseCasts("Default")
check(selfKey.key:GetText() == "F6" and GetBindingAction("F7", true) == "", "back on everyone's: F6 again")
NS.Profiles.UseCasts(NS.Profiles.Own())
NS.Profiles.UseCasts("Default")

print("== emptied, a mouse button, and what is refused")
clickOn(selfKey.key, "RightButton")
check(kept("self") == nil and selfKey.key:GetText() == NOT_BOUND and GetBindingAction("F6", true) == "",
    "a right-click empties it")
clickOn(selfKey.key)
clickOn(selfKey.key, "Button5")
check(kept("self") == "BUTTON5" and selfKey.key:GetText() == "BUTTON5", "a mouse button clicked on the waiting button is its key")
clickOn(focusKey.key)
typeKey("BACKSPACE")
check(kept("focus") == nil and focusKey.key:GetText() == NOT_BOUND and W.focus == nil, "Backspace empties the waiting one")
check(NS.Model.AddHold("j") ~= nil, "J becomes a modifier key")
clickOn(focusKey.key)
typeKey("J")
check(kept("focus") == nil and W.focus ~= nil and W.errors[#W.errors] == "J is a modifier key already.",
    "a modifier key is refused as a cast key, and it still waits: " .. tostring(W.errors[#W.errors]))
typeKey("ESCAPE")
check(W.focus == nil and not focusKey.key.selected, "Escape ends the wait")
local before = W.saved
W.combat = true
fire("PLAYER_REGEN_DISABLED")
local ok, why = NS.Model.SetCastKey("self", "F9")
check(ok == nil and why == NS.Model.TEXT.fight and kept("self") == "BUTTON5" and W.saved == before,
    "in a fight nothing is set: " .. tostring(why))
W.combat = false
fire("PLAYER_REGEN_ENABLED")

print("== the gamepad UI: a drop down opens a list of the addon's own")
W.shown = nil
NS.Window.Open()
NS.Model.AddHold("K")
local list = NS.List
local line
for _, r in ipairs(rows) do
    if r.what:IsShown() then line = r end
end
line.mode:OpenMenu()
check(W.menus == 1 and list.Owner() == nil, "with it off the game's own menu opens")
W.padUI = true
for _, drop in ipairs({ line.mode, line.what, line.to, window.keysDrop, window.profiles, window.castProfiles }) do
    drop:OpenMenu()
    check(W.menus == 1 and list.Owner() == drop, "with it on the game's menu stays shut and the list is up: "
        .. tostring(list.Row(1).words:GetText()))
    list.Close()
end
line.mode:OpenMenu()
check(list.Row(1).ticked:IsShown() and not list.Row(2).ticked:IsShown() and list.Row(3).words:GetText() == "Toggle"
    and list.Row(4) and not list.Row(4):IsShown(), "Hold, Tap, Toggle, the one in use ticked, no row left from a longer list")
clickOn(list.Row(3))
check(list.Owner() == nil and line.mode.Text:GetText() == "Toggle" and NS.Model.Toggle(line.i), "a click picks Toggle and shuts the list")
line.to:OpenMenu()
line.to:OpenMenu()
check(list.Owner() == nil, "the drop down clicked again shuts it")
line.to:OpenMenu()
fire("GLOBAL_MOUSE_DOWN")
check(list.Owner() == nil, "so does a click anywhere else")
line.to:OpenMenu()
NS.Window.Close()
check(list.Owner() == nil, "and shutting the window")
W.padUI = false

print("== Escape")
-- pressed as the game runs it: the button its binding clicks; true where the key is the game's own
local function escape()
    local name = GetBindingAction("ESCAPE", true):match("^CLICK (.+):LeftButton$")
    if not name then return true end
    clickOn(_G[name])
    return false
end
line.mode:CloseMenu()
check(escape(), "with the setup shut Escape is the game's")
NS.Window.Open()
line.mode:OpenMenu()
check(not escape() and not line.mode:IsMenuOpen() and NS.Window.Shown(), "Escape shuts an open menu first, the setup stays")
W.padUI = true
line.mode:OpenMenu()
check(not escape() and list.Owner() == nil and NS.Window.Shown(), "the same for the list of our own")
W.padUI = false
check(not escape() and not NS.Window.Shown(), "Escape shuts the setup, and the game menu stays away")
check(escape(), "the next Escape is the game's again")
NS.Window.Open()
clickOn(line.key)
typeKey("ESCAPE")
check(W.focus == nil and NS.Window.Shown(), "while a key is waited for, Escape ends the wait alone")
fire("PLAYER_REGEN_DISABLED")
W.combat = true
check(escape() and not NS.Window.Shown(), "a fight shuts the setup and Escape is the game's in it")
W.combat = false
fire("PLAYER_REGEN_ENABLED")

-- no file of the addon's opens a menu of the game's past that list
for _, file in ipairs(tocFiles()) do
    if file ~= "UI/List.lua" then
        local f = assert(io.open(file)); local text = f:read("a"); f:close()
        check(not text:find("DropdownTemplate") and not text:find("MenuUtil"), file .. " makes no menu of its own")
    end
end

print(fails == 0 and "WINDOW TEST: PASS" or ("WINDOW TEST: FAIL (" .. fails .. ")"))
os.exit(fails == 0 and 0 or 1)
