-- A second scenario for tests/run.lua, in a process of its own: logging in (or
-- /reload) in the middle of a fight. Nothing secure may be touched until the
-- fight ends.
local ADDON = "BattleTextForever"
local ns = {}
-- "Hide the game's XP text" is on in the saved settings, which are there before the files load
-- (LoadSavedVariablesFirst): the empty font is set right then, in time for the game to take it
BattleTextForeverDB = { hideXP = true }
for _, file in ipairs({ "Theme.lua", "Locales/Locales.lua", "Locales/koKR.lua", "Parse.lua", "Core.lua", "Display.lua", "Incoming.lua", "Spells.lua", "Alerts.lua", "Attribution.lua", "Notices.lua", "GameText.lua", "Settings.lua", "Options.lua" }) do
    local f = assert(io.open(ADDON_DIR .. "/" .. file)) local src = f:read("*a") f:close()
    assert(loadstring(src, "@" .. file))(ADDON, ns)
end
local BT = ns.BT
local function fire(event, ...)
    for _, f in ipairs(ALL_FRAMES) do
        if f.__events and f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
    end
end
local function assertEq(a, b, msg)
    if a ~= b then error(("ASSERT %s: got %s expected %s"):format(msg, tostring(a), tostring(b)), 2) end
end

assertEq(DAMAGE_TEXT_FONT, "Interface\\AddOns\\BattleTextForever\\Media\\Blank.ttf", "the empty font is set as the files load")
assertEq(table.concat(VIOLATIONS, "; "), "assigned the game's global DAMAGE_TEXT_FONT", "and nothing else of the game's")
VIOLATIONS[1], BT.gameFontBlank = nil, nil
getmetatable(_G).__index.DAMAGE_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

print("STEP logging in during a fight, with the Combat Log tab showing")
-- The window is up from the moment you log in, but the game hasn't loaded its
-- filter (that takes a click), so no lines arrive yet
ClickTab(ChatFrame2Tab)
STATE.filterApplied = false
COMBAT = true
BattleTextForeverDB = { loginMessage = false, debug = true,   -- (turned off: no line in chat; debug left on last time)
    -- and a broken save (1.57.1): each of these would break something the first time it's used
    fontSize = "big", scrollTime = 0 / 0, height = 9999, outStyle = "zoom", nCombat = "yes", routeOutDamage = "nowhere",
    areas = { incoming = "left", outgoing = { x = "a", y = 40 } }, critSpots = { heal = { x = 1 } },
    spellRules = { "Fireball", { name = "Frostbolt", color = { "red" }, hide = true } }, colors = 7 }
fire("ADDON_LOADED", ADDON)
do
    local db = BT.db
    assertEq(db.fontSize, BT.DEFAULTS.fontSize, "broken save: a word for the text size goes back to the usual size")
    assertEq(db.scrollTime, BT.DEFAULTS.scrollTime, "not a number: the usual one")
    assertEq(db.height, BT.RANGES.height[2], "out of range: brought into it")
    assertEq(db.outStyle, BT.DEFAULTS.outStyle, "not one of the styles: the usual one")
    assertEq(db.nCombat, true, "a word for a switch: the usual one")
    assertEq(db.routeOutDamage, "outgoing", "an area that doesn't exist: the usual one")
    assertEq(db.areas.incoming.x, BT.DEFAULTS.areas.incoming.x, "an area's place that isn't one: the usual one")
    assertEq(db.areas.outgoing.x .. "," .. db.areas.outgoing.y, BT.DEFAULTS.areas.outgoing.x .. ",40",
        "half a place: the good half kept")
    assertEq(db.critSpots.heal, nil, "half a crit box spot: dropped")
    assertEq(#db.spellRules, 1, "a Spells tab rule that isn't one: dropped")
    assertEq(db.spellRules[1].name .. tostring(db.spellRules[1].color) .. tostring(db.spellRules[1].hide),
        "Frostboltniltrue", "a good rule kept, without its broken color")
    assertEq(type(db.colors), "table", "colors that aren't a list: the usual ones")
    assertEq(db.loginMessage, false, "good settings are kept")
end
fire("PLAYER_LOGIN")
-- (until 1.64.0 debug went off at each login, BT-024; now it stays on, its log saved with the settings)
assertEq(BT.db.debug, true, "debug from last session stays on")
do
    local marked = false
    for _, r in ipairs(BT.recorded or {}) do if r:find("SESSION .- clock %d") then marked = true end end
    assertEq(marked, true, "a new session is marked in its log")
end
for _, line in ipairs(LOG) do assert(not line:find("loaded. Type /btf", 1, true), "login message turned off: " .. line) end
fire("PLAYER_ENTERING_WORLD")
fire("UNIT_COMBAT", "player", "WOUND", "", 23, 1)
fire("PLAYER_SWING", 2.6, 0)   -- (you fight back: lines would come for that)
do   -- The lines are kept on from login (they flow if the game loaded its filter)
    STATE.filteredEvents = false
    Advance(4)
    assertEq(BT.started or false, false, "(not started: no filter, so no lines)")
    assertEq(STATE.filteredEvents, true, "BattleText keeps the lines on")
end
assertEq(table.concat(BLOCKED, ", "), "", "protected frame touched in combat")
assertEq(BT.startButton, nil, "no Start button yet")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
local start = BT.startButton
assert(start and start:IsShown(), "the Start button appears when the fight ends")
ClickButton(start)
assertEq(STATE.filterApplied, true, "and works")
assertEq(SELECTED_DOCK_FRAME, ChatFrame2, "leaving you on the tab you were on")
assertEq(start:IsShown(), false, "started")
assertEq(table.concat(VIOLATIONS, "; "), "", "rule broken")
print("RELOAD-IN-COMBAT PASSED")
