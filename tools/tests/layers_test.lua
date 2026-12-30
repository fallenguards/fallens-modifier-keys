-- The addon alone in the fake client: lua tools/tests/run.lua tools/tests/layers_test.lua [captured|relookup]
-- luacheck: ignore
local HOLD1 = "CLICK FallensModifierKeysHold1:LeftButton"
local function does(key) return GetBindingAction(key, true) end
local function held() return NS.Layers.Held() end
local function litCount()
    local n = 0
    for _ in pairs(NS.Show.Lit()) do n = n + 1 end
    return n
end

print("== the game's bars, nothing set up (" .. MODEL .. ")")
boot()
flush(4)
check(NS.Profiles.Data().keys.bar == "ActionButton", "the action keys start as those of the bar with the most keys")
check(does("3") == "ACTIONBUTTON3", "with no hold key every key is the game's")
tap("3")
check(cast() == 3, "3 casts the main bar's third")

print("== one hold key")
local M = NS.Model
check(M.AddHold("z") == 1, "Z becomes a hold key")
check(NS.Profiles.Data().holds[1].lines[1].to == "MultiBarBottomLeftButton", "it points at the first other bar in view")
check(does("Z") == HOLD1, "Z is bound to its hold button")
local second, third = _G.MultiBarBottomLeftButton2.HotKey, _G.MultiBarBottomLeftButton3.HotKey
check(second:GetText() == "F" and second:IsShown() and not third:IsShown(),
    "not held: the second bar's buttons show their own keys, or none")
