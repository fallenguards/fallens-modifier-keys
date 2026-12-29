local _, ns = ...
-- luacheck: read globals UIParent CreateFrame InCombatLockdown C_Timer GetTime
-- luacheck: read globals ClearOverrideBindings SetOverrideBindingClick IsKeyDown IsMouseButtonDown
-- luacheck: read globals AUTO_SELF_CAST_KEY_TEXT FOCUS_CAST_KEY_TEXT

-- Cast keys: while one is down every bar button casts at the player, or at the focus.
-- The keys are kept in a profile, picked apart from the bars' own; the game's saved keys are left alone.
local C = {}
ns.Casts = C
local Bars, Profiles = ns.Bars, ns.Profiles

local ROOT = "FallensModifierKeysCastRoot"
C.ROOT = ROOT
C.CATEGORY = "BINDING_HEADER_FALLENSMODIFIERKEYS"
local TEXT = {
    self = AUTO_SELF_CAST_KEY_TEXT or "Self Cast Key",
    focus = FOCUS_CAST_KEY_TEXT or "Focus Cast Key",
    help = "Hold one and your action bars cast on yourself or on your focus, not limited to Shift/Ctrl/Alt "
        .. "like the defaults are.",
    -- the one line under the addon's heading in the game's key menu
    menu = "Set your modifier, self cast and focus cast keys with /fmk.",
}
C.TEXT = TEXT
-- each: its button, who its casts go to
local KINDS = {
    { id = "self", button = "FallensModifierKeysSelfCast", unit = "player" },
    { id = "focus", button = "FallensModifierKeysFocusCast", unit = "focus" },
}
C.KINDS = KINDS
-- a release the game never sent is looked for this often
local STUCK_EVERY, STUCK_AFTER = 0.25, 2

-- the game reads its key menu's texts from globals of these names
_G[C.CATEGORY] = ns.TITLE
_G.PREFACE_FALLENSMODIFIERKEYS_HELP = TEXT.menu

-- The cast key pressed last and still down is the one in use. "on" is set last,
-- so whoever hears it change finds every button already aimed.
local TURN = [[
    do
        local to, best
        for k = 1, owner:GetAttribute("kinds") or 0 do
            local cast = owner:GetFrameRef("cast" .. k)
            local stamp = cast:GetAttribute("stamp")
            if stamp and (not best or stamp > best) then to, best = cast:GetAttribute("to"), stamp end
        end
        if to ~= owner:GetAttribute("on") then
            for n = 1, owner:GetAttribute("count") or 0 do
                owner:GetFrameRef("b" .. n):SetAttribute("unit", to or owner:GetAttribute("old" .. n))
            end
            owner:SetAttribute("on", to)
        end
    end
]]
-- a release with no press of its own before it is nothing
local WRAP = [[
    if down then
        local n = (owner:GetAttribute("seq") or 0) + 1
        owner:SetAttribute("seq", n)
        self:SetAttribute("stamp", n)
    else
        if not self:GetAttribute("stamp") then return false end
        self:SetAttribute("stamp", nil)
    end
]] .. TURN .. [[
    return false
]]
-- nothing held, every button its own unit
local CLEAR = [[
    local owner = self
    for k = 1, owner:GetAttribute("kinds") or 0 do owner:GetFrameRef("cast" .. k):SetAttribute("stamp", nil) end
    owner:SetAttribute("seq", 0)
]] .. TURN
-- the dev addon runs it by hand: a real key cannot be pressed by code
C.WRAP = WRAP

local root
local aimed, bound = false, nil
local pending, pendingDeep = false, false
local watch, upFor, trusted = nil, 0, false
local listeners = {}

-- fn() when the cast keys change
function C.OnChange(fn) listeners[#listeners + 1] = fn end

-- who casts go to now: "player", "focus", or nil for their own
function C.On() return root and root:GetAttribute("on") or nil end

-- the key kept for a kind, in use or not
function C.Kept(id)
    local key = ns.started and Profiles.Casts()[id]
    return type(key) == "string" and key ~= "" and key or nil
end

-- a modifier key of the bars' profile wins over a cast key: the two can be of different profiles
function C.Blocked(id)
    local key = C.Kept(id)
    for _, hold in ipairs(key and Profiles.Data().holds or {}) do
        if hold.key == key then return true end
    end
    return false
end

-- the keys in use for a kind
function C.Keys(id)
    local key = C.Kept(id)
    if not key or C.Blocked(id) then return {} end
    return { key }
end

-- every cast key: key to its kind
function C.All()
    local all = {}
    for _, kind in ipairs(KINDS) do
        for _, key in ipairs(C.Keys(kind.id)) do all[key] = kind.id end
    end
    return all
end

local function KeySet()
    local parts = {}
    for _, kind in ipairs(KINDS) do parts[#parts + 1] = kind.id .. "=" .. table.concat(C.Keys(kind.id), " ") end
    return table.concat(parts, "|")
end
C.KeySet = KeySet

local function KeyDown(key)
    local n = key:match("^BUTTON(%d+)$")
    if n then return IsMouseButtonDown("Button" .. n) end
    return IsKeyDown(key)
end

-- the key of the cast in use reads as up while it counts as down: its release was lost
local function Stuck(on)
    for _, kind in ipairs(KINDS) do
        if kind.unit == on then
            for _, key in ipairs(C.Keys(kind.id)) do
                if KeyDown(key) then
                    upFor, trusted = 0, true
                    return false
                end
            end
        end
    end
    -- a key the game never reads as down proves nothing by reading as up
    if not trusted then return false end
    upFor = upFor + 1
    return upFor >= STUCK_AFTER
end

local function Root()
    if root then return root end
    root = CreateFrame("Frame", ROOT, UIParent, "SecureHandlerBaseTemplate")
    root:HookScript("OnAttributeChanged", function(_, name)
        if name == "on" then C.Changed() end
    end)
    for k, kind in ipairs(KINDS) do
        -- starts shown: a key's click reaches it either way, and it draws nothing
        local button = CreateFrame("Button", kind.button, UIParent, "SecureActionButtonTemplate")
        button:RegisterForClicks("AnyDown", "AnyUp")
        button:SetAttribute("to", kind.unit)
        root:WrapScript(button, "OnClick", WRAP)
        root:SetFrameRef("cast" .. k, button)
    end
    root:SetAttribute("kinds", #KINDS)
    return root
end

-- Binds the cast keys. `deep`: the bar buttons are looked for anew.
-- In a fight it waits. Nothing changed: nothing is touched, a held one stays.
function C.Apply(deep)
    if not ns.started then return false end
    if InCombatLockdown() then
        pending, pendingDeep = true, pendingDeep or deep == true
        return false
    end
    deep = deep or pendingDeep or not aimed
    pending, pendingDeep = false, false
    local keys = KeySet()
    if keys == bound and not deep then return false end
    -- units are their own before they are read
    Root():Execute(CLEAR)
    if deep then
        local n = 0
        for _, bar in ipairs(Bars.List()) do
            for _, button in ipairs(bar.buttons) do
                n = n + 1
                root:SetFrameRef("b" .. n, button)
                root:SetAttribute("old" .. n, button:GetAttribute("unit"))
            end
        end
        root:SetAttribute("count", n)
        aimed = true
        ns.Log(("casts: %d bar buttons"):format(n))
    end
    if keys ~= bound then
        ClearOverrideBindings(root)
        for _, kind in ipairs(KINDS) do
            for _, key in ipairs(C.Keys(kind.id)) do
                SetOverrideBindingClick(root, true, key, kind.button, "LeftButton")
            end
        end
        bound = keys
        ns.Log("casts: keys " .. keys)
        for _, fn in ipairs(listeners) do fn() end
    end
    return true
end

function C.Changed()
    local on = C.On()
    ns.Log(("casts: %s at %.2f"):format(tostring(on), GetTime()))
    upFor, trusted = 0, false
    if on and not watch then
        watch = C_Timer.NewTicker(STUCK_EVERY, function()
            local now = C.On()
            if not now then
                watch:Cancel()
                watch = nil
                if pending then C.Apply() end
            elseif Stuck(now) and not InCombatLockdown() then
                ns.Log("casts: a release was lost, casts put back")
                root:Execute(CLEAR)
            end
        end)
    end
end

ns.OnStart(function()
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function()
        if pending then C.Apply() end
    end)
    C.Apply(true)
    -- bars of other addons are placed after login
    C_Timer.After(3, function() C.Apply(true) end)
end)