check(does("3") == "ACTIONBUTTON3", "not held: 3 is still the main bar's")
local casts = #W.casts
tap("Z")
check(#W.casts == casts and held() == nil, "a tap of the hold key casts nothing and leaves nothing held")
press("Z")
check(held() == 1, "held: the layer is on")
check(does("3") == "MULTIACTIONBAR1BUTTON3", "held: 3 is the second bar's third")
check(does("SHIFT-1") == "MULTIACTIONBAR1BUTTON7", "held: a key with Shift follows too")
check(does("Z") == HOLD1, "held: the hold key stays its own")
check(NS.Show.Lit().MultiBarBottomLeftButton3 == "3", "held: the bar's third is lit and shows 3")
check(NS.Show.Lit().ActionButton3 == nil, "held: the main bar is not lit")
check(second:GetText() == "2" and third:GetText() == "3" and third:IsShown(),
    "held: each button's own key text reads its new key, after the game wrote its own again")
check(_G.ActionButton3.HotKey:GetText() == "3", "held: the main bar's key text is left alone")
local MUTE = "CLICK " .. NS.Layers.MUTE .. ":LeftButton"
check(does("F") == MUTE, "held: F, the second bar's own key for the button that shows 2, does nothing: " .. does("F"))
casts = #W.casts
tap("F")
check(#W.casts == casts and held() == 1, "held: F casts nothing and the layer stays on")
press("3")
check(cast() == 63, "held: 3 casts the second bar's third")
release("3")
release("Z")
check(held() == nil and does("3") == "ACTIONBUTTON3", "let go: 3 is the main bar's again")
check(does("F") == "MULTIACTIONBAR1BUTTON2", "let go: F is the second bar's second again")
tap("F")
check(cast() == 62, "let go: F casts the second bar's second")
check(litCount() == 0, "let go: nothing is lit")
check(second:GetText() == "F" and second:IsShown() and not third:IsShown(),
    "let go: the buttons show their own keys again, or none")
tap("3")
check(cast() == 3, "let go: 3 casts the main bar's third")
check(M.Sentence(1) == "1 2 3 4 5 6 SHIFT-1 press Action Bar 2.", "its line reads: " .. M.Sentence(1))

print("== in a fight")
W.combat = true
press("Z")
press("4")
check(cast() == 64, "a fight: held, 4 casts the second bar's fourth")
release("4")
release("Z")
tap("4")
check(cast() == 4, "a fight: let go, 4 casts the main bar's fourth")
press("Z")
press("5")
release("Z")
release("5")
check(held() == nil and does("5") == "ACTIONBUTTON5", "a fight: the hold key let go first leaves every key its own")
tap("5")
check(cast() == 5, "a fight: and 5 casts the main bar's fifth")
local added, why = M.AddHold("X")
check(added == nil and why == M.TEXT.fight, "a fight: no hold key is added, and it says why")
W.combat = false
fire("PLAYER_REGEN_ENABLED")

print("== two hold keys")
check(M.AddHold("X") == 2, "X becomes the second")
check(NS.Profiles.Data().holds[2].lines[1].to == "MultiBarBottomRightButton", "it points at the next bar")
press("Z")
press("X")
check(held() == 2 and does("3") == "MULTIACTIONBAR2BUTTON3", "both down: the last pressed counts")
release("X")
check(held() == 1 and does("3") == "MULTIACTIONBAR1BUTTON3", "the last let go: the first counts again")
press("X")
release("Z")
check(held() == 2 and does("3") == "MULTIACTIONBAR2BUTTON3", "the first let go: the last still counts")
release("X")
check(held() == nil and does("3") == "ACTIONBUTTON3", "both let go: every key its own")
check(select(2, M.AddHold("Z")) == M.TEXT.taken:format("Z"), "a hold key is not added twice")
check(select(2, M.AddHold("SHIFT-Q")) == M.TEXT.combo, "a key with Shift is refused")
check(select(2, M.AddHold("ESCAPE")) == M.TEXT.noKey, "Escape is refused")

print("== a bar switched in place")
check(M.SetLine(2, 1, "ActionButton", "MultiBarRightButton") == true, "X: the main bar shows the fourth bar")
check(_G.ActionButton3.action == 3, "not held: the main bar's third holds its own")
press("X")
check(_G.ActionButton3.action == 27, "held: the main bar's third holds the fourth bar's third")
check(does("3") == "ACTIONBUTTON3", "held: its key is the same key")
check(NS.Show.Lit().ActionButton3 == false, "held: it is lit, with no key of ours on it")
press("3")
check(cast() == 27, "held: 3 casts it")
release("3")
release("X")
check(_G.ActionButton3.action == 3, "let go: the main bar's third holds its own again")
W.combat = true
press("X")
check(_G.ActionButton12.action == 36, "a fight: held, the whole bar is switched")
release("X")
check(_G.ActionButton12.action == 12, "a fight: let go, it is back")
W.combat = false
check(M.SetLine(2, 1, "ActionButton", "MultiBarLeftButton") == true, "X: the main bar shows a bar that is turned off")
press("X")
check(_G.ActionButton2.action == 38, "held: it shows that bar's actions")
press("Z")
check(_G.ActionButton2.action == 2 and does("2") == "MULTIACTIONBAR1BUTTON2", "the other hold key pressed: the bar is back, the keys go to its bar")
release("Z")
check(_G.ActionButton2.action == 38, "that one let go: switched again")
release("X")
check(_G.ActionButton2.action == 2, "let go: back")
check(M.AddLine(2) == true and M.SetLine(2, 2, "MultiBarBottomLeftButton", "MultiBarBottomRightButton") == true,
    "X: a second bar is switched by the same key")
press("X")
check(_G.ActionButton1.action == 37 and _G.MultiBarBottomLeftButton1.action == 49, "held: both bars are switched")
release("X")
check(_G.ActionButton1.action == 1 and _G.MultiBarBottomLeftButton1.action == 61, "let go: both are back")
check(M.RemoveLine(2, 2) == true, "the second line is taken off")

print("== a key of its own")
check(M.Bind(1, "t", "MultiBarRightButton5") == true, "Z: T is given to one button")
press("Z")
check(does("T") == "MULTIACTIONBAR3BUTTON5", "held: T is that button")
press("T")
check(cast() == 29, "held: T casts it")
release("T")
release("Z")
check(does("T") == "", "let go: T is nothing again")
check(M.Unbind(1, "T") == true, "the key is taken off")

print("== a hold key that was an action key")
check(M.AddHold("2") == 3, "2 becomes a hold key")
press("Z")
check(does("2") == "CLICK FallensModifierKeysHold3:LeftButton", "held: 2 is no action key")
check(does("3") == "MULTIACTIONBAR1BUTTON3", "held: the others still are")
release("Z")
check(M.RemoveHold(3) == true and does("2") == "ACTIONBUTTON2", "taken off, 2 is the main bar's again")

print("== a release the game never sent")
press("Z")
flush(0.25)
W.keyDown.Z, W.held.Z = nil, nil
flush(0.25)
check(held() == 1, "one look is not enough")
flush(0.25)
check(held() == nil and does("3") == "ACTIONBUTTON3", "the key reads up twice: the keys are put back")
press("Z")
check(does("3") == "MULTIACTIONBAR1BUTTON3" and #NS.Layers.Plan().holds[1].binds >= 7,
    "after that the hold key still sends every action key (" .. #NS.Layers.Plan().holds[1].binds .. " keys)")
release("Z")
W.combat = true
press("Z")
flush(0.25)
W.keyDown.Z, W.held.Z = nil, nil
flush(0.25)
flush(0.25)
check(held() == 1, "a fight: nothing can be put back from our side")
tap("Z")
check(held() == nil, "a fight: the next tap of the key puts it right")
W.combat = false

print("== the key menu changes a key")
flush(2)
SetBinding("G", "ACTIONBUTTON8")
flush(2)
press("Z")
check(does("G") == "MULTIACTIONBAR1BUTTON8", "a key newly set on the main bar is an action key")
release("Z")

print("== the bars are not searched on every press")
flush(6)
local walks = W.walks
for _ = 1, 5 do tap("Z") end
flush(2)
check(W.walks == walks, "five taps of a hold key walk no frames")

print("== keys of the player's own")
check(M.UseList() == true, "the action keys become the player's own")
local list = NS.Profiles.Data().keys.list
check(#list == 12 and list[1] == "1" and list[7] == "SHIFT-1" and list[8] == "G" and list[9] == false,
    "twelve spots, started from the bar's keys")
check(M.SetKey(9, "q") == true and list[9] == "Q", "spot 9 takes Q")
check(select(2, M.SetKey(10, "Z")) == M.TEXT.isHold:format("Z") and list[10] == false, "a hold key is refused")
press("Z")
check(does("Q") == "MULTIACTIONBAR1BUTTON9", "held: Q is the ninth")
release("Z")
check(M.SetKey(3, "Q") == true and list[3] == "Q" and list[9] == false, "Q given to spot 3 leaves spot 9")
press("Z")
check(does("Q") == "MULTIACTIONBAR1BUTTON3" and does("3") == "ACTIONBUTTON3", "held: Q is the third, 3 is no action key")
release("Z")
check(M.SetKey(3, nil) == true and list[3] == false, "a spot is emptied")
check(M.UseBar("ActionButton") == true and NS.Profiles.Data().keys.list == nil, "back to the bar's keys")

print("== after a reload")
boot()
flush(4)
check(does("Z") == HOLD1, "the hold keys are bound again")
press("Z")
press("1")
check(cast() == 61, "and work")
release("1")
release("Z")
check(#W.errors == 0, "no error line was shown")

print("== a login in a fight")
boot()
W.combat = true
fire("PLAYER_REGEN_DISABLED")
flush(4)
W.combat = false
fire("PLAYER_REGEN_ENABLED")
flush(1)
check(does("Z") == HOLD1, "the hold keys are bound")

print("== another character")
char = { guid = "Player-1-0000000B", class = "DRUID", name = "Tester B" }
boot()
flush(4)
check(#NS.Profiles.Data().holds == 0 and does("Z") == "TOGGLESHEATH", "it has no hold keys of the first")
check(NS.Profiles.Use("Tester A") == true, "it takes the first one's profile")
flush(1)
check(does("Z") == HOLD1, "and its hold keys")
char = { guid = "Player-1-0000000A", class = "MAGE", name = "Tester A" }

print("== bars of their own buttons")
barWorld = "own"
FallensModifierKeysDB = nil
boot()
flush(4)
M = NS.Model
check(NS.Profiles.Data().keys.bar == "@OwnBar1", "the action keys start as those of the bar in use")
check(M.AddHold("Z") == 1 and NS.Profiles.Data().holds[1].lines[1].to == "@OwnBar2", "Z points at the other bar")
press("Z")
check(does("3") == "CLICK OwnBarButton7:Keybind", "held: 3 clicks the other bar's third as its own bar's keys click theirs")
press("3")
check(cast() == 15, "held: 3 casts it")
release("3")
release("Z")
tap("3")
check(cast() == 3, "let go: 3 casts its own")
check(M.SetLine(1, 1, "@OwnBar1", "@OwnBar2") == true, "Z: the first bar shows the second")
press("Z")
check(_G.OwnBarButton2.action == 14, "held: its second holds the other's")
release("Z")
check(_G.OwnBarButton2.action == 2, "let go: its own")

print("== bars whose keys go through a helper")
barWorld = "helper"
FallensModifierKeysDB = nil
boot()
flush(4)
M = NS.Model
check(M.AddHold("Z") == 1, "Z is a hold key")
NS.Profiles.Data().keys.bar, NS.Profiles.Data().keys.list = nil, { "Q", "E", "R" }
check(M.SetLine(1, 1, "keys", "@SideBarFrame2") == true, "Z: Q E R press the side bar")
press("Z")
check(does("Q") == "CLICK SideBarButton1Hotkey:HOTKEY", "held: Q clicks the first as its own key does")
check(does("R") == "CLICK SideBarButton3Hotkey:HOTKEY", "held: R clicks a button with no key of its own the same way")
press("R")
check(cast() == 123, "held: R casts it")
release("R")
release("Z")
barWorld = "game"

print("== tapped instead of held")
barWorld = "game"
FallensModifierKeysDB = nil
boot()
flush(4)
M = NS.Model
check(NS.Window.Shown(), "the setup came up by itself, a first login")
NS.Window.Close()
check(M.AddHold("1") == 1 and M.AddHold("2") == 2, "1 and 2 become hold keys, though they are action keys")
check(M.SetTap(1, true) == true and M.SetTap(2, true) == true, "both are set to work by a tap")
check(does("1") == HOLD1, "1 is bound to its hold button")
tap("1")
check(held() == 1, "a tap of 1: its layer stays on")
check(does("3"):find("^CLICK FallensModifierKeysKey%d+:LeftButton$") ~= nil, "3 goes through a button of the addon's: " .. does("3"))
check(does("ESCAPE") == "CLICK FallensModifierKeysHold1:cancel", "Escape lets go of the layer")
check(NS.Show.Lit().MultiBarBottomLeftButton1 == "1", "the bar's first button shows 1")
casts = #W.casts
tap("F")
check(#W.casts == casts and held() == 1, "F, that bar's own key for its second, casts nothing and the layer stays on")
tap("3")
check(cast() == 63 and held() == nil, "3 casts the second bar's third, and the layer is over")
check(does("3") == "ACTIONBUTTON3" and does("1") == HOLD1 and does("ESCAPE") == "TOGGLEGAMEMENU", "every key is its own again")
tap("1"); tap("1")
check(cast() == 61 and held() == nil, "1 then 1 casts the second bar's first")
tap("2"); tap("1")
check(cast() == 49 and held() == nil, "2 then 1 casts the third bar's first")
tap("1"); tap("2")
check(cast() == 62 and held() == nil, "1 then 2 casts the second bar's second: 2 is a key there, no hold key")
tap("1")
casts = #W.casts
tap("ESCAPE")
check(held() == nil and #W.casts == casts and does("ESCAPE") == "TOGGLEGAMEMENU", "Escape ends it and casts nothing")
NS.Window.Open()
tap("1")
tap("ESCAPE")
check(held() == nil and NS.Window.Shown(), "with the setup open, Escape ends the tapped key first")
tap("ESCAPE")
check(not NS.Window.Shown() and does("ESCAPE") == "TOGGLEGAMEMENU", "and then shuts the setup")
tap("1")
press("4")
check(cast() == 64 and held() == 1, "the next key held down: cast on its press, the layer on until it is let go")
release("4")
check(held() == nil, "let go: over")
W.combat = true
tap("1"); tap("5")
check(cast() == 65 and held() == nil and does("5") == "ACTIONBUTTON5", "a fight: 1 then 5 casts the second bar's fifth")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
-- A macro on the button a tapped key is meant for: the addon's button runs it itself, as Fallen's Flyouts does.
-- Through a /click of that button the game would run nothing (the fake client does the same).
W.macros[1] = { name = " @", body = "/cast [@cursor] Blizzard", spell = 10 }
W.macros[2] = { name = " @", body = "/cast Frostbolt", spell = 20 }
W.slots[63] = { place = 1 }
fire("ACTIONBAR_SLOT_CHANGED", 63)
flush(1)
tap("1"); tap("3")
check(cast() == "macro 1" and held() == nil, "1 then 3 runs the macro on the second bar's third: " .. tostring(cast()))
W.slots[63] = { place = 2, id = 20, sub = "spell" }
fire("ACTIONBAR_SLOT_CHANGED", 63)
flush(1)
tap("1"); tap("3")
check(cast() == "macro 2", "one the game names by the spell it stands for: the macro of that name for that spell: "
    .. tostring(cast()))
W.combat = true
W.slots[64] = { place = 1 }
tap("1"); tap("4")
check(cast() == "macro 1" and held() == nil, "a fight: a macro put on the fourth since is run, read at the press: "
    .. tostring(cast()))
W.slots[63], W.slots[64] = nil, nil
tap("1"); tap("3")
check(cast() == 63, "the macro gone: 1 then 3 casts the slot's spell again")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
W.macros = {}
fire("ACTIONBAR_SLOT_CHANGED", 63)
flush(1)
check(M.SetLine(2, 1, "ActionButton", "MultiBarRightButton") == true, "2: the main bar shows the fourth bar in place")
tap("2")
check(held() == 2 and _G.ActionButton3.action == 27, "a tap of 2: the bar is switched and stays so")
tap("3")
check(cast() == 27 and held() == 2, "its keys cast what it shows, as often as wanted")
tap("2")
check(held() == nil and _G.ActionButton3.action == 3, "a second tap of 2 switches it back")
print("== one tapped, one held")
check(M.SetLine(2, 1, "keys", "MultiBarBottomRightButton") == true and M.SetTap(2, false) == true, "2 is held again; 1 stays tapped")
press("2")
check(held() == 2 and does("3") == "MULTIACTIONBAR2BUTTON3", "2 held: 3 is the third bar's third, bound straight")
check(does("1") == HOLD1, "2 held: 1 is still a hold key")
release("2")
check(held() == nil, "2 let go: nothing is on")
tap("1")
check(held() == 1 and does("2"):find("FallensModifierKeysKey", 1, true) ~= nil, "1 tapped: 2 is a key of its bar there")
tap("2")
check(cast() == 62 and held() == nil, "1 then 2 casts the second bar's second")
press("2")
tap("1")
check(held() == 1, "2 held, 1 tapped: the tapped layer is on")
release("2")
check(held() == 1, "2 let go: the tapped layer stays on")
tap("5")
check(cast() == 65 and held() == nil and #W.errors == 0, "its next key casts and ends it; no error line")
print("== toggled: on until the key is tapped again")
check(M.SetToggle(1, true) == true and M.Toggle(1) and not M.Tap(1), "1 is set to toggle, no longer to a tap")
check(does("1") == HOLD1, "1 is bound to its hold button")
tap("1")
check(held() == 1 and does("3") == "MULTIACTIONBAR1BUTTON3", "a tap of 1: on, 3 bound straight to the second bar")
check(does("ESCAPE") == "TOGGLEGAMEMENU", "Escape still opens the game menu")
check(NS.Show.Lit().MultiBarBottomLeftButton3 == "3" and NS.Show.Lit().MultiBarBottomLeftButton1 == nil,
    "the second bar's third shows 3; its first shows no key, as when held: 1 is no action key here")
tap("3")
check(cast() == 63 and held() == 1, "3 casts the second bar's third, and it stays on")
tap("4")
check(cast() == 64 and held() == 1, "4 too: as many keys as wanted")
flush(2)
check(held() == 1, "its key up for seconds is no lost release")
tap("1")
check(held() == nil and does("3") == "ACTIONBUTTON3", "a second tap of 1: off, every key its own")
tap("1")
press("2")
check(held() == 2 and does("3") == "MULTIACTIONBAR2BUTTON3", "toggled on, 2 held: the held one is on for now")
release("2")
check(held() == 1 and does("3") == "MULTIACTIONBAR1BUTTON3", "2 let go: back to the toggled one")
tap("3")
check(cast() == 63 and held() == 1, "and its keys cast there")
press("2")
tap("1")
check(held() == 1, "2 held, 1 tapped: the toggled one is on")
release("2")
check(held() == 1, "2 let go: the toggled one stays on")
tap("1")
check(held() == nil, "tapped again: off")
W.combat = true
tap("1"); tap("5"); tap("5")
check(cast() == 65 and held() == 1, "a fight: on, 5 twice on the second bar")
tap("1")
check(held() == nil and does("5") == "ACTIONBUTTON5", "a fight: off again")
W.combat = false
fire("PLAYER_REGEN_ENABLED")
check(M.SetTap(1, true) == true and M.Tap(1) and not M.Toggle(1), "set to a tap again: no longer toggled")
tap("1"); tap("3")
check(cast() == 63 and held() == nil and #W.errors == 0, "a tap again: one key, then over; no error line")
print("== one key, two lines on one bar: its keys sent there and the bar switched in place")
local own3 = _G.MultiBarBottomRightButton3.HotKey:GetText()
local slot3 = _G.MultiBarBottomRightButton3.action
check(M.AddLine(2) == true and M.SetLine(2, 2, "MultiBarBottomRightButton", "MultiBarRightButton") == true,
    "2: the action keys press the third bar, and the third bar shows the fourth")
press("2")
check(does("3") == "MULTIACTIONBAR2BUTTON3" and _G.MultiBarBottomRightButton3.action == 27,
    "2 held: 3 is the third bar's third, which shows the fourth bar's third")
check(NS.Show.Lit().MultiBarBottomRightButton3 == "3" and _G.MultiBarBottomRightButton3.HotKey:GetText() == "3",
    "its key text is 3, though the bar is lit by both lines")
tap("3")
check(cast() == 27, "3 casts what it shows")
release("2")
check(held() == nil and _G.MultiBarBottomRightButton3.action == slot3, "let go: the third bar is its own again")
check(_G.MultiBarBottomRightButton3.HotKey:GetText() == own3 and NS.Show.Lit().MultiBarBottomRightButton3 == nil,
    "and its own key text is back")

print("== cast keys: held, every bar button casts at the player or at the focus")
boot()
flush(4)
M = NS.Model
-- the sets before left their modifier keys in the saved setup
while #NS.Profiles.Data().holds > 0 do M.RemoveHold(1) end
M.UseBar("ActionButton")
local SELFCLICK = "CLICK FallensModifierKeysSelfCast:LeftButton"
local function unitOf(name) return _G[name]:GetAttribute("unit") end
local file = assert(io.open("Bindings.xml"))
local xml = file:read("a")
file:close()
check(BINDING_HEADER_FALLENSMODIFIERKEYS == "Fallen's Modifier Keys and Action Bar Pages"
    and PREFACE_FALLENSMODIFIERKEYS_HELP == "Set your modifier, self cast and focus cast keys with /fmk."
    and select(2, xml:gsub("<Binding name", "")) == 1 and xml:find('name="PREFACE_FALLENSMODIFIERKEYS_HELP"', 1, true),
    "the game's key menu gets the addon's heading and one line pointing to /fmk, and no row")
check(does("BUTTON5") == "" and NS.Casts.On() == nil, "no key on a row: nothing is bound")
local savedBase = W.saved
M.SetCastKey("self", "BUTTON5")
check(W.base.BUTTON5 == nil and W.saved == savedBase, "the game's own saved keys are not touched")
flush(1)
check(does("BUTTON5") == SELFCLICK, "a key set on the row is bound to the self cast button: " .. does("BUTTON5"))
tap("1")
check(cast() == 1 and aimed() == nil, "not held: 1 casts the main bar's first at the game's own pick")
press("BUTTON5")
check(NS.Casts.On() == "player" and unitOf("ActionButton1") == "player" and unitOf("MultiBarBottomLeftButton3") == "player"
    and unitOf("MultiBarLeftButton12") == "player", "held: every bar button casts at the player, a hidden bar's too")
tap("1")
check(cast() == 1 and aimed() == "player", "held: 1 casts the main bar's first at the player")
release("BUTTON5")
check(NS.Casts.On() == nil and unitOf("ActionButton1") == nil and unitOf("MultiBarLeftButton12") == nil,
    "let go: every button's unit is its own again")
tap("1")
check(cast() == 1 and aimed() == nil, "let go: 1 casts at the game's own pick again")

W.combat = true
press("BUTTON5")
tap("2")
check(cast() == 2 and aimed() == "player", "a fight: held, 2 casts at the player")
release("BUTTON5")
tap("2")
check(aimed() == nil and unitOf("ActionButton2") == nil, "a fight: let go, its own again")
W.combat = false
fire("PLAYER_REGEN_ENABLED")

print("== a cast key held together with a modifier key")
check(M.AddHold("q") == 1, "Q becomes a modifier key: the action keys press the second bar")
press("Q")
press("BUTTON5")
check(held() == 1 and NS.Casts.On() == "player", "Q and the self cast key down together: the layer stays on")
tap("3")
check(cast() == 63 and aimed() == "player", "3 casts the second bar's third at the player: " .. tostring(cast()))
release("BUTTON5")
tap("3")
check(cast() == 63 and aimed() == nil and held() == 1, "the cast key let go first: the second bar still, at the game's own pick")
release("Q")
check(held() == nil and does("3") == "ACTIONBUTTON3", "Q let go: every key its own")

print("== the focus cast key, and both at once")
M.SetCastKey("focus", "BUTTON4")
flush(1)
press("BUTTON4")
check(NS.Casts.On() == "focus" and unitOf("ActionButton1") == "focus", "the focus cast key held: every button casts at the focus")
tap("1")
check(aimed() == "focus", "1 casts at the focus")
press("Q")
flush(1)
check(NS.Casts.On() == "focus" and held() == 1, "a modifier key pressed while it is held: the cast key is not let go of")
release("Q")
press("BUTTON5")
check(NS.Casts.On() == "player", "the self cast key pressed over it: the one pressed last is in use")
release("BUTTON5")
check(NS.Casts.On() == "focus", "let go: back to the one still down")
release("BUTTON4")
check(NS.Casts.On() == nil and unitOf("ActionButton1") == nil, "both let go: every button its own")

print("== a cast key is no other kind of key")
local ok, why = M.SetHoldKey(1, "BUTTON5")
check(ok == nil and why == "BUTTON5 is set as Self Cast Key.", "refused as a modifier key: " .. tostring(why))
ok, why = M.SetKey(3, "BUTTON4")
check(ok == nil and why == "BUTTON4 is set as Focus Cast Key.", "refused as an action key: " .. tostring(why))
check(table.concat(NS.Layers.HoldKeys(), " ") == "Q BUTTON4 BUTTON5", "the other addon is told to leave them alone, as it does a modifier key: "
    .. table.concat(NS.Layers.HoldKeys(), " "))
-- an action key of the player's own list that the key menu then gives to a row
check(M.UseList() == true and NS.Profiles.Data().keys.list[3] == "3", "the action keys become the player's own list, 3 its third")
M.SetCastKey("self", "3")
flush(1)
press("Q")
check(does("3") == SELFCLICK and does("2") == "MULTIACTIONBAR1BUTTON2",
    "3 given to the self cast row: under Q it stays the cast key, 2 still presses the second bar: " .. does("3"))
release("Q")
M.SetCastKey("self", "BUTTON5")
flush(1)
check(does("3") == "ACTIONBUTTON3", "3 given back in the key menu: the main bar's third again")

print("== a release the game never sent, and a key taken off its row")
press("BUTTON5")
flush(1)
check(NS.Casts.On() == "player", "held and seen down")
W.keyDown.BUTTON5, W.held.BUTTON5 = nil, nil
flush(1)
flush(1)
check(NS.Casts.On() == nil and unitOf("ActionButton1") == nil, "the key reads up with no release: the casts are put back")
tap("BUTTON5")
check(NS.Casts.On() == nil, "a tap after it leaves nothing on")
M.SetCastKey("self", nil)
flush(1)
check(does("BUTTON5") == "" and does("BUTTON4") == "CLICK FallensModifierKeysFocusCast:LeftButton",
    "a key taken off its row in the key menu is no cast key any more; the other row's stays")

print("== the bars' modifier key wins over a cast key of another profile")
M.SetCastKey("self", "T")
NS.Profiles.Data().holds[#NS.Profiles.Data().holds + 1] = { key = "T", lines = {}, binds = {} }
NS.Casts.Apply()
NS.Layers.Apply()
check(does("T"):find("FallensModifierKeysHold") ~= nil and NS.Model.CastNote("self") ~= nil,
    "T is a modifier key in these bars: it works as one, and the window says so: " .. tostring(NS.Model.CastNote("self")))
M.RemoveHold(#NS.Profiles.Data().holds)
check(does("T") == SELFCLICK and NS.Model.CastNote("self") == nil, "taken off there, T casts at the player again")

print("== keys that are on no US keyboard, and Caps Lock")
FallensModifierKeysDB = nil
barWorld = "game"
preload = function()
    for i = 1, 6 do W.base[tostring(i)] = nil end
    W.base["&"], W.base["\u{C9}"], W.base["SHIFT-\u{C9}"] = "ACTIONBUTTON1", "ACTIONBUTTON2", "ACTIONBUTTON3"
    W.base.CAPSLOCK, W.base.PADDUP = "ACTIONBUTTON4", "ACTIONBUTTON5"
    W.base["SHIFT-PADDUP"], W.base["SHIFT-BUTTON1"] = "ACTIONBUTTON6", "ACTIONBUTTON8"
    W.base["\u{D9}"] = "MULTIACTIONBAR1BUTTON2"
end
boot()
flush(4)
M = NS.Model
local spots = M.Spots()
check(spots[1] == "&" and spots[2] == "\u{C9}" and spots[3] == "SHIFT-\u{C9}" and spots[4] == "CAPSLOCK",
    "the main bar's keys are read, whatever keyboard they are on: " .. tostring(spots[1]) .. " " .. tostring(spots[2])
    .. " " .. tostring(spots[3]) .. " " .. tostring(spots[4]))
check(spots[5] == false and spots[6] == false and spots[8] == false, "a controller's buttons and the left mouse button are not action keys")
M.AddHold("Z")
press("Z")
check(does("&") == "MULTIACTIONBAR1BUTTON1" and does("CAPSLOCK") == "MULTIACTIONBAR1BUTTON4",
    "held: they press the second bar: " .. does("&") .. ", " .. does("CAPSLOCK"))
check(does("\u{D9}") == "CLICK " .. NS.Layers.MUTE .. ":LeftButton", "held: the second bar's own such key does nothing")
tap("\u{C9}")
check(cast() == 62, "held: a press casts the second bar's second: " .. tostring(cast()))
release("Z")
check(does("&") == "ACTIONBUTTON1", "let go: they are the main bar's again")
-- saved on another addon's button, which is in no list of the game's
FallensModifierKeysDB = nil
barWorld = "own"
preload = function()
    W.base["\u{C9}"], W.base.CAPSLOCK = "CLICK OwnBarButton5:Keybind", "CLICK OwnBarButton6:LeftButton"
    W.base.PAUSE = "CLICK OwnBarButton7:HOTKEY"
end
boot()
flush(4)
local own = NS.Bars.Bar("@OwnBar2")
check(own and NS.Bars.Keys(own.buttons[1])[1] == "\u{C9}" and NS.Bars.Keys(own.buttons[2])[1] == "CAPSLOCK"
    and NS.Bars.Keys(own.buttons[3])[1] == "PAUSE", "another addon's bar: its buttons' saved keys are read too")
preload = nil

print(fails == 0 and "LAYERS TEST: PASS" or ("LAYERS TEST: FAIL (" .. fails .. ")"))
os.exit(fails == 0 and 0 or 1)
