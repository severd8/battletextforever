-- Test scenarios for BattleText Forever. Run via tests/run.lua (see DEVNOTES.md).
-- Any Lua error aborts with a traceback.
--
-- The combat log lines used here are real: tests/real_lines.lua holds what the
-- game's own Combat Log code writes (see tests/tools/make_real_lines.lua), and
-- the few lines built by hand below are checked against it first.
local ADDON = "BattleTextForever"
local ns = {}
local function read_file(path)
    local f = assert(io.open(path)) local src = f:read("*a") f:close()
    return src
end
local function load_file(path, into)
    local chunk = assert(loadstring(read_file(path), "@" .. path))
    chunk(ADDON, into or ns)
end
local function step(name) print("STEP " .. name) end
local function assertEq(a, b, msg)
    if a ~= b then error(("ASSERT %s: got %s expected %s"):format(msg, tostring(a), tostring(b)), 2) end
end
-- Nothing an addon must never do has happened (see VIOLATIONS in wowstub.lua)
local function assertClean(when)
    assertEq(table.concat(VIOLATIONS, "; "), "", "rule broken " .. when)
    assertEq(STATE.logBroken, false, "the game's combat log is intact " .. when)
end

---------------------------------------------------------------------------
step("files and keybindings")
local toc = read_file(ADDON_DIR .. "/" .. ADDON .. ".toc")
local tocFiles = {}
for line in toc:gmatch("[^\r\n]+") do
    if not line:find("^#") and line:find("%S") then tocFiles[#tocFiles + 1] = line:match("^%s*(.-)%s*$"):gsub("\\", "/") end
end
assertEq(table.concat(tocFiles, " "), "Theme.lua Locales/Locales.lua Locales/deDE.lua Locales/esES.lua Locales/esMX.lua Locales/frFR.lua "
    .. "Locales/itIT.lua Locales/koKR.lua Locales/ptBR.lua Locales/ruRU.lua Locales/zhCN.lua Locales/zhTW.lua Parse.lua "
    .. "Core.lua Display.lua Incoming.lua Spells.lua Alerts.lua Attribution.lua Notices.lua GameText.lua Settings.lua Options.lua",
    "the files the game loads, in order")
for _, file in ipairs(tocFiles) do assert(io.open(ADDON_DIR .. "/" .. file), "listed file is missing: " .. file) end
assertEq(toc:match("## Interface: (%d+)"), "16001", "made for WoW: Forever")
assert(toc:find("## SavedVariables: BattleTextForeverDB", 1, true), "settings are saved")
local icon = toc:match("## IconTexture: Interface\\AddOns\\" .. ADDON .. "\\(%S+)")
assert(icon and io.open(ADDON_DIR .. "/" .. icon:gsub("\\", "/") .. ".tga"), "the icon file exists")

for _, file in ipairs(tocFiles) do load_file(ADDON_DIR .. "/" .. file) end
local BT, Parser = ns.BT, ns.Parser
assertClean("while the files load")

local bindings = read_file(ADDON_DIR .. "/Bindings.xml")
local bindingNames = {}
for name in bindings:gmatch('<Binding name="([^"]+)"') do
    bindingNames[#bindingNames + 1] = name
    assert(type(_G["BINDING_NAME_" .. name]) == "string", "keybinding has no label: " .. name)
end
assertEq(#bindingNames, 2, "two keybindings")

-- What the packager ships: everything at the top of the repo that .pkgmeta doesn't leave out
-- (the packager itself skips names starting with a dot). Nothing else, and no access tokens in it.
do
    local pkgmeta = read_file(ADDON_DIR .. "/.pkgmeta")
    local ignored = {}
    for name in pkgmeta:match("ignore:(.*)$"):gmatch("%-%s*(%S+)") do ignored[name] = true end
    local SHIPPED = { ["BattleTextForever.toc"] = true, ["Theme.lua"] = true, ["Parse.lua"] = true, ["Core.lua"] = true, ["Display.lua"] = true, ["Incoming.lua"] = true, ["Spells.lua"] = true, ["Alerts.lua"] = true, ["Attribution.lua"] = true, ["Notices.lua"] = true, ["GameText.lua"] = true, ["Settings.lua"] = true,
        ["Options.lua"] = true, ["Bindings.xml"] = true, ["CHANGELOG.md"] = true, ["README.md"] = true, ["LICENSE"] = true,
        Fonts = true, Media = true, Locales = true }
    local listing = io.popen('ls -A "' .. ADDON_DIR .. '"')
    for name in listing:lines() do
        if not name:find("^%.") and not ignored[name] then
            assert(SHIPPED[name], "this would ship in the addon download: " .. name .. " (add it to .pkgmeta's ignore list)")
        end
    end
    listing:close()
    local files = io.popen('find "' .. ADDON_DIR .. '" -type f -not -path "*/.git/*" -not -name "*.ttf" -not -name "*.tga" -not -name "*.png"')
    for path in files:lines() do
        local text = read_file(path)
        assert(not text:find("gh[pousr]_%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w%w") and not text:find("github_pat_%w"),
            "an access token is written in " .. path .. ": revoke it and keep it in the repository's secrets instead")
    end
    files:close()
end

local function fire(event, ...)
    for _, f in ipairs(ALL_FRAMES) do
        if f.__events and f.__events[event] and f.__scripts.OnEvent then f.__scripts.OnEvent(f, event, ...) end
    end
end
-- The lines currently in an area, oldest first, as text
local function lines(area)
    BT:FlushHits(true)   -- (hits are worked out when their frame is over: looking is the end of the frame)
    local out = {}
    for _, o in ipairs(BT.areas[area].active) do out[#out + 1] = o.text:GetText() end
    return out
end
local function last(area) local l = lines(area) return l[#l] end
local function clear()
    Advance(8)
    for _, a in pairs(BT.areas) do assertEq(#a.active, 0, "area emptied: " .. a.key) end
end
-- Icons and spell names, in every section of the options at once
local function SetIcons(on) BT.db.outIcons, BT.db.inIcons, BT.db.healIcons, BT.db.nIcons = on, on, on, on end
local function SetNames(on) BT.db.outNames, BT.db.inNames, BT.db.healNames = on, on, on end

---------------------------------------------------------------------------
-- Real lines
---------------------------------------------------------------------------
local REAL = dofile(ADDON_DIR .. "/tests/real_lines.lua")
local byId = {}
for _, entry in ipairs(REAL) do byId[entry.id] = entry end
local function real(id) return assert(byId[id], "no such real line: " .. id).raw end

-- A few lines are built here so their numbers can vary. Each is the game's
-- exact format (checked against the real lines below).
local ME = "|Hunit:Player-5555-0ABCDEF1:Abla|h"
local MOB = "|Hunit:Creature-0-1-2-3-4-000001:Bristleback Hunter Fizzlesticks|hBristleback Hunter Fizzlesticks|h"
local function notes(n) return n and (n .. " ") or "" end
local function hit(spell, id, amount, school, n)   -- "Your Claw hit <mob> 50 Physical. (Critical)"
    return ME .. "Your|h |Hspell:" .. id .. ":0:SPELL_DAMAGE|h|cffffffff" .. spell .. "|r|h |Haction:SPELL_DAMAGE|hhit|h "
        .. MOB .. " |cffffffff" .. amount .. "|r |cffffffff" .. (school or "Physical") .. "|r. " .. notes(n)
end
local function swing(amount, n)                     -- "Your Melee hit <mob> 27 Physical."
    return ME .. "Your|h |Haction:SWING_DAMAGE|h|cffffffffMelee|r|h |Haction:SWING_DAMAGE|hhit|h "
        .. MOB .. " |cffffffff" .. amount .. "|r |cffffffffPhysical|r. " .. notes(n)
end
local function hitMe(spell, id, amount, school)     -- "<mob> Fireball hit You 84 Fire."
    return MOB .. " |Hspell:" .. id .. ":0:SPELL_DAMAGE|h|cffff1313" .. spell .. "|r|h |Haction:SPELL_DAMAGE|hhit|h "
        .. ME .. "You|h |cffff1313" .. amount .. "|r |cffff1313" .. school .. "|r. "
end
local function healMe(spell, id, amount, n)         -- "Your Healing Touch healed You 380 Nature."
    return ME .. "Your|h |Hspell:" .. id .. ":0:SPELL_HEAL|h|cffffffff" .. spell .. "|r|h |Haction:SPELL_HEAL|h|cff7f7f7fhealed|r|h "
        .. ME .. "You|h |cffffffff" .. amount .. "|r |cffffffffNature|r. " .. notes(n)
end

step("the hand-built lines are the game's format")
assertEq(hit("Claw", 16827, 50, "Physical", "(1 Blocked)"), real("spell"), "a spell hit")
assertEq(hit("Moonfire", 8921, 112, "Arcane", "(Critical)"), real("spell, crit"), "a spell crit")
assertEq(swing(27), real("swing"), "a swing")
assertEq(swing(56, "(Critical)"), real("swing, crit"), "a swing crit")
assertEq(hitMe("Fireball", 133, 84, "Fire"), real("spell at me"), "a spell at me")
assertEq(healMe("Healing Touch", 5185, 380, "(120 Overhealed)"), real("heal on myself"), "a heal on myself")

-- Everything BattleText acts on. A field left out of `expect` must be unset.
local FIELDS = { "kind", "fromMe", "toMe", "melee", "spell", "spellId", "amount", "unit", "crit", "glancing", "crushing",
    "periodic", "split", "blocked", "absorbed", "resisted", "overkill", "overheal", "missType",
    "extraSpell", "extraSpellId", "aura", "stolen" }
local function sameParse(got, expect, fields, id)
    if expect == nil then
        assertEq(got, nil, id .. ": nothing to show")
        return
    end
    assert(got, id .. ": not read at all")
    for _, field in ipairs(fields) do
        local want = expect[field]
        if field == "missType" and want == nil and expect.kind == "miss" then want = "MISS" end
        local have = got[field]
        if have == false then have = nil end
        assertEq(have, want, id .. ": " .. field)
    end
    if expect.srcGUID and fields == FIELDS then assertEq(got.srcGUID, expect.srcGUID, id .. ": who did it") end
end

step("reading the game's combat log lines")
Parser:Init()
for _, entry in ipairs(REAL) do sameParse(Parser:Parse(entry.raw), entry.expect, FIELDS, entry.id) end
assert(#REAL > 150, "the real lines were all there")
-- Other ways of writing big numbers (other languages)
for _, written in ipairs({ "1.234", "1 234", "1\194\160234", "1'234", "1234" }) do
    local line = real("spell"):gsub("|cffffffff50|r", "|cffffffff" .. written .. "|r")
    assertEq(Parser:Parse(line).amount, 1234, "amount written as " .. written)
    assertEq(Parser:Parse(line).unit, "Physical", "and what follows it")
end
Parser:AddSeparator("\239\188\140")   -- a separator the game might name that isn't built in
assertEq(Parser:Parse((real("spell"):gsub("|cffffffff50|r", "|cffffffff1\239\188\140234|r"))).amount, 1234, "the game's own separator")
-- Told apart by the link's GUID even if the word isn't "You"
local p0 = Parser:Parse((real("spell at me"):gsub("|hYou|h", "|hAbla|h")))
assertEq(p0.toMe, true, "at me, by GUID")
p0 = Parser:Parse((real("spell"):gsub("|hYour|h", "|hAbla's|h")))
assertEq(p0.fromMe, true, "mine, by GUID")
p0 = Parser:Parse((real("spell"):gsub("Claw", "Mob [Elite]")))
assertEq(p0.spell, "Mob [Elite]", "a bracket in a name is kept")
assertEq(Parser:Parse(""), nil, "empty line")
assertEq(Parser:Parse(Secret(real("spell"))), nil, "hidden text isn't read")
assertEq(Parser:Parse(nil), nil, "no text at all")

step("reading them without the game's text (built-in English)")
-- The links alone say what happened, whatever the language
WithoutGameText(function()
    local bare = {}
    load_file(ADDON_DIR .. "/Parse.lua", bare)
    bare.Parser:Init()
    local basics = { "kind", "fromMe", "toMe", "melee", "spell", "spellId", "amount", "unit", "crit", "blocked",
        "absorbed", "resisted", "overkill", "overheal" }
    for _, entry in ipairs(REAL) do
        sameParse(bare.Parser:Parse(entry.raw), entry.expect, basics, entry.id .. " (no game text)")
    end
    assertEq(bare.Parser:Parse(real("swing fails: DODGE")).missType, "DODGE", "a dodge, from the built-in words")
    assertEq(bare.Parser:Parse(real("spell fails: RESIST")).missType, "RESIST", "a resist, from the built-in words")
end)

step("reading the words when a line has no links")
-- What's left when the links and colours are taken away: the text as it looks
-- on screen. Your own lines read the same; anyone else's lose the spell name,
-- because it runs into their (scrambled) name.
local function onScreen(raw)
    return (raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"))
end
assertEq(onScreen(real("spell")), "Your Claw hit Bristleback Hunter Fizzlesticks 50 Physical. (1 Blocked) ", "as seen in game")
local NO_ID = { "kind", "fromMe", "toMe", "melee", "spell", "amount", "unit", "crit", "glancing", "crushing", "split",
    "blocked", "absorbed", "resisted", "overkill", "overheal", "missType" }
local THEIRS = { "kind", "fromMe", "toMe", "melee", "amount", "unit", "crit", "crushing", "blocked", "absorbed", "resisted",
    "missType" }
-- Too little is left of these to tell them apart by words alone
local WORDS_CANT = {
    ["spell name with an action word"] = true,   -- "Your Critical hit Proc hit ..."
    ["the world, nobody named"] = true,          -- "Falling damaged You ..." (no "Unknown" in front)
    ["I die (a death recap link, not a sentence)"] = true,
}
local readByWords = 0
for _, entry in ipairs(REAL) do
    local expect, id = entry.expect, entry.id .. " (words)"
    if not WORDS_CANT[entry.id] and not entry.id:find("^look: ") then
        local got = Parser:Parse(onScreen(entry.raw))
        if expect == nil then
            assertEq(got, nil, id .. ": nothing to show")
        elseif expect.kind == "interrupt" or expect.kind == "dispel" or expect.kind == "died" then
            assertEq(got and got.kind, expect.kind, id .. ": kind")
        elseif expect.fromMe then
            sameParse(got, expect, NO_ID, id)
        elseif expect.kind == "kill" then
            assertEq(got and got.fromMe, nil, id .. ": not my kill")
        else
            sameParse(got, expect, THEIRS, id)
        end
        readByWords = readByWords + 1
    end
end
assert(readByWords > 130, "nearly every line can be read by its words")
local p = Parser:Parse(onScreen(real("look: timestamps")))
assertEq(p.fromMe, true, "a timestamp in front doesn't hide whose line it is"); assertEq(p.amount, 50, "timestamp: amount")
p = Parser:Parse(onScreen(real("look: braces around names and spells")))
assertEq(p.fromMe, true, "braces: mine"); assertEq(p.spell, "Claw", "braces: spell"); assertEq(p.crit, true, "braces: crit")
assertEq(Parser:Parse("Stormsnout dies, you gain 103 experience."), nil, "not a combat line")

step("hidden values are never compared")
-- Comparing a hidden ("secret") value throws in game, even against nil. The
-- fake game here can't make that throw, so the code is checked by eye: these
-- may hold a hidden value and must only ever be tested with IsSecret.
for _, file in ipairs(tocFiles) do
    local n = 0
    for line in (read_file(ADDON_DIR .. "/" .. file) .. "\n"):gmatch("(.-)\n") do
        n = n + 1
        local code = line:gsub("%-%-.*$", "")
        local bad = code:find("opts%.secret%s*[~=]=")
            or code:find("[^%w_%.]amount%s*[~=]=") or code:find("[^%w_%.]amount%s*[<>]")
            or (code:find("[^%w_%.]order%s*[~=]=") and not code:find("IsSecret(order)", 1, true))
            or code:find("[^%w_%.]message%s*[~=]=")
        assert(not bad, file .. ":" .. n .. " compares a value that may be hidden: " .. line)
    end
end

---------------------------------------------------------------------------
step("hidden values look like the game's")
-- type() of a hidden number is "number" in the game (Blizzard's Dump.lua relies on it): the stub
-- does the same, so a type check can't pass for an issecretvalue check in the tests
assertEq(type(Secret(5)), "number", "a hidden number's type")
assertEq(type(Secret("Fireball")), "string", "a hidden name's type")
assertEq(issecretvalue(Secret(5)), true, "still hidden")

step("load and log in")
fire("ADDON_LOADED", ADDON)
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD")
assert(BT.areas.incoming and BT.areas.outgoing and BT.areas.notify, "three text areas")
assertEq(BT.db.enabled, true, "on by default")
assertEq(BT.DEFAULTS.loginMessage, true, "the login message is on to start with")
local loadedLine = false
for _, line in ipairs(LOG) do if line:find("loaded. Type /btf", 1, true) then loadedLine = true end end
assert(loadedLine, "the login message is in chat")
assertEq(BT.areas.outgoing.mover:IsShown(), false, "areas are locked by default")
-- A new install holds crits above their area (1.53.0). The tests below were written for crits
-- beside the lines, as every save from before 1.53.0 keeps; "crits above their area" checks the rest.
assertEq(BT.db.critsAbove, true, "a new install: crits above their area")
BT.db.critsAbove = false
for _, name in ipairs(bindingNames) do
    local button = name:match("^CLICK (%S+):LeftButton$")
    if button then assert(_G[button] and _G[button].__protected, "the keybinding's button exists and is secure: " .. button) end
end
assertClean("after logging in")
assert(BT.areas.heal, "and a fourth for heals")
assertEq(BT:HealArea("outgoing") .. "," .. BT:HealArea("incoming"), "heal,heal", "heals have their own area by default")
-- The older checks read heals where they were before the Healing area: on the
-- left (on you) and on the right (yours). The Healing area has its own steps.
BT.db.healArea = false

-- A combat log line reaches addons only when the game is writing them: its
-- filter is loaded and the lines are turned on
local function flowing() return STATE.filterApplied and STATE.filteredEvents and not STATE.logBroken end
local function log(line, order, r, g, b)
    if not flowing() then return false end
    fire("COMBAT_LOG_MESSAGE", line, r or 1, g or 1, b or 1, order or Enum.CombatLogMessageOrder.Newest)
    return true
end

step("starting by itself")
-- As in the game: its Combat Log code loaded the filter at login, and turned the
-- lines off because its window is hidden. BattleText turns them on, no click needed.
do
    local was = { STATE.filterApplied, STATE.filteredEvents }
    STATE.filterApplied, STATE.filteredEvents = true, false
    BT.started = nil
    LOG = {}
    fire("PLAYER_ENTERING_WORLD")
    assertEq(STATE.filteredEvents, true, "BattleText turned the lines on at login")
    assertEq(BT.startButton:IsShown(), false, "no Start button at login")
    fire("PLAYER_REGEN_DISABLED")
    assertEq(log(swing(27)), true, "lines arrive in the first fight")
    assertEq(BT.started, true, "started by itself")
    fire("PLAYER_REGEN_ENABLED")
    assertEq(BT.startButton:IsShown(), false, "and no Start button after it")
    -- The game turns them off whenever its Combat Log window hides; they come back
    STATE.filteredEvents = false
    Advance(3.1)
    assertEq(STATE.filteredEvents, true, "kept on")
    for _, line in ipairs(LOG) do assert(not line:find("Start BattleText", 1, true), "no reminder: " .. line) end
    clear()
    BT.started, BT.startNeeded = nil, nil
    STATE.filterApplied, STATE.filteredEvents = was[1], was[2]
end
assertClean("after starting by itself")

step("a reminder in chat when a fight ends and no line came")
local function reminders()
    local found = {}
    for _, line in ipairs(LOG) do
        if line:find("Start BattleText", 1, true) and line:find("click", 1, true) then found[#found + 1] = line end
    end
    return found
end
LOG = {}
Advance(30)
assertEq(#reminders(), 0, "nothing before a fight")
assertEq(BT.startButton:IsShown(), false, "and no Start button")
-- A fight where you only got hit (you did nothing): "My actions" has no line for that
fire("PLAYER_REGEN_DISABLED")
fire("PLAYER_REGEN_ENABLED")
assertEq(#reminders(), 0, "a fight you didn't act in proves nothing: no reminder")
assertEq(BT.startButton:IsShown(), false, "and no Start button")
fire("PLAYER_REGEN_DISABLED")
fire("PLAYER_SWING", 2.6, 0)   -- (you swung)
BT.swungAt, BT.meleeAt, BT.hands, BT.swings = nil, nil, nil, nil
assertEq(log(swing(27)), false, "the game isn't writing lines (its filter didn't load)")
fire("PLAYER_REGEN_ENABLED")
assertEq(#reminders(), 1, "one reminder when the fight ends")
assertEq(BT.startButton:IsShown(), true, "and the Start button shows")
assert(reminders()[1]:find("|cffe8a040BattleText Forever|r: click", 1, true), "it comes from BattleText, with the shared chat prefix: " .. reminders()[1])
assert(not reminders()[1]:find("press", 1, true), "no key is named when none is bound")
fire("PLAYER_REGEN_DISABLED")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-again", 6603)   -- (a cast counts as acting too)
fire("PLAYER_REGEN_ENABLED")
assertEq(#reminders(), 1, "and only the one")
-- With a key bound to Start, the reminder names it
LOG = {}
STATE.bindingKeys = { ["CLICK BattleTextForeverStart:LeftButton"] = "F9" }
BT:RemindStart()
assert(reminders()[1] and reminders()[1]:find("(or press F9)", 1, true), "the bound key is named: " .. tostring(reminders()[1]))
STATE.bindingKeys = nil
-- Not when it's turned off, when BattleText is off, or once Start has been clicked
LOG = {}
BT.db.startReminder = false
BT:RemindStart()
assertEq(#reminders(), 0, "no reminder when the setting is off")
BT.db.startReminder = true
BT.db.enabled = false
BT:RemindStart()
assertEq(#reminders(), 0, "no reminder when BattleText is off")
BT.db.enabled = true
BT.started = true
BT:RemindStart()
assertEq(#reminders(), 0, "no reminder once it's started")
BT.started = nil
BT:RemindStart()
assertEq(#reminders(), 1, "and one when it isn't")
LOG = {}
assertClean("after the reminder")

step("start button: the combat log needs opening once")
do   -- (the Combat Log window is ChatFrame2 before Blizzard's Combat Log code names it, too)
    local was = COMBATLOG
    rawset(_G, "COMBATLOG", nil)
    assertEq(BT:CombatLogFrame(), ChatFrame2, "the Combat Log window, before COMBATLOG is set")
    rawset(_G, "COMBATLOG", was)
end
local start = BT.startButton
assertEq(start:IsShown(), true, "Start button shows after that fight")
assertEq(BT.started, nil, "not started yet")
assertEq(log(swing(27)), false, "the game isn't writing lines yet")
-- History replayed when the game refills the Combat Log window isn't a sign of life
fire("COMBAT_LOG_MESSAGE", swing(27), 1, 1, 1, Enum.CombatLogMessageOrder.Oldest)
assertEq(start:IsShown(), true, "old lines don't hide the button")
assertEq(#lines("outgoing"), 0, "and aren't shown")

ClickTab(ChatFrame3Tab)   -- you're on your Loot tab
ClickButton(start)
assertEq(STATE.filterApplied, true, "the click opened the Combat Log tab (the game loaded its filter)")
assertEq(SELECTED_DOCK_FRAME, ChatFrame3, "and went back to the tab you were on")
assertEq(ChatFrame2:IsShown(), false, "the Combat Log is hidden again")
assertEq(STATE.filteredEvents, true, "BattleText turned the lines back on after the game turned them off")
assertEq(BT.started, true, "started")
assertEq(start:IsShown(), false, "Start button gone")
assertClean("after the Start click")
assertEq(log(swing(27)), true, "lines arrive now")
clear()
-- The game turns the lines off whenever its window hides; they come back
STATE.filteredEvents = false
Advance(3.1)
assertEq(STATE.filteredEvents, true, "BattleText keeps the lines on")
ClickTab(ChatFrame2Tab)   -- you look at the Combat Log yourself...
ClickTab(ChatFrame1Tab)   -- ...and go back
assertEq(STATE.filteredEvents, true, "still on after you close the Combat Log")
-- Logged in with the Combat Log tab already showing: the game hasn't loaded its
-- filter (that needs a click), so the button is still there, and its click
-- leaves the tab and comes back
ClickTab(ChatFrame2Tab)
BT.started = nil
STATE.filterApplied = false
BT:UpdateStartButton()
assertEq(start:IsShown(), true, "Start button shows with the Combat Log tab open")
ClickButton(start)
assertEq(STATE.filterApplied, true, "the click reopened the tab")
assertEq(SELECTED_DOCK_FRAME, ChatFrame2, "and you're still on it")
assertEq(start:IsShown(), false, "started")
ClickTab(ChatFrame1Tab)
assertClean("after starting from the Combat Log tab")
-- A chat addon (like Chattynator) that replaced the game's chat window: its tabs are
-- hidden, so clicking the Combat Log tab opens nothing
local wasApplied = STATE.filterApplied
BT.started, BT.startFailSaid = nil, nil
STATE.filterApplied = false
BT:UpdateStartButton()
local realTab = ChatFrame2Tab.__scripts.OnClick
ChatFrame2Tab.__scripts.OnClick = function() end
-- (the tab is there to see: the click reached it, so a chat addon isn't why; nothing is said)
local said = #LOG
ClickButton(start)
Advance(0.5)
assertEq(#LOG, said, "with the game's Combat Log tab in sight, no chat-addon warning")
ChatFrame2Tab:Hide()
ClickButton(start)
Advance(0.5)
assertEq(start:IsShown(), true, "the click opened nothing: the button stays")
assert(#LOG > said and LOG[#LOG]:find("couldn't open the game's Combat Log tab", 1, true),
    "and chat says why, and what to do")
said = #LOG
ClickButton(start)
Advance(0.5)
assertEq(#LOG, said, "said once, not on every click")
ClickButton(start, "RightButton")
assertEq(start:IsShown(), false, "right-click hides it")
assertEq(STATE.filterApplied, false, "without running the click's macro")
BT:RemindStart()
assertEq(#LOG, said, "and no reminder about it")
ChatFrame2Tab.__scripts.OnClick = realTab
ChatFrame2Tab:Show()
STATE.filterApplied = wasApplied
BT.started, BT.startHidden = true, nil
BT:UpdateStartButton()
assertClean("after a chat addon hid the Combat Log tab")
-- Started from your own macro: /click BattleTextForeverStart only sends the release,
-- and it works with "act on key down" on (the game's default) or off
for _, keyDown in ipairs({ true, false }) do
    STATE.useKeyDown = keyDown
    BT.started = nil
    STATE.filterApplied, STATE.filteredEvents = false, false
    BT:UpdateStartButton()
    ClickTab(ChatFrame3Tab)
    ClickButton(start, "LeftButton", true)
    assertEq(STATE.filterApplied, true, "a /click in a macro starts it (key down " .. tostring(keyDown) .. ")")
    assertEq(SELECTED_DOCK_FRAME, ChatFrame3, "and goes back to your tab")
    assertEq(BT.started, true, "started from the macro")
    assertEq(start:IsShown(), false, "the button goes")
    -- Pressed again and again with that macro: nothing happens to your chat tabs
    local opened = 0
    local realShow = ChatFrame2.__scripts.OnShow
    ChatFrame2.__scripts.OnShow = function(...) opened = opened + 1 if realShow then return realShow(...) end end
    ClickButton(start, "LeftButton", true)
    ClickButton(start)
    ChatFrame2.__scripts.OnShow = realShow
    assertEq(opened, 0, "once started, the click doesn't open the Combat Log again")
    assertEq(SELECTED_DOCK_FRAME, ChatFrame3, "you stay on your tab")
    assertEq(STATE.filteredEvents, true, "and the lines stay on")
end
STATE.useKeyDown = false
ClickTab(ChatFrame1Tab)
assertClean("after starting from a macro")

---------------------------------------------------------------------------
step("your hits")
SetIcons(false)
log(swing(27))
assertEq(last("outgoing"), "27", "a swing shows its number")
Advance(1)
log(hit("Claw", 16827, 50, "Physical", "(1 Blocked)"))
assertEq(last("outgoing"), "Claw 50 |cffb0b0b0(1 blocked)|r", "a spell shows its name, number and what was blocked")
assertEq(#lines("incoming"), 0, "nothing in the incoming area")
SetNames(false)
Advance(1)
log(hit("Claw", 16827, 50))
assertEq(last("outgoing"), "50", "spell names off")
SetNames(true); SetIcons(true)
Advance(1)
log(hit("Claw", 16827, 51))
assertEq(last("outgoing"), "|T132140:0|t Claw 51", "spell icon, found by the spell's ID")
BT.db.iconZoom = true
Advance(1)
log(hit("Claw", 16827, 52))
assertEq(last("outgoing"), "|T132140:0:0:0:0:64:64:5:59:5:59|t Claw 52", "Icon zoom: the icon's edge cropped")
BT.db.iconZoom = false
SetIcons(false)
Advance(1)
log(hit("Fireball", 133, 1234, "Fire"))
assertEq(last("outgoing"), "Fireball 1,234", "thousands")
assertEq(BT.areas.outgoing.active[#BT.areas.outgoing.active].text.__color[2], 0.5, "tinted by its school (fire)")
-- A damage shield's readable line ("Your Thorns damages <mob> 11 Nature.") obeys "Damage shields"
local thornsLine = ME .. "Your|h |Hspell:467:0:DAMAGE_SHIELD|h|cffffffffThorns|r|h |Haction:DAMAGE_SHIELD|hdamages|h "
    .. MOB .. " |cffffffff11|r |cffffffffNature|r. "
Advance(1)
log(thornsLine)
assertEq(last("outgoing"), "Thorns 11", "a damage shield's line")
clear()
BT.db.outShields = false
Advance(1)
log(thornsLine)
assertEq(#lines("outgoing"), 0, "\"Damage shields\" off: its line is hidden too")
BT.db.outShields = true
clear()

step("rapid hits add up")
log(hit("Swipe", 779, 40))
log(hit("Swipe", 779, 45))
log(hit("Swipe", 779, 50))
assertEq(#lines("outgoing"), 1, "one line for three hits")
assertEq(last("outgoing"), "Swipe 135 |cffb0b0b0(x3)|r", "total and count")
Advance(1.5)
log(hit("Swipe", 779, 40))
assertEq(#lines("outgoing"), 2, "a later hit is its own line")
clear()
-- A steady stream doesn't pile onto one line forever: after a second, a new line
for _ = 1, 4 do
    log(hit("Swipe", 779, 10))
    Advance(0.4)
end
assertEq(#lines("outgoing"), 2, "a new line after a second of adding up")
BT.db.merge = false
clear()
log(hit("Swipe", 779, 40))
log(hit("Swipe", 779, 45))
assertEq(#lines("outgoing"), 2, "adding up turned off")
BT.db.merge = true
clear()

step("ticks and area hits add up for longer")
local function tick(spell, id, amount, school)   -- the same line, from a damage-over-time spell
    return (hit(spell, id, amount, school):gsub("SPELL_DAMAGE", "SPELL_PERIODIC_DAMAGE"))
end
assertEq(BT.DEFAULTS.tickMerge, 0, "off to start with: ticks add up as quickly as other hits")
BT.db.outTicks = false
log(tick("Rake", 1822, 12))
log(hit("Rake", 1822, 30))
assertEq(table.concat(lines("outgoing"), " / "), "Rake 30", "DoTs off: a tick from the log is hidden, the spell's own hit isn't")
BT.db.outTicks = true
clear()
log(tick("Rake", 1822, 12))
Advance(0.9)
log(tick("Rake", 1822, 12))
assertEq(#lines("outgoing"), 2, "ticks 0.9 seconds apart are two lines")
clear()
BT.db.tickMerge = 1.5
log(tick("Rake", 1822, 12))
Advance(0.9)
log(tick("Rake", 1822, 13))
assertEq(lines("outgoing")[1], "Rake 25 |cffb0b0b0(x2)|r", "with the window, they add up")
assertEq(#lines("outgoing"), 1, "on one line")
log(hit("Rake", 1822, 30))
assertEq(#lines("outgoing"), 2, "the spell's own hit isn't a tick")
Advance(0.8)
log(tick("Rake", 1822, 12))
assertEq(lines("outgoing")[1], "Rake 37 |cffb0b0b0(x3)|r", "a third tick, still adding up")
Advance(1.0)
log(tick("Rake", 1822, 12))
assertEq(lines("outgoing")[1], "Rake 37 |cffb0b0b0(x3)|r", "a line most of the way across takes no more")
BT.db.tickMerge = 0
clear()

step("auto attacks can be hidden")
assertEq(BT.DEFAULTS.outSwings, true, "shown to start with")
BT.db.outSwings = false
log(swing(27))
assertEq(#lines("outgoing"), 0, "a swing is hidden")
log(hit("Claw", 16827, 50))
assertEq(last("outgoing"), "Claw 50", "a spell still shows")
BT.db.outSwings = true
log(swing(27))
assertEq(last("outgoing"), "27", "shown again")
clear()

step("size by hit")
assertEq(BT.DEFAULTS.sizeByHit, false, "off to start with")
BT.db.sizeByHit = true
BT.areas.outgoing.usualHit = nil
log(hit("Claw", 16827, 50))
assertEq(BT.areas.outgoing.active[1].text.__font[2], 20, "the first hit is the usual size")
Advance(1)
log(hit("Wrath", 5176, 500, "Nature"))
local big = BT.areas.outgoing.active[2].text.__font[2]
assert(big > 20 and big <= 30, "a much bigger hit shows bigger, at most half again: " .. big)
Advance(1)
log(hit("Claw", 16827, 5))
local small = BT.areas.outgoing.active[3].text.__font[2]
assert(small < 20 and small >= 15, "a small one shows smaller, at least three quarters: " .. small)
BT.db.sizeByHit = false
Advance(1)
log(hit("Wrath", 5176, 5000, "Nature"))
assertEq(BT.areas.outgoing.active[4].text.__font[2], 20, "turned off: every hit the same size")
clear()

step("sounds on crits and killing blows")
assertEq(BT.DEFAULTS.soundCrit or BT.DEFAULTS.soundKill, false, "off to start with")
STATE.sounds = {}
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
BT:ShowCombat({ kind = "kill", fromMe = true })
assertEq(#STATE.sounds, 0, "no sounds while they're off")
clear()
BT.db.soundCrit, BT.db.soundKill = true, true
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
assertEq(STATE.sounds[1], 208810, "the crit sound on a crit")
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
assertEq(#STATE.sounds, 1, "not twice at once")
log(hit("Claw", 16827, 40))
assertEq(#STATE.sounds, 1, "not on a normal hit")
BT:ShowCombat({ kind = "kill", fromMe = true })
assertEq(STATE.sounds[2], 50111, "the kill sound on a killing blow")
-- Picking one in the options plays it
assertEq(#BT.SOUNDS >= 15, true, "plenty to pick from")
BT:SetAlertSound("crit", "UI_EPICLOOT_TOAST")
assertEq(BT.db.critSound, "UI_EPICLOOT_TOAST", "picked")
assertEq(STATE.sounds[3], 31578, "and heard straight away")
-- One this game doesn't have: said so, and the fallback plays in a fight
STATE.missingSounds = { [31578] = true }
local printed = #LOG
BT:SetAlertSound("crit", "UI_EPICLOOT_TOAST")
assert(LOG[#LOG] and #LOG > printed and LOG[#LOG]:find("Epic loot isn't in this game's sounds", 1, true),
    "a sound the game lacks is named in chat")
Advance(1)
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
assertEq(STATE.sounds[#STATE.sounds], 3175, "a crit then plays the ping instead")
STATE.missingSounds = nil
BT.db.critSound = BT.DEFAULTS.critSound
-- Every sound plays at "Sound volume", not the game's own volume for it (GitHub #51: Whoosh is 1% in
-- the game's own sound table on Forever, so it played but nobody heard it)
assertEq(BT.db.soundVolume, 100, "full volume to start with")
assertEq(STATE.soundVolumes[#STATE.sounds], 1, "the volume goes to the game with the sound")
BT:SetAlertSound("crit", "UI_LOSS_OF_CONTROL_START")
assertEq(STATE.sounds[#STATE.sounds], 34468, "Whoosh plays")
assertEq(STATE.soundVolumes[#STATE.sounds], 1, "at full volume")
BT.db.soundVolume = 40
BT.db.debug = true
BT.recorded = {}
Advance(1)
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
assertEq(STATE.soundVolumes[#STATE.sounds], 0.4, "at the volume picked")
do
local soundLine = false
for _, l in ipairs(BT.recorded) do
    if l:find("SOUND UI_LOSS_OF_CONTROL_START (34468) at 40%: the game plays it at 0.50", 1, true) then soundLine = true end
end
assert(soundLine, "/btf debug writes down how loud the game says it played")
end
BT.db.debug, BT.recorded = false, {}
BT.db.soundVolume = BT.DEFAULTS.soundVolume
BT.db.critSound = BT.DEFAULTS.critSound
-- Turned off (/btf off): no sounds, and the fight around you isn't worked out at all
do
Advance(1)
BT.db.enabled = false
local heard = #STATE.sounds
local savedWho, savedUnits = STATE.who.target, STATE.unit.offMob
STATE.unit.offMob = { enemy = true, guid = "Creature-0-1-2-3-4-000321", target = "me" }
STATE.who.target = "offMob"
BT.seq = nil
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 99, 1)
assertEq(BT.seq == nil or #BT.seq == 0, true, "nothing is queued to work out while BattleText is turned off")
BT:FlushHits(true)
BT:ShowCombat({ kind = "kill", fromMe = true })
assertEq(#STATE.sounds, heard, "and no sounds")
STATE.xp = STATE.xp + 30
fire("PLAYER_XP_UPDATE", "player")
assertEq(BT.lastXP, STATE.xp, "your experience is still followed, so turning it on later doesn't show it all at once")
BT.db.enabled = true
STATE.xp = STATE.xp - 30
BT.lastXP = STATE.xp
STATE.who.target, STATE.unit.offMob = savedWho, savedUnits
end
BT.db.soundCrit, BT.db.soundKill = false, false
clear()

step("low health and low mana warnings")
do
local function says() return table.concat(lines("notify"), " / ") end
local edges = LowHealthFrame
assertEq(BT.DEFAULTS.warnHealth or BT.DEFAULTS.warnMana, false, "off to start with")
assertEq(BT.healthLow, false, "where your health is, noted at login")
STATE.sounds = {}
-- Off: nothing
edges:Show()
fire("UNIT_HEALTH", "player")
assertEq(says(), "", "no warning while it's off")
assertEq(#STATE.sounds, 0, "and no sound")
edges:Hide()
-- Your health is hidden from addons: the game's red screen edges say it's low
BT.db.warnHealth = true
edges:Show()
assertEq(says(), "Low health!", "the red edges coming up warn")
assertEq(STATE.sounds[1], 8959, "with its sound (the raid warning)")
fire("UNIT_HEALTH", "player")
fire("UNIT_HEALTH", "player")
assertEq(#lines("notify"), 1, "once, while they stay up")
assertEq(#STATE.sounds, 1, "one sound")
-- Healed back up, then low again: it warns again (but not twice in a few seconds)
edges:Hide()
fire("UNIT_HEALTH", "player")
edges:Show()
assertEq(#lines("notify"), 1, "not again straight away")
edges:Hide()
Advance(6)
edges:Show()
assertEq(last("notify"), "Low health!", "again after healing back up")
assertEq(#STATE.sounds, 2, "with its sound")
edges:Hide()
clear()
-- In a fight the edges also flash while the map is open: that says nothing about your health
STATE.fullscreenPanel = UIParent
edges:Show()
assertEq(says(), "", "the map open in a fight isn't low health")
edges:Hide()
STATE.fullscreenPanel = nil
-- A game that lets addons read your health: worked out here, at the same 35%
STATE.healthReadable = true
STATE.health = 360
fire("UNIT_HEALTH", "player")
assertEq(says(), "", "36% isn't low")
STATE.health = 350
fire("UNIT_HEALTH", "player")
assertEq(says(), "Low health!", "35% is, read as it is")
STATE.health = 900
fire("UNIT_HEALTH", "player")
Advance(6)
-- Dead isn't low
STATE.health, STATE.dead = 0, true
fire("UNIT_HEALTH", "player")
assertEq(says(), "", "no warning as you die")
STATE.dead = false
STATE.health, STATE.healthReadable = 1000, nil
fire("UNIT_HEALTH", "player")
clear()
-- Low mana: read as it is, at the line you pick
BT.db.warnMana = true
assertEq(BT.db.lowManaAt, 35, "35% to start with")
local heard = #STATE.sounds
STATE.mana = 360
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(says(), "", "36% mana isn't low")
STATE.mana = 340
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(says(), "Low mana!", "34% is")
assertEq(STATE.sounds[heard + 1], 8960, "with its own sound (the ready check)")
-- Mana coming back a little and going again (drinking, a tick of regen) doesn't warn again
Advance(6)
heard = #STATE.sounds
STATE.mana = 420
fire("UNIT_POWER_UPDATE", "player", "MANA")
STATE.mana = 330
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(#STATE.sounds, heard, "not again until 10% over the line")
STATE.mana = 450
fire("UNIT_POWER_UPDATE", "player", "MANA")
STATE.mana = 300
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(last("notify"), "Low mana!", "again once it's been back up")
assertEq(#STATE.sounds, heard + 1, "a second time")
-- Hidden mana, or none (a warrior): nothing
STATE.mana = 1000
fire("UNIT_POWER_UPDATE", "player", "MANA")
Advance(6)
STATE.mana, STATE.manaHidden = 100, true
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(#STATE.sounds, heard + 1, "nothing while the game hides your mana")
-- ...but a steady "Low mana" above the notifications, shown by the game's own percent: the addon
-- hands it a curve and gives the hidden answer straight to SetAlpha (issue #26: Forever hides it)
local sign = BT.manaSign
assert(sign and sign:IsShown(), "a sign while your mana is hidden")
assertEq(sign.text:GetText(), "Low mana", "that says so")
assert(issecretvalue(sign.__alpha), "its see-through-ness is the game's hidden answer, never read")
assertEq(sign.__alpha.v, 1, "seen at 10% (line 35%)")
assertEq(BT.manaLow, false, "the addon still can't tell")
STATE.mana = 360
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(sign.__alpha.v, 0, "see-through at 36%")
STATE.mana = 350
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(sign.__alpha.v, 1, "the line itself is low, as when it's read")
BT.db.lowManaAt = 30
BT:ApplyAreas()   -- (what the slider does)
assertEq(sign.__alpha.v, 0, "a lower line moves it")
BT.db.lowManaAt = 35
BT:ApplyAreas()
assertEq(sign.__alpha.v, 1, "and back")
assertEq(#STATE.sounds, heard + 1, "no sound: the addon can't tell when to play one")
BT.db.warnMana = false
BT:ApplyAreas()
assert(not sign:IsShown(), "gone with the warning off")
BT.db.warnMana = true
BT:ApplyAreas()
assert(sign:IsShown(), "back with it on")
STATE.dead = true
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(not sign:IsShown(), "not while dead")
STATE.dead = false
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(sign:IsShown(), "back once alive")
STATE.mana, STATE.manaHidden = 1000, nil
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(not sign:IsShown(), "mana the addon can read: the usual warning instead")
STATE.manaHidden = true
local GAME = getmetatable(_G).__index
local keepPercent = GAME.UnitPowerPercent
GAME.UnitPowerPercent = nil
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(not sign:IsShown(), "a game without the percent: nothing")
GAME.UnitPowerPercent = keepPercent
STATE.manaHidden = nil
STATE.mana, STATE.manaMax = 0, 0
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(#STATE.sounds, heard + 1, "nothing with no mana at all")
STATE.mana, STATE.manaMax = 1000, 1000
fire("UNIT_POWER_UPDATE", "player", "MANA")
clear()
-- Logging in while low: noted, not warned
BT.healthLow, BT.manaLow = nil, nil
edges:Show()
STATE.mana = 100
fire("PLAYER_ENTERING_WORLD")
assertEq(says(), "", "no warning for where you already are when you log in")
assertEq(BT.healthLow and BT.manaLow, true, "but it's noted")
edges:Hide()
STATE.mana = 1000
fire("UNIT_POWER_UPDATE", "player", "MANA")
fire("UNIT_HEALTH", "player")
-- Turned off (/btf off): nothing
Advance(6)
BT.db.enabled = false
edges:Show()
STATE.mana = 100
fire("UNIT_POWER_UPDATE", "player", "MANA")
assertEq(says(), "", "nothing while BattleText is turned off")
BT.db.enabled = true
edges:Hide()
STATE.mana = 1000
fire("UNIT_POWER_UPDATE", "player", "MANA")
-- "Stealthed": a steady sign above the notifications while in stealth (GitHub #51)
step("stealthed sign")
do
assertEq(BT.db.nStealth, false, "off to start with")
STATE.stealthed = true
fire("UPDATE_STEALTH")
assert(not BT.stealthSign or not BT.stealthSign:IsShown(), "nothing while it's off")
BT.db.nStealth = true
BT:ApplyAreas()   -- (what the switch does, through ApplySettings)
local hush = BT.stealthSign
assert(hush and hush:IsShown(), "shown in stealth once it's on")
assertEq(hush.text:GetText(), "Stealthed", "says so")
assertEq(hush.__alpha == nil or hush.__alpha == 1, true, "fully seen")
assertEq(says(), "", "a sign, not a line that scrolls by")
STATE.stealthed = false
fire("UPDATE_STEALTH")
assert(not hush:IsShown(), "gone as you come out")
STATE.stealthed = true
fire("UPDATE_STEALTH")
assert(hush:IsShown(), "back as you go in again")
-- Above the "Low mana" sign while that one shows (a prowling druid whose mana the game hides)
-- (the sign sits on its holder, which is placed: 1.53.0)
local holder = BT.stealthHolder
assertEq(hush.__rel == holder and hush.__point == "BOTTOM" and hush.__pos[2], 0, "the sign sits on its holder")
local function upBy() return holder.__rel == BT.areas.notify and holder.__point == "BOTTOM" and holder.__pos[2] or nil end
assertEq(upBy(), 6, "just above the notifications")
STATE.mana, STATE.manaHidden = 100, true
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(BT.manaSign:IsShown(), "low mana sign too")
assertEq(upBy(), 6 + BT.manaSign.fontSize + 4, "stealth sits above it")
STATE.mana, STATE.manaHidden = 1000, nil
fire("UNIT_POWER_UPDATE", "player", "MANA")
assert(not BT.manaSign:IsShown(), "mana back")
assertEq(upBy(), 6, "stealth moves back down")
BT.db.enabled = false
BT:ApplyAreas()
assert(not hush:IsShown(), "nothing while BattleText is turned off")
BT.db.enabled = true
STATE.stealthed = false
fire("UPDATE_STEALTH")
BT.db.nStealth = false
BT:ApplyAreas()
end
-- The Stealthed sign's own look and place (1.53.0, GitHub #51: "smaller, in Avant Garde, colored
-- for my druid, right over my unit frame"; and Crit size changed it while it showed)
step("stealthed sign: its own font, size, color and place")
do
    STATE.stealthed = true
    BT.db.nStealth = true
    BT:ApplyAreas()
    local hush, holder = BT.stealthSign, BT.stealthHolder
    assertEq(hush.fontSize, 30, "its own size, as big as it was (20 at 150%)")
    assertEq(hush.text.__font[1], BT:FontPath(true), "the crits' font to start with")
    -- the bug: Crit size (the slider calls ApplyAreas) resized it while it showed
    BT.db.critScale = 300
    BT:ApplyAreas()
    assertEq(hush.text.__font[2], 30, "Crit size leaves it alone")
    BT.db.fontSize = 30
    BT:ApplyAreas()
    assertEq(hush.text.__font[2], 30, "and so does Text size")
    BT.db.critScale, BT.db.fontSize = 150, 20
    BT.db.stealthSize = 14
    BT:ApplyAreas()
    assertEq(hush.text.__font[2], 14, "its own size")
    BT.db.stealthSize = 500
    BT:ApplyAreas()
    assertEq(hush.text.__font[2], 80, "kept in its range")
    BT.db.stealthSize = 14
    BT.db.stealthFont = "Bangers"
    BT:UpdateStealthSign()
    assertEq(hush.text.__font[1], BT:FontPath(false, "Bangers"), "its own font")
    assert(hush.text.__font[1] ~= BT:FontPath(true), "not the crits'")
    -- color: its own, or the class's
    assertEq(table.concat(hush.text.__color, ","), table.concat(BT.TEXT_COLORS.stealth, ","), "its own color")
    BT:SetColor("stealth", 0.1, 0.2, 0.3)
    assertEq(table.concat(hush.text.__color, ","), "0.1,0.2,0.3", "a picked color shows at once")
    local oldCC, oldRCC = C_ClassColor, RAID_CLASS_COLORS
    C_ClassColor = { GetClassColor = function(class)
        if class == "DRUID" then return { r = 1, g = 0.49, b = 0.04 } end
    end }
    BT.db.stealthClassColor = true
    BT:ApplyAreas()
    assertEq(table.concat(hush.text.__color, ","), "1,0.49,0.04", "a druid's orange")
    C_ClassColor = nil
    RAID_CLASS_COLORS = { DRUID = { r = 0.9, g = 0.5, b = 0.1 } }
    BT:ApplyAreas()
    assertEq(table.concat(hush.text.__color, ","), "0.9,0.5,0.1", "or from the game's class colors table")
    RAID_CLASS_COLORS = nil
    BT:ApplyAreas()
    assertEq(table.concat(hush.text.__color, ","), "0.1,0.2,0.3", "no class color known: its own")
    C_ClassColor, RAID_CLASS_COLORS = oldCC, oldRCC
    BT.db.stealthClassColor = false
    BT:SetColor("stealth")
    -- unlocked: its box shows, with the sign in it even out of stealth, to place and style it
    STATE.stealthed = false
    fire("UPDATE_STEALTH")
    assertEq(hush:IsShown() or holder.box:IsShown(), false, "locked and out of stealth: nothing")
    SlashCmdList.BATTLETEXTFOREVER("unlock")
    assertEq(holder.box:IsShown() and hush:IsShown(), true, "unlocked: its box, with the sign in it")
    -- dragged: its middle is kept from the screen's middle, wherever the notifications are
    holder.GetCenter = function() return 700, 200 end
    holder.box.__scripts.OnDragStart(holder.box)
    assertEq(holder.__moving, true, "the box drags the sign")
    holder.box.__scripts.OnDragStop(holder.box)
    holder.GetCenter = nil
    local ux, uy = UIParent:GetCenter()
    assertEq(BT.db.stealthSpot.x .. "," .. BT.db.stealthSpot.y, (700 - ux) .. "," .. (200 - uy), "where it was dropped")
    assertEq(holder.__rel == UIParent and holder.__point .. " " .. holder.__pos[1] .. "," .. holder.__pos[2],
        "CENTER " .. (700 - ux) .. "," .. (200 - uy), "placed there")
    -- moved, it no longer moves up for the "Low mana" sign
    STATE.mana, STATE.manaHidden = 100, true
    fire("UNIT_POWER_UPDATE", "player", "MANA")
    assertEq(holder.__rel == UIParent and holder.__pos[2], 200 - uy, "the mana sign doesn't push a moved one")
    STATE.mana, STATE.manaHidden = 1000, nil
    fire("UNIT_POWER_UPDATE", "player", "MANA")
    -- a click picks it; the arrow keys nudge it
    holder.box.__scripts.OnMouseDown(holder.box, "LeftButton")
    assertEq(BT.selectedArea == holder.box and holder.box.selected[1]:IsShown(), true, "picked, with a gold edge")
    local keys = BT.nudgeKeys
    keys.__scripts.OnKeyDown(keys, "RIGHT")
    STATE.shift = true
    keys.__scripts.OnKeyDown(keys, "DOWN")
    STATE.shift = nil
    assertEq(BT.db.stealthSpot.x .. "," .. BT.db.stealthSpot.y, (700 - ux + 1) .. "," .. (200 - uy - 10), "nudged")
    assertEq(holder.__pos[1] .. "," .. holder.__pos[2], (700 - ux + 1) .. "," .. (200 - uy - 10), "and moved")
    -- shared settings: its place goes only with positions, and is checked when read
    local t = BT:ReadSettings(BT:ExportSettings())
    assertEq(t.stealthSpot.x .. " " .. t.stealthSize .. " " .. t.stealthFont, (700 - ux + 1) .. " 14 Bangers", "shared")
    local bad = BT:ReadSettings("BTF1:" .. BT.Serialize({ stealthSpot = { x = 9000, y = 3 }, stealthFont = "Nope", stealthSize = 2 }))
    assertEq(bad.stealthSpot.x .. " " .. tostring(bad.stealthFont) .. " " .. bad.stealthSize, "2000 nil 10", "checked when read")
    BT:TakeSettings({ stealthSpot = { x = 1, y = 2 } }, false)
    assertEq(BT.db.stealthSpot.x, 700 - ux + 1, "not taken without positions")
    -- locking lets go and hides the box; in stealth the sign stays where it was put
    SlashCmdList.BATTLETEXTFOREVER("lock")
    assertEq(BT.selectedArea == nil and holder.box:IsShown() or hush:IsShown(), false, "locked: box and sign gone")
    STATE.stealthed = true
    fire("UPDATE_STEALTH")
    assertEq(hush:IsShown() and holder.__rel == UIParent, true, "in stealth: shown where it was put")
    -- Reset positions: back above the notifications
    SlashCmdList.BATTLETEXTFOREVER("reset")
    assertEq(next(BT.db.stealthSpot), nil, "reset")
    assertEq(holder.__rel == BT.areas.notify and holder.__point .. " " .. holder.__pos[2], "BOTTOM 6", "back above the notifications")
    STATE.stealthed = false
    fire("UPDATE_STEALTH")
    BT.db.nStealth, BT.db.stealthFont, BT.db.stealthSize = false, "", 30
    BT:ApplyAreas()
end
-- Picking a sound plays it
heard = #STATE.sounds
BT:SetAlertSound("lowMana", "RAID_WARNING")
assertEq(BT.db.lowManaSound, "RAID_WARNING", "picked")
assertEq(STATE.sounds[heard + 1], 8959, "and heard")
assertEq(BT:Choices("lowManaSound").RAID_WARNING, true, "a sound shared settings text can carry")
BT.db.lowManaSound = BT.DEFAULTS.lowManaSound
BT.db.warnHealth, BT.db.warnMana = false, false
clear()
end

step("fight summary")
assertEq(BT.DEFAULTS.nSummary, true, "on to start with")
fire("PLAYER_REGEN_DISABLED")
log(hit("Claw", 16827, 300))
Advance(1)
log(swing(100))
log(healMe("Healing Touch", 5185, 250))
Advance(19)
fire("PLAYER_REGEN_ENABLED")
assertEq(last("notify"), "400 damage (20 DPS), 250 healed in 20s", "damage, DPS and healing when the fight ends")
clear()
fire("PLAYER_REGEN_DISABLED")
Advance(5)
fire("PLAYER_REGEN_ENABLED")
assertEq(last("notify"), "-Combat", "nothing done: no summary")
clear()
BT.db.nSummary = false
fire("PLAYER_REGEN_DISABLED")
log(hit("Claw", 16827, 300))
fire("PLAYER_REGEN_ENABLED")
assertEq(last("notify"), "-Combat", "turned off")
BT.db.nSummary = true
clear()

step("movement: scroll, pop, fountain, horizontal")
assertEq(BT.DEFAULTS.outStyle, "scroll", "scroll to start with")
for _, style in ipairs({ "pop", "fountain", "horizontal" }) do
    BT.db.outStyle = style
    BT:Emit("outgoing", "a", { 1, 1, 1 })
    BT:Emit("outgoing", "b", { 1, 1, 1 })
    local a, b = BT.areas.outgoing.active[1], BT.areas.outgoing.active[2]
    assertEq(a.style, style, style .. ": the line moves that way")
    assertEq(b.start, a.start, style .. ": no waiting for room")
    Advance(BT:ScrollTime(BT.areas.outgoing) / 2)
    assertEq(a:IsShown() and BT.areas.outgoing.active[1] == a, true, style .. ": still there halfway")
    clear()
end
BT.db.outStyle = "something odd"
BT:Emit("outgoing", "a", { 1, 1, 1 })
assertEq(BT.areas.outgoing.active[1].style, nil, "an unknown style scrolls")
BT.db.outStyle = "scroll"
clear()

step("keep Pop numbers apart")
assertEq(BT.DEFAULTS.popApart, false, "off to start with")
local realRandom = math.random
math.random = function() return 0.5 end   -- every Pop line picks the same spot
local function boxes(area)
    local out = {}
    for _, o in ipairs(BT.areas[area].active) do
        local w = o.boxW
        local left = (o.anchor == "LEFT" and o.px) or (o.anchor == "RIGHT" and o.px - w) or o.px - w / 2
        out[#out + 1] = { left, left + w, o.py + o.size / 2, o.py - o.size / 2, o }
    end
    return out
end
local function overlapping(area)
    local b, n = boxes(area), 0
    for i = 1, #b do
        for j = i + 1, #b do
            local p, q = b[i], b[j]
            if p[1] < q[2] and q[1] < p[2] and p[4] < q[3] and q[4] < p[3] then n = n + 1 end
        end
    end
    return n
end
for _, area in ipairs({ "outgoing", "incoming", "notify", "heal" }) do
    local prefix = BT.AREAS[area].prefix
    BT.db[prefix .. "Style"] = "pop"
    BT.db.popApart = false
    for i = 1, 4 do BT:Emit(area, tostring(1000 + i), { 1, 1, 1 }) end
    assert(overlapping(area) > 0, area .. ": without it, four hits at once land on one another")
    clear()
    BT.db.popApart = true
    for i = 1, 4 do BT:Emit(area, tostring(1000 + i), { 1, 1, 1 }) end
    assertEq(overlapping(area), 0, area .. ": with it, four hits at once all readable")
    local first = BT.areas[area].active[1]
    -- (the random spot: the middle, or halfway into the box from a Left or Right edge)
    local want = first.inward * 0.5 * (BT.AREAS[area].dir == 0 and 120 or 50)
    assertEq(first.px == want and first.py == -BT:AreaHeight(BT.areas[area]) * 0.475, true,
        area .. ": the first keeps its own spot")
    for _, o in ipairs(BT.areas[area].active) do
        local h = BT:AreaHeight(BT.areas[area])
        assert(o.py < 0 and o.py > -h, area .. ": moved, but still in the area")
    end
    -- Gone ones leave room: once they've faded, the next lands on its own spot again
    Advance(BT.areas[area].active[1].duration + 0.1)
    BT:Emit(area, "2000", { 1, 1, 1 })
    assertEq(BT.areas[area].active[1].py, -BT:AreaHeight(BT.areas[area]) * 0.475, area .. ": room again")
    clear()
    BT.db[prefix .. "Style"] = "scroll"
end
-- A crit holding in place counts as taken too (centered Outgoing text: they'd share the middle)
BT.db.outStyle, BT.db.popApart, BT.db.outAlign = "pop", true, "CENTER"
BT:Emit("outgoing", "999", { 1, 1, 1 }, { crit = true })
BT:Emit("outgoing", "123", { 1, 1, 1 })
local crit, pop = BT.areas.outgoing.active[1], BT.areas.outgoing.active[2]
assertEq(crit.sticky and pop.style == "pop", true, "a crit and a Pop line")
local h = BT:AreaHeight(BT.areas.outgoing)
local apartUp = math.abs(pop.py - -h / 2) >= (crit.size + pop.size) / 2
local apartSide = math.abs(pop.px - -14) >= (crit.boxW + pop.boxW) / 2
assert(apartUp or apartSide, "the Pop line keeps off the crit")
BT.db.outAlign = "LEFT"
-- A crowd: more than fit still all show, none lost
clear()
for i = 1, 40 do BT:Emit("outgoing", tostring(i), { 1, 1, 1 }) end
assertEq(#BT.areas.outgoing.active, 40, "a crowd: every line still shows")
assert(BT.freeSpotChecks <= 121, "and finding a spot for one stays a small job (BT-023): " .. BT.freeSpotChecks .. " checks")
math.random = realRandom
BT.db.outStyle, BT.db.popApart = "scroll", false
clear()

step("share settings")
local saved = {}
for k, v in pairs(BT.db) do saved[k] = v end
BT.db.fontSize, BT.db.outline, BT.db.nStyle, BT.db.tickMerge = 27, "SHADOW", "pop", 1.5
BT.db.colors = { melee = { 0.5, 0.25, 1 } }
local text = BT:ExportSettings()
assertEq(text:sub(1, 5), "BTF1:", "marked as BattleText's")
assert(not text:find("shieldAmounts", 1, true), "nothing learned in fights goes in")
assert(not text:find("enabled", 1, true), "nor whether it's turned on")
BT.db.fontSize, BT.db.outline, BT.db.nStyle, BT.db.tickMerge, BT.db.colors = 20, "OUTLINE", "scroll", 0, {}
local count = BT:ImportSettings("  " .. text .. "\n")
assert(count and count > 20, "read back: " .. tostring(count))
assertEq(BT.db.fontSize, 27, "a number")
assertEq(BT.db.outline, "SHADOW", "a word")
assertEq(BT.db.nStyle, "pop", "a style")
assertEq(BT.db.tickMerge, 1.5, "a half")
assertEq(BT.db.colors.melee[2], 0.25, "a color")
assertEq(select(2, BT:ImportSettings("hello")), "that isn't BattleText settings text", "not settings")
assertEq(BT:ImportSettings(text:sub(1, 40)), nil, "cut short")
assertEq(BT:ImportSettings('BTF1:{fontSize="big",nothing=t,colors={melee=t}}'), nil, "wrong kinds are left out")
assertEq(BT.db.fontSize, 27, "and change nothing")
assertEq(BT:ImportSettings('BTF1:{fontSize=os.exit()}'), nil, "code is never run")
-- Out of range or not in its list: kept in range, or left as it was
BT:ImportSettings('BTF1:{fontSize=1000,scrollTime=0,nSize=5,font="Comic Sans",outline="SHADOW",outStyle="spin",'
    .. 'critSound="NOPE",colors={melee={1=2,2=-1,3=0.5}}}')
assertEq(BT.db.fontSize, 40, "a size too big becomes the biggest the slider has")
assertEq(BT.db.scrollTime, 1, "a time of 0 becomes the shortest")
assertEq(BT.db.nSize, 50, "an area size too small, the smallest")
assertEq(BT.db.font, saved.font, "a font that isn't in the list is left as it was")
assertEq(BT.db.outline, "SHADOW", "one that is, taken")
assertEq(BT.db.outStyle, saved.outStyle, "a movement that doesn't exist, left")
assertEq(BT.db.critSound, saved.critSound, "a sound that doesn't exist, left")
assertEq(BT.db.colors.melee[1] .. "," .. BT.db.colors.melee[2], "1,0", "colors kept between 0 and 1")
-- Where the text areas are only changes when asked
BT.db.areas.outgoing.x = 230
BT:ImportSettings('BTF1:{areas={outgoing={x=-500,y=40}}}')
assertEq(BT.db.areas.outgoing.x, 230, "your text areas stay where they are")
BT:ImportSettings('BTF1:{areas={outgoing={x=-500,y=40}}}', true)
assertEq(BT.db.areas.outgoing.x, -500, "unless you ask for their places too")
BT.db.areas.outgoing.x, BT.db.areas.outgoing.y = 305, 20
BT:ImportSettings(text)
assertEq(BT.Deserialize('{a="x\\"y",b={1=2,2=-3.5}}').a, 'x"y', "quotes inside words")
SlashCmdList.BATTLETEXTFOREVER("export")
assertEq(BT.copyWindow.edit:GetText():sub(1, 5), "BTF1:", "/btf export shows it to copy")
SlashCmdList.BATTLETEXTFOREVER("import")
assertEq(BT.copyWindow.edit:GetText(), "", "/btf import: an empty box")
BT.copyWindow.edit:SetText("not settings")
BT.copyWindow.action.__scripts.OnClick(BT.copyWindow.action)
assert(not (BT.confirmWindow and BT.confirmWindow:IsShown()), "text that isn't settings asks nothing")
assert(LOG[#LOG]:find("couldn't import", 1, true), "and says why in chat")
BT.copyWindow.edit:SetText(text)
BT.db.fontSize = 20
BT.copyWindow.action.__scripts.OnClick(BT.copyWindow.action)
assertEq(BT.db.fontSize, 20, "Import asks first")
assertEq(BT.confirmWindow:IsShown(), true, "in a small window")
assert(BT.confirmWindow.text:GetText():find("settings every character shares", 1, true), "saying whose settings change")
BT.confirmWindow.no.__scripts.OnClick(BT.confirmWindow.no)
assertEq(BT.db.fontSize, 20, "Cancel changes nothing")
BT.copyWindow.action.__scripts.OnClick(BT.copyWindow.action)
BT.confirmWindow.yes.__scripts.OnClick(BT.confirmWindow.yes)
assertEq(BT.db.fontSize, 27, "Import reads the box")
assertEq(BT.copyWindow:IsShown(), false, "and closes it")
for k in pairs(BT.db) do BT.db[k] = nil end
for k, v in pairs(saved) do BT.db[k] = v end
BT.db.colors = {}
BT:ApplySettings()
clear()

step("crits are bigger and hold")
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
local crit = BT.areas.outgoing.active[1]
assertEq(crit.sticky, true, "sticky")
assertEq(crit.text.__font[2], 30, "150% of the text size")
log(hit("Claw", 16827, 40))
assertEq(#lines("outgoing"), 2, "a normal hit right after is its own line")
assertEq(crit.text:GetText(), "Claw 100", "and leaves the crit's number alone")
log(hit("Claw", 16827, 110, "Physical", "(Critical)"))
assertEq(BT.areas.outgoing.active[3].slot, 1, "a second crit stacks above the first")
Advance(0.5)
assertEq(crit.__scale, 1, "settled after the pop")
clear()
-- A crit every second: each one takes the lowest free place, so they don't climb
local highest = 0
for i = 1, 12 do
    log(hit("Claw", 16827, 100 + i, "Physical", "(Critical)"))
    for _, o in ipairs(BT.areas.outgoing.active) do highest = math.max(highest, o.slot or 0) end
    Advance(1)
end
assert(highest <= 1, "crits a second apart stay in the bottom two places (got " .. highest .. ")")
-- A burst of area crits: no more held than fit in the area (BT-008)
do
    clear()
    local a = BT.areas.outgoing
    local most = math.floor(BT:AreaHeight(a) / (30 + 4))
    local top = 0
    for i = 1, most + 6 do
        log(hit("Blizzard", 10, 100 + i, "Frost", "(Critical)"))
        for _, o in ipairs(a.active) do top = math.max(top, o.slot or 0) end
    end
    assert(top < most, "crits stay inside the area (top place " .. top .. " of " .. most .. ")")
    Advance(0.1)
    local held = 0
    for _, o in ipairs(a.active) do if o.sticky then held = held + 1 end end
    assertEq(held, most, "the oldest made way for the newest")
    clear()
end
BT.db.sticky = false
clear()
log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
assertEq(BT.areas.outgoing.active[1].sticky, false, "sticky off: crits scroll, still bigger")
assertEq(BT.areas.outgoing.active[1].text.__font[2], 30, "still bigger")
BT.db.sticky = true
clear()

step("heals and small hits")
log(real("heal on a friend"))
assertEq(last("outgoing"), "Rejuvenation +61", "a heal on someone else")
log(real("heal on a friend, overheal, crit"))
assertEq(last("outgoing"), "Flash Heal +1,034 |cffb0b0b0(200 over)|r", "overhealing is noted")
log(real("damage shared out"))
assertEq(#lines("outgoing"), 2, "damage shared to your pet isn't a hit of yours")
BT.db.minDamage = 30
log(swing(12))
assertEq(last("outgoing"), "Flash Heal +1,034 |cffb0b0b0(200 over)|r", "hits below the limit are hidden")
BT.db.minDamage = 0
BT.db.outHeals = false
log(real("heal on a friend"))
assertEq(#lines("outgoing"), 2, "heals turned off")
BT.db.outHeals = true
clear()

step("misses, when the Combat Log's filter includes them")
log(real("swing fails: DODGE"))
assertEq(last("outgoing"), "Dodge", "a dodged swing")
log(real("swing fails: MISS"))
assertEq(last("outgoing"), "Miss", "a plain miss")
log(real("swing fails: BLOCK"))
assertEq(last("outgoing"), "Block", "blocked")
log(real("spell fails: RESIST"))
assertEq(last("outgoing"), "Moonfire Resist", "a resisted spell")
log(real("spell fails: IMMUNE"))
assertEq(last("outgoing"), "Moonfire Immune", "immune")
log(real("tick fails: PARRY"))
assertEq(last("outgoing"), "Rend Parry", "a parried tick")
BT.db.outMisses = false
log(real("swing fails: DODGE"))
assertEq(last("outgoing"), "Rend Parry", "misses turned off")
BT.db.outMisses = true
clear()

---------------------------------------------------------------------------
step("what happens to you, without the combat log")
fire("UNIT_COMBAT", "player", "WOUND", "", 23, 1)
assertEq(last("incoming"), "-23", "a hit on you")
fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 58, 1)
assertEq(BT.areas.incoming.active[2].sticky, true, "a crit on you holds")
fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
assertEq(last("incoming"), "Dodge", "you dodged")
fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", 0, 1)
assertEq(last("incoming"), "Absorb", "a hit fully absorbed")
fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
assertEq(last("incoming"), "Miss", "a hit for nothing")
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("incoming"), 5, "other units are ignored")
fire("UNIT_COMBAT", "player", "WOUND", "", Secret(40), 1)
assertEq(last("incoming"), "<secret fmt>", "a hidden amount is still shown by the game")
clear()
-- A shield that soaked it all (GitHub #55, Shadow Ward): the game's amount is a hidden 0, so the
-- line was blank. The word shows anyway, after the number if one comes with it
do
    local function shown() local a = BT.areas.incoming.active return a[#a] and a[#a].text.__shown end
    local AV = "|cff8cccffAbsorb|r"
    fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", Secret(0), 32)
    assertEq(shown(), AV, "fully absorbed, amount hidden: the word alone")
    fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", Secret(120), 32)
    assertEq(shown(), "-<secret> Shadow " .. AV, "some got through: the number, then the word")
    fire("UNIT_COMBAT", "player", "WOUND", "BLOCK", Secret(0), 1)
    assertEq(shown(), "|cff8cccffBlock|r", "a full block with the amount hidden")
    fire("UNIT_COMBAT", "player", "WOUND", "RESIST", Secret(0), 16)
    assertEq(shown(), "|cff8cccffResist|r", "a full resist with the amount hidden")
    fire("UNIT_COMBAT", "player", "WOUND", "", Secret(0), 1)
    assertEq(shown(), "", "no flag: a hidden 0 still writes nothing")
    BT.db.inMisses = false
    fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", Secret(0), 32)
    assertEq(shown(), "", "\"Attacks you avoid\" off: no word")
    BT.db.inMisses = true
    local wrap = C_StringUtil.WrapString
    C_StringUtil.WrapString = nil
    fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", Secret(0), 32)
    assertEq(shown(), "-<secret> Shadow " .. AV, "without the game's string tools: number and word")
    C_StringUtil.WrapString = wrap
    clear()
end
-- A hit you partly blocked: the game says so, not by how much (a CurseForge request)
do
fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 230, 1)
assertEq(last("incoming"), "-230 |cffb0b0b0(blocked)|r", "partly blocked: marked")
fire("UNIT_COMBAT", "player", "WOUND", "", 233, 1)
assertEq(last("incoming"), "-233", "not blocked: no mark")
local realEmit = BT.Emit
local gotAfter
BT.Emit = function(self, area, text, color, opts) gotAfter = opts and opts.after return realEmit(self, area, text, color, opts) end
fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", Secret(230), 1)
assertEq(gotAfter, " |cffb0b0b0(blocked)|r", "a hidden amount is marked too")
BT.Emit = realEmit
BT.db.inBlocked = false
fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 231, 1)
assertEq(last("incoming"), "-231", "\"Show blocked\" off: just the number")
local blockedLine = MOB .. " |Haction:SWING_DAMAGE|h|cffff1313Melee|r|h |Haction:SWING_DAMAGE|hhit|h " .. ME
    .. "You|h |cffff1313232|r |cffff1313Physical|r. (150 Blocked) "
log(blockedLine)
assertEq(last("incoming"), "-232", "off: a readable line leaves its blocked amount out too")
BT.db.inBlocked = true
log(blockedLine)
assertEq(last("incoming"), "-232 |cffb0b0b0(150 blocked)|r", "on: a readable line has the amount")
Advance(4)
fire("UNIT_COMBAT", "player", "WOUND", "", 241, 1)
assertEq(last("incoming"), "-241", "the log's last line 4 seconds ago: a hit on you shows from UNIT_COMBAT")
-- GitHub #33: a magic hit on you is in its school's color, with the school's name; physical stays red
do
    local function colorIs(c)
        local a = BT.areas.incoming.active
        local got = a[#a].text.__color
        return got[1] == c[1] and got[2] == c[2] and got[3] == c[3]
    end
    local SHADOW, FIRE, FROST = ns.S.MASK_COLORS[32], ns.S.MASK_COLORS[4], ns.S.MASK_COLORS[16]
    assertEq(BT.DEFAULTS.inSchools, true, "schools on to start with")
    fire("UNIT_COMBAT", "player", "WOUND", "", 120, 32)
    assertEq(last("incoming"), "-120 Shadow", "a shadow hit names its school")
    assert(colorIs(SHADOW), "in shadow's color")
    fire("UNIT_COMBAT", "player", "WOUND", "", 121, 1)
    assertEq(last("incoming"), "-121", "a physical hit: just the number")
    assert(colorIs(BT.TEXT_COLORS.inDamage), "in the damage color")
    fire("UNIT_COMBAT", "player", "WOUND", "", 122, 48)
    assertEq(last("incoming"), "-122 Frost", "a mix of schools (Frost and Shadow) goes by its first")
    assert(colorIs(FROST), "in its color")
    fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 123, 4)
    assertEq(last("incoming"), "-123 Fire |cffb0b0b0(blocked)|r", "the school goes before the blocked note")
    local realEmit = BT.Emit
    local gotAfter, gotColor
    BT.Emit = function(self, area, text, color, opts)
        gotAfter, gotColor = opts and opts.after, color
        return realEmit(self, area, text, color, opts)
    end
    fire("UNIT_COMBAT", "player", "WOUND", "", Secret(124), 4)
    assertEq(gotAfter, " Fire", "a hidden amount still has its school (the school isn't hidden)")
    assertEq(gotColor, FIRE, "and its color")
    fire("UNIT_COMBAT", "player", "WOUND", "", Secret(125), Secret(4))
    assertEq(gotAfter, nil, "a hidden school: no word")
    assertEq(gotColor, BT.TEXT_COLORS.inDamage, "and the damage color")
    BT.Emit = realEmit
    BT.db.inSchools = false
    fire("UNIT_COMBAT", "player", "WOUND", "", 126, 32)
    assertEq(last("incoming"), "-126", "\"Damage schools\" off: just the number")
    assert(colorIs(BT.TEXT_COLORS.inDamage), "off: the damage color")
    BT.db.inSchools = true
    -- From a readable log line: its school word, left out when the spell's name says it
    log(hitMe("Shadow Bolt", 686, 84, "Shadow"))
    assertEq(last("incoming"), "-84 Shadow Bolt", "the name says the school: not twice")
    assert(colorIs(SHADOW), "in shadow's color")
    log(hitMe("Curse of Agony", 980, 15, "Shadow"))
    assertEq(last("incoming"), "-15 Shadow Curse of Agony", "a name that doesn't: the school before it")
    log(hitMe("Rend", 772, 9, "Physical"))
    assertEq(last("incoming"), "-9 Rend", "physical: no word")
    assert(colorIs(BT.TEXT_COLORS.inDamage), "in the damage color")
    clear()
    Advance(4)
end
BT.fromLog = nil   -- (the log stops delivering)
end
clear()
-- A mob's special attack arrives in two parts, one of them for nothing: that's no miss
Advance(0.1)
local incomingSoFar = #lines("incoming")
fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
fire("UNIT_COMBAT", "player", "WOUND", "", 33, 1)
assertEq(#lines("incoming"), incomingSoFar + 1, "a hit for nothing beside a blow that landed isn't shown")
assertEq(last("incoming"), "-33", "only the blow")
Advance(0.1)
fire("UNIT_COMBAT", "player", "WOUND", "", 34, 1)
fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
assertEq(last("incoming"), "-34", "whichever part comes first")
Advance(0.1)
fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
Advance(0.1)
fire("UNIT_COMBAT", "player", "WOUND", "", 35, 1)
assertEq(table.concat(lines("incoming"), " "):match("Miss %-35$"), "Miss -35", "in different frames they're two attacks")
Advance(0.1)
fire("UNIT_COMBAT", "player", "WOUND", "ABSORB", 0, 1)
fire("UNIT_COMBAT", "player", "WOUND", "", 36, 1)
assertEq(table.concat(lines("incoming"), " "):match("Absorb %-36$"), "Absorb -36", "a hit that says what stopped it is its own attack")
WithoutTimers(function()
    fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
    assertEq(BT.areas.incoming.active[#BT.areas.incoming.active].text:GetText(), "Miss", "no timers: shown at once")
end)
BT.db.inMisses = false
Advance(0.1)
local shownBefore2 = #lines("incoming")
fire("UNIT_COMBAT", "player", "WOUND", "", 0, 1)
assertEq(#lines("incoming"), shownBefore2, "avoids turned off: not shown")
BT.db.inMisses = true
clear()
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
assertEq(last("incoming"), "+120", "a heal on you")
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(120), 8)
Advance(0.3)
assertEq(last("incoming"), "<secret fmt>", "a heal with a hidden amount")
BT.db.inPower = true
local shownBefore = #lines("incoming")
fire("UNIT_COMBAT", "player", "ENERGIZE", "", Secret(10), 1)
assertEq(#lines("incoming"), shownBefore + 1, "a power gain with a hidden amount is shown")
assertEq(last("incoming"), "<secret fmt>", "by the game itself")
BT.db.inPower = false
clear()
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
fire("UNIT_COMBAT", "player", "ENERGIZE", "", 10, 1)
assertEq(last("incoming"), "+120", "power gains are off by default")
BT.db.inPower = true
fire("UNIT_COMBAT", "player", "ENERGIZE", "", 10, 1)
assertEq(last("incoming"), "+10", "a druid's power gain: no word, the game doesn't say which power (BT-017)")
STATE.class = "WARRIOR"
fire("UNIT_COMBAT", "player", "ENERGIZE", "", 10, 1)
assertEq(last("incoming"), "+10 Rage", "a warrior's says what it is")
-- Shield Specialization (1.35.0, CurseForge): a paladin with the talent gets 4% mana back on a
-- block, once every 3 seconds. The mana comes with no spell; next to a block it's named.
do
    local GAME = getmetatable(_G).__index
    local powerType = GAME.UnitPowerType
    GAME.UnitPowerType = function() return 0, "MANA" end
    STATE.class = "PALADIN"
    STATE.spellNames[20150] = "Shield Specialization"
    STATE.spellIcons[20150] = 134952
    BT.lastBlock, BT.shieldSpecAt = nil, nil
    local function lastMana()
        local l = lines("incoming")
        for i = #l, 1, -1 do
            if l[i]:find("Mana", 1, true) or l[i]:find("<secret", 1, true) then return l[i] end
        end
    end
    Advance(5)
    clear()
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 40, 1)
    assertEq(lastMana(), "+40 Mana", "without the talent, mana is plain mana")
    STATE.knownSpells[20150] = true
    fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 40, 1)
    Advance(0.3)
    assertEq(lastMana(), "+40 Mana Shield Specialization", "mana with a block: Shield Specialization's")
    Advance(4)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 41, 1)
    Advance(0.1)
    fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 20, 1)
    Advance(0.2)
    assertEq(lastMana(), "+41 Mana Shield Specialization", "the block can come just after the mana")
    Advance(1)
    fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 42, 1)
    Advance(0.3)
    assertEq(lastMana(), "+42 Mana", "within 3 seconds of the last one: something else")
    Advance(4)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 43, 1)
    Advance(0.3)
    assertEq(lastMana(), "+43 Mana", "no block: plain mana")
    fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", Secret(44), 1)
    Advance(0.3)
    assertEq(lastMana(), "<secret fmt>", "a hidden amount is named too")
    SetIcons(true)
    Advance(4)
    fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 45, 1)
    Advance(0.3)
    assertEq(lastMana(), "+45 Mana |T134952:0|t Shield Specialization", "with its icon when icons are on")
    SetIcons(false)
    STATE.knownSpells[20150] = nil
    GAME.UnitPowerType = powerType
    BT.lastBlock, BT.shieldSpecAt = nil, nil
    clear()
    STATE.class = "WARRIOR"
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 10, 1)   -- (the line the next part expects)
end
STATE.class = "DRUID"
BT.db.inPower = false
BT.db.inMisses = false
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(last("incoming"), "+10 Rage", "avoids turned off")
BT.db.inMisses = true
clear()

step("your own heals aren't shown twice")
fire("UNIT_COMBAT", "player", "HEAL", "", 380, 8)
log(healMe("Healing Touch", 5185, 380, "(120 Overhealed)"))
Advance(0.3)
assertEq(#lines("incoming"), 1, "one line")
assertEq(last("incoming"), "+380 Healing Touch |cffb0b0b0(120 over)|r", "with the spell's name")
assertEq(#lines("outgoing"), 0, "and not in the outgoing area as well")
clear()
BT.db.inHeals = false
fire("UNIT_COMBAT", "player", "HEAL", "", 380, 8)
log(healMe("Healing Touch", 5185, 380))
Advance(0.3)
assertEq(#lines("incoming"), 0, "incoming heals off")
assertEq(last("outgoing"), "Healing Touch +380", "your own heal still counts as something you did")
BT.db.inHeals = true
clear()
log(real("heal on myself, all overheal"))
assertEq(#lines("incoming"), 0, "a heal that was all overhealing isn't shown")
Advance(1)
-- Someone else's heal landing at the same moment as yours still shows (only your
-- heal's own amount is taken for the log's line)
fire("UNIT_COMBAT", "player", "HEAL", "", 380, 8)
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
log(healMe("Healing Touch", 5185, 380))
Advance(0.3)
local healed = table.concat(lines("incoming"), " / ")
assertEq(healed, "+380 Healing Touch / +120", "yours once, with its name, and the other heal too")
clear()
-- An amount the game hides can't be compared: a heal of yours just then is taken for it
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(380), 8)
log(healMe("Healing Touch", 5185, 380))
Advance(0.3)
assertEq(#lines("incoming"), 1, "a hidden amount isn't shown twice either")
clear()

step("a heal you cast on yourself is named, though UNIT_COMBAT has no name")
-- (a player's report: Holy Light on yourself showed only "+number")
STATE.spellNames[635], STATE.spellIcons[635] = "Holy Light", 135920
STATE.helpful = { [635] = true }
SetIcons(true)
local savedTarget = STATE.who.target
STATE.who.target = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 250, 2)
Advance(0.3)
assertEq(last("incoming"), "+250 |T135920:0|t Holy Light", "with its icon and name")
fire("UNIT_COMBAT", "player", "HEAL", "", 90, 2)
Advance(0.3)
assertEq(last("incoming"), "+90", "only that one heal: the next one is someone else's")
clear()
fire("UNIT_COMBAT", "player", "HEAL", "", 260, 2)   -- (the heal first, then the cast, in one frame)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl2", 635)
Advance(0.3)
assertEq(last("incoming"), "+260 |T135920:0|t Holy Light", "either way round")
clear()
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl3", 635)
Advance(1)
fire("UNIT_COMBAT", "player", "HEAL", "", 70, 2)
Advance(0.3)
assertEq(last("incoming"), "+70", "a heal a second after your cast isn't it")
clear()
STATE.unit.healTestMob = { enemy = true }
STATE.who.target = "healTestMob"   -- an enemy targeted: the heal goes on you
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl4", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 240, 2)
Advance(0.3)
assertEq(last("incoming"), "+240 |T135920:0|t Holy Light", "with an enemy targeted")
clear()
STATE.unit.friendA = STATE.unit.friendA or { enemy = false }
STATE.who.party1 = "friendA"
STATE.who.target = "friendA"   -- a friend targeted: it went to them
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl5", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 2)
Advance(0.3)
assertEq(last("incoming"), "+120", "a heal on you while you heal a friend isn't your spell")
STATE.who.party1 = nil
clear()
STATE.unit.vendor = { enemy = false, npc = true }
STATE.who.target = "vendor"   -- a vendor can't be healed: the game casts it on you
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl6", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 230, 2)
Advance(0.3)
assertEq(last("incoming"), "+230 |T135920:0|t Holy Light", "with a vendor targeted, the heal is on you and named")
STATE.unit.vendor = nil
clear()
STATE.who.target = nil
STATE.helpful = {}
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-x", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 2)
Advance(0.3)
assertEq(last("incoming"), "+120", "a spell that isn't helpful never names a heal")
clear()
STATE.helpful = { [635] = true }
SetIcons(false)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl6", 635)
fire("UNIT_COMBAT", "player", "HEAL", "", 250, 2)
Advance(0.3)
assertEq(last("incoming"), "+250 Holy Light", "the name alone with icons off")
SetIcons(true)
clear()
-- Hidden by a setting, a heal of yours still counts in the fight (BT-010)
do
    BT.fight = { start = GetTime(), damage = 0, heal = 0 }
    BT.db.inHeals = false
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl7", 635)
    fire("UNIT_COMBAT", "player", "HEAL", "", 200, 2)
    Advance(0.3)
    assertEq(#lines("incoming") + #lines("heal"), 0, "\"Heals you get\" off: not shown")
    assertEq(BT.fight.heal, 200, "but counted in the fight")
    BT.db.inHeals = true
    BT.db.spellRules, BT.rulesByName = { { name = "Holy Light", hide = true } }, nil
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hl8", 635)
    fire("UNIT_COMBAT", "player", "HEAL", "", 100, 2)
    Advance(0.3)
    assertEq(#lines("incoming") + #lines("heal"), 0, "a hidden spell: not shown")
    assertEq(BT.fight.heal, 300, "but counted too")
    BT.db.spellRules, BT.rulesByName = {}, nil
    BT.db.inHeals = false
    fire("UNIT_COMBAT", "player", "HEAL", "", 80, 2)
    Advance(0.3)
    assertEq(#lines("incoming") + #lines("heal"), 0, "someone else's heal with \"Heals you get\" off: not shown")
    BT.db.inHeals = true
    BT.fight = nil
    clear()
end
-- A heal over time on yourself: its ticks are heals on you with no name (a player's report:
-- a druid's HoT ticks had no icon)
STATE.spellNames[774], STATE.spellIcons[774] = "Rejuvenation", 136081
BT.iconCache = nil
STATE.helpful[774] = true
STATE.who.target = "healTestMob"   -- (an enemy targeted: it goes on you)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rj", 774)
Advance(3)
fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
Advance(0.3)
assertEq(last("incoming"), "+30 |T136081:0|t Rejuvenation", "a tick of your heal over time on you")
Advance(1.2)
fire("UNIT_COMBAT", "player", "HEAL", "", 90, 8)
Advance(0.3)
assertEq(last("incoming"), "+90", "a heal off its beat is someone else's")
Advance(1.2)   -- (6s after the cast: on its beat)
fire("UNIT_COMBAT", "player", "HEAL", "", 30, 2)
Advance(0.3)
assertEq(last("incoming"), "+30", "a heal of another school isn't it")
Advance(2.7)   -- (9s after the cast)
fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
Advance(0.3)
assertEq(last("incoming"), "+30 |T136081:0|t Rejuvenation", "the next tick on its beat")
local onEnemy = false
for _, list in pairs(BT.dots or {}) do if list.Rejuvenation then onEnemy = true end end
assertEq(onEnemy, false, "and it isn't taken for a tick on the enemy you had targeted")
Advance(30)
fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
Advance(0.3)
assertEq(last("incoming"), "+30", "long after it ran out: not it")
-- A player's debug log (Regrowth then Rejuvenation on themself, at full health): every
-- tick on its beat, but the game doesn't give a heal on you its spell's school. A tick
-- with Physical or no school is still named; another magic school still isn't (above).
clear()
BT.selfHots = nil
STATE.spellNames[8938], STATE.spellIcons[8938] = "Regrowth", 136085
STATE.spellNames[2090], STATE.spellIcons[2090] = "Rejuvenation", 136081
BT.iconCache = nil
STATE.helpful[8938], STATE.helpful[2090] = true, true
do
    local now = 315.05
    local function at(t) Advance(t - now) now = t end
    fire("UNIT_COMBAT", "player", "HEAL", "", 150, 1)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rg-log", 8938)
    at(315.69)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rj-log", 2090)
    local named = {}
    for i, t in ipairs({ 317.99, 318.73, 320.98, 321.71, 324.03, 324.67 }) do
        at(t)
        fire("UNIT_COMBAT", "player", "HEAL", "", 20 + i, i % 2 == 1 and 1 or 0)
        Advance(0.3) now = now + 0.3
        named[#named + 1] = last("incoming")
    end
    assertEq(named[1], "+21 |T136085:0|t Regrowth", "Regrowth's tick with Physical as its school, from the log")
    assertEq(named[2], "+22 |T136081:0|t Rejuvenation", "Rejuvenation's tick with no school")
    assertEq(named[5], "+25 |T136085:0|t Regrowth", "Regrowth's third tick")
    assertEq(named[6], "+26 |T136081:0|t Rejuvenation", "Rejuvenation's third tick")
end
-- Regrowth's own heal as it lands (the same player: its ticks were named, it wasn't).
-- Its buff on you is learned as a buff of yours, yet the cast still names its heal;
-- Rejuvenation (no heal as it lands) still names nothing.
clear()
BT.selfHots = nil
BT.db.learnedBuffs = { Regrowth = true, Rejuvenation = true }
fire("UNIT_COMBAT", "player", "HEAL", "", 185, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rg-buff", 8938)
Advance(0.3)
assertEq(last("incoming"), "+185 |T136085:0|t Regrowth", "Regrowth's heal as it lands, though it leaves a buff")
Advance(1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rj-buff", 2090)
fire("UNIT_COMBAT", "player", "HEAL", "", 99, 1)
Advance(0.3)
assertEq(last("incoming"), "+99", "Rejuvenation lands with no heal of its own: a heal then isn't it")
BT.db.learnedBuffs = nil
BT.selfHots = nil
clear()
STATE.who.party1 = "friendA"
STATE.who.target = "friendA"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rj2", 774)
Advance(3)
fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
Advance(0.3)
assertEq(last("incoming"), "+30", "cast on a friend: its ticks aren't on you")
STATE.who.party1 = nil
clear()
-- Heals the game doesn't name, with their number hidden, can't be held to "Hide heals below"
-- (a player's report: Thrill of Adventure's small heals kept showing): a switch hides them
BT.db.minHeal = 50
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(12), 8)
Advance(0.3)
assertEq(#lines("incoming"), 1, "a hidden number always shows, whatever \"Hide heals below\" says")
BT.db.inOtherHeals = false
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(12), 8)
Advance(0.3)
assertEq(#lines("incoming"), 1, "\"Unnamed heals on you\" off: hidden")
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
assertEq(#lines("incoming"), 1, "readable ones too")
STATE.who.target = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rg3", 8938)   -- (Regrowth: Rejuvenation heals nothing as cast)
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(300), 8)
Advance(0.3)
assertEq(#lines("incoming"), 2, "your own heal still shows: it has a name")
BT.db.inOtherHeals, BT.db.minHeal = true, 0
clear()
-- Thrill of Adventure (the author's druid logs, 1.40.3): after your killing blow, five unnamed heals on
-- you 2s apart, the first ~2s after your last hit. The kill can't be read: the last hit of yours
-- on a mob (NoteFought) and the beat name them. Not in dungeons.
-- (kept short: the group steps later on lean on spells cast earlier, within 45s)
do
local thrillFought = BT.fought
BT.selfHots, BT.thrill, BT.fought = nil, nil, nil
BT:NoteFought("Creature-thrill", GetTime())
Advance(1.06)   -- (the first heal 1.06s after the killing hit, the author's second log)
local thrillDebug = BT.db.debug
BT.db.debug, BT.recorded = true, {}
fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
Advance(0.3)
assert(table.concat(BT.recorded, "\n"):find("player heal: named Thrill of Adventure", 1, true), "a hidden one: named too")
BT.db.debug = thrillDebug
Advance(1.7)
for k = 2, 5 do
    fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
    Advance(0.3)
    assert(last("incoming"):find("Thrill of Adventure", 1, true), "Thrill of Adventure's heal " .. k)
    Advance(k == 2 and 1.75 or 1.7)
end
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
Advance(0.3)
assert(not last("incoming"):find("Thrill", 1, true), "a sixth heal on its beat isn't it")
Advance(3)
BT.thrill, BT.fought = nil, nil
BT:NoteFought("Creature-thrill", GetTime())
Advance(0.5)
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
Advance(0.3)
assert(not last("incoming"):find("Thrill", 1, true), "a heal 0.5s after your last hit isn't it")
Advance(3)
BT.thrill, BT.fought = nil, nil
BT:NoteFought("Creature-thrill", GetTime())
Advance(2)
STATE.instance = "party"
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
Advance(0.3)
assert(not last("incoming"):find("Thrill", 1, true), "not in a dungeon")
STATE.instance = nil
BT.thrill, BT.fought = nil, thrillFought
clear()
end
BT.selfHots, BT.iconCache = nil, nil
STATE.spellIcons[774] = nil
STATE.helpful = nil
STATE.unit.healTestMob = nil
STATE.who.target = savedTarget
clear()

step("the Healing area")
BT.db.healArea = true
log(real("heal on a friend"))
assertEq(last("heal"), "Rejuvenation +61", "a heal you do")
assertEq(#lines("outgoing"), 0, "isn't with your hits")
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
assertEq(last("heal"), "+120", "a heal you get")
assertEq(#lines("incoming"), 0, "isn't with the damage you take")
log(real("heal on a friend, overheal, crit"))
assertEq(last("heal"), "Flash Heal +1,034 |cffb0b0b0(200 over)|r", "overhealing is noted")
BT.db.healOver = false
log(real("heal on a friend, overheal, crit"))
assertEq(last("heal"), "Flash Heal +1,034", "unless it's turned off")
BT.db.healOver = true
local before = #lines("heal")
BT.db.minHeal = 100
log(real("heal on a friend"))
fire("UNIT_COMBAT", "player", "HEAL", "", 50, 8)
Advance(0.3)
assertEq(#lines("heal"), before, "heals below \"Hide heals below\" are hidden, given or got")
BT.db.minHeal = 0
BT.db.inHeals = false
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
assertEq(#lines("heal"), before, "heals you get can be turned off")
BT.db.inHeals = true
local area = BT.areas.heal
assertEq(BT:AreaHeight(area), math.floor(BT.db.height * 0.6), "a shorter area than the damage ones")
assertEq(BT:ScrollTime(area), BT.db.scrollTime, "scrolling at the usual pace")
BT.db.healArea = false
clear()

step("a friend's heal isn't shown twice when the log starts covering heals")
fire("UNIT_COMBAT", "player", "HEAL", "", 300, 2)
log(real("a friend's heal on me"))
Advance(0.3)
assertEq(#lines("incoming"), 1, "one line")
assertEq(last("incoming"), "+300 Flash Heal", "the one with the spell's name")
for _ = 1, 4 do fire("UNIT_COMBAT", "player", "HEAL", "", 50, 2) end   -- (the filter is switched back)
Advance(0.3)
assertEq(BT:LogDelivers("heal"), false, "and UNIT_COMBAT takes over again when the log stops")
clear()

step("damage you do to yourself is shown once")
fire("UNIT_COMBAT", "player", "WOUND", "", 30, 4)
log(real("spell at myself"))
assertEq(#lines("incoming"), 1, "once, as damage taken")
assertEq(#lines("outgoing"), 0, "not as a hit")
clear()

step("what happens to you, when the combat log shows it")
-- The player picked a filter that includes it ("What happened to me?")
fire("UNIT_COMBAT", "player", "WOUND", "", 12, 1)
log(real("swing at me"))
assert(BT:LogDelivers("damage"), "the log covers damage you take")
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
local inc = lines("incoming")
assertEq(inc[#inc], "-84 Fireball", "with the spell's name")
assertEq(#inc, 3, "the second hit is shown once")
log(real("swing at me, crushing"))
assertEq(BT.areas.incoming.active[4].sticky, true, "a crushing blow stands out like a crit")
-- That filter has no misses, so your dodges still come from UNIT_COMBAT
fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1)
log(hitMe("Fireball", 133, 20, "Fire"))
fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
assertEq(last("incoming"), "Dodge", "a dodge between two hits isn't swallowed")
clear()
-- A spell with an icon shows it, on lines about you too
STATE.spellIcons[133], STATE.spellIcons[5185], BT.iconCache = 135812, 136041, nil
SetIcons(true)
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
assertEq(last("incoming"), "-84 |T135812:0|t Fireball", "a spell that hits you, with its icon")
log(healMe("Healing Touch", 5185, 380))
assertEq(last("incoming"), "+380 |T136041:0|t Healing Touch", "a heal you get, with its icon")
SetNames(false)
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
assertEq(last("incoming"), "-84 Fire |T135812:0|t", "names off: the icon alone, and the school (it was in the name)")
SetNames(true); SetIcons(false)
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
assertEq(last("incoming"), "-84 Fireball", "icons off: no icon anywhere")
-- Each section has its own boxes
SetIcons(true)
BT.db.inIcons = false
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
assertEq(last("incoming"), "-84 Fireball", "Incoming's icons off")
log(healMe("Healing Touch", 5185, 380))
assertEq(last("incoming"), "+380 |T136041:0|t Healing Touch", "a heal follows Healing's boxes, not Incoming's")
BT.db.inIcons, BT.db.healNames = true, false
log(healMe("Healing Touch", 5185, 380))
assertEq(last("incoming"), "+380 |T136041:0|t", "Healing's names off")
fire("UNIT_COMBAT", "player", "WOUND", "", 84, 4)
log(hitMe("Fireball", 133, 84, "Fire"))
assertEq(last("incoming"), "-84 |T135812:0|t Fireball", "and Incoming keeps its names")
BT.db.healNames = true
-- The old single boxes become the new ones they were split into
local old = { icons = false, spellNames = true, outNames = false }
BT:MoveOldSettings(old)
assertEq(old.outIcons, false, "icons off carries over to Outgoing")
assertEq(old.inIcons, false, "to Incoming")
assertEq(old.healIcons, false, "to Healing")
assertEq(old.nIcons, false, "and to Notifications")
assertEq(old.inNames, true, "names carry over")
assertEq(old.outNames, false, "but never over a new setting already made")
assertEq(old.icons, nil, "the old setting goes")
assertEq(old.spellNames, nil, "both of them")
STATE.spellIcons[133], STATE.spellIcons[5185], BT.iconCache = nil, nil, nil
clear()
-- A filter that has misses too: then they come from the log, once
log(real("swing at me fails: PARRY"))
assertEq(last("incoming"), "Parry", "an avoided swing, from the log")
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(#lines("incoming"), 1, "and not again from UNIT_COMBAT")
log(real("spell at me fails: RESIST"))
assertEq(last("incoming"), "Resist Fireball", "a resisted spell, with its name")
-- The player switches back to "My actions": no more incoming lines in the log
for _ = 1, 4 do fire("UNIT_COMBAT", "player", "WOUND", "", 10, 1) end
assertEq(BT:LogDelivers("damage"), false, "noticed the log stopped covering it")
assertEq(last("incoming"), "-10", "UNIT_COMBAT takes over again")
for _ = 1, 4 do fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1) end
assertEq(last("incoming"), "Dodge", "for avoids too")
clear()

---------------------------------------------------------------------------
step("old and hidden lines")
log(hit("Claw", 16827, 50), Enum.CombatLogMessageOrder.Oldest)
assertEq(#lines("outgoing"), 0, "replayed history isn't shown")
log(Secret(hit("Claw", 16827, 50)))
assertEq(#lines("outgoing"), 0, "a line whose text the game hides isn't shown")
clear()

---------------------------------------------------------------------------
-- The game hides the text of its combat log lines (each arrives as a token
-- like |Ky7|k). Your hits are then read from UNIT_COMBAT on the unit you hit.
---------------------------------------------------------------------------
step("your hits, when the game hides its combat log lines")
local C = BT.TEXT_COLORS
local function colorOf(line) return line.text.__color[1] .. " " .. line.text.__color[2] .. " " .. line.text.__color[3] end
local function isColor(line, c) return colorOf(line) == c[1] .. " " .. c[2] .. " " .. c[3] end
local function newest() BT:FlushHits(true) local a = BT.areas.outgoing.active return a[#a] end
local function hidden(n) return log("|Ky" .. (n or 7) .. "|k") end
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "friend" }
STATE.unit.friend = { enemy = false, guid = "Player-5555-0FRIEND1" }
STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.mouseover = "mobA", "mobA", "mobB", "friend"
STATE.who.targettarget = "me"
BT.hiddenSeen = nil
assertEq(hidden(), true, "a hidden line arrives")
assertEq(#lines("outgoing"), 0, "it can't be read, so it isn't shown")
assertEq(BT.hiddenSeen, true, "but it's noticed")
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "your hit on your target, with your line")
Advance(1.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 1, "alone, once the lines arrive, a hit needs one of yours too: someone else's hit on your target")
-- (what follows is about how hits are shown, so as before Start BattleText is clicked: alone, every hit is yours)
BT.hiddenSeen, BT.credits, BT.hiddenAt = nil, nil, nil
clear()
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "your hit on your target")
assert(isColor(newest(), C.melee), "a physical hit is white")
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 1, "the same hit under the unit's other name is counted once")
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 2, "a second hit in the same moment is a second hit")
Advance(0.1)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 31, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
assertEq(#lines("outgoing"), 3, "whichever name arrives first is the one that counts")
assertEq(last("outgoing"), "31", "with its amount")
clear()
STATE.unit.mobA.guid = nil   -- a unit whose GUID the game won't give
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 27, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 1, "still once: your target counts as \"target\"")
STATE.unit.mobA.guid = Secret("Creature-0-1-2-3-100-00000A")
Advance(0.1)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 27, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 2, "and with a hidden GUID")
STATE.unit.mobA.guid = "Creature-0-1-2-3-100-00000A"
clear()
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 80, 1)
assertEq(newest().sticky, true, "a crit holds")
assert(isColor(newest(), C.melee), "a crit keeps its usual color while \"Crits in their own color\" is off")
-- "Crits in their own color" (GitHub #56): your crits take the crit color, over the school's
BT.db.critColor = true
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 81, 1)
assert(isColor(newest(), C.crit), "a melee crit takes the crit color")
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 90, 4)
assert(isColor(newest(), C.crit), "a fire crit too, over the school's color")
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", Secret(91), 4)
assert(isColor(newest(), C.crit), "a crit the game hides the number of too")
fire("UNIT_COMBAT", "target", "WOUND", "", 44, 4)
assert(isColor(newest(), BT:SchoolColor("Fire")), "a hit that isn't a crit keeps its color")
BT.db.minCrit = 100
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 82, 1)
assert(isColor(newest(), C.melee), "a crit below \"Smallest crit\" is a normal line, in its usual color")
BT.db.minCrit = 0
BT:ShowCombat({ kind = "damage", fromMe = true, spell = "Moonfire", amount = 112, unit = "Arcane", crit = true })
assert(isColor(newest(), C.crit), "a crit from a readable log line takes it too")
BT:ShowCombat({ kind = "damage", fromMe = true, spell = "Moonfire", amount = 113, unit = "Arcane" })
assert(isColor(newest(), BT:SchoolColor("Arcane")), "and its plain hit keeps the school's color")
BT.db.critColor = false
fire("UNIT_COMBAT", "target", "WOUND", "", 44, 4)
assert(isColor(newest(), BT:SchoolColor("Fire")), "a fire hit is tinted fire")
fire("UNIT_COMBAT", "target", "WOUND", "", 44, 6)
assert(isColor(newest(), C.spell), "a hit of two schools is spell-colored")
fire("UNIT_COMBAT", "target", "WOUND", "", 44, Secret(4))
assert(isColor(newest(), C.melee), "a hidden school isn't looked at")
fire("UNIT_COMBAT", "target", "WOUND", "GLANCING", 12, 1)
assertEq(last("outgoing"), "12 |cffb0b0b0(glancing)|r", "a glancing blow says so")
-- "Show hit notes" off (Outgoing tab, GitHub #82): your hits lose their notes, hits on you keep theirs
BT.db.outNotes = false
fire("UNIT_COMBAT", "target", "WOUND", "GLANCING", 13, 1)
assertEq(last("outgoing"), "13", "Show hit notes off: no (glancing)")
BT:ShowCombat({ kind = "damage", fromMe = true, spell = "Fireball", amount = 120, unit = "Fire", resisted = 40 })
assertEq(last("outgoing"), "Fireball 120", "nor (40 resisted) from a readable line")
fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 30, 1)
assert(tostring(last("incoming")):find("(blocked)", 1, true), "a hit on you keeps its (blocked)")
BT.db.outNotes = true
-- In another language the game's own word is used (GitHub #36: German "Streifschlag")
do local glanceWord, crushWord = TEXT_MODE_A_STRING_RESULT_GLANCING, TEXT_MODE_A_STRING_RESULT_CRUSHING
local function game(key, v) rawset(_G, "TEXT_MODE_A_STRING_RESULT_" .. key, v) end
STATE.locale = "deDE"
game("GLANCING", "(Streifschlag)")
fire("UNIT_COMBAT", "target", "WOUND", "GLANCING", 12, 1)
assertEq(last("outgoing"), "12 |cffb0b0b0(Streifschlag)|r", "German: a glancing blow in the game's word")
assertEq(BT:HitNote("glancing"), "Streifschlag", "the note itself")
game("CRUSHING", "(Schmetternd)")
assertEq(BT:HitNote("crushing"), "Schmetternd", "a crushing blow too")
game("GLANCING", Secret("(Streifschlag)"))
assertEq(BT:HitNote("glancing"), "glancing", "a hidden game word falls back to English")
game("GLANCING", "")
assertEq(BT:HitNote("glancing"), "glancing", "and so does an empty one")
assertEq(BT:HitNote("blocked"), "blocked", "a note the game has no word for stays English")
STATE.locale = "enUS"
game("GLANCING", glanceWord)
game("CRUSHING", crushWord) end
assertEq(BT:HitNote("glancing"), "glancing", "English: the addon's own lowercase word")
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 1)
assertEq(last("outgoing"), "<secret fmt>", "a hidden amount is still shown by the game")
clear()
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "your attack was dodged")
fire("UNIT_COMBAT", "target", "WOUND", "", 0, 1)
assertEq(last("outgoing"), "Miss", "a hit for nothing is a miss")
fire("UNIT_COMBAT", "target", "WOUND", "ABSORB", 0, 1)
assertEq(last("outgoing"), "Absorb", "or says what stopped it")
-- The miss word: a translation in Locales wins, then the game's word, then English (GitHub #47)
do local L, blockWord = ns.L, rawget(_G, "BLOCK")
rawset(_G, "BLOCK", "Blocken")
fire("UNIT_COMBAT", "target", "BLOCK", "", 0, 1)
assertEq(last("outgoing"), "Blocken", "a block in the game's word")
L["Block"] = "방어"
fire("UNIT_COMBAT", "target", "BLOCK", "", 0, 1)
assertEq(last("outgoing"), "방어", "a translated miss word wins over the game's")
fire("UNIT_COMBAT", "target", "WOUND", "BLOCK", 0, 1)
assertEq(last("outgoing"), "방어", "also on a wound for nothing that was blocked")
rawset(L, "Block", nil)
rawset(_G, "BLOCK", Secret("Block"))
assertEq(BT.MissText("BLOCK"), "Block", "a hidden game word falls back to English")
rawset(_G, "BLOCK", "")
assertEq(BT.MissText("BLOCK"), "Block", "and so does an empty one")
rawset(_G, "BLOCK", blockWord)
assertEq(BT.MissText("SOMETHING_NEW"), "Miss", "an unknown way of missing is a miss") end
BT.db.outMisses = false
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
assertEq(#lines("outgoing"), 6, "misses turned off")
BT.db.outMisses = true
BT.db.minDamage = 40
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 6, "hits below \"Hide hits below\" are hidden")
BT.db.minDamage = 0
BT.db.outDamage = false
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 6, "damage turned off")
BT.db.outDamage = true
fire("UNIT_COMBAT", "target", "ENERGIZE", "", 10, 1)
assertEq(#lines("outgoing"), 6, "a mob gaining power is nothing of yours")
clear()
-- Someone else's fight: you target a mob another player tagged and is fighting
local mobA, wasSeen = STATE.unit[STATE.who.target], BT.hiddenSeen
local wasTarget, wasTT = mobA.target, STATE.who.targettarget
mobA.tapDenied, mobA.target, BT.hiddenSeen, STATE.who.targettarget = true, "friend", nil, nil
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
fire("UNIT_COMBAT", "target", "WOUND", "", 24, 32)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
assertEq(#lines("outgoing"), 0, "their hits on your target aren't yours")
BT.hiddenSeen, BT.credits = true, nil
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
assertEq(#lines("outgoing"), 0, "with the combat lines arriving: still not, without a line of yours")
BT.hiddenSeen = nil
mobA.target = "me"
fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
assertEq(last("outgoing"), "31", "unless it turns on you: then it's your fight too")
mobA.tapDenied, mobA.target, BT.hiddenSeen, STATE.who.targettarget = nil, wasTarget, wasSeen, wasTT
fire("UNIT_COMBAT", "target", "WOUND", "", 26, 1)
assertEq(last("outgoing"), "26", "a mob nobody else tagged: your target's hits are yours, as before")
clear()

-- Whose fight it is
local incomingBefore = #lines("incoming")
fire("UNIT_COMBAT", "targettarget", "WOUND", "", 50, 1)
assertEq(#lines("outgoing") + #lines("incoming"), incomingBefore, "you, under another name, aren't your own target")
fire("UNIT_COMBAT", "mouseover", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 0, "a friend being hit isn't your hit")
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 0, "nor is a mob that's fighting someone else")
STATE.unit.mobB.target = "me"
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 50, 1)
assertEq(last("outgoing"), "50", "a mob that's after you is your fight")
STATE.unit.mobB.target, STATE.pet = "pet", true
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 51, 1)
assertEq(last("outgoing"), "51", "so is one that's after your pet")
STATE.unit.mobB.target = "friend"
STATE.unit.pet = { target = "mobB" }
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 52, 1)
assertEq(last("outgoing"), "52", "and the one your pet is on")
STATE.unit.pet, STATE.pet = nil, false
clear()
STATE.who.target = "friend"
-- Your heals land with your cast (names off here, to read the numbers)
local castN = 0
local function healed(...)
    castN = castN + 1
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-h-" .. castN, 5185)
    fire("UNIT_COMBAT", ...)
end
local namesWere, iconsWere = BT.db.healNames, BT.db.healIcons
BT.db.healNames, BT.db.healIcons = false, false
healed("target", "HEAL", "CRITICAL", 120, 2)
assertEq(last("outgoing"), "+120", "a heal on the friend you're targeting")
assert(isColor(newest(), C.heal), "in the heal color")
assertEq(newest().sticky, true, "a crit heal holds")
healed("target", "HEAL", "", Secret(90), 2)
assertEq(last("outgoing"), "<secret fmt>", "with a hidden amount too")
BT.db.outHeals = false
healed("target", "HEAL", "", 120, 2)
assertEq(#lines("outgoing"), 2, "heals turned off")
BT.db.outHeals = true
healed("target", "HEAL", "", 0, 2)
assertEq(#lines("outgoing"), 2, "a heal for nothing isn't shown")
BT.db.healArea = true
healed("target", "HEAL", "", 130, 2)
assertEq(last("heal"), "+130", "with the Healing area on, a heal on a friend goes there")
assertEq(#lines("outgoing"), 2, "and not with your hits")
BT.db.minHeal = 200
healed("target", "HEAL", "", 150, 2)
assertEq(#lines("heal"), 1, "heals below \"Hide heals below\" are hidden")
healed("target", "HEAL", "", Secret(90), 2)
assertEq(last("heal"), "<secret fmt>", "a hidden amount can't be compared, so it shows")
BT.db.healNames, BT.db.healIcons = namesWere, iconsWere
BT.db.minHeal, BT.db.healArea = 0, false
STATE.who.target = "mobA"
Advance(0.1)
fire("UNIT_COMBAT", "mouseover", "HEAL", "", 120, 2)
assertEq(#lines("outgoing"), 2, "a heal on a friend you aren't targeting could be anyone's")
fire("UNIT_COMBAT", "target", "HEAL", "", 300, 2)
assertEq(#lines("outgoing"), 2, "a mob healing itself isn't your heal")
STATE.who.target = "me"
fire("UNIT_COMBAT", "target", "HEAL", "", 120, 2)
assertEq(#lines("outgoing"), 2, "a heal on yourself is shown with what happens to you, not here")
STATE.pet, STATE.who.target = true, "pet"
fire("UNIT_COMBAT", "target", "HEAL", "", 75, 2)
assertEq(#lines("outgoing"), 2, "your pet under another name is left to its own event")
STATE.who.target = "mobA"
BT.petName = nil
fire("UNIT_COMBAT", "pet", "HEAL", "", 75, 2)
assertEq(last("outgoing"), "+75 |cffc9f7ccPet|r", "a heal on your pet (its name unread: \"Pet\")")
fire("UNIT_COMBAT", "pet", "WOUND", "", 30, 1)
assertEq(#lines("outgoing"), 3, "a hit on your pet isn't your hit")
-- Mend Pet, Health Funnel, a bandage: the pet's name after the heal (GitHub #49)
STATE.unit.pet = { name = "Fluffy" }
Advance(0.1)
fire("UNIT_COMBAT", "pet", "HEAL", "", 76, 2)
assertEq(last("outgoing"), "+76 |cffc9f7ccFluffy|r", "a heal on your pet says its name")
STATE.unit.pet.secretName = true
Advance(0.1)
fire("UNIT_COMBAT", "pet", "HEAL", "", 77, 2)
assertEq(last("outgoing"), "+77 |cffc9f7ccFluffy|r", "a hidden pet name: the last one read")
Advance(0.1)
fire("UNIT_COMBAT", "pet", "HEAL", "", Secret(78), 2)
assert(newest().text.__shown:find("|cffc9f7ccFluffy|r$"), "a hidden amount keeps the pet's name after it")
STATE.unit.pet.secretName = nil
BT.db.healWho = false
Advance(0.1)
fire("UNIT_COMBAT", "pet", "HEAL", "", 79, 2)
assertEq(last("outgoing"), "+79", "no name with \"Show who you healed\" off")
BT.db.healWho = true
STATE.unit.pet, BT.petName = nil, nil
STATE.pet = false
clear()

-- The spell: a cast of yours that finishes in the very frame the hit lands
SetIcons(true)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1", 16827)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(last("outgoing"), "|T132140:0|t Claw 100 |cffb0b0b0(x2)|r", "named, with its icon, and rapid hits of it add up")
assert(isColor(newest(), C.spell), "and spell-colored")
clear()
-- A hit of another school in that frame isn't the cast's (your damage shield answering a blow)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1b", 16827)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 3, 8)
assertEq(table.concat(lines("outgoing"), " / "), "|T132140:0|t Claw 50 / 3", "only the hit of the spell's school is named")
Advance(1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1c", 16827)
fire("UNIT_COMBAT", "target", "WOUND", "", 4, 8)
assertEq(last("outgoing"), "4", "and next time the spell's school is remembered")
clear()
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "a hit a moment later is just a hit")
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 2, "hits without a spell don't add up (they may be different things)")
Advance(0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-2", 16827)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-3", 8921)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(last("outgoing"), "50", "two casts in one frame: no telling which it was")
Advance(0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4", Secret(16827))
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(last("outgoing"), "50", "a hidden spell isn't named")
Advance(0.1)
SetNames(false); SetIcons(false)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-5", 16827)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "names and icons turned off")
SetNames(true); SetIcons(true)
Advance(0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-6", 16827)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
assertEq(last("outgoing"), "|T132140:0|t Claw Parry", "a named miss")
SetIcons(false)
clear()

-- A line that can be read is shown from the line, not a second time from the unit
-- (the line's link names the mob: here the target is that mob)
do
local targetGuid = STATE.unit[STATE.who.target].guid
STATE.unit[STATE.who.target].guid = "Creature-0-1-2-3-4-000001"
log(hit("Claw", 16827, 50))
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 1, "a readable line's hit isn't shown twice")
Advance(1)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 1, "even when the unit reports it a second later")
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "after that, the unit's hits show again")
clear()
-- Only that mob's: a hit on another mob at the same moment (its line hidden) still shows
STATE.unit.otherMob = { enemy = true, guid = "Creature-0-1-2-3-4-000777", target = "me" }
STATE.who.nameplate7 = "otherMob"
log(hit("Claw", 16827, 50))
fire("UNIT_COMBAT", "nameplate7", "WOUND", "", 31, 1)
assertEq(last("outgoing"), "31", "a readable line only stands in for the hits on the mob it names")
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 2, "the named mob's hit is still left to the line")
STATE.unit[STATE.who.target].guid = nil
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(#lines("outgoing"), 2, "a unit with no GUID to go by is left to the line too")
STATE.who.nameplate7, STATE.unit.otherMob = nil, nil
STATE.unit[STATE.who.target].guid = targetGuid
end
clear()
log(hitMe("Fireball", 133, 84, "Fire"))
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "a readable line about someone else's hit doesn't stand in for yours")
clear()

-- Dungeons and raids (addon-restricted maps): the game hides "is nameplate5's target me?".
-- The threat table says it instead, so a mob after you is still your fight.
STATE.restrictedMap = true
STATE.unit.packMob = { enemy = true, guid = "Creature-0-1-2-3-4-000555", target = "me" }
STATE.who.nameplate5 = "packMob"
fire("UNIT_COMBAT", "nameplate5", "DODGE", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "on a restricted map, a mob after you (not targeted) is still your fight")
Advance(0.1)
STATE.unit.packMob.target = "friend"
fire("UNIT_COMBAT", "nameplate5", "PARRY", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "and one after someone else isn't")
STATE.restrictedMap, STATE.who.nameplate5, STATE.unit.packMob = nil, nil, nil
clear()

-- In a group, anyone could have hit the mob. A hidden line says you did
-- something just then: each one vouches for one hit.
STATE.group = true
STATE.who.party1 = "friend"
BT.credits, BT.hiddenSeen = nil, true
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 0, "in a group, a hit with no line of yours is someone else's")
Advance(0.1)
hidden(8)
Advance(0.5)
-- (only a swing's line comes ahead of its hit, and you haven't swung: GitHub #140, a shadow
-- priest's spare lines went to the tank's white hits and showed as random melee hits)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 0, "a white hit after your line isn't yours when you haven't swung")
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(last("outgoing"), "27", "your swing's hit after its line is yours (a swing lands with its animation)")
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 1, "one swing, one hit")
Advance(0.1)
BT.credits, BT.swings, BT.swungAt = nil, nil, nil
fire("UNIT_COMBAT", "target", "WOUND", "", 28, 1)
hidden(9)
assertEq(last("outgoing"), "28", "the line may arrive just after its hit, in the same frame")
assertEq(#lines("outgoing"), 2, "shown once")
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 2, "and the line is used up by it")
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 29, 1)
hidden(14) hidden(15)
assertEq(#lines("outgoing"), 3, "a second line in that frame doesn't show the hit again")
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
assertEq(#lines("outgoing"), 4, "it vouches for the next hit instead")
clear()
BT.credits = nil
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
Advance(0.1)
hidden(10)
assertEq(#lines("outgoing"), 0, "a hit left waiting is forgotten by the next frame")
Advance(1.7)   -- (a swing's hit can land 1.5s after its line: SWING_LAND)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 0, "a line from long ago vouches for nothing")
Advance(0.1)
hidden(11) hidden(12)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 2, "two lines, two hits")
assertEq(last("outgoing"), "31", "the first two")
Advance(0.1)
hidden(13)
fire("UNIT_COMBAT", "party1", "HEAL", "", 120, 2)
assertEq(last("outgoing"), "31", "a heal on a party member with no heal of yours going is someone else's")
assertEq(#BT.credits, 1, "and it leaves your line for your own hit")
Advance(0.1)
hidden(14)
STATE.helpful = STATE.helpful or {}
STATE.helpful[5185] = true   -- (the game says Healing Touch is helpful)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9-1", 5185)
fire("UNIT_COMBAT", "party1", "HEAL", "", 120, 2)
assertEq(last("outgoing"), "Healing Touch +120", "your heal on a party member you aren't targeting")
-- The "My actions" lines don't come for every swing (issues #15, #16: white hits in a group
-- went missing). The game's swing timer event says when you swing: each vouches for one
-- physical hit or miss on your target.
clear()
BT.credits, BT.swings = nil, nil
fire("PLAYER_SWING", 2.6, 0)
Advance(0.6)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
assertEq(last("outgoing"), "41", "a swing of yours vouches for the white hit after it")
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(#lines("outgoing"), 1, "one swing, one hit")
Advance(0.1)
fire("PLAYER_SWING", 1.8, 1)
Advance(0.5)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "and for the mob dodging it")
Advance(0.1)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 32)
assertEq(last("outgoing"), "Dodge", "not for a spell's hit (someone's Shadow Bolt)")
Advance(0.1)
STATE.unit.swingMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000C1", target = "me" }
STATE.who.nameplate7 = "swingMob"   -- another mob, after you
fire("UNIT_COMBAT", "nameplate7", "WOUND", "", 99, 1)
fire("UNIT_COMBAT", "nameplate7", "MISS", "", 0, 1)
assertEq(last("outgoing"), "Dodge", "nor for a hit on another mob (you only swing at your target)")
STATE.who.nameplate7, STATE.unit.swingMob = nil, nil
Advance(1.7)   -- (SWING_LAND)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 1)
assertEq(last("outgoing"), "Dodge", "a swing from long ago vouches for nothing")
clear()
-- A cast's miss has no line ("My actions" leaves misses out): the cast in its frame is enough
STATE.spellNames[6572] = "Revenge"
BT.credits, BT.swings = nil, nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rev", 6572)
fire("UNIT_COMBAT", "target", "MISS", "", 0, 1)
assertEq(last("outgoing"), "Revenge Miss", "your cast missing, in a group")
clear()
-- Issue #16 (a protection warrior's party): a party member's wand hits and white hits on your
-- target showed as yours. Your lines that vouched for nothing in their own frame (Sunder Armor,
-- Shield Block, and the line of a swing PLAYER_SWING already vouched for) were left over, and
-- any hit within 1.2s took one. A line now vouches for a hit in its own frame (or just ahead of
-- it); only a white hit may take an earlier one, and not on your target while your swings are
-- vouched for by PLAYER_SWING.
STATE.spellNames[7405] = "Sunder Armor"
BT.credits, BT.swings, BT.swungAt = nil, nil, nil
fire("PLAYER_SWING", 2.6, 0)
hidden(5441)   -- (your swing's line)
Advance(0.6)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
assertEq(last("outgoing"), "41", "your white hit, after your swing and its line")
Advance(0.2)
fire("UNIT_COMBAT", "target", "WOUND", "", 98, 1)
assertEq(last("outgoing"), "41", "a party member's white hit doesn't take your swing's line")
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 97, 64)
assertEq(last("outgoing"), "41", "nor does their wand's hit")
Advance(0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sunder", 7405)
hidden(5432)   -- (Sunder Armor's line: it does no damage)
Advance(0.4)
fire("UNIT_COMBAT", "target", "WOUND", "", 96, 64)
assertEq(last("outgoing"), "41", "Sunder Armor's line doesn't vouch for a wand's hit after it")
Advance(0.2)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
assertEq(last("outgoing"), "41", "nor for someone's white hit being parried")
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 52, 4)
hidden(77)
assertEq(last("outgoing"), "52", "a spell's hit with its line in its frame is still yours")
Advance(0.1)
hidden(78)
Advance(0.11)
fire("UNIT_COMBAT", "target", "WOUND", "", 53, 32)
assertEq(last("outgoing"), "53", "and with its line just ahead of it (a warlock's bolt, real_fight5)")
-- Your pet's lines (with Pet ticked under "Done By") come ahead of its swings too
Advance(0.3)
STATE.pet, STATE.unit.pet = true, { target = STATE.who.target }
hidden(79)
Advance(0.6)
fire("UNIT_COMBAT", "target", "WOUND", "", 19, 1)
-- (no swing of yours matched it, so it shows as your pet's, even 2.6s after a melee swing of yours: GitHub #195)
assertEq(last("outgoing"), "(Pet) 19", "your pet on your target: a white hit may take an earlier line")
STATE.pet, STATE.unit.pet = false, nil
-- Not swinging (no PLAYER_SWING for a while): an earlier line is no swing's, and a white hit after
-- it is someone else's (GitHub #140: a shadow priest saw the tank's white hits as random melee
-- hits of his; #142, a balance druid's share: 76 of them, a Hurricane's or a tick's spare line each)
Advance(6.5)
clear()
hidden(80)
Advance(0.6)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
assertEq(#lines("outgoing"), 0, "with no swing of yours lately, a line ahead of a white hit doesn't vouch for it")
Advance(0.1)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
assertEq(#lines("outgoing"), 0, "nor for someone's white hit being parried")
clear()
BT.hiddenSeen = nil
BT.credits, BT.waitingHits = nil, nil
fire("UNIT_COMBAT", "target", "WOUND", "", 33, 1)
assertEq(last("outgoing"), "33", "in a group before any line has arrived: hits on your target are shown")
STATE.group = false
STATE.who.party1 = nil
fire("GROUP_ROSTER_UPDATE")   -- (the game says so when the group changes; the answer is kept for the frame)
assertEq(BT:InGroup(), false, "not in a group")
STATE.who.party1 = "friend"
fire("GROUP_ROSTER_UPDATE")
assertEq(BT:InGroup(), true, "a party member means a group, whatever the game says")
STATE.who = {}
clear()

-- Alone, once the lines arrive (Start BattleText clicked), the same goes: a player outside your
-- group hitting your target showed as your numbers (a CurseForge comment, 1.18.4)
STATE.group = false
STATE.unit.soloMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000D1", target = "me" }
STATE.who.target = "soloMob"
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.swings = true, nil, nil, nil
Advance(2)
fire("UNIT_COMBAT", "target", "WOUND", "", 99, 4)
fire("UNIT_COMBAT", "target", "WOUND", "", 98, 1)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
assertEq(#lines("outgoing"), 0, "alone, with the lines arriving: someone else's hits on your target aren't yours")
Advance(0.1)
hidden(50)
fire("UNIT_COMBAT", "target", "WOUND", "", 44, 4)
assertEq(last("outgoing"), "44", "a hit with a line of yours is")
Advance(0.1)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 37, 1)
assertEq(last("outgoing"), "37", "and so is a white hit with your swing")
STATE.unit.soloPlayer = { enemy = true, guid = "Player-5555-0ENEMY01", target = "me" }
STATE.who.target = "soloPlayer"
Advance(1.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 97, 32)
assertEq(last("outgoing"), "37", "an enemy player you're fighting: someone else's Shadow Bolt on them isn't yours")
-- Your pet's hits have no line in "My actions": on a unit your pet is on, hits show as before
STATE.who.target = "soloMob"
STATE.pet, STATE.unit.pet = true, { target = "soloMob" }
Advance(1.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 21, 1)
assertEq(last("outgoing"), "(Pet) 21", "your pet on your target: its hits (and so any) still show")
STATE.pet, STATE.unit.pet = false, nil
Advance(1.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 96, 1)
assertEq(last("outgoing"), "(Pet) 21", "pet gone: back to needing a line or a swing")
-- A swing's hit can land 1.5s after the swing and its line (the author's bear, 2026-12-04, checked
-- against the game's combat log file: 4 white hits 1.26 to 1.50s late were dropped in 1.60.0)
Advance(1.3)
fire("PLAYER_SWING", 2.6, 0)
hidden(51)
Advance(1.45)
fire("UNIT_COMBAT", "target", "WOUND", "", 38, 1)
assertEq(last("outgoing"), "38", "alone: a white hit 1.45s after your swing is still yours")
Advance(1.7)
clear()
fire("PLAYER_SWING", 2.6, 0)
hidden(52)
Advance(1.7)
fire("UNIT_COMBAT", "target", "WOUND", "", 95, 1)
assertEq(#lines("outgoing"), 0, "but not 1.7s after")
-- Before any line has arrived (Start not clicked), alone, every hit on your target is yours, as before
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.swings = nil, nil, nil, nil
Advance(1.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 22, 1)
assertEq(last("outgoing"), "22", "no lines yet: alone, your target's hits are yours")
STATE.who, STATE.unit.soloMob, STATE.unit.soloPlayer = {}, nil, nil
clear()

-- GitHub #27 (a shaman's log): Windfury Weapon's extra attacks after a Stormstrike. They come with
-- no PLAYER_SWING and no line in their own frame, and showed nowhere ("no line of yours with it").
STATE.spellNames[17364] = "Stormstrike"
STATE.unit.wfMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000E1", target = "me" }
STATE.who.target = "wfMob"
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.swings, BT.extra = true, nil, nil, nil, nil
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
Advance(1.5)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ss", 17364)
hidden(2020)
fire("UNIT_COMBAT", "target", "WOUND", "", 60, 1)
hidden(2021)
hidden(2022)
Advance(0.22)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 81, 1)
Advance(0.28)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 82, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Dodge / Stormstrike 60 / 81 / 82",
    "alone: Windfury's two hits after your Stormstrike show")
Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", 83, 1)
assertEq(#lines("outgoing"), 4, "but no third")
clear()
-- (after a white hit of yours too; but not long after it)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
Advance(0.9)
fire("UNIT_COMBAT", "target", "WOUND", "", 42, 1)
assertEq(table.concat(lines("outgoing"), " / "), "81 |cffb0b0b0(x2)|r",
    "alone: Windfury's hit after your white hit shows, added up with it (GitHub #79); a hit a second later doesn't")
clear()
-- GitHub #25 (1.29.0, a shaman's log): Stormstrike and a swing in one frame, the swing's hit 0.4s
-- later, then Windfury's two hits 0.36s and 0.94s after it. The second was "no line of yours with it".
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ss2", 17364)
hidden(2030)
fire("UNIT_COMBAT", "target", "WOUND", "", 62, 1)
hidden(2031)
hidden(2032)
Advance(0.4)
fire("UNIT_COMBAT", "target", "WOUND", "", 44, 1)
Advance(0.36)
fire("UNIT_COMBAT", "target", "WOUND", "", 87, 1)
Advance(0.58)
fire("UNIT_COMBAT", "target", "WOUND", "", 88, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Stormstrike 62 / 219 |cffb0b0b0(x3)|r",
    "alone: Windfury's second hit, 0.94s after your swing's, shows (added up with the swing, GitHub #79)")
clear()
-- GitHub #79: Windfury's hits add up with the white hit that gave them, but two white hits of
-- yours never do (each swing is its own line), and with "Add up rapid hits" off each shows alone
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 42, 1)
assertEq(table.concat(lines("outgoing"), " / "), "123 |cffb0b0b0(x3)|r", "#79: a swing and its two Windfury hits on one line")
Advance(0.4)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(table.concat(lines("outgoing"), " / "), "123 |cffb0b0b0(x3)|r / 50", "#79: the next swing is a line of its own")
clear()
fire("PLAYER_SWING", 2.6, 0)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 31, 1)
assertEq(#lines("outgoing"), 2, "#79: two white hits in one moment are still two lines")
clear()
BT.db.merge = false
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
assertEq(table.concat(lines("outgoing"), " / "), "40 / 41", "#79: with Add up rapid hits off, Windfury's hit shows alone")
BT.db.merge = true
clear()
-- (a Windfury crit is still a crit of its own; a plain one after it adds up with the swing)
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 90, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 42, 1)
assertEq(table.concat(lines("outgoing"), " / "), "82 |cffb0b0b0(x2)|r / 90", "#79: a Windfury crit stays its own line")
clear()
-- GitHub #89: "Show Windfury hits separately" on keeps every extra hit on a line of its own (with its own
-- number), while other rapid hits of one spell still add up
assertEq(BT.DEFAULTS.splitExtra, false, "#89: Windfury hits add up by default")
BT.db.splitExtra = true
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 41, 1)
Advance(0.3)
fire("UNIT_COMBAT", "target", "WOUND", "", 42, 1)
assertEq(table.concat(lines("outgoing"), " / "), "40 / 41 / 42", "#89: Show Windfury hits separately: each extra hit shows alone")
BT.db.splitExtra = false
clear()
-- In a group a party member's white hit can follow your blow: an extra attack also takes a spare
-- line of yours from the blow's own frame (Windfury's lines come with it)
STATE.group = true
Advance(2)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ss", 17364)
hidden(2025)
fire("UNIT_COMBAT", "target", "WOUND", "", 61, 1)
hidden(2026)
hidden(2027)
Advance(0.22)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 84, 1)
Advance(0.28)
fire("UNIT_COMBAT", "target", "WOUND", "", 85, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Stormstrike 61 / 84 / 85",
    "in a group: Windfury's hits take the Stormstrike frame's spare lines")
clear()
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
hidden(5441)
Advance(0.5)
fire("UNIT_COMBAT", "target", "WOUND", "", 43, 1)
Advance(0.2)
fire("UNIT_COMBAT", "target", "WOUND", "", 86, 1)
assertEq(table.concat(lines("outgoing"), " / "), "43",
    "in a group: a hit after your white hit with no spare line of yours with it isn't yours")
STATE.group = false
STATE.who, STATE.unit.wfMob, BT.extra = {}, nil, nil
clear()

---------------------------------------------------------------------------
step("ticks, and your damage shield")
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool = nil, nil, nil, nil, nil
    BT.schoolSeen = nil
local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-x", id) end
local function wound(amount, school, flag) fire("UNIT_COMBAT", "target", "WOUND", flag or "", amount, school or 1) end
-- With the hidden lines arriving, a tick is the hit with a line right behind it, on its spell's beat
hidden(20)
cast(1822)   -- Rake: hits, then bleeds every 3 seconds
hidden(21)
wound(35)
assertEq(last("outgoing"), "Rake 35", "the cast's own hit")
Advance(2)
wound(28) hidden(22)
assertEq(last("outgoing"), "28", "off the beat: not a tick")
Advance(1)
hidden(23) wound(27)
assertEq(last("outgoing"), "27", "on the beat, but its line came first: a swing that landed with the next swing's line")
wound(14)
BT:FlushHits()   -- (a look in the middle of the frame works nothing out yet)
hidden(24)
assertEq(last("outgoing"), "Rake 14", "on the beat, with its line behind it: Rake's tick")
assert(isColor(newest(), C.spell), "spell-colored")
Advance(3)
fire("PLAYER_SWING", 2.6, 0)   -- (alone with the lines, the white hit needs your swing too)
wound(14) wound(27) hidden(124)
assertEq(table.concat(lines("outgoing"), " / "):match("Rake 14 / 27$"), "Rake 14 / 27", "one line vouches for one tick")
Advance(3)
wound(14, 8) hidden(25)
assertEq(last("outgoing"), "14", "a nature hit isn't a bleed's tick")
Advance(3)
STATE.who.target = "mobB"
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "me" }
wound(14) hidden(26)
assertEq(last("outgoing"), "14", "another mob isn't bleeding")
STATE.who.target = "mobA"
Advance(3)
cast(1079)   -- Rip: only bleeds, every 2 seconds
hidden(27)
wound(30)
assertEq(last("outgoing"), "30", "a spell that only ticks doesn't name a hit in its cast's frame")
wound(13) hidden(28)
assertEq(last("outgoing"), "Rake 13", "(Rake still ticking, 15 seconds on)")
Advance(2)
wound(9) hidden(29)
assertEq(last("outgoing"), "Rip 9", "Rip's first tick, two seconds on")
Advance(1)
wound(13) hidden(30)
assertEq(last("outgoing"), "Rake 13", "two bleeds: the one whose beat it is")
Advance(30)
wound(13) hidden(31)
assertEq(last("outgoing"), "13", "a bleed is forgotten 45 seconds after its cast (48 on, and on Rake's beat)")
-- A rogue's Death Mark (GitHub #80: shown as a basic attack). Wowhead Forever 1316709: a Physical
-- curse, "Apply Aura: Periodic Damage, Interval: 6 seconds", lasting 6 seconds; the stored damage
-- lands once, 6 seconds after the cast, and nothing in the cast's own frame
Advance(50)
STATE.spellNames[1316709] = "Death Mark"
cast(1316709) hidden(32)
assertEq(last("outgoing"), nil, "Death Mark's cast hits nothing")
Advance(6)
wound(120) hidden(33)
assertEq(last("outgoing"), "Death Mark 120", "its burst 6 seconds on, named (GitHub #80)")
Advance(6)
wound(41) hidden(34)
assertEq(last("outgoing"), "41", "it lands once: a hit 6 seconds later isn't another")
clear()
-- Two bleeds both near their beat: the nearer one
cast(1822) hidden(40) wound(35)
Advance(0.8)
cast(1079) hidden(41)
Advance(2.2)
wound(13) hidden(42)
assertEq(last("outgoing"), "Rake 13", "Rake dead on its beat, Rip a little off: Rake")
Advance(3)
cast(1822) hidden(43) wound(35)
Advance(3.8)
cast(1079) hidden(44)
Advance(2)
wound(9) hidden(45)
assertEq(last("outgoing"), "Rip 9", "Rip dead on its beat, Rake a little off: Rip")
BT.dots = nil
clear()
-- Lacerate (Forever 1328616) stacks: cast again, it keeps ticking on its first beat (the author's
-- bear, 2026-12-04, with the game's combat log file: cast at 639.7 and 641.5, ticks at 642.6,
-- 645.6, 648.6; in 1.60.0 every tick showed with no name)
STATE.spellNames[1328616] = "Lacerate"
cast(1328616) hidden(46) wound(69)
assertEq(last("outgoing"), "Lacerate 69", "Lacerate's own hit")
Advance(1.8)
cast(1328616) hidden(47) wound(70)
Advance(1.2)
wound(14) hidden(48)
assertEq(last("outgoing"), "Lacerate 14", "a tick 3s after the first cast, 1.2s after the second: on its old beat")
Advance(3)
wound(15) hidden(49)
assertEq(last("outgoing"), "Lacerate 15", "and on from there")
Advance(16)
cast(1328616) hidden(50) wound(71)
Advance(1)
wound(16) hidden(51)
assertEq(last("outgoing"), "16", "worn off (nothing for 15s): a new cast starts a new beat")
Advance(2)
wound(17) hidden(52)
assertEq(last("outgoing"), "Lacerate 17", "3s after that cast")
STATE.spellNames[1328616] = nil
BT.dots = nil
clear()
-- A cast that's parried put nothing on the mob
cast(1079)
fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
hidden(32)
assertEq(last("outgoing"), "Rip Parry", "the miss is named")
Advance(2)
wound(9) hidden(33)
assertEq(last("outgoing"), "9", "and there's no tick to name")
clear()
-- Rip's ticks come with no line at all (GitHub, a ptBR druid's /btf debug), while Rake's and
-- Thorns' lines keep arriving: its beat vouches for it, six ticks over its 12 seconds
-- (a new fight: the Rip ticks above came with their lines, which since 1.55.2 switches its beat off
-- for that fight, BT.tickLines)
BT.dots, BT.credits, BT.swings, BT.swungAt, BT.tickLines = nil, nil, nil, nil, nil
hidden(60)
cast(1079) hidden(61)
for k = 1, 5 do
    Advance(2)
    BT.hiddenAt = GetTime()   -- (other lines of yours still arriving)
    wound(20 + k, 1, k == 1 and "CRITICAL" or nil)
    assertEq(last("outgoing"), "Rip " .. (20 + k), "Rip's tick " .. k .. " with no line: named by its beat")
end
-- (GitHub #30, after 1.32.2) Rip's 6th tick lands between your swing and the swing's own hit:
-- the tick on the beat is Rip's, and the swing keeps its credit for its own (glancing) hit
Advance(1.73)
BT.hiddenAt = GetTime()
fire("PLAYER_SWING", 2.6, 0)
Advance(0.27)
wound(26, 1, "CRITICAL")
assertEq(last("outgoing"), "Rip 26", "a tick right on Rip's beat, with a swing of yours pending, is Rip's")
Advance(0.17)
wound(30, 1, "GLANCING")
assertEq(last("outgoing"):match("^30"), "30", "and the swing's own hit after it is the swing's")
BT.swings, BT.swungAt = nil, nil
cast(1079) hidden(62)
Advance(2)
BT.hiddenAt = GetTime()
wound(27, 1, "GLANCING")
assert(not table.concat(lines("outgoing"), " / "):find("Rip 27", 1, true), "a glancing blow on the beat is a swing, not Rip")
Advance(2)
BT.hiddenAt = GetTime()
wound(28)
assertEq(last("outgoing"), "Rip 28", "the next tick is still named")
Advance(10)
BT.hiddenAt = GetTime()
wound(29)
assert(last("outgoing") ~= "Rip 29", "past its 12 seconds: not Rip")
BT.dots = nil
clear()
-- A Rip tick and a Rake tick in the same frame, neither with a line: one is Rip's
BT.dots, BT.swings, BT.swungAt = nil, nil, nil
cast(1822) hidden(63) wound(35)
Advance(1)
cast(1079) hidden(64)
Advance(2)
BT.hiddenAt = GetTime()
wound(15)
wound(9, 1, "CRITICAL")
do
    local both = table.concat(lines("outgoing"), " / ")
    assert(both:find("Rip 15", 1, true), "the first of the two hits on both beats is Rip's (got " .. both .. ")")
    assert(not both:find("Rip 9", 1, true), "and only one: Rip ticks once a beat")
end
BT.dots = nil
clear()
-- The author's druid log (1.40.2): Rake's three ticks came with no line, 3s apart from the cast, while
-- Thorns' lines kept coming. They showed as plain white hits; its beat names them now, no more
-- than three, and not past its 9 seconds
BT.dots, BT.swings, BT.swungAt, BT.tickLines = nil, nil, nil, nil
hidden(70)
cast(1822) wound(30)   -- (the cast's own hit)
for k = 1, 3 do
    Advance(k == 1 and 3.03 or 3)
    BT.hiddenAt = GetTime()   -- (Thorns' lines still arriving)
    wound(10 + k, 1, k == 3 and "CRITICAL" or nil)
    assertEq(last("outgoing"), "Rake " .. (10 + k), "Rake's tick " .. k .. " with no line: named by its beat")
end
Advance(3)
BT.hiddenAt = GetTime()
wound(19)
assert(last("outgoing") ~= "Rake 19", "a fourth hit on the beat, past its 9 seconds: not Rake")
BT.dots = nil
clear()
-- On a game that sends Rake's ticks their lines (the ptBR log), two ticks named by their lines
-- stop its beat alone from naming a hit: a swing on the beat with no line behind stays a swing
BT.dots, BT.swings, BT.swungAt, BT.tickLines = nil, nil, nil, nil
cast(1822) hidden(71) wound(35)
Advance(3)
wound(14) hidden(72)
assertEq(last("outgoing"), "Rake 14", "a tick with its line")
Advance(3)
wound(15) hidden(73)
assertEq(last("outgoing"), "Rake 15", "and another")
cast(1822) hidden(74) wound(35)
Advance(3)
BT.hiddenAt = GetTime()
wound(27)
Advance(1.5)
do
    local out = table.concat(lines("outgoing"), " / ")
    assert(not out:find("Rake 27", 1, true), "then a hit on the beat with no line isn't Rake's (" .. out .. ")")
end
BT.dots, BT.tickLines = nil, nil
clear()
-- Deep Wounds (GitHub #44): a warrior's melee crit makes the mob bleed, cast by the game, not you.
-- Its ticks showed as swings with your weapon's icon; your crit now starts the bleed, named by
-- its beat (no line) or by the line behind it, at most four ticks over its 12 seconds
do
STATE.spellNames[12162], STATE.spellIcons[12162] = "Deep Wounds", 132090
STATE.knownSpells[12834] = true
local function dwFresh() BT.dots, BT.swings, BT.swungAt, BT.tickLines = nil, nil, nil, nil clear() end
dwFresh()
hidden(80)
fire("PLAYER_SWING", 3.6, 0) wound(60, 1, "CRITICAL")
assertEq(last("outgoing"), "60", "your white crit")
for k = 1, 4 do
    Advance(3)
    BT.hiddenAt = GetTime()   -- (other lines of yours still arriving)
    wound(7)
    assertEq(last("outgoing"), "Deep Wounds 7", "Deep Wounds' tick " .. k .. " with no line: named by its beat")
end
SetIcons(true)
dwFresh()
fire("PLAYER_SWING", 3.6, 0) wound(60, 1, "CRITICAL")
Advance(3)
BT.hiddenAt = GetTime()
wound(7)
assert(last("outgoing"):find("132090", 1, true), "with its own icon, not the weapon's (" .. last("outgoing") .. ")")
SetIcons(false)
Advance(3)
BT.hiddenAt = GetTime()
fire("PLAYER_SWING", 3.6, 0) wound(41)
assert(not last("outgoing"):find("Deep Wounds", 1, true), "a swing on its beat for another amount stays a swing")
Advance(3)
BT.hiddenAt = GetTime()
wound(7)
assertEq(last("outgoing"), "Deep Wounds 7", "the next tick is still named")
Advance(6)
BT.hiddenAt = GetTime()
wound(7)
assert(not (last("outgoing") or ""):find("Deep Wounds", 1, true), "past its 12 seconds: not Deep Wounds")
-- A crit starts it over (its ticks counted from the new crit); a cast blow's crit (Mortal Strike) too
dwFresh()
STATE.spellNames[12294] = "Mortal Strike"
cast(12294) hidden(81) wound(90, 1, "CRITICAL")
assertEq(last("outgoing"), "Mortal Strike 90", "your blow crits")
Advance(3)
wound(9) hidden(82)
assertEq(last("outgoing"), "Deep Wounds 9", "a cast blow's crit starts it too")
Advance(1)
fire("PLAYER_SWING", 3.6, 0) hidden(83) wound(55, 1, "CRITICAL")
Advance(2)
BT.hiddenAt = GetTime()
wound(9)
assert(not (last("outgoing") or ""):find("Deep Wounds", 1, true), "on the old crit's beat, after a new crit: not a tick")
Advance(1)
wound(9) hidden(84)
assertEq(last("outgoing"), "Deep Wounds 9", "on the new crit's beat, with its line behind it: Deep Wounds")
-- Not without the talent, not from a plain hit, not from a shot
dwFresh()
STATE.knownSpells[12834] = nil
fire("PLAYER_SWING", 3.6, 0) hidden(85) wound(60, 1, "CRITICAL")
Advance(3)
BT.hiddenAt = GetTime()
wound(7)
assert(not (last("outgoing") or ""):find("Deep Wounds", 1, true), "no Deep Wounds talent: no bleed")
STATE.knownSpells[12834] = true
dwFresh()
fire("PLAYER_SWING", 3.6, 0) hidden(86) wound(60)
Advance(3)
BT.hiddenAt = GetTime()
wound(7)
assert(not (last("outgoing") or ""):find("Deep Wounds", 1, true), "a hit that isn't a crit starts no bleed")
dwFresh()
STATE.spellNames[2764] = "Throw"
cast(2764) hidden(87) wound(60, 1, "CRITICAL")
Advance(3)
BT.hiddenAt = GetTime()
wound(7)
assert(not (last("outgoing") or ""):find("Deep Wounds", 1, true), "a thrown weapon's crit starts no bleed (melee only)")
dwFresh()
STATE.knownSpells[12834] = nil
BT.dots = nil
clear()
end
-- Ignite (GitHub #152, a fire mage's share in a group): a Fire crit of a spell of yours makes the mob burn,
-- cast by the game: a Fire hit with a line just ahead of it 2s and 4s after the crit. Those showed with no
-- name, and a Pyroblast landing on their beat was left unnamed too
do
STATE.spellNames[412545], STATE.spellNames[2136], STATE.spellNames[2120] = "Ignite", "Fire Blast", "Flamestrike"
STATE.knownSpells[11119] = true
for _, inGroup in ipairs({ false, true }) do
    BT.dots, BT.unnamed, BT.flying = nil, nil, nil
    clear()
    STATE.group = inGroup
    if inGroup then BT.hiddenSeen = true end
    Advance(3)
    cast(2136) hidden(1501) wound(80, 4, "CRITICAL")
    assertEq(last("outgoing"), "Fire Blast 80", "your Fire Blast crits")
    for k = 1, 2 do
        Advance(k == 1 and 2.03 or 2.0)
        hidden(1501 + k) wound(12, 4)
        assertEq(last("outgoing"), "Ignite 12", "Ignite's hit " .. k .. (inGroup and ", in a group" or ""))
    end
    Advance(2.0)
    hidden(1504) wound(12, 4)
    assert(not (last("outgoing") or ""):find("Ignite", 1, true), "past its 4 seconds: not Ignite")
end
STATE.group, BT.hiddenSeen = false, nil
-- Not without the talent, not from a plain hit, not from an area spell's crit (its own ticks share the beat)
for _, c in ipairs({ { false, "CRITICAL", 2136 }, { true, "", 2136 }, { true, "CRITICAL", 2120 } }) do
    BT.dots, BT.unnamed, BT.areaOn = nil, nil, nil
    clear()
    STATE.knownSpells[11119] = c[1] or nil
    Advance(10)
    cast(c[3]) hidden(1510) wound(80, 4, c[2] ~= "" and c[2] or nil)
    Advance(2.03)
    hidden(1511) wound(12, 4)
    assert(not (last("outgoing") or ""):find("Ignite", 1, true), "no Ignite: " .. tostring(last("outgoing")))
end
STATE.knownSpells[11119] = nil
BT.dots, BT.unnamed, BT.areaOn = nil, nil, nil
clear()
end
-- Without the lines, a bleed's tick can't be told from a swing; another school's can
BT.hiddenSeen, BT.hiddenAt = nil, nil
cast(1822)
wound(35)
Advance(3)
wound(14)
assertEq(last("outgoing"), "14", "no lines: a physical hit on the beat is left unnamed")
cast(8921)   -- Moonfire: arcane, hits and then ticks every 3 seconds
wound(20, 64)
assertEq(last("outgoing"), "Moonfire 20", "Moonfire lands")
Advance(3)
wound(8, 64)
assertEq(last("outgoing"), "Moonfire 8", "no lines: an arcane hit on Moonfire's beat is its tick")
wound(8, Secret(64))
assertEq(last("outgoing"), "8", "a hidden school isn't guessed at")
clear()
-- No GUID for the mob: your target is still followed
STATE.unit.mobA.guid = nil
cast(8921)
wound(20, 64)
Advance(3)
wound(8, 64)
assertEq(last("outgoing"), "Moonfire 8", "ticks are followed on your target without a GUID")
STATE.unit.mobA.guid = "Creature-0-1-2-3-100-00000A"
clear()

-- Damage shields: what hurts whoever strikes you. An item's is read from its tooltip.
local function blow() fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1) end
local function reset()
    BT.db.shieldAmounts = {}
    BT.shieldCounts, BT.shieldPending = nil, nil
    clear()
end
reset()
STATE.equipped[15] = { name = "Sporid Cape", icon = 133762, lines = { "Soulbound", "Back", "+6 Stamina",
    "Equip: When struck in combat, inflicts 1 Nature damage to the attacker.", "Requires Level 17" } }
STATE.equipped[16] = { name = "Staff of the Grove", icon = 135145,
    lines = { "Equip: Increases damage done by Nature spells and effects by up to 11." } }
fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
assertEq(#BT.itemShields, 1, "one item of yours stings back (the staff's line is no shield)")
assertEq(BT.itemShields[1].name, "Sporid Cape", "the cape")
assertEq(BT.itemShields[1].amount .. " " .. BT.itemShields[1].school, "1 8", "for 1 Nature")
SetIcons(true)
wound(1, 8)
assertEq(last("outgoing"), "|T133762:0|t Sporid Cape 1", "its hit is named after the item, with the item's icon")
SetIcons(false)
wound(1, 4)
assertEq(last("outgoing"), "1", "a hit of another school isn't the cape's")
wound(2, 8)
assertEq(last("outgoing"), "2", "nor one of another size")
clear()
BT.db.outShields = false
wound(1, 8)
assertEq(#lines("outgoing"), 0, "Damage shields unticked: the cape's hit is hidden")
wound(27)
assertEq(last("outgoing"), "27", "your own hits still show")
BT.db.outShields = true
clear()
-- Gear can't be read in a fight: what was read before stands, and it's read again after
COMBAT = true
STATE.equipped[15] = nil
fire("PLAYER_EQUIPMENT_CHANGED", 15, false)
assertEq(#BT.itemShields, 1, "in a fight: not read")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
assertEq(#BT.itemShields, 0, "after it: the cape is off")
STATE.equipped[15] = { name = "Sporid Cape", hidden = true }
fire("PLAYER_REGEN_DISABLED")
assertEq(#BT.itemShields, 0, "a tooltip the game hides tells nothing")
STATE.equipped[15] = nil
STATE.equipped[13] = { name = "Essence of the Pure Flame", icon = 135805,
    lines = { "Equip: When struck in combat inflicts 13 Fire damage to the attacker." } }
STATE.equipped[11] = { name = "Ring of Riddles", lines = { "Equip: When struck in combat inflicts 3 Chaos damage to the attacker." } }
fire("PLAYER_EQUIPMENT_CHANGED", 13, true)
assertEq(#BT.itemShields, 1, "a trinket that burns back (a school the game doesn't have isn't guessed at)")
assertEq(BT.itemShields[1].amount .. " " .. BT.itemShields[1].school, "13 4", "for 13 Fire")
STATE.equipped[13], STATE.equipped[11] = nil, nil
STATE.equipped[2] = { name = "Naglering", icon = 133345, oldShape = true,
    lines = { "Equip: When struck in combat inflicts 3 Arcane damage to the attacker." } }
fire("PLAYER_EQUIPMENT_CHANGED", 2, true)
assertEq(BT.itemShields[1] and BT.itemShields[1].name .. " " .. BT.itemShields[1].school, "Naglering 64",
    "the tooltip's older shape is read too")
STATE.equipped[2] = nil
fire("PLAYER_EQUIPMENT_CHANGED", 2, false)
clear()

-- A buff's is learned: the hit, then the blow it answered (shown a moment later), twice
STATE.buffs = { { name = "Mark of the Wild", spellId = 1126 }, { name = "Thorns", spellId = 782 } }
fire("UNIT_AURA", "player")
assertEq(BT.buffShields.Thorns.id, 782, "Thorns is on you (the rank you're wearing, for its icon)")
wound(3, 8)
assertEq(#lines("outgoing"), 0, "the first answer waits for the blow it answers")
Advance(0.6)
blow()
assertEq(last("outgoing"), "Thorns 3", "and is named when the blow lands (amounts are often hidden: see below)")
assertEq(BT.db.shieldAmounts.Thorns, nil, "one answer isn't enough to learn its amount")
Advance(1)
wound(3, 8)
Advance(0.6)
blow()
assertEq(BT.db.shieldAmounts.Thorns, 3, "two answers of the same size: learned, and kept")
Advance(1)
wound(3, 8)
assertEq(last("outgoing"), "Thorns 3", "from then on it's named")
assert(isColor(newest(), BT:SchoolColor("Nature")), "in its school's color")
wound(3, 8)
assertEq(last("outgoing"), "Thorns 6 |cffb0b0b0(x2)|r", "two mobs hitting you at once add up")
wound(45, 8)
assertEq(last("outgoing"), "45", "a nature hit of another size is something else (a spell of yours landing)")
wound(3, 4)
assertEq(last("outgoing"), "3", "and so is a hit of another school")
clear()
BT.db.outShields = false
wound(3, 8)
assertEq(#lines("outgoing"), 0, "Damage shields unticked: Thorns is hidden")
BT.db.outShields = true
-- What doesn't teach: no blow behind it, a blow you dodged, a frame with a combat log line in it
reset()
wound(3, 8)
Advance(1.5)
blow()
for _ = 1, 2 do
    Advance(1)
    wound(3, 8)
    Advance(0.5)
    fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
end
Advance(1)
hidden(50)
wound(3, 8)
Advance(0.5)
blow()
Advance(1)
hidden(51)
wound(3, 8)
Advance(0.5)
blow()
assertEq(BT.db.shieldAmounts.Thorns, nil, "nothing learned from those")
Advance(1)
wound(3, 8)
Advance(0.5)
blow()
Advance(1)
wound(3, 8)
Advance(0.5)
blow()
assertEq(BT.db.shieldAmounts.Thorns, 3, "two clean answers: learned")
BT.hiddenSeen, BT.hiddenAt = nil, nil
-- A new rank hits for more: the old amount gives way after three answers
for i = 1, 3 do
    assertEq(BT.db.shieldAmounts.Thorns, 3, "not yet (" .. i .. ")")
    Advance(1)
    wound(6, 8)
    Advance(0.5)
    blow()
end
assertEq(BT.db.shieldAmounts.Thorns, 6, "three answers of the new size: learned again")
clear()

-- Two shields at once: Thorns and the cape, answering the same blow
reset()
STATE.equipped[15] = { name = "Sporid Cape", icon = 133762,
    lines = { "Equip: When struck in combat, inflicts 1 Nature damage to the attacker." } }
fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
for _ = 1, 2 do
    wound(11, 8) wound(1, 8)
    Advance(0.5)
    blow()
    Advance(1)
end
assertEq(BT.db.shieldAmounts.Thorns, 11, "the cape's 1 is the cape's, so the 11 is Thorns'")
wound(1, 8) wound(11, 8)
assertEq(table.concat(lines("outgoing"), " / "):match("Sporid Cape 1 / Thorns 11$"), "Sporid Cape 1 / Thorns 11", "each is named")
-- The same on a client that can't read the cape (another language): two amounts, one buff.
-- Thorns' own description says which is its.
reset()
STATE.equipped[15].lines = { "Anlegen: Fügt dem Angreifer 1 Naturschaden zu." }
fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
assertEq(#BT.itemShields, 0, "the cape isn't recognised")
for _ = 1, 3 do
    wound(11, 8) wound(1, 8)
    Advance(0.5)
    blow()
    Advance(1)
end
assertEq(BT.db.shieldAmounts.Thorns, nil, "two amounts and no telling which is Thorns': neither is taken")
STATE.spellDescriptions[782] = "Thorns sprout from the friendly target causing 11 Nature damage to attackers when hit. Lasts 10 min."
wound(11, 8) wound(1, 8)
Advance(0.5)
blow()
assertEq(BT.db.shieldAmounts.Thorns, 11, "the description names 11")
Advance(1)
wound(11, 8) wound(1, 8)
assertEq(table.concat(lines("outgoing"), " / "):match("Thorns 11 / 1$"), "Thorns 11 / 1", "Thorns is named; the other is just a hit")
STATE.spellDescriptions[782] = nil
STATE.equipped[15] = nil
fire("PLAYER_EQUIPMENT_CHANGED", 15, false)
-- Two buffs of one school (a druid's Thorns on a shaman): the descriptions say whose is whose
reset()
STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Lightning Shield", spellId = 324 } }
STATE.spellDescriptions[782] = "causing 11 Nature damage to attackers when hit."
STATE.spellDescriptions[324] = "struck in combat, the attacker takes 13 Nature damage. Lasts 10 min."
fire("UNIT_AURA", "player")
for _ = 1, 2 do
    wound(13, 8) wound(11, 8)
    Advance(0.5)
    blow()
    Advance(1)
end
assertEq(BT.db.shieldAmounts.Thorns .. " " .. BT.db.shieldAmounts["Lightning Shield"], "11 13", "each buff gets its own amount")
-- A description is read for whole numbers: a 1 isn't the "11" in it
reset()
STATE.spellDescriptions[324] = "the attacker takes 23 Nature damage."
for _ = 1, 3 do
    wound(1, 8)
    Advance(0.5)
    blow()
    Advance(1)
end
assertEq(next(BT.db.shieldAmounts), nil, "neither description says 1")
STATE.spellDescriptions[782], STATE.spellDescriptions[324] = nil, nil
reset()
for _ = 1, 3 do
    wound(13, 8)
    Advance(0.5)
    blow()
    Advance(1)
end
assertEq(next(BT.db.shieldAmounts), nil, "two buffs it could be, and no description: not taken")
clear()

-- In a fight the game hides your buffs: the last answer stands
STATE.buffs = { { name = "Thorns", spellId = 782 } }
fire("UNIT_AURA", "player")
BT.db.shieldAmounts = { Thorns = 3 }
STATE.buffsHidden = true
fire("UNIT_AURA", "player")
wound(3, 8)
assertEq(last("outgoing"), "Thorns 3", "buffs hidden: still known")
STATE.buffsHidden = false
STATE.buffs = { Secret({ name = "x" }) }
fire("UNIT_AURA", "player")
assertEq(BT.buffShields.Thorns ~= nil, true, "a hidden buff tells nothing")
STATE.buffs = { { name = Secret("Thorns") } }
fire("PLAYER_REGEN_DISABLED")
assertEq(BT.buffShields.Thorns ~= nil, true, "nor a hidden name")
STATE.buffs = { { name = "Lightning Shield", spellId = 324 } }
fire("PLAYER_REGEN_DISABLED")
assertEq(BT.buffShields["Lightning Shield"] ~= nil and BT.buffShields.Thorns == nil, true,
    "your buffs are looked at as a fight starts")
STATE.buffs = { { name = "Mark of the Wild", spellId = 1126 } }
fire("PLAYER_ENTERING_WORLD")
assertEq(next(BT.buffShields), nil, "it wore off")
Advance(1)
wound(3, 8)
assertEq(last("outgoing"), "3", "no shield on you: just a hit")
STATE.buffs = { { name = "Thorns", spellId = 782 } }
fire("PLAYER_REGEN_ENABLED")
assertEq(BT.buffShields.Thorns ~= nil, true, "and they're looked at again when a fight ends")
fire("PLAYER_ENTERING_WORLD", false, false)
cast(324)   -- Lightning Shield, put up mid-fight
assertEq(BT.buffShields["Lightning Shield"].id, 324, "a shield you cast is known at once")
assertEq(BT.buffShields.Thorns ~= nil, true, "beside the one you had")
BT.db.shieldAmounts = { ["Lightning Shield"] = 13, Thorns = 3 }
Advance(1)
wound(13, 8)
assertEq(last("outgoing"), "Lightning Shield 13", "and named")
wound(Secret(13), 8)
Advance(1.3)
assertEq(last("outgoing"), "<secret fmt>", "a hidden amount can't be matched, and no blow came: just a hit")
-- Amounts are often hidden (players' logs), so they can't be learned: a hit of the shield's
-- school on a mob after you is the shield's when the blow it answered lands on you (a player's
-- report: Retribution Aura showed no icon)
clear()
-- (the game draws a hidden amount itself: the line's name is read from the debug record)
local function lastNamed()
    local list = BT.recorded or {}
    for i = #list, 1, -1 do
        local what = list[i]:match(": (shield of .+)$") or list[i]:match(": (nothing came for it: shown)$")
        if what then return what end
    end
end
BT.db.debug, BT.recorded = true, {}
wound(Secret(13), 8)
assertEq(#lines("outgoing"), 0, "a hidden amount waits for a blow on you")
Advance(0.6)
blow()
assertEq(#lines("outgoing"), 1, "and is shown when one lands")
assertEq(lastNamed(), "shield of Lightning Shield", "as the shield's")
Advance(1)
blow()
Advance(0.2)
BT.recorded = {}
wound(Secret(13), 8)
assertEq(#lines("outgoing"), 2, "a blow just before counts too: shown at once")
assertEq(lastNamed(), "shield of Lightning Shield", "as the shield's")
Advance(1)
BT.recorded = {}
wound(Secret(13), 8)
Advance(1.3)
assertEq(lastNamed(), "nothing came for it: shown", "no blow: shown as it is")
-- Named, it can be hidden (a player's report: Retribution Aura stayed on screen with "Damage
-- shields" off and a Hide rule for it, because it had no name)
BT.recorded = {}
clear()
BT.db.outShields = false
wound(Secret(13), 8)
Advance(0.6)
blow()
Advance(1)
assertEq(#lines("outgoing"), 0, "\"Damage shields\" off: hidden")
BT.db.outShields = true
BT:AddSpellRule("Lightning Shield")
BT:SetSpellRule(BT.db.spellRules[#BT.db.spellRules], "hide", true)
wound(Secret(13), 8)
Advance(0.6)
blow()
Advance(1)
assertEq(#lines("outgoing"), 0, "hidden on the Spells tab: hidden")
BT:RemoveSpellRule(#BT.db.spellRules)
BT.db.debug, BT.recorded = false, nil
Advance(1)
wound(Secret(14), 4)
Advance(0.5)
blow()
Advance(1)
assertEq(last("outgoing"), "<secret fmt>", "not a hit of another school than your shields'")
-- Two damage shields answer one blow (a CurseForge comment: a paladin with Retribution Aura
-- and a druid's Thorns; one blow named only one of them, and the other showed unnamed, even
-- with "Damage shields" off)
do
    clear()
    local wasClass = STATE.class
    STATE.class = "PALADIN"
    BT.db.debug, BT.recorded = true, {}
    STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.db.shieldAmounts = {}
    Advance(2)
    wound(Secret(11), 8) wound(Secret(9), 2)
    Advance(0.6) blow() Advance(1.5)
    local named = {}
    for _, r in ipairs(BT.recorded) do
        local what = r:match(": (shield of .+)$") or r:match(": (nothing came for it: shown)$")
        if what then named[#named + 1] = what end
    end
    table.sort(named)
    assertEq(table.concat(named, " / "), "shield of Retribution Aura / shield of Thorns",
        "one blow: each shield's answer is named")
    -- On anyone but a paladin, a party paladin's Retribution Aura answers for the paladin (GitHub #131,
    -- a shaman's share): its hit isn't yours
    clear()
    STATE.class = "SHAMAN"
    STATE.buffs = { { name = "Lightning Shield", spellId = 325 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 2) wound(Secret(11), 8)
    Advance(0.6) blow() Advance(1.5)
    named = {}
    for _, r in ipairs(BT.recorded) do
        local what = r:match(": (shield of .+)$")
        if what then named[#named + 1] = what end
    end
    assertEq(table.concat(named, " / "), "shield of Lightning Shield", "a party paladin's aura isn't your shield")
    STATE.class = "PALADIN"
    STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    clear()
    BT.db.outShields = false
    Advance(2)
    wound(Secret(11), 8) wound(Secret(9), 2)
    Advance(0.6) blow() Advance(1.5)
    assertEq(#lines("outgoing"), 0, "\"Damage shields\" off: both hidden")
    -- but one shield answers a blow only once: two Thorns hits and one blow leave one unnamed
    BT.db.outShields = true
    BT.recorded = {}
    Advance(2)
    wound(Secret(11), 8) Advance(0.1) wound(Secret(11), 8)
    Advance(0.5) blow() Advance(1.5)
    named = {}
    for _, r in ipairs(BT.recorded) do
        local what = r:match(": (shield of .+)$") or r:match(": (nothing came for it: shown)$")
        if what then named[#named + 1] = what end
    end
    table.sort(named)
    assertEq(table.concat(named, " / "), "nothing came for it: shown / shield of Thorns",
        "the same shield twice for one blow: the second isn't its answer")
    -- Thorns and a ring that stings back, both Nature, both hidden (the author's debug log, 1.25.1:
    -- every blow had two Nature hits; the Spiked Shell Band's 2 showed unnamed beside Thorns)
    STATE.buffs = { { name = "Thorns", spellId = 782 } }
    fire("PLAYER_REGEN_ENABLED")
    STATE.equipped[11] = { name = "Spiked Shell Band", icon = 133345,
        lines = { "Equip: When struck in combat, inflicts 2 Nature damage to the attacker." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 11, true)
    local function shieldsNamed()
        local list = {}
        for _, r in ipairs(BT.recorded) do
            local what = r:match(": (shield of .+)$") or r:match(": (nothing came for it: shown)$")
            if what then list[#list + 1] = what end
        end
        return table.concat(list, " / ")
    end
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 8) wound(Secret(2), 8)
    Advance(0.6) blow() Advance(1.5)
    assertEq(shieldsNamed(), "shield of Thorns / shield of Spiked Shell Band", "the blow names both: Thorns, then the ring")
    -- the blow just before: the same
    BT.recorded = {}
    Advance(2)
    blow() Advance(0.1)
    wound(Secret(9), 8) wound(Secret(2), 8)
    Advance(1.5)
    assertEq(shieldsNamed(), "shield of Thorns / shield of Spiked Shell Band", "a blow just before names both too")
    -- The author's second log (1.28.2): the blow came 0.57s before, or only as a miss
    BT.recorded = {}
    Advance(2)
    blow() Advance(0.57)
    wound(Secret(9), 8) wound(Secret(2), 8)
    Advance(1.5)
    assertEq(shieldsNamed(), "shield of Thorns / shield of Spiked Shell Band", "a blow 0.57s before names both")
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 8) wound(Secret(2), 8)
    Advance(0.3) fire("UNIT_COMBAT", "player", "MISS", "", 0, 1)
    Advance(1.5)
    assertEq(shieldsNamed(), "shield of Thorns (with the others) / shield of Spiked Shell Band (with the others)",
        "no blow, but one Nature hit for each Nature shield at once: theirs")
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 8)
    Advance(1.5)
    assertEq(shieldsNamed(), "nothing came for it: shown", "one Nature hit alone, no blow: just a hit")
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 8) Advance(0.1) wound(Secret(2), 8)
    Advance(1.5)
    assertEq(shieldsNamed(), "nothing came for it: shown / nothing came for it: shown", "not at the same moment: just hits")
    -- a readable 2 is the ring's, whichever comes first
    BT.db.shieldAmounts = { Thorns = 9 }
    BT.recorded = {}
    Advance(2)
    wound(2, 8) wound(9, 8)
    Advance(0.6) blow() Advance(1.5)
    local shown = table.concat(lines("outgoing"), " / ")
    assert(shown:find("Spiked Shell Band 2", 1, true) and shown:find("Thorns 9", 1, true), "readable: each by its amount (" .. shown .. ")")
    -- The author's druid log (1.40.2): the ring hidden on the Spells tab. Each blow's two hidden Nature
    -- hits: Thorns' is shown, the ring's hidden, and the debug log says which one was hidden
    BT.db.shieldAmounts = {}
    BT:AddSpellRule("Spiked Shell Band")
    BT:SetSpellRule(BT:SpellRule("Spiked Shell Band"), "hide", true)
    clear()
    BT.recorded = {}
    Advance(2)
    wound(Secret(9), 8) wound(Secret(2), 8)
    Advance(0.39) blow() Advance(1.5)
    do
        local rec = table.concat(BT.recorded, "\n")
        assert(rec:find(": shield of Thorns", 1, true), "Thorns' hit is named and shown")
        assert(rec:find(": hidden on the Spells tab (Spiked Shell Band)", 1, true),
            "the ring's is the one hidden, and the log names it")
        assertEq(#lines("outgoing"), 1, "one of the two on screen")
    end
    for j, r in ipairs(BT.db.spellRules) do
        if r.name == "Spiked Shell Band" then BT:RemoveSpellRule(j) break end
    end
    STATE.equipped[11] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 11, false)
    BT.db.shieldAmounts = {}
    STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    clear()

    -- Unsealed Wrath (Forever's Retribution talent; same comment's author: it showed no damage).
    -- A Holy hit with your swing, no seal that hurts on you, is the talent's, not Retribution
    -- Aura's answer to the mob's blow (that was hidden with "Damage shields" off)
    BT.db.outShields = false
    STATE.knownSpells[1310735] = true
    STATE.spellNames[1310735] = "Unsealed Wrath"
    BT.recorded = {}
    clear()
    Advance(2)
    fire("PLAYER_SWING", 2.6, 0)
    wound(Secret(40), 1) wound(Secret(20), 2)
    Advance(0.3) blow() Advance(1.5)
    local uw
    for _, r in ipairs(BT.recorded) do uw = uw or r:match(": (seal of Unsealed Wrath)$") end
    assertEq(uw, "seal of Unsealed Wrath", "a Holy hit with your swing: Unsealed Wrath")
    assertEq(#lines("outgoing"), 2, "shown with \"Damage shields\" off (the swing and the talent)")
    -- its hit can come ahead of the swing's, just after a blow on you: it waits for the swing
    BT.recorded = {}
    clear()
    Advance(2)
    blow() Advance(0.2)
    wound(Secret(20), 2)
    Advance(0.3)
    fire("PLAYER_SWING", 2.6, 0)
    wound(Secret(40), 1)
    Advance(1.5)
    uw = nil
    for _, r in ipairs(BT.recorded) do uw = uw or r:match(": (seal of Unsealed Wrath)$") end
    assertEq(uw, "seal of Unsealed Wrath", "ahead of the swing, after a blow: still Unsealed Wrath")
    -- without the talent, it's Retribution Aura's as before
    STATE.knownSpells[1310735] = nil
    BT.db.outShields = true
    BT.recorded = {}
    clear()
    Advance(2)
    fire("PLAYER_SWING", 2.6, 0)
    wound(Secret(40), 1) wound(Secret(20), 2)
    Advance(0.3) blow() Advance(1.5)
    uw = nil
    for _, r in ipairs(BT.recorded) do uw = uw or r:match(": (shield of Retribution Aura)$") end
    assertEq(uw, "shield of Retribution Aura", "no talent: the aura's answer")
    BT.db.debug, BT.recorded = false, nil
    STATE.buffs = {}
    fire("PLAYER_REGEN_ENABLED")
    clear()
    STATE.class = wasClass
end

-- Touch of the Grave (the Undead racial on Forever; issue: its damage and its heal on you
-- showed with no name). Its hit on the mob and its heal on you land together.
do
    clear()
    BT.db.debug, BT.recorded = true, {}
    SetNames(true) SetIcons(false)
    STATE.spellNames[1260189] = "Touch of the Grave"
    STATE.spellNames[1260201] = "Touch of the Grave"
    local function verdicts()
        local out = {}
        for _, r in ipairs(BT.recorded) do
            local v = r:match("^.-target [^:]+: (.+)$")
            if v then out[#out + 1] = v end
        end
        BT.recorded = {}
        return table.concat(out, " / ")
    end
    local function heals()
        local out = {}
        for _, area in pairs({ "incoming", "outgoing", "heal" }) do
            if BT.areas[area] then
                for _, o in ipairs(BT.areas[area].active) do
                    local t = o.text.__shown or o.text:GetText() or ""
                    if t:find("+", 1, true) and t:find("Touch of the Grave", 1, true) then out[#out + 1] = t end
                end
            end
        end
        return #out
    end
    local function grave(amount, school) fire("UNIT_COMBAT", "player", "HEAL", "", amount, school or 32) end
    STATE.knownSpells[1260201] = true   -- (a mage, priest or warlock's)
    -- the hit, then the heal, in one frame
    Advance(2)
    wound(Secret(30), 32) grave(Secret(30))
    Advance(0.5)
    assertEq(verdicts(), "proc of Touch of the Grave", "its hit is named")
    lines("outgoing")
    assertEq(heals(), 1, "and so is its heal on you")
    -- the heal first
    clear() BT.recorded = {}
    Advance(2)
    grave(Secret(30)) wound(Secret(30), 32)
    Advance(0.5)
    assertEq(verdicts(), "proc of Touch of the Grave", "heal first: still named")
    lines("outgoing")
    assertEq(heals(), 1, "heal first: the heal too")
    -- GitHub #144 (a raid): its hit is always Shadow. A Holy or Nature hit with a heal on you in its
    -- frame took its name
    for _, school in ipairs({ 2, 8 }) do
        clear() BT.recorded = {}
        Advance(2)
        wound(Secret(30), school) grave(Secret(30))
        Advance(0.5)
        assert(not verdicts():find("Touch of the Grave", 1, true), "a school " .. school .. " hit isn't the racial's")
        lines("outgoing")
        assertEq(heals(), 0, "nor is the heal with it (school " .. school .. ")")
    end
    -- GitHub #58 (1.53.2): its hit and heal land in the same frame (tests/real_fight7.txt). A heal
    -- a moment later is something else's (Thrill of Adventure's): the hit isn't held for it
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 32)
    Advance(0.1)
    grave(Secret(30))
    Advance(0.5)
    assertEq(verdicts(), "shown", "a heal 0.1s after: not the racial")
    lines("outgoing")
    assertEq(heals(), 0, "nor is the heal")
    -- no heal comes: an unnamed Shadow hit, shown at once
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 32)
    Advance(0.01)
    assertEq(verdicts(), "shown", "no heal: not the racial")
    assertEq(#lines("outgoing"), 1, "shown at once")
    -- issue #23: a debug line had tostring(amount), a secret string in the game, and
    -- /btf copy failed on it (table.concat). It says "(hidden amount)" and copies.
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 32)
    Advance(0.5)
    for i, r in ipairs(BT.recorded) do assert(not issecretvalue(r), "line " .. i .. " is plain text") end
    assert(table.concat(BT.recorded, "\n"):find("(hidden amount): shown", 1, true), "the amount says hidden")
    BT:OpenCopyWindow()
    assert(BT.copyWindow.edit:GetText():find("(hidden amount): shown", 1, true), "/btf copy shows it")
    -- and a hidden value that still gets in is left as a note, and the window opens
    BT:Record(Secret("x"))
    BT.recorded[#BT.recorded + 1] = Secret("y")
    BT:OpenCopyWindow()
    local copied = BT.copyWindow.edit:GetText()
    assertEq(select(2, copied:gsub("%(a line with a hidden value%)", "")), 2, "hidden lines: notes in /btf copy")
    assert(copied:find("(hidden amount): shown", 1, true), "the rest is still there")
    BT.copyWindow:Hide()
    clear() BT.recorded = {}
    -- a physical hit with a heal on you isn't it
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 1) grave(Secret(30), 2)
    Advance(0.5)
    assertEq(verdicts(), "shown", "a swing isn't the racial")
    lines("outgoing")
    assertEq(heals(), 0, "nor the heal with it")
    -- one heal names one hit
    clear() BT.recorded = {}
    Advance(2)
    grave(Secret(30)) wound(Secret(30), 32) wound(Secret(31), 32)
    Advance(0.5)
    assertEq(verdicts(), "proc of Touch of the Grave / shown", "one heal: one hit")
    -- GitHub #58: Thrill of Adventure's heals (2s apart) aren't the racial's, even in a Shadow
    -- hit's frame: before 1.53.2 the Eye's 2 showed as "Touch of the Grave 2", and the heal as its
    clear() BT.recorded = {}
    Advance(2)
    BT.thrill = { ticks = 1, last = GetTime() - 2 }
    wound(Secret(2), 32) grave(Secret(20), 1)
    Advance(0.5)
    assertEq(verdicts(), "shown", "a Thrill of Adventure heal on its beat doesn't name a Shadow hit")
    lines("outgoing")
    assertEq(heals(), 0, "nor is that heal Touch of the Grave's")
    BT.thrill = nil
    -- not Undead: a Shadow hit and a heal on you stay as they were
    STATE.knownSpells[1260201] = nil
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 32) grave(Secret(30))
    Advance(0.5)
    assertEq(verdicts(), "shown", "without the racial: unnamed, at once")
    lines("outgoing")
    assertEq(heals(), 0, "without the racial: the heal isn't named")
    -- an Undead character the game won't say knows the passive
    STATE.race = "Scourge"
    clear() BT.recorded = {}
    Advance(2)
    wound(Secret(30), 32) grave(Secret(30))
    Advance(0.5)
    assertEq(verdicts(), "proc of Touch of the Grave", "Undead: named")
    STATE.race = nil
    BT.db.debug, BT.recorded = false, nil
    clear()
end
clear()
BT.buffShields, BT.itemShields, BT.dots = nil, nil, nil
STATE.buffs, STATE.equipped = {}, {}
reset()
-- The spell lists: by name, in English and in the game's language
local periodic, shields = BT:SpellLists()
assertEq(periodic.Rip.period, 2, "Rip ticks every two seconds")
assertEq(periodic.Rake.direct, true, "Rake's cast hits too")
assertEq(periodic.Rip.direct, false, "Rip's doesn't")
assertEq(shields.Thorns.school, 8, "Thorns is nature")
assertEq(periodic["Insect Swarm"] ~= nil, true, "listed by name even if this game has no such ID")
BT.periodic, BT.shields = nil, nil
STATE.locale, STATE.spellNames[1079], STATE.spellNames[1822] = "deDE", "Zerfetzen", "Mount Hyjal"
periodic = BT:SpellLists()
assertEq(periodic.Zerfetzen.period, 2, "another language: the ID's name is used as well")
STATE.locale = "enUS"
BT.periodic, BT.shields = nil, nil
periodic = BT:SpellLists()
assertEq(periodic["Mount Hyjal"], nil, "English: an ID this game gave to another spell is left out")
STATE.spellNames[1079], STATE.spellNames[1822] = "Rip", "Rake"
BT.periodic, BT.shields = nil, nil
-- A client with no timers works each hit out as it comes
local timers = C_Timer
WithoutTimers(function()
    cast(16827)
    fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
    assertEq(BT.areas.outgoing.active[#BT.areas.outgoing.active].text:GetText(), "Claw 50", "no timers: shown at once")
end)
assert(C_Timer == timers, "(timers are back)")
STATE.who = {}
clear()

---------------------------------------------------------------------------
-- tests/real_fight.txt and real_fight2.txt are real /btf copy recordings: a cat
-- druid killing mobs with Claw, Rake and Rip, wearing a cape that stings back
-- (and, in the second, Thorns). Each line is replayed at its own time.
--
-- A hit on your target is recorded twice, under its nameplate and then as
-- "target": that's how the replay knows which mob your target is.
-- whoToo(who, target): more units to have about (your pet, and what it's on)
-- friends: nameplate tokens that are a friend's (a party member's nameplate), not a mob's
-- Every hit in every real recording is checked against tests/labels/ (the labelled corpus):
-- what BattleText took each hit for ("  nameplate1 (hidden amount): tick of Rake", BattleText's
-- own debug verdicts), in order, with the recording's time. A label line starting "ok " was
-- confirmed in game (/btf verify); the rest are what BattleText said when the label was written.
-- Any change to any verdict fails the run, so a fix shows every hit it changes, in every log.
-- After checking each change is right: LABELS=write lua5.1 tests/run.lua (keeps the "ok "s
-- of lines that didn't change; a confirmed line that changed loses it, and is listed).
local replay
do
local labelRuns = {}
local LABELS_WRITE = os.getenv("LABELS") == "write"
local function labelFile(file)
    labelRuns[file] = (labelRuns[file] or 0) + 1
    local n = labelRuns[file]
    return ADDON_DIR .. "/tests/labels/" .. file:gsub("%.txt$", "") .. (n > 1 and ("-" .. n) or "") .. ".txt"
end
local function checkLabels(file, got)
    local path = labelFile(file)
    local want, okd = {}, {}
    local fh = io.open(path)
    if fh then
        for line in fh:lines() do
            local ok, rest = line:match("^(ok )(.*)$")
            rest = rest or line
            want[#want + 1] = rest
            okd[#want] = ok ~= nil
        end
        fh:close()
    end
    local diffs, confirmed, same = {}, 0, 0
    for i = 1, math.max(#want, #got) do
        if want[i] == got[i] then
            same = same + 1
            if okd[i] then confirmed = confirmed + 1 end
        else
            diffs[#diffs + 1] = ("  hit %d%s\n    label: %s\n    now:   %s"):format(i,
                okd[i] and " (CONFIRMED IN GAME)" or "", tostring(want[i]), tostring(got[i]))
        end
    end
    if os.getenv("LABELS") then
        io.stderr:write(("LABELS %s: %d hits, %d same, %d confirmed in game\n"):format(path:match("[^/]+$"), #got, same, confirmed))
    end
    if LABELS_WRITE and #diffs > 0 then
        local out = assert(io.open(path, "w"))
        for i, v in ipairs(got) do out:write((want[i] == v and okd[i]) and "ok " or "", v, "\n") end
        out:close()
        io.stderr:write(("LABELS written: %s (%d changed)\n%s\n"):format(path, #diffs, table.concat(diffs, "\n")))
        return
    end
    if #diffs > 0 then
        local shown = {}
        for i = 1, math.min(#diffs, 12) do shown[i] = diffs[i] end
        error(("%s: %d of %d verdicts differ from the labels%s\n%s\nIf each change is right: LABELS=write lua5.1 tests/run.lua")
            :format(path, #diffs, math.max(#want, #got), #diffs > 12 and " (first 12)" or "", table.concat(shown, "\n")), 0)
    end
end

function replay(file, happenings, whoToo, friends)
    local events = {}
    for line in read_file(ADDON_DIR .. "/tests/" .. file):gmatch("[^\r\n]+") do
        local time, what = line:match("^%s*([%d%.]+)%s%s(.*)$")
        assert(time, "a line of the recording: " .. line)
        if what:find("^%s+DEATH %S+ %[dead yes") then
            -- (since 1.51.1: the hit just before it found its mob dead)
            events[#events].dead = true
        elseif what:find("^SENT") or what:find("^STEALTH") or what:find("^SOUND") or what:find("^KILL")
            or what:find("^TARGET HEALTH") or what:find("^MARK") or what:find("^SHIELD SPEC")
            or what:find("^NOTE") then
            -- (notes only: nothing the game sent that the replay needs)
        elseif not what:find("^%s") then   -- (indented lines are BattleText's own verdicts)
            local e = { time = tonumber(time), what = what }
            e.unit, e.action, e.flag, e.amount, e.school = what:match("^UNIT_COMBAT (%S+) (%S+) (%S*) (%S+) school (%d+)")
            if not e.unit then   -- (a hidden amount: "(hidden amount)")
                e.unit, e.action, e.flag, e.school = what:match("^UNIT_COMBAT (%S+) (%S+) (%S*) %(hidden amount%) school (%d+)")
                e.secret = e.unit ~= nil
            end
            events[#events + 1] = e
        end
    end
    local targetIs
    for i = #events, 1, -1 do
        local e = events[i]
        if e.unit == "target" and events[i - 1].unit and events[i - 1].unit:find("^nameplate") then
            targetIs = events[i - 1].unit
        end
        e.targetIs = targetIs
    end
    for i = 2, #events do events[i].targetIs = events[i].targetIs or events[i - 1].targetIs end

    local out = {}
    local realEmit = BT.Emit
    BT.Emit = function(self, area, text, ...)
        if area == "outgoing" then out[#out + 1] = text end
        return realEmit(self, area, text, ...)
    end
    local base = FAKE_TIME + 10 - events[1].time
    -- (the verdicts, for the labels: debug is on for the replay so BattleText records them)
    local verdicts, realRecord, debugWas = {}, BT.Record, BT.db.debug
    BT.db.debug = true
    BT.Record = function(self, text, time, ...)
        if type(text) == "string" and text:find("^  %S") and not text:find("^  DEATH ") then
            verdicts[#verdicts + 1] = ("%.3f %s"):format((time or GetTime()) - base, text:sub(3))
        end
        return realRecord(self, text, time, ...)
    end
    local mobs, seen, count = {}, {}, 0
    -- The mob behind a nameplate: a new one when that nameplate hasn't been heard of for a while
    local function mob(token, now)
        if not mobs[token] or now - seen[token] >= 8 then
            count = count + 1
            mobs[token] = "replay" .. count
            STATE.unit[mobs[token]] = { enemy = true, guid = "Creature-0-1-2-3-300-0000" .. count, target = "me" }
        end
        seen[token] = now
        return mobs[token]
    end
    -- The older recordings came before BattleText listened to the swing timer (PLAYER_SWING),
    -- which in the game fires for every swing: there, each white hit on the mob gets its swing
    -- (once, under its first name). Alone with the lines arriving, a white hit needs it (1.18.4).
    local swingsRecorded = false
    for _, e in ipairs(events) do
        if e.what:find("^SWING") then swingsRecorded = true end
    end
    -- (a recording from after then with no swing in it says so: "NOTE swings recorded")
    if read_file(ADDON_DIR .. "/tests/" .. file):find("NOTE swings recorded", 1, true) then swingsRecorded = true end
    local frame, before
    for _, e in ipairs(events) do
        if e.time ~= frame then
            -- A new frame: the one before is over (its timer runs)
            frame = e.time
            FAKE_TIME = base + e.time
            -- (in the order the game would run them: soonest first, then in the order they were set.
            -- Until 1.55.1 the last set ran first, so a heal's 0.25s wait ran before its frame's
            -- zero-delay ResolveFrame when both were due at once)
            local due = {}
            for i = #TIMERS, 1, -1 do
                if TIMERS[i].at <= FAKE_TIME then
                    local t = table.remove(TIMERS, i)
                    t.order = t.order or i
                    table.insert(due, 1, t)
                end
            end
            for i, t in ipairs(due) do t.order = i end
            table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.order < b.order end)
            for _, t in ipairs(due) do t.fn() end
            for i, h in ipairs(happenings or {}) do
                if h.at and e.time >= h.at then h.at = nil h.fn() end
            end
        end
        if not swingsRecorded and e.unit and e.unit ~= "player" and e.school == "1"
            and (e.unit == e.targetIs or (e.unit == "target" and not (before and before.unit == e.targetIs
                and before.time == e.time and before.amount == e.amount))) then
            fire("PLAYER_SWING", 1.5, 0)
        end
        before = e
        local target = e.targetIs and mob(e.targetIs, e.time)
        STATE.who = { target = target, softenemy = target }
        for token, id in pairs(mobs) do STATE.who[token] = id end
        if whoToo then whoToo(STATE.who, target) end
        if e.what:find("^PLATE GONE") then
            -- A nameplate going (since 1.51.1): its mob dead or alive as the recording says
            local token = e.what:match("^PLATE GONE (%S+)")
            local id = mobs[token]
            if id then
                local dead = e.what:find("[dead yes", 1, true) ~= nil
                if dead then STATE.unit[id].dead = true end
                fire("NAME_PLATE_UNIT_REMOVED", token)
                -- (a dead mob's nameplate token goes to the next mob)
                if dead then mobs[token], seen[token] = nil, nil end
            end
        elseif e.what:find("^hidden") then
            local r, g, b = e.what:match(" color (%S+) (%S+) (%S+)")
            assertEq(log(e.what:match("(|K.-|k)"), nil, tonumber(r), tonumber(g), tonumber(b)), true, "the line arrives")
        elseif e.what:find("^CAST") then
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-r", tonumber(e.what:match("^CAST (%d+)")))
        elseif e.what:find("^SWING") then
            fire("PLAYER_SWING", 1.5, tonumber(e.what:match("^SWING (%d+)")))
        elseif e.unit then
            if e.unit:find("^nameplate") and not (friends and friends[e.unit]) then
                STATE.who[e.unit] = mob(e.unit, e.time)
            end
            local amount = e.secret and Secret(100) or tonumber(e.amount)
            if e.dead and STATE.who[e.unit] then STATE.unit[STATE.who[e.unit]].dead = true end
            fire("UNIT_COMBAT", e.unit, e.action, e.flag, amount, tonumber(e.school))
        else
            -- (logs since 1.18.1 end in "school <n>")
            local what, school = e.what:match("^(.-) school (%S+)$")
            what = what or e.what
            local action, flag, amount = what:match("^UNIT_COMBAT player (%S+) (%S*) (%S+)$")
            if not action then
                action, flag = what:match("^UNIT_COMBAT player (%S+) (%S*) %(hidden amount%)$")
                amount = Secret(20)
            end
            assert(action, "what happened to you: " .. e.what)
            fire("UNIT_COMBAT", "player", action, flag, tonumber(amount) or amount, tonumber(school) or 1)
        end
    end
    BT:FlushHits(true)
    BT.Emit = realEmit
    BT.Record, BT.db.debug = realRecord, debugWas
    STATE.who = {}
    -- (REPLAY_NO_LABELS: a test's own run of a file under other conditions, checked by the test itself)
    if not REPLAY_NO_LABELS then checkLabels(file, verdicts) end
    return out, count
end
end
local function freshFight()
    BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool = nil, nil, nil, nil, nil
    BT.db.shieldAmounts = {}
    BT.shieldCounts, BT.shieldPending, BT.buffShields, BT.itemShields = nil, nil, nil, nil
    STATE.buffs, STATE.equipped = {}, {}
    clear()
end
local function same(out, expect)
    if os.getenv("DUMP") then io.stderr:write(table.concat(out, " | "), "\n") end
    for i = 1, math.max(#expect, #out) do
        assertEq(out[i], expect[i], "hit " .. i .. " of the fight")
    end
end
local CAPE = { name = "Sporid Cape", icon = 133762,
    lines = { "Equip: When struck in combat, inflicts 1 Nature damage to the attacker." } }

step("a real fight, as the game sent it")
freshFight()
BT.db.merge = false
STATE.equipped[15] = CAPE
fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
local out, mobCount = replay("real_fight.txt")
assertEq(mobCount, 3, "three mobs")
same(out, {
    -- first mob
    "Claw 56", "27", "32", "Sporid Cape 1", "Rake 35", "29", "Sporid Cape 1", "31", "Sporid Cape 1", "Rake 28",
    "28", "32", "Sporid Cape 1", "Rip 16", "56", "Sporid Cape 1", "29",
    -- second mob: the first Rip is parried, the second ticks three times (the last one a crit)
    "Claw 111", "Sporid Cape 1", "60", "Sporid Cape 1", "28", "Rip Parry", "Sporid Cape 1", "27", "29", "31",
    "Sporid Cape 1", "Rip 10", "56", "Sporid Cape 1", "Rip 10", "Sporid Cape 1", "Rip 19",
    -- third mob: the cape answers in the very frame of the opening Claw; Rip ticks six times
    "Claw 108", "Sporid Cape 1", "64", "Sporid Cape 1", "30", "Sporid Cape 1", "30", "Rip 10", "Sporid Cape 1",
    "Sporid Cape 1", "Rip 9", "Sporid Cape 1", "Rip 9", "Sporid Cape 1", "Sporid Cape 1", "Rip 9", "Sporid Cape 1",
    "Rip 9", "Sporid Cape 1", "Rip 9", "Sporid Cape 1", "Claw 59",
})

step("a second real fight: Thorns and the cape together")
freshFight()
STATE.equipped[15] = CAPE
STATE.buffs = { { name = "Thorns", spellId = 1075 } }
fire("PLAYER_ENTERING_WORLD")
out = replay("real_fight2.txt", {
    -- Thorns ran out between the second and third fights (its 11s stop), and was cast again before the last
    { at = 630, fn = function() STATE.buffs = {} fire("UNIT_AURA", "player") end },
})
same(out, {
    -- Thorns' 11 is named from the first one: each answers a blow on you (amounts can't be relied
    -- on: they're often hidden). After Thorns runs out only the cape answers.
    "29", "Sporid Cape 1", "31", "Thorns 11", "26", "27", "Sporid Cape 1", "Thorns 11", "Rake 67",
    "Sporid Cape 1", "Thorns 11", "50", "Sporid Cape 1", "Claw 108", "29", "29", "Sporid Cape 1", "Rake 27",
    "Sporid Cape 1", "Claw 53", "27", "Rake 33", "Sporid Cape 1", "24", "Sporid Cape 1", "28", "48",
    "Sporid Cape 1", "Sporid Cape 1", "Rake 27", "Rip 16", "29", "Sporid Cape 1", "Sporid Cape 1", "30",
    "Rip 31", "Sporid Cape 1", "29", "Sporid Cape 1", "59", "Claw 49", "Sporid Cape 1", "28", "26",
    "Sporid Cape 1", "Rake 33", "Sporid Cape 1", "47", "26", "30", "Rake 27", "Sporid Cape 1", "28", "29",
    "Sporid Cape 1", "27", "Thorns 11", "Thorns 11", "Sporid Cape 1", "28", "Thorns 11", "Sporid Cape 1",
    "Thorns 11", "Sporid Cape 1", "Thorns 11", "Sporid Cape 1", "Thorns 11", "Sporid Cape 1", "Claw 52", "27",
    "Thorns 11", "Sporid Cape 1", "Claw 103",
})
assertEq(BT.db.shieldAmounts.Thorns, 11, "Thorns was learned on the way")

step("a third real fight: mobs that can't bleed, and attacks that land in two parts")
freshFight()
STATE.equipped[15] = CAPE
STATE.buffs = { { name = "Thorns", spellId = 1075 } }
fire("PLAYER_ENTERING_WORLD")
BT.db.shieldAmounts = { Thorns = 11 }
local taken = {}
local emit = BT.Emit
BT.Emit = function(self, area, text, ...)
    if area == "incoming" then taken[#taken + 1] = text end
    return emit(self, area, text, ...)
end
out = replay("real_fight3.txt", {
    -- (in the recording Thorns was cast before the second fight; the first has only the cape's answers)
    { at = 390, fn = function() STATE.buffs = {} fire("UNIT_AURA", "player") end },
})
BT.Emit = emit
same(out, {
    -- first mob: Rake lands but never ticks
    "Claw 54", "Sporid Cape 1", "29", "55", "Claw 56", "29", "24", "Rake 35", "Sporid Cape 1", "62", "Claw 55", "29",
    "Sporid Cape 1", "25",
    -- second mob, with Thorns up again: both shields answer every blow
    "Thorns 11", "Sporid Cape 1", "30", "52", "Rake 35", "Thorns 11", "Sporid Cape 1", "25", "27", "Thorns 11",
    "Sporid Cape 1", "57", "Claw 109", "28", "Thorns 11", "Sporid Cape 1", "26", "27", "31",
    -- third mob: Rip finds it immune
    "Thorns 11", "Sporid Cape 1", "Claw 50", "29", "29", "Rake 34", "Thorns 11", "Sporid Cape 1", "25", "Rip Immune",
    "Thorns 11", "Sporid Cape 1", "27", "50", "Rake 35", "Thorns 11", "Sporid Cape 1", "27", "27", "28", "Thorns 11",
    "Sporid Cape 1", "Rake 35", "27", "27", "Thorns 11", "Sporid Cape 1",
})
-- What happened to you: three of the mobs' attacks came as "WOUND 0" and "WOUND 33" in one
-- frame. Each is one blow, not a miss and a blow.
same(taken, { "-19", "Dodge", "-33", "-19", "-18", "-36", "-19", "-21", "-18", "-19", "-36", "-21", "-20", "-20" })
-- Cast naming goes by order: a hit ahead of the cast in its frame isn't the cast's
freshFight()
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target = "mobA"
fire("UNIT_COMBAT", "target", "WOUND", "", 7, 8)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-o", 1082)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(table.concat(lines("outgoing"), " / "), "7 / Claw 50", "the hit before the cast is just a hit")
-- And a shield's answer between a cast and its hit is still the shield's
freshFight()
STATE.equipped[15] = CAPE
fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-p", 1082)
fire("UNIT_COMBAT", "target", "WOUND", "", 1, 8)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Sporid Cape 1 / Claw 50", "the cape's answer isn't taken for the cast's hit")
-- Your own attacks can come in two parts too (Maul): one blow, not a miss and a hit
freshFight()
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target = "mobA"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-q", 1082)   -- (any attack; the game sends Maul this way)
fire("UNIT_COMBAT", "target", "WOUND", "", 0, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 37, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Claw 37", "an attack in two parts: no Miss with it")
Advance(1)
fire("UNIT_COMBAT", "target", "WOUND", "", 0, 1)
assertEq(last("outgoing"), "Miss", "a hit for nothing on its own is still a miss")
Advance(1)
fire("UNIT_COMBAT", "target", "WOUND", "PARRY", 0, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
assertEq(table.concat(lines("outgoing"), " / "), "Claw 37 / Miss / Parry / 30", "a parry says so, whatever lands with it")
-- With the amounts hidden the empty part can't be read as 0 (the game draws "0"). Two frames from
-- a player's /btf debug: Maul, a hit, a line, a crit; and Maul with Thorns answering in between.
local function maulFrame(...)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-m-" .. GetTime(), 6807)
    for _, step in ipairs({ ... }) do
        if step == "line" then hidden(1668) else fire("UNIT_COMBAT", "target", "WOUND", step[2] or "", Secret(step[1]), step[3] or 1) end
    end
    return lines("outgoing")
end
clear()
local got = maulFrame({ 0 }, "line", { 43, "CRITICAL" })
assertEq(#got, 1, "Maul with hidden amounts: one line, no \"0\"")
assertEq(BT.areas.outgoing.active[1].sticky, true, "and it's the crit")
clear()
got = maulFrame({ 0 }, { 11, "", 8 }, "line", { 40 })
assertEq(#got, 2, "Maul and Thorns: two lines, no \"0\"")
STATE.who = {}

step("a fourth real fight: Shred, whose hit comes ahead of its cast")
-- tests/real_fight4.txt opens with a Shred from stealth. The game sent the line, the hit, the
-- cast and then both damage shields' answers in one frame: the hit with a line just ahead of
-- it is the cast's, whichever side of the cast it falls on.
freshFight()
STATE.equipped[15] = CAPE
STATE.buffs = { { name = "Thorns", spellId = 1075 } }
fire("PLAYER_ENTERING_WORLD")
BT.db.shieldAmounts = { Thorns = 11 }
BT.db.outShields = false   -- as in the recording
out = replay("real_fight4.txt")
same(out, {
    "Shred 131", "59", "31", "26", "Rake 35", "Dodge", "24", "60", "Rake 29", "Rip 17", "Parry", "27", "Rip 17", "27",
    "Rake 29",
})
assertEq(BT.schoolSeen and BT.schoolSeen[5221] and BT.schoolSeen[5221].school, 1, "Shred was seen as physical")
assertEq(BT.spellSchool and BT.spellSchool[5221], nil, "but one frame isn't enough to learn it")
BT.db.outShields = true
-- The same fight with neither shield known yet: their answers still aren't taken for Shred
freshFight()
out = replay("real_fight4.txt")
assertEq(out[1], "Shred 131", "the hit with the line is Shred's")
assertEq(out[2], "11", "the first shield answer is just a hit (the frame's second line vouches for it)")
-- (alone with the lines, a hit no line vouches for and no shield of yours explains isn't shown: 1.18.4)
assertEq(out[3], "59", "the second, with no line left for it, is left out")
assertEq(BT.schoolSeen and BT.schoolSeen[5221] and BT.schoolSeen[5221].school, 1, "and Shred isn't taken for a nature spell")
-- A swing landing in the frame of a cast whose own hit has the line: only that hit is the cast's
freshFight()
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target = "mobA"
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
log("|Ky1|k")
fire("UNIT_COMBAT", "target", "WOUND", "", 72, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-s", 5221)
fire("PLAYER_SWING", 1.5, 0)   -- (the 30 and the 9 are swings: alone with the lines, they need theirs)
fire("PLAYER_SWING", 1.5, 0)
fire("UNIT_COMBAT", "target", "WOUND", "", 9, 1)
assertEq(table.concat(lines("outgoing"), " / "), "30 / Shred 72 / 9", "one line, one hit for the cast")
-- A miss with its line ahead of the cast is the cast's too
freshFight()
STATE.who.target = "mobA"
log("|Ky2|k")
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-t", 5221)
assertEq(table.concat(lines("outgoing"), " / "), "Shred Dodge", "a dodged Shred says so")
-- Ravage from Prowl with no line (the author's log, 1.40.4, 737.03): SWING, its one hit, then its CAST,
-- all in one frame while the lines flow. The hit ahead of the cast is Ravage's, not a white hit
freshFight()
STATE.who.target = "mobA"
log("|Ky3|k")   -- (lines arriving lately: Thrill of Adventure's)
Advance(1.6)
fire("PLAYER_SWING", 1.5, 0)
fire("UNIT_COMBAT", "target", "WOUND", "", 140, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-rv", 6785)
assertEq(table.concat(lines("outgoing"), " / "), "Ravage 140", "the one hit ahead of the cast is Ravage's")
-- With a hit after the cast too, that one is the cast's, as before
freshFight()
STATE.who.target = "mobA"
log("|Ky4|k")
Advance(1.6)
fire("PLAYER_SWING", 1.5, 0)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-cl", 1082)
fire("UNIT_COMBAT", "target", "WOUND", "", 60, 1)
assertEq(table.concat(lines("outgoing"), " / "), "30 / Claw 60", "a hit after the cast is the cast's")
-- A spell's school takes two frames to learn, and two frames to unlearn (BT-006)
do
    local function clawFrame(school)
        clear()
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-6-" .. GetTime(), 1082)
        fire("UNIT_COMBAT", "target", "WOUND", "", 20, school)
        Advance(0.1)
        return table.concat(lines("outgoing"), " / ")
    end
    freshFight()
    STATE.who.target = "mobA"
    clawFrame(8)   -- an unlucky first frame: a nature answer right behind the cast
    assertEq(BT.spellSchool and BT.spellSchool[1082], nil, "one nature frame doesn't make Claw a nature spell")
    assertEq(clawFrame(1), "Claw 20", "so Claw's real hit is still named")
    clawFrame(1)
    assertEq(BT.spellSchool and BT.spellSchool[1082], 1, "two physical frames: Claw is learned as physical")
    -- Learned wrong anyway: two frames of the spell's own hits put it right
    BT.spellSchool[1082], BT.schoolSeen[1082] = 8, { school = 8, n = 2 }
    assertEq(clawFrame(1), "20", "learned wrong, the hit isn't named")
    clawFrame(1)
    assertEq(BT.spellSchool[1082], 1, "two frames of physical hits relearn it")
    assertEq(clawFrame(1), "Claw 20", "and Claw is named again")
end
-- The units you struck are forgotten after a while (BT-014)
do
    BT.struck = { old = GetTime() - 60, new = GetTime() }
    BT:ForgetOldDots()
    assertEq(BT.struck.old, nil, "a unit struck a minute ago is forgotten")
    assert(BT.struck.new, "one struck just now isn't")
    BT.struck = nil
end
-- A line from the pool that has the font already isn't given it again; a new font is (BT-022)
do
    clear()
    log(hit("Claw", 16827, 41))
    local o = BT.areas.outgoing.active[1]
    clear()
    local calls = 0
    local setFont = o.text.SetFont
    o.text.SetFont = function(...) calls = calls + 1 return setFont(...) end
    log(hit("Claw", 16827, 42))
    assertEq(BT.areas.outgoing.active[1], o, "(the same line, from the pool)")
    assertEq(calls, 0, "same font, size and outline: not set again")
    clear()
    local fontWas = BT.db.font
    BT.db.font = BT.FONTS[3].name
    log(hit("Claw", 16827, 43))
    assertEq(BT.areas.outgoing.active[1] == o, true, "(the same line again)")
    assertEq(calls, 1, "another font: set")
    assertEq(o.text.__font[1], BT.FONTS[3].path, "to the new one")
    BT.db.font = fontWas
    o.text.SetFont = nil
    clear()
end
-- An icon the game can't find by name yet is asked for again a little later (BT-019)
do
    BT.iconCache, BT.iconMissAt = nil, nil
    assertEq(BT:IconText("Late Spell"), "", "no icon yet")
    STATE.spellIcons["Late Spell"] = 135000
    Advance(1)
    assertEq(BT:IconText("Late Spell"), "", "not asked again straight away")
    Advance(10)
    assertEq(BT:IconText("Late Spell"), "|T135000:0|t ", "but a little later it's found")
    STATE.spellIcons["Late Spell"], BT.iconCache, BT.iconMissAt = nil, nil, nil
end
-- Lines are arriving, but this frame's hit has none: it goes by order, as before
freshFight()
STATE.who.target = "mobA"
log("|Ky3|k")
Advance(1)
fire("PLAYER_SWING", 1.5, 0)
fire("UNIT_COMBAT", "target", "WOUND", "", 7, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-u", 1082)
fire("UNIT_COMBAT", "target", "WOUND", "", 50, 1)
assertEq(table.concat(lines("outgoing"), " / "), "7 / Claw 50", "no line in the frame: the hit after the cast is its hit")
STATE.who = {}
BT.db.merge = true
freshFight()

step("a fifth real fight: a warlock's Shadow Bolt landing just after Bane of Agony ticked")
-- tests/real_fight5.txt (issue #20, 1.16.5, every amount hidden): Bane of Agony ticks every 2s
-- at .55, Corruption every 3s, a shadow wand shoots. Shadow Bolt is cast at 416.27; Bane of Agony
-- ticks at 416.55 and the bolt lands at 416.66, still inside that beat's slack. 1.16.5 took the
-- bolt for a second tick of Bane of Agony (a tick on its beat beats a spell on its way when the
-- amounts can't be compared), found no line behind it, and showed it with no name.
do
local function warlockFight()
    freshFight()
    STATE.class, STATE.pet = "WARLOCK", true
    for id, name in pairs({ [6217] = "Bane of Agony", [17920] = "Searing Pain", [7648] = "Corruption",
            [7641] = "Shadow Bolt", [5019] = "Shoot" }) do STATE.spellNames[id] = name end
    BT.db.debug, BT.recorded = true, {}
    -- (the physical hits on the mob every 2s, before the first wand shot, are the pet's: it's on
    -- the mob. Since 1.66.4 a line ahead of a white hit only vouches for your pet's, or a swing's:
    -- GitHub #140)
    replay("real_fight5.txt", nil, function(who, target) who.pettarget = target end)
    BT.db.debug = false
    local named = {}
    for _, l in ipairs(BT.recorded) do
        local what = l:match("^%s*[%d.]+%s%s%s%snameplate2 %(hidden amount%): (.*)$")
        if what then named[#named + 1] = what end
    end
    STATE.class, STATE.pet, BT.recorded = "DRUID", false, nil
    return named
end
local named = warlockFight()
local bolt = 0
for _, what in ipairs(named) do if what == "cast of Shadow Bolt" then bolt = bolt + 1 end end
assertEq(bolt, 1, "the Shadow Bolt is named")
assertEq(named[14], "tick of Bane of Agony", "the tick before it is still Bane of Agony's")
assertEq(named[15], "cast of Shadow Bolt", "and the hit 0.1s later is the bolt")
local ticks = { ["tick of Bane of Agony"] = 0, ["tick of Corruption"] = 0 }
for _, what in ipairs(named) do if ticks[what] then ticks[what] = ticks[what] + 1 end end
assertEq(ticks["tick of Bane of Agony"], 6, "every Bane of Agony tick is named (one a beat)")
assertEq(ticks["tick of Corruption"], 3, "and every Corruption tick")
-- The other way round: the bolt lands 0.2s before Bane of Agony's beat, with a line behind it.
-- Once the dot has ticked its beat is known closely, so the bolt isn't taken for the tick (and
-- the tick, when it comes, isn't taken for the bolt).
freshFight()
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target = "mobA"
STATE.spellNames[6217], STATE.spellNames[7641] = "Bane of Agony", "Shadow Bolt"
local function hiddenHit(n) fire("UNIT_COMBAT", "target", "WOUND", "", Secret(n), 32) end
BT.db.debug, BT.recorded = true, {}
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w-1", 6217)
Advance(2) hiddenHit(30) hidden(9001)
Advance(2) hiddenHit(30) hidden(9001)
Advance(1.5) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w-2", 7641)
Advance(0.3) hiddenHit(90) hidden(9002)
Advance(0.2) hiddenHit(30) hidden(9001)
BT:FlushHits(true)
BT.db.debug = false
local got = {}
for _, l in ipairs(BT.recorded) do
    local what = l:match("^%s*[%d.]+%s%s%s%starget %(hidden amount%): (.*)$")
    if what then got[#got + 1] = what end
end
assertEq(table.concat(got, " / "), "tick of Bane of Agony / tick of Bane of Agony / cast of Shadow Bolt / tick of Bane of Agony",
    "a bolt just ahead of the beat is the bolt, and the tick is the tick")
STATE.who, BT.recorded = {}, nil
end

step("a sixth real fight: a Shadow damage that BattleText doesn't know ticks while a Shadow Bolt flies")
-- tests/real_fight6.txt (issue #21, 1.21.0, every amount hidden): Bane of Agony ticks every 2s at
-- .5x, Corruption every 3s, Immolate, and a Shadow damage of the warlock's that BattleText has no
-- name for (Demonic Brand) every 2s at .6x, 0.1s after Bane of Agony. Shadow Bolt is cast at
-- 675.01; Bane of Agony ticks at 675.52, the unknown one at 675.66, and the bolt lands (a crit)
-- at 676.27. 1.21.0 gave the unknown tick the bolt's name and showed the bolt with none.
do
freshFight()
STATE.class, STATE.pet = "WARLOCK", true
for id, name in pairs({ [6217] = "Bane of Agony", [17920] = "Searing Pain", [7648] = "Corruption",
        [7641] = "Shadow Bolt", [2941] = "Immolate" }) do STATE.spellNames[id] = name end
BT.db.debug, BT.recorded = true, {}
replay("real_fight6.txt")
BT.db.debug = false
-- (by the recording's own times: its first verdict is at 663.58)
local at, first = {}, nil
for _, l in ipairs(BT.recorded) do
    local t, what = l:match("^%s*([%d.]+)%s%s%s%snameplate7 %(hidden amount%): (.*)$")
    if t then
        first = first or tonumber(t)
        at[("%.2f"):format(tonumber(t) - first + 663.58)] = what
    end
end
STATE.class, STATE.pet, BT.recorded = "DRUID", false, nil
assertEq(at["675.52"], "tick of Bane of Agony", "Bane of Agony's tick is its own")
assertEq(at["675.66"], "shown", "the unknown Shadow tick on its 2s beat isn't taken for the bolt")
assertEq(at["676.27"], "cast of Shadow Bolt", "the bolt is named when it lands")
local ticks = { ["tick of Bane of Agony"] = 0, ["tick of Corruption"] = 0, ["tick of Immolate"] = 0 }
local bolts = 0
for _, what in pairs(at) do
    if ticks[what] then ticks[what] = ticks[what] + 1 end
    if what == "cast of Shadow Bolt" then bolts = bolts + 1 end
end
assertEq(bolts, 1, "one Shadow Bolt landed in the recording")
assertEq(ticks["tick of Bane of Agony"], 8, "every Bane of Agony tick is named")
assertEq(ticks["tick of Corruption"], 4, "and every Corruption tick")
assertEq(ticks["tick of Immolate"], 2, "and Immolate's")
STATE.who = {}
end

step("a seventh real fight: the unknown Shadow tick lands in a Shadow Bolt's cast frame")
-- tests/real_fight7.txt (issue #24, 1.21.6, every amount hidden, an Undead warlock): the Shadow
-- damage BattleText has no name for ticks every ~2.5s (560.54, 563.05, 565.57). The second Shadow
-- Bolt is cast at 565.57, in the very frame of that tick, and lands at 566.15. 1.21.6 took the
-- tick for the bolt (a spell that needs no time to land) and left the bolt with no name.
do
freshFight()
STATE.class, STATE.pet, STATE.race = "WARLOCK", true, "Scourge"
for id, name in pairs({ [11711] = "Bane of Agony", [17920] = "Searing Pain", [7648] = "Corruption",
        [7641] = "Shadow Bolt", [1260189] = "Touch of the Grave", [1260201] = "Touch of the Grave" }) do
    STATE.spellNames[id] = name
end
BT.db.debug, BT.recorded = true, {}
replay("real_fight7.txt")
BT.db.debug = false
local at, first = {}, nil
for _, l in ipairs(BT.recorded) do
    local t, what = l:match("^%s*([%d.]+)%s%s%s%snameplate1 %(hidden amount%): (.*)$")
    if t then
        first = first or tonumber(t)
        local k = ("%.2f"):format(tonumber(t) - first + 555.53)
        at[k] = at[k] and (at[k] .. " / " .. what) or what
    end
end
STATE.class, STATE.pet, STATE.race, BT.recorded = "DRUID", false, nil, nil
assertEq(at["562.47"], "cast of Shadow Bolt", "the first bolt is named")
assert(not (at["565.57"] or ""):find("Shadow Bolt", 1, true),
    "the unknown tick in the second bolt's cast frame isn't the bolt: " .. tostring(at["565.57"]))
assertEq(at["566.15"], "cast of Shadow Bolt", "the second bolt is named when it lands")
local bolts = 0
for _, what in pairs(at) do
    for _ in what:gmatch("cast of Shadow Bolt") do bolts = bolts + 1 end
end
assertEq(bolts, 2, "two Shadow Bolts landed in the recording")
STATE.who = {}
clear()
end

step("an eighth real fight: a paladin's blocks give Shield Specialization's mana")
-- tests/real_fight8.txt (1.41.0, the author's Protection paladin, every amount hidden): six blocks
-- (901.84, 902.10, 903.82, 904.16, 908.16, 920.18) and not one mana line from the game, no
-- UNIT_COMBAT ENERGIZE and no combat log line near any of them. Until 1.41.1 the talent's mana
-- waited for an ENERGIZE, so it never showed. The talent gives mana at most once every 3 seconds:
-- the blocks at 901.84, 908.16 and 920.18.
do
local GAME = getmetatable(_G).__index
local powerType = GAME.UnitPowerType
GAME.UnitPowerType = function() return 0, "MANA" end
STATE.class = "PALADIN"
STATE.spellNames[20150] = "Shield Specialization"
STATE.spellNames[20925], STATE.spellNames[1292851] = "Holy Shield", "Lightning Bolt"
STATE.knownSpells[20150] = true
BT.db.inPower = true
local mana = {}
local realEmit = BT.Emit
BT.Emit = function(self, area, text, ...)
    if type(text) == "string" and text:find("Mana", 1, true) then mana[#mana + 1] = text end
    return realEmit(self, area, text, ...)
end
local function fight()
    freshFight()
    BT.lastBlock, BT.shieldSpecAt, BT.energizeAt, BT.manaRise = nil, nil, nil, nil
    mana = {}
    replay("real_fight8.txt")
    return mana
end
-- Forever hides your mana, and the most you can have too: the talent's 4%
STATE.mana, STATE.manaMax, STATE.manaHidden, STATE.manaMaxHidden = 600, 1000, true, true
local got = fight()
assertEq(#got, 3, "one Shield Specialization per 3 seconds of blocks: " .. table.concat(got, " | "))
assertEq(got[1], "+4% Mana Shield Specialization", "both hidden: it says 4%")
-- Only your mana hidden: 4% of the most
STATE.manaMaxHidden = nil
got = fight()
assertEq(#got, 3, "the same three blocks")
assertEq(got[1], "+40 Mana Shield Specialization", "4% of 1000 mana")
-- Your mana can be read, and the bar didn't move (full, or rank 1's chance missed): nothing
STATE.manaHidden = nil
got = fight()
assertEq(#got, 0, "no rise, no mana shown: " .. table.concat(got, " | "))
-- The bar rose at the block: that rise
local blocks, gaveAt = 0, nil
local onCombat = BT.OnUnitCombat
BT.OnUnitCombat = function(self, unit, action, ...)
    local r = onCombat(self, unit, action, ...)
    if unit == "player" and action == "BLOCK" then
        blocks = blocks + 1
        if not gaveAt or GetTime() - gaveAt >= 3 then   -- (the game's own 3 seconds)
            gaveAt = GetTime()
            STATE.mana = STATE.mana + 37
            BT:OnMana()
        end
    end
    return r
end
STATE.mana = 500
BT.manaSeen = 500
got = fight()
BT.OnUnitCombat = onCombat
assertEq(blocks, 6, "six blocks")
assertEq(got[1], "+37 Mana Shield Specialization", "the bar's own rise")
assertEq(#got, 3, "still once per 3 seconds")
-- Without the talent, a block gives nothing
STATE.knownSpells[20150] = nil
STATE.manaHidden = true
got = fight()
assertEq(#got, 0, "no talent, no mana")
-- The game's own ENERGIZE beside a block is shown once, not twice
STATE.knownSpells[20150] = true
clear()
BT.lastBlock, BT.shieldSpecAt, BT.energizeAt, mana = nil, nil, nil, {}
Advance(5)
fire("UNIT_COMBAT", "player", "BLOCK", "", 0, 1)
Advance(0.1)
fire("UNIT_COMBAT", "player", "ENERGIZE", "", 40, 1)
Advance(0.6)
assertEq(#mana, 1, "one line: " .. table.concat(mana, " | "))
assertEq(mana[1], "+40 Mana Shield Specialization", "the game's own amount")
BT.Emit = realEmit
STATE.knownSpells[20150] = nil
STATE.manaHidden, STATE.manaMaxHidden, BT.manaSeen = nil, nil, nil
STATE.mana, STATE.manaMax = 1000, 1000
GAME.UnitPowerType = powerType
BT.db.inPower = false
BT.lastBlock, BT.shieldSpecAt, BT.energizeAt, BT.manaRise = nil, nil, nil, nil
STATE.class = "DRUID"
STATE.who = {}
clear()
end

step("a ninth real fight: a hunter shooting, with a pet and hawks on the same mob")
-- tests/real_fight9.txt (1.42.0, GitHub #41, every amount hidden)
do
STATE.class = "HUNTER"
STATE.spellNames[75], STATE.spellNames[1293525], STATE.spellNames[20901] = "Auto Shot", "Summon Hawk", "Aimed Shot"
STATE.spellNames[14319] = "Aspect of the Hawk"
local function fight()
    freshFight()
    BT.flying, BT.hawks, BT.swings, BT.hands, BT.swungAt, BT.meleeAt = nil, nil, nil, nil, nil, nil
    BT:RemakeSpellLists()
    BT.db.debug, BT.recorded = true, {}
    local out = replay("real_fight9.txt", nil, function(who, target) who.pettarget = target end)
    local verdicts = {}
    for _, r in ipairs(BT.recorded) do
        local at, v = r:match("^%s*([%d%.]+)%s+nameplate1 [^:]+: (.+)$")
        if v then verdicts[#verdicts + 1] = v end
    end
    BT.db.debug, BT.recorded = false, nil
    return out, verdicts
end
STATE.pet, STATE.unit.pet = true, { friend = true }
STATE.group = false
fire("GROUP_ROSTER_UPDATE")
-- Until 1.43.0 the pet's blow right after a shot took the shot's name (its dodge at 501.99 was
-- "Auto Shot Dodge", its parry at 505.33 "Aimed Shot Parry") and the shot itself, landing with
-- its line, showed as the pet's. Each of the eight lines in the recording comes with one shot.
local out = fight()
local named, wrong = {}, {}
for _, text in ipairs(out) do
    if not text:find("^%(") then
        named[#named + 1] = text:match("^(.-Shot)") or text:match("^(Summon Hawk)") or text
        if text:find("Dodge") or text:find("Parry") then wrong[#wrong + 1] = text end
    end
end
assertEq(table.concat(named, ", "), "Auto Shot, Summon Hawk, Auto Shot, Auto Shot, Aimed Shot, Summon Hawk, Auto Shot, Auto Shot",
    "every shot with its line named, and nothing else")
assertEq(#wrong, 0, "no dodge or parry (the pet's) named after a shot: " .. table.concat(wrong, ", "))
STATE.pet, STATE.unit.pet = false, nil
STATE.class = "DRUID"
STATE.who = {}
clear()
end

step("a tenth real fight: the same hunter, with the pet's and hawks' lines arriving too")
-- tests/real_fight10.txt (1.43.0, GitHub #41, every amount hidden, SENT lines left out). After the
-- first fight, every shot showed as the pet's: the pet's and hawks' blows, shown as "(Pet)", were
-- also kept as unnamed hits of yours, so thick that every shot's hit seemed on the beat of an
-- unknown tick (OnUnnamedBeat) and lost its name.
do
STATE.class = "HUNTER"
STATE.spellNames[75], STATE.spellNames[1293525], STATE.spellNames[20901] = "Auto Shot", "Summon Hawk", "Aimed Shot"
STATE.spellNames[14323] = "Hunter's Mark"
STATE.pet, STATE.unit.pet = true, { friend = true }
STATE.group = false
fire("GROUP_ROSTER_UPDATE")
freshFight()
BT.flying, BT.hawks, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed = nil, nil, nil, nil, nil, nil, nil
BT:RemakeSpellLists()
-- (the recording starts mid-fight: you'd been shooting already)
local out = replay("real_fight10.txt", { { at = 0, fn = function() BT.swungAt = GetTime() end } },
    function(who, target) who.pettarget = target end)
local named, pets, glancing = {}, 0, {}
for _, text in ipairs(out) do
    if text:find("^%(") then
        pets = pets + 1
    else
        named[#named + 1] = (text:gsub("%s+$", ""))
    end
end
assertEq(table.concat(named, ", "), "Summon Hawk, Auto Shot, Aimed Shot Miss, Auto Shot, Summon Hawk, Auto Shot, "
    .. "Auto Shot, Aimed Shot, Summon Hawk, Auto Shot, Auto Shot, Auto Shot, Aimed Shot",
    "each shot and hawk dive names one hit")
assertEq(pets, 45, "the rest are the pet's (and hawks')")
-- A glancing blow is a melee auto attack's: never a shot's, even with a line just ahead of it
BT.flying = { { name = "Auto Shot", id = 75, key = "glance-mob", at = GetTime() - 0.4, school = 1, auto = true } }
BT.credits, BT.hiddenSeen = { GetTime() }, true
STATE.unit.glanceMob = { enemy = true, guid = "glance-mob" }
local h = { unit = "glanceMob", key = "glance-mob", kind = "damage", action = "WOUND", flag = "GLANCING", school = 1, time = GetTime() }
assertEq(BT:FlightFor(h), nil, "a glancing blow isn't the shot's")
h.flag = ""
assertEq(BT:FlightFor(h) ~= nil, true, "a plain hit is")
BT.flying, BT.credits, STATE.unit.glanceMob = nil, nil, nil
STATE.pet, STATE.unit.pet = false, nil
STATE.class = "DRUID"
STATE.who = {}
clear()
end

step("an eleventh real fight: the author's cat druid, Rake's bleed with Thorns and the ring stinging back")
-- tests/real_fight11.txt (1.47.2, the author's druid, every amount hidden, SENT lines left out). Rake's
-- ticks come with no line on his game, while Thorns' and the Spiked Shell Band's lines keep coming.
-- Until 1.47.2 a shield's line landing in the frame of a hit on Rake's beat was counted as Rake's
-- tick coming with its line (BT.tickLines); after two, Rake's beat named nothing for the rest of the
-- session. In game every tick showed as a plain white hit, the last one (127.28, no swing near it)
-- turned away as "no line of yours with it".
do
STATE.class = "DRUID"
STATE.spellNames[1823], STATE.spellNames[3029], STATE.spellNames[768] = "Rake", "Claw", "Cat Form"
STATE.spellNames[1066], STATE.spellNames[414924] = "Aquatic Form", "Feral Charge (Cat)"
local RING = { name = "Spiked Shell Band", icon = 133345,
    lines = { "Equip: When struck in combat, inflicts 2 Nature damage to the attacker." } }
local function geared()
    STATE.buffs = { { name = "Thorns", spellId = 782 } }
    fire("PLAYER_REGEN_ENABLED")
    STATE.equipped[11] = RING
    fire("PLAYER_EQUIPMENT_CHANGED", 11, true)
end
local function fight()
    freshFight()
    BT.flying, BT.hawks, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed = nil, nil, nil, nil, nil, nil, nil
    geared()
    BT:RemakeSpellLists()
    BT.db.debug, BT.recorded = true, {}
    local out = replay("real_fight11.txt")
    local ticks, zero = {}, nil
    for _, r in ipairs(BT.recorded) do
        -- (times as recorded: the first Rake, dodged, was at 110.80)
        local cast = r:match("^%s*([%d%.]+)%s+nameplate1 [^:]+: cast of Rake$")
        if cast and not zero then zero = tonumber(cast) - 110.80 end
        local at = r:match("^%s*([%d%.]+)%s+nameplate1 [^:]+: tick of Rake$")
        -- (debug times wrap at 1000 seconds: a replay can start just before the wrap)
        if at then ticks[#ticks + 1] = string.format("%.2f", (tonumber(at) - zero) % 1000) end
    end
    BT.db.debug, BT.recorded = false, nil
    local rakes = 0
    for _, text in ipairs(out) do
        if text:find("^Rake") and not text:find("Dodge") then rakes = rakes + 1 end
    end
    return ticks, rakes
end

-- The hits on Rake's beat: 115.59 (3s after the cast at 112.69), then 121.31, 124.34 and 127.28 (from
-- the cast again at 118.26)
local function shift(list) return table.concat(list, " ") end
BT.dots, BT.tickLines = nil, nil
local ticks, rakes = fight()
assertEq(shift(ticks), "115.59 121.31 124.34 127.28", "Rake's ticks named by their beat")
assertEq(rakes, 2 + 4, "on screen: the two Rakes that hit, and four ticks")
-- The debug log's times have three decimals: hits a few milliseconds apart are seen not to be
-- in the same frame (1.47.2, the author's ask)
BT.recorded = {}
BT:Record("x", 123.4567)
assertEq(BT.recorded[1], " 123.457  x", "debug times to the millisecond")
BT.recorded = nil
-- A session's earlier fights: Thorns and the ring answering a blow (a line, two Nature hits) in the
-- frame of a hit on Rake's beat, twice. Their line isn't Rake's tick's: Rake keeps its beat.
freshFight()
geared()
BT.dots, BT.swings, BT.swungAt, BT.tickLines = nil, nil, nil, nil
STATE.unit.rakeMob = { enemy = true, guid = "Creature-0-1-2-3-311-00000R", target = "me" }
STATE.who = { target = "rakeMob", nameplate1 = "rakeMob" }
hidden(356)
cast(1823) wound(30)
for k = 1, 2 do
    Advance(k == 1 and 3 or 2.7)
    wound(12) hidden(356 + k) wound(9, 8) wound(2, 8)
    Advance(0.3) fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1)
end
Advance(2)
assertEq(lines("outgoing")[#lines("outgoing") - 2], "Rake 12", "(each one Rake's tick)")
assert(((BT.tickLines or {}).Rake or 0) < 2, "a shield's lines aren't Rake's ticks' lines")
STATE.unit.rakeMob = nil
BT.dots = nil
ticks, rakes = fight()
assertEq(shift(ticks), "115.59 121.31 124.34 127.28", "after them, Rake's ticks are still named")
-- And a tick on its beat with no line behind it wipes out a line counted for it before
BT.dots, BT.tickLines = nil, { Rake = 1 }
fight()
assertEq((BT.tickLines or {}).Rake, nil, "a tick with no line: this game sends none for Rake's ticks")
-- (on a game that does send them, two in a row still switch its beat off: see "Rake on a game that
-- sends Rake's ticks their lines" above)
BT.tickLines = { Rake = 2 }
BT.dots = nil
ticks = fight()
assertEq(#ticks, 0, "switched off: no tick by its beat alone (what the author saw)")
-- (1.55.0) but only for that fight: the next one starts without what this one counted
fire("PLAYER_REGEN_DISABLED")
assertEq(BT.tickLines, nil, "a new fight forgets the count")
BT.dots = nil
ticks = fight()
assertEq(shift(ticks), "115.59 121.31 124.34 127.28", "and Rake's beat names its ticks again")
fire("PLAYER_REGEN_ENABLED")
BT.dots, BT.tickLines = nil, nil
STATE.equipped[11] = nil
fire("PLAYER_EQUIPMENT_CHANGED", 11, false)
STATE.buffs = {}
STATE.class = "DRUID"
STATE.who = {}
clear()
end

step("a twelfth real fight: a paladin wanding, a party member's white hit on the same mob (GitHub #52)")
-- tests/real_fight12.txt (1.47.2, CaMo1369's report, every amount hidden, SENT lines left out). A
-- paladin wands a mob a party member (the tank, party1) is fighting. The wand's Shoot comes with a
-- swing (SWING 2). Until 1.48.2 that swing vouched for the next physical hit on the target within
-- CREDIT_TIME: the tank's white crit 0.2s later (254.173) showed as the paladin's auto attack, with
-- the weapon's icon. A wand's bolt is never physical, so its swing vouches for none. The tank's hit a
-- moment before (252.854, no swing near it) was already turned away.
do
STATE.class, STATE.group = "PALADIN", true
STATE.spellNames[5019] = "Shoot"
freshFight()
BT.flying, BT.hawks, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed = nil, nil, nil, nil, nil, nil, nil
BT.rangedCastAt, BT.wandCastAt = nil, nil
STATE.equipped[16] = { name = "Mace", icon = 133476, lines = {} }
BT.db.debug, BT.recorded = true, {}
BT.hiddenSeen = true   -- (the lines were on: "no line of yours with it")
local out = replay("real_fight12.txt", nil, function(who)
    who.party1, who.targettarget, who.nameplate1 = "friend", "friend", "friend"
end, { nameplate1 = true })
if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
BT.db.debug, BT.recorded = false, nil
same(out, {})
STATE.equipped[16] = nil
-- A hunter's Auto Shot swing (physical, SWING 2 with its cast) still vouches for its shot
freshFight()
BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.rangedCastAt, BT.wandCastAt = nil, nil, nil, nil, nil, nil, nil
STATE.who.target = "mobA"
STATE.spellNames[75] = "Auto Shot"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-as12", 75)
fire("PLAYER_SWING", 2.8, 2)
assertEq(#BT.swings, 1, "Auto Shot's swing is kept")
-- and a wand's swing that came just before its Shoot is taken back
Advance(2)
fire("PLAYER_SWING", 1.6, 2)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w12", 5019)
assertEq(#BT.swings, 0, "the wand's swing just before its cast: undone")
BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.rangedCastAt, BT.wandCastAt = nil, nil, nil, nil, nil, nil, nil
STATE.class, STATE.group = "DRUID", false
STATE.who = {}
clear()
end

do   -- (the two paladin fights share verdicts)
-- What BattleText named each hit of a replay, by the recording's own time and unit
-- ("421.660 nameplate1" = { "tick of Consecration", ... }), "waiting" verdicts left out. The cast's
-- CAST line sets the clock: castAt is its time in the recording.
local function verdicts(recorded, castAt)
    local offset
    for _, r in ipairs(recorded) do
        local t = r:match("^%s*([%d%.]+)%s+CAST ")
        if t then offset = tonumber(t) - castAt break end
    end
    assert(offset, "the replay's cast is recorded")
    local by, wrap, last = {}, 0, nil
    for _, r in ipairs(recorded) do
        -- (debug times wrap at 1000: carry on past it, as the clock did)
        local any = tonumber(r:match("^%s*([%d%.]+)%s") or "")
        if any then
            if last and any + 500 < last then wrap = wrap + 1000 end
            last = any
        end
        local t, unit, what = r:match("^%s*([%d%.]+)%s+(nameplate%d) %(hidden amount%): (.+)$")
        if t and not what:match("^waiting") then
            local key = ("%.3f %s"):format(tonumber(t) + wrap - offset, unit)
            by[key] = by[key] or {}
            table.insert(by[key], what)
            table.sort(by[key])
        end
    end
    return by
end

step("a thirteenth real fight: a paladin tanking in Consecration with Retribution Aura (xSky7)")
-- tests/real_fight13.txt (1.47.2, xSky7's /btf report, every amount hidden). A paladin alone,
-- Retribution Aura on, tanks two mobs in Consecration. At 421.660 Consecration ticks on both mobs
-- with no line in that frame; three lines come 0.27s later (421.928), with no hit. Until 1.49.4 the
-- two hits were taken for Retribution Aura's answers to the blows on the paladin just before. At
-- 422.664 nameplate1 takes two Holy hits in one frame: Consecration hits a mob once a beat, so one
-- is its tick and the other the aura's answer (the blow on the paladin shows at 423.222). Until
-- 1.49.5 both were named Consecration. The cast isn't in the report: it's put a beat before the ticks
-- at 421.660 and 422.664 (each a second apart). Only what the log proves is checked: the other Holy
-- hits (421.011, 421.799, 423.041, off the beat) can't be told for sure.
do
STATE.class = "PALADIN"
STATE.spellNames[26573] = "Consecration"
freshFight()
BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed, BT.actTimes = nil, nil, nil, nil, nil, nil, nil
BT.recentBlows, BT.sealWait, BT.areaOn = nil, nil, nil
STATE.buffs = { { name = "Retribution Aura", spellId = 10301 } }
fire("PLAYER_REGEN_ENABLED")
BT.db.debug, BT.recorded = true, {}
BT.hiddenSeen, BT.hiddenAt = true, FAKE_TIME + 9   -- (the lines were on: "no line of yours with it")
replay("real_fight13.txt")
Advance(3)
if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
local by = verdicts(BT.recorded, 420.660)
BT.db.debug, BT.recorded = false, nil
local function said(key) return table.concat(by[key] or {}, " / ") end
assertEq(said("421.660 nameplate1"), "tick of Consecration, its line late", "421.660: Consecration, its line late")
assertEq(said("421.660 nameplate2"), "tick of Consecration, its line late", "421.660: on both mobs")
assertEq(said("422.664 nameplate2"), "tick of Consecration", "422.664: Consecration on nameplate2")
local two = by["422.664 nameplate1"] or {}
assertEq(#two, 2, "422.664: two Holy hits on nameplate1")
local ticks = 0
for _, w in ipairs(two) do if w:find("Consecration", 1, true) then ticks = ticks + 1 end end
assertEq(ticks, 1, "one tick of Consecration a mob a beat: " .. said("422.664 nameplate1"))
-- A blow on you and a Holy hit after it with no line, late or not: still the aura's answer
BT.recorded, BT.db.debug = {}, true
STATE.who.target = "mobA"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons13", 26573)
Advance(0.9)   -- (the hit on Consecration's beat)
blow() Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(7), 2)
Advance(0.5)
hidden(40)   -- (a line too late for it)
Advance(1.5)
local why
for _, r in ipairs(BT.recorded) do why = r:match("target %\(hidden amount%\): (shield of .+)$") or why end
assertEq(why, "shield of Retribution Aura", "no line came for it: the aura's answer")
-- A critical Holy hit right after a blow is never the aura's (xSky7: a 194 crit named Retribution Aura)
BT.recorded = {}
Advance(9)
blow() Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", Secret(194), 2)
Advance(1.5)
why = nil
local shielded = false
for _, r in ipairs(BT.recorded) do
    local w = r:match("target %\(hidden amount%\): (.+)$")
    if w and w:find("Retribution Aura", 1, true) then shielded = true end
    if w and not w:match("^waiting") then why = w end
end
assertEq(shielded, false, "a crit isn't a damage shield's: " .. tostring(why))
-- Consecration burning, a blow on you, a Holy hit with no line, then a swing of yours with its
-- line: that line is the swing's, not a late one for the hit (still the aura's answer)
BT.recorded = {}
Advance(5)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons13b", 26573)
Advance(0.9)   -- (the hit on Consecration's beat)
blow() Advance(0.1)
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(7), 2)
Advance(0.2)
fire("PLAYER_SWING", 2.4, 0) hidden(41)
Advance(1.5)
why = nil
for _, r in ipairs(BT.recorded) do why = r:match("target %\(hidden amount%\): (shield of .+)$") or why end
assertEq(why, "shield of Retribution Aura", "a swing's line isn't the hit's")
-- the blow coming just after the hit, while it waited for a line: still the aura's answer
BT.recorded = {}
Advance(1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons13c", 26573)
Advance(1)
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(7), 2)
Advance(0.2)
blow()
Advance(1.5)
why = nil
for _, r in ipairs(BT.recorded) do why = r:match("target %\(hidden amount%\): (shield of .+)$") or why end
assertEq(why, "shield of Retribution Aura", "a blow while it waited: the aura's answer")
BT.db.debug, BT.recorded = false, nil
STATE.buffs = {}
fire("PLAYER_REGEN_ENABLED")
BT.areaOn, BT.recentBlows, BT.sealWait = nil, nil, nil
STATE.class = "DRUID"
STATE.who = {}
clear()
end

step("a fourteenth real fight: Consecration, Retribution Aura and Thorns on two mobs (xSky7)")
-- tests/real_fight14.txt (1.49.4, xSky7's /btf debug, every amount hidden, his SENT line left out).
-- A paladin alone, with Retribution Aura and a druid's Thorns, tanks two mobs in Consecration. Every
-- hit in it is checked. What the log shows:
-- - Consecration ticks each mob once a second from the cast (1.015s after it, then 2.033, 3.042...),
--   each tick with a line, nothing in the cast's frame.
-- - Each blow on him is answered by Thorns (Nature) and the aura (Holy) on that mob in one frame,
--   with ONE line for both, 0.1 to 0.5s before the blow on him shows (ten times).
-- In 1.49.4: when the answers landed with a tick on the same mob (618.378, 620.333) both Holy hits were
-- named Consecration ("6 Consecration (2 hits)" in his screenshot) and the other mob's tick lost its
-- line and went unshown; answers off the beat (616.472, 622.581, 624.576) were named Consecration; in
-- the cast's frame Thorns was named Consecration.
local SHIELDS = "shield of Retribution Aura / shield of Thorns"
local SHIELDS_TICK = "shield of Retribution Aura / shield of Thorns / tick of Consecration"
local TICK = "tick of Consecration"
local expect14 = {
    ["616.345 nameplate1"] = SHIELDS, ["616.472 nameplate2"] = SHIELDS,
    ["617.360 nameplate1"] = TICK, ["617.360 nameplate2"] = TICK,
    ["618.378 nameplate1"] = SHIELDS_TICK, ["618.378 nameplate2"] = TICK, ["618.547 nameplate2"] = SHIELDS,
    ["619.387 nameplate1"] = TICK, ["619.387 nameplate2"] = TICK,
    ["620.333 nameplate1"] = SHIELDS_TICK, ["620.333 nameplate2"] = TICK,
    ["621.335 nameplate1"] = TICK, ["621.335 nameplate2"] = TICK,
    ["622.336 nameplate1"] = SHIELDS_TICK, ["622.336 nameplate2"] = TICK, ["622.581 nameplate2"] = SHIELDS,
    ["623.355 nameplate1"] = TICK, ["623.355 nameplate2"] = TICK,
    ["624.370 nameplate1"] = SHIELDS_TICK, ["624.370 nameplate2"] = TICK, ["624.576 nameplate2"] = SHIELDS,
    ["626.566 nameplate2"] = SHIELDS,
}
-- (alone, as he was; and in a group, where every hit needs a line: the answers' one line covers both)
for _, grouped in ipairs({ false, true }) do
    STATE.class = "PALADIN"
    STATE.spellNames[26573] = "Consecration"
    STATE.group = grouped
    freshFight()
    BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed, BT.actTimes = nil, nil, nil, nil, nil, nil, nil
    BT.recentBlows, BT.sealWait, BT.areaOn, BT.schoolSeen = nil, nil, nil, nil
    STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.db.debug, BT.recorded = true, {}
    replay("real_fight14.txt")
    Advance(3)
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    local by = verdicts(BT.recorded, 616.345)
    BT.db.debug, BT.recorded = false, nil
    local seen = 0
    for key, want in pairs(expect14) do
        assertEq(table.concat(by[key] or {}, " / "), want, key .. (grouped and " (in a group)" or ""))
    end
    for key in pairs(by) do
        seen = seen + 1
        assert(expect14[key], "a hit the log doesn't have: " .. key)
    end
    assertEq(seen, 22, "every frame's hits named")
    STATE.buffs = {} fire("PLAYER_REGEN_ENABLED")
    BT.areaOn, BT.recentBlows, BT.sealWait = nil, nil, nil
    STATE.class, STATE.group = "DRUID", false
    STATE.who = {}
    clear()
end
step("a sixteenth real fight: Backstab and Touch of the Grave in one frame (the author, Undead rogue)")
-- tests/real_fight16.txt (1.55.0, the author's level 13 Undead rogue, every amount hidden, /btf verify on).
-- Backstab from stealth (426.369): the frame holds Backstab's physical hit, then its CAST, then
-- Touch of the Grave's Shadow hit and its heal on him (the game's own line, drawn by /btf verify:
-- "Your Touch of the Grave healed You 0 Shadow (17 Overhealed)"). 1.55.0 named the Shadow hit
-- Backstab (the hit after the cast), showed Backstab's own hit as a white hit, and the heal with
-- no name. No line of his own attacks came at all (his Combat Log filter sends only lines about him).
do
    freshFight()
    STATE.class, STATE.race = "ROGUE", "Scourge"
    for id, name in pairs({ [2589] = "Backstab", [1757] = "Sinister Strike", [6760] = "Eviscerate",
            [1260189] = "Touch of the Grave", [1260201] = "Touch of the Grave" }) do
        STATE.spellNames[id] = name
    end
    BT.db.debug, BT.recorded = true, {}
    replay("real_fight16.txt")
    local by = verdicts(BT.recorded, 410.154)   -- (the first cast: Stealth)
    assertEq(table.concat(by["426.369 nameplate1"] or {}, " / "), "cast of Backstab / proc of Touch of the Grave",
        "Backstab's hit is Backstab's, the Shadow hit is Touch of the Grave's")
    local heal
    for _, r in ipairs(BT.recorded) do
        if r:find("player heal: ", 1, true) and not heal then heal = r:match("player heal: (.+)$") end
    end
    assertEq(heal, "named Touch of the Grave", "and its heal on you is named after it")
    assertEq(table.concat(by["427.880 nameplate1"] or {}, " / "), "cast of Sinister Strike", "Sinister Strike as before")
    assertEq(table.concat(by["429.565 nameplate1"] or {}, " / "), "cast of Eviscerate", "Eviscerate as before")
    BT.db.debug, BT.recorded = false, nil
    STATE.class, STATE.race = "DRUID", nil
    STATE.who = {}
    clear()
end
step("a seventeenth real fight: Rip's tick with its line, a white crit just ahead of it (the author, cat druid)")
-- tests/real_fight17.txt (1.55.1, the author's cat druid with /btf verify, Combat Log on "My actions" at
-- last: his earlier logs were on "What happened to me?", so no line of his own attacks came). Rip's
-- ticks have their lines here ("Your Rip damaged ... 74", #702, every 2s). Rip cast at 254.917: a white
-- crit at 256.674 (its swing's line, "Melee ... 83 (Critical)", came with SWING 0 at 255.891) landed
-- 0.24s ahead of Rip's beat with no line, and was named "tick of Rip" by its beat alone (Rip was in
-- NO_LINE_DOTS, any hit within TICK_SLACK). The real tick at 256.934 ("Your Rip damaged ... 148
-- (Critical)", its line right behind it) was then too close to that "tick" and showed as a white hit.
do
    freshFight()
    STATE.class = "DRUID"
    local namesBefore = {}
    for id, name in pairs({ [1823] = "Rake", [5201] = "Claw", [9493] = "Rip", [6785] = "Ravage",
            [22568] = "Ferocious Bite" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    STATE.buffs = { { name = "Thorns", spellId = 782 } }
    fire("PLAYER_REGEN_ENABLED")
    STATE.equipped[11] = { name = "Spiked Shell Band", icon = 133345,
        lines = { "Equip: When struck in combat, inflicts 2 Nature damage to the attacker." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 11, true)
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    replay("real_fight17.txt")
    local by = verdicts(BT.recorded, 250.511)   -- (the first cast: Rake)
    assertEq(table.concat(by["256.674 nameplate1"] or {}, " / "), "shown",
        "the white crit ahead of Rip's beat is a white hit (in 1.55.1: tick of Rip)")
    assertEq(table.concat(by["256.934 nameplate1"] or {}, " / "), "tick of Rip",
        "Rip's tick with its line right behind it is Rip's (in 1.55.1: shown)")
    for _, at in ipairs({ "258.871", "260.931", "262.890" }) do
        assertEq(table.concat(by[at .. " nameplate1"] or {}, " / "), "tick of Rip", "Rip's tick at " .. at)
    end
    for _, at in ipairs({ "253.552", "256.593", "261.300" }) do
        assertEq(table.concat(by[at .. " nameplate1"] or {}, " / "), "tick of Rake", "Rake's tick at " .. at)
    end
    BT.db.debug, BT.recorded = false, nil
    STATE.equipped[11] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 11, false)
    STATE.buffs = {}
    BT.tickLines = nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end   -- (as the later replays expect)
    STATE.who = {}
    clear()
end
step("an eighteenth real fight: a mage's and a warlock's spells in the frame of your swing (the author, cat druid)")
-- tests/real_fight18.txt (1.59.0, the author's cat druid in a group, Combat Log on "My actions"). A mage
-- (Frost, Fire) and a warlock (Shadow, its heals on party1) hit the same mob. At 240.937 a Frostbolt crit
-- came first in the frame of his SWING and Claw, ahead of both their lines, and took one of them: it
-- showed as his white hit. At 248.054 a Shadow hit did the same with his swing's line. Now the line
-- right behind your swing is the swing's, and the line ahead of your cast's hit is the cast's: no
-- spell's hit takes them.
do
    freshFight()
    STATE.class, STATE.group = "DRUID", true
    local namesBefore = {}
    for id, name in pairs({ [1823] = "Rake", [5201] = "Claw", [6783] = "Prowl" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    fire("PLAYER_REGEN_ENABLED")
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil
    BT.reservedLines, BT.swingLineDue = nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true

    replay("real_fight18.txt", nil, function(who)
        who.party1, who.party2, who.party3, who.partypet1, who.targettarget = "friend", "friend", "friend", "friend", "friend"
        who.nameplate2, who.nameplate4, who.nameplate5, who.nameplate6 = "friend", "friend", "friend", "friend"
    end, { nameplate2 = true, nameplate4 = true, nameplate5 = true, nameplate6 = true })
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    local by = verdicts(BT.recorded, 232.544)   -- (the first cast: Prowl)
    assertEq(table.concat(by["240.937 nameplate3"] or {}, " / "), "cast of Claw / no line of yours with it",
        "the Frostbolt crit in the frame of the swing and Claw isn't yours (in 1.59.0: shown)")
    assertEq(table.concat(by["241.051 nameplate3"] or {}, " / "), "no line of yours with it",
        "nor the Shadow hit right after it, with the swing's line still about")
    assertEq(table.concat(by["248.054 nameplate3"] or {}, " / "), "no line of yours with it",
        "the Shadow hit in the frame of the swing isn't yours (in 1.59.0: shown)")
    assertEq(table.concat(by["248.417 nameplate3"] or {}, " / "), "shown",
        "the swing's blow, with its line still there, is (in 1.59.0 the Shadow hit had taken it)")
    for _, at in ipairs({ "241.388", "243.077", "244.603", "246.690" }) do
        assertEq(table.concat(by[at .. " nameplate3"] or {}, " / "), "shown", "your white hit at " .. at .. ", as before")
    end
    assertEq(table.concat(by["242.311 nameplate3"] or {}, " / "), "cast of Rake", "Rake as before")
    assertEq(table.concat(by["247.520 nameplate3"] or {}, " / "), "cast of Claw / no line of yours with it",
        "Claw as before, the Fire crit with it not yours")
    BT.db.debug, BT.recorded = false, nil
    STATE.class, STATE.group = "DRUID", false
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    STATE.who = {}
    clear()
end
step("a nineteenth real fight: a healer's Wild Growth, and a mob that is its own target (the author, druid in a dungeon)")
-- tests/real_fight19.txt (1.59.0, the author's resto druid in a dungeon group, auto attack on with a
-- staff; party members' and the nameplates' copies of friendly hits left out). Two causes of other
-- players' hits on his target showing as his white hits:
-- 1. Wild Growth (Forever 408120, cast 798.927) ticked on all five of the group each second for 7s,
-- each tick with its line. It wasn't known, so its ticks were "no heal of yours with it" and their
-- lines stood as credits: from 800.851 on (over 6s since his last swing, so WideClaim took any
-- physical hit on the target) every white hit on the target took one and showed.
-- 2. The mob healed itself (800.273) and was its own target: every hit on it came under
-- "targettarget" too. In a dungeon the game hides that token's GUID and UnitIsUnit, so it wasn't
-- known for the same mob, and the splash rule showed it again "with your hit" ("281 281").
do
    freshFight()
    STATE.class, STATE.group, STATE.restrictedMap = "DRUID", true, true
    local namesBefore = {}
    for id, name in pairs({ [8910] = "Rejuvenation", [408120] = "Wild Growth" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    fire("PLAYER_REGEN_ENABLED")
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil
    BT.reservedLines, BT.swingLineDue, BT.healLineDue, BT.areaOn = nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    STATE.hiddenGuids = { targettarget = true }   -- (hidden for a unit's target in a dungeon)
    -- (the replay leaves SENT out: who each Rejuvenation went to, from its ticks' beat)
    local function sentTo(name)
        return function() fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s-" .. GetTime(), 8910) end
    end
    replay("real_fight19.txt", { { at = 794.746, fn = sentTo("Mate2") }, { at = 800.656, fn = sentTo("Mate1") } },
            function(who, target)
        for i = 1, 4 do
            STATE.unit["mate" .. i] = STATE.unit["mate" .. i] or { enemy = false, guid = "Player-5555-0MATE0" .. i, name = "Mate" .. i }
            who["party" .. i] = "mate" .. i
        end
        who.targettarget = target   -- (the mob, its own target)
        for _, id in pairs(who) do   -- (the mobs are on the tank, not on you)
            if STATE.unit[id] and STATE.unit[id].enemy then STATE.unit[id].target = "mate1" end
        end
    end)
    STATE.hiddenGuids = nil
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    -- (by the recording's time and any unit; the first CAST, Rejuvenation at 794.746, sets the clock)
    local by, offset = {}, nil
    for _, r in ipairs(BT.recorded) do
        local t = r:match("^%s*([%d%.]+)%s+CAST ")
        if t then offset = tonumber(t) - 794.746 break end
    end
    for _, r in ipairs(BT.recorded) do
        local t, unit, what = r:match("^%s*([%d%.]+)%s+(%S+) %(hidden amount%): (.+)$")
        if t and not what:match("^waiting") then
            local key = ("%.3f %s"):format(tonumber(t) - offset, unit)
            by[key] = by[key] or {}
            table.insert(by[key], what)
            table.sort(by[key])
        end
    end
    local function on(at, unit) return table.concat(by[at .. " " .. unit] or {}, " / ") end
    for _, at in ipairs({ "800.851", "800.998", "801.082", "801.949", "802.384", "802.726", "803.066",
            "804.071", "804.951", "805.218" }) do
        assertEq(on(at, "nameplate3"), "no line of yours with it",
            "a party member's hit on the target during Wild Growth isn't yours (in 1.59.0: shown) at " .. at)
        assertEq(on(at, "targettarget"), "", "nor shown again under targettarget at " .. at)
    end
    assertEq(on("800.075", "nameplate3"), "no line of yours with it",
        "a miss 0.14s after Wild Growth ticked on you doesn't take that tick's line (in 1.59.0: shown)")
    assertEq(on("792.113", "nameplate3"), "shown", "your own white hit, as before")
    assertEq(on("794.837", "nameplate3"), "no line of yours with it / shown", "your own white hit, as before")
    assertEq(on("803.223", "nameplate3"), "shown", "your own white hit after your swing at 803.189")
    for _, at in ipairs({ "799.933", "800.936", "802.930", "803.923", "805.934" }) do
        for _, unit in ipairs({ "party1", "party2", "party3", "party4" }) do
            local got = on(at, unit)
            assertEq(got == "tick of Wild Growth" or got == "tick of Rejuvenation", true,
                "Wild Growth's tick on " .. unit .. " at " .. at .. " (got " .. got .. ")")
        end
    end
    local named = 0
    for _, r in ipairs(BT.recorded) do
        if r:find("player heal: named Wild Growth", 1, true) then named = named + 1 end
    end
    assertEq(named, 7, "Wild Growth's seven ticks on you are named")
    BT.db.debug, BT.recorded = false, nil
    STATE.class, STATE.group, STATE.restrictedMap = "DRUID", false, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    STATE.who = {}
    clear()
end
step("a twentieth real fight: Seal of Light's heals (a prot paladin, GitHub #88)")
-- tests/real_fight20.txt (1.62.0, a prot paladin's /btf debug, "My actions"): Seal of Light cast at
-- 778.450, judged at 780.078 and 797.985. Six heals on you, each in the frame of a swing of yours
-- (PLAYER_SWING) or of Holy Strike's cast, with a heal line; in the game they showed as Thrill of
-- Adventure or with no name. Its 30s ran out at 808.450, so the heal at 810.073 is the Judgement's;
-- the second heal in that frame (with a Shadow hit) isn't another one.
do
    freshFight()
    STATE.class, STATE.group = "PALADIN", false
    local namesBefore = {}
    for id, name in pairs({ [20347] = "Seal of Light", [20165] = "Seal of Light", [20271] = "Judgement",
            [20927] = "Holy Shield", [5569] = "Holy Strike", [20185] = "Judgement of Light" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.swungAt, BT.meleeAt, BT.unnamed, BT.hands = nil, nil, nil, nil, nil, nil
    BT.seal, BT.lightJudged, BT.lightHealAt, BT.lastCast = nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    local heals = {}
    local recordWas = BT.Record
    BT.Record = function(self, text, ...)
        if type(text) == "string" and text:find("player heal: ", 1, true) then
            heals[#heals + 1] = text:match("player heal: (.*)$")
        end
        return recordWas(self, text, ...)
    end
    replay("real_fight20.txt")
    BT.Record = recordWas
    assertEq(table.concat(heals, " / "), "named Seal of Light / named Seal of Light / named Seal of Light / "
        .. "named Seal of Light / named Judgement of Light / no cast of yours with it",
        "Seal of Light's heals named, each with your swing or strike (GitHub #88)")
    STATE.class = "DRUID"
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.seal, BT.lightJudged = nil, nil
    STATE.who = {}
    clear()
end
step("a twenty-first real fight: an Undead priest's wand, Touch of the Grave beside Thrill of Adventure")
-- tests/real_fight21.txt (1.63.1, the author's Undead shadow priest, /btf debug, "My actions" coloured by
-- kind). Shadow Word: Pain, then the wand (Shoot, Arcane). The game's own combat log file of his other
-- fights that day: Touch of the Grave's hit and heal (SPELL_DAMAGE + SPELL_HEAL) land with the hit that
-- set it off, a Shoot or Shadow Word: Pain, and Thrill of Adventure's heals are SPELL_PERIODIC_HEAL,
-- five, 2s apart. Their lines: the racial's heal a "heal" line (|Ky14|k, |Ky39|k), Thrill's a "hot"
-- line (|Ky9|k, |Ky24|k), every time.
-- 915.938: a Shoot's hit, the racial's Shadow hit and its heal (|Ky39|k, the same line as the named
-- racial heal at 932.361) came 1.68s after Thrill's heal at 914.258, inside Thrill's beat slack, so the
-- heal was taken for Thrill's, the Shadow hit showed with no name, and Thrill's real heal at 916.253
-- was then off its beat ("no cast of yours"). And the wand's three misses (921.833, 937.002, 948.375,
-- each a Shoot cast with no hit of its own, MISS school 1, no line) were dropped.
do
    freshFight()
    STATE.class, STATE.race, STATE.group = "PRIEST", "Scourge", false
    local namesBefore = {}
    for id, name in pairs({ [594] = "Shadow Word: Pain", [5019] = "Shoot",
            [1260189] = "Touch of the Grave", [1260201] = "Touch of the Grave" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT:RemakeSpellLists()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    BT.flying, BT.swings, BT.swungAt, BT.thrill, BT.graveHeal, BT.graveHit, BT.healLineAt = nil, nil, nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    local heals = {}
    local recordWas = BT.Record
    BT.Record = function(self, text, ...)
        if type(text) == "string" and text:find("player heal: ", 1, true) then
            heals[#heals + 1] = text:match("player heal: (.*)$")
        end
        return recordWas(self, text, ...)
    end
    replay("real_fight21.txt")
    BT.Record = recordWas
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    local by = verdicts(BT.recorded, 898.529)
    local T, G = "named Thrill of Adventure", "named Touch of the Grave"
    assertEq(table.concat(heals, " / "), table.concat({ G, T, T, T, G, T, T, T, T, T, G, T, T,
        T, T, T, T, T }, " / "), "each heal named: the racial's with its hit, Thrill's five after each kill")
    assertEq(table.concat(by["915.938 nameplate2"] or {}, " / "), "cast of Shoot / proc of Touch of the Grave",
        "the Shoot's hit and the racial's Shadow hit in one frame on Thrill's beat")
    assertEq(table.concat(by["898.529 nameplate1"] or {}, " / "), "proc of Touch of the Grave", "the racial with Shadow Word: Pain, as before")
    assertEq(table.concat(by["932.361 nameplate1"] or {}, " / "), "proc of Touch of the Grave", "and again")
    for _, at in ipairs({ "921.833 nameplate2", "937.002 nameplate1", "948.375 nameplate1" }) do
        assertEq(table.concat(by[at] or {}, " / "), "cast of Shoot", "the wand's miss at " .. at)
    end
    for _, at in ipairs({ "926.873 nameplate2", "960.443 nameplate2", "961.810 nameplate2", "962.481 nameplate2" }) do
        -- (the replay can't tell a new mob under an old nameplate token the way the game did: dropped either way)
        local v = table.concat(by[at] or {}, " / ")
        assertEq(v == "not your fight" or v == "no line of yours with it", true, "someone else's hit, not shown: " .. at .. " (" .. v .. ")")
    end
    -- In a group a miss on your mob could be anyone's: the wand's misses stay unshown there
    freshFight()
    STATE.group = true
    BT.flying, BT.thrill, BT.graveHeal, BT.graveHit, BT.healLineAt = nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, true
    replay("real_fight21.txt")
    by = verdicts(BT.recorded, 898.529)
    for _, at in ipairs({ "921.833 nameplate2", "937.002 nameplate1", "948.375 nameplate1" }) do
        assertEq(table.concat(by[at] or {}, " / ") ~= "cast of Shoot", true, "in a group, not the wand's: " .. at)
    end
    STATE.group = false
    mine.settings, mine.colors = nil, nil
    BT:ReadKindPalette()
    BT.Record = recordWas
    STATE.class, STATE.race = "DRUID", nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT:RemakeSpellLists()
    BT.thrill, BT.graveHeal, BT.graveHit, BT.flying = nil, nil, nil, nil
    STATE.who = {}
    clear()
end
step("a twenty-second real fight: a paladin's shield spike and Aegis answering his blocks (GitHub #92)")
-- tests/real_fight22.txt (1.63.1, atdoig's paladin, /btf verify, Seal of Fury, Retribution Aura, a
-- druid's Thorns). He wears Aegis of the Scarlet Commander ("Equip: Deals 13 to 15 Holy damage every
-- time you block.", its spell 1293539 Scarlet Retribution) with an Iron Shield Spike on it (enchant 43,
-- its hit spell 9784). His verify window, at each of his three blocks (177.095, 181.159, 187.126):
-- "Your Scarlet Retribution hit Syndicate Footpad 13 Holy." and "Your Iron Shield Spike hit Syndicate
-- Footpad 9 Physical.", both in one frame 0.35s ahead of the BLOCK on him (176.747, 180.797,
-- 186.774), no swing or cast of his in it. 1.63.1 named the Holy hit Seal of Fury and showed the
-- Physical one as a plain white hit.
do
    freshFight()
    STATE.class = "PALADIN"
    local namesBefore = {}
    for id, name in pairs({ [20419] = "Seal of Fury", [20925] = "Holy Shield", [2495] = "Holy Strike",
            [20271] = "Judgement", [1293539] = "Scarlet Retribution", [9784] = "Iron Shield Spike",
            [3564] = "Mining", [6603] = "Attack", [26573] = "Consecration" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT.periodic, BT.seals = nil, nil
    BT:RemakeSpellLists()
    STATE.equipped[17] = { id = 7726, name = "Aegis of the Scarlet Commander", icon = 134951, enchant = 43,
        lines = { "Equip: Deals 13 to 15 Holy damage every time you block." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 17, true)
    assertEq(#BT.blockShields, 2, "two things on the shield hit back when you block")
    assertEq(BT.blockShields[1].name .. " " .. BT.blockShields[1].school, "Scarlet Retribution 2", "the Aegis, by its item ID")
    assertEq(BT.blockShields[2].name .. " " .. BT.blockShields[2].school, "Iron Shield Spike 1", "the spike, by its enchant")
    local report = BT:ReportGear()
    assert(table.concat(report, "\n"):find("when you block: Iron Shield Spike (enchant 43)", 1, true), "/btf gear says so")
    BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed, BT.actTimes = nil, nil, nil, nil, nil, nil, nil
    BT.recentBlows, BT.sealWait, BT.blockWait, BT.areaOn, BT.schoolSeen = nil, nil, nil, nil, nil
    -- (in a group, as his log shows: Thorns' and the aura's answers, with no line, were "no line of yours with it")
    STATE.group = true
    STATE.buffs = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.db.debug, BT.recorded = true, {}
    replay("real_fight22.txt")
    Advance(3)
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    local by = verdicts(BT.recorded, 133.442)   -- (its first cast: Mining)
    BT.db.debug, BT.recorded = false, nil
    local ANSWER = "answer to your block: Iron Shield Spike / answer to your block: Scarlet Retribution"
    for _, at in ipairs({ "176.747", "180.797", "186.774" }) do
        assertEq(table.concat(by[at .. " nameplate2"] or {}, " / "), ANSWER, "his block at " .. at .. ": the Aegis and the spike")
    end
    -- (Seal of Fury's hits with his swing are still the seal's)
    for _, at in ipairs({ "164.332", "166.489", "170.935", "175.192" }) do
        local v = table.concat(by[at .. " nameplate2"] or {}, " / ")
        assertEq(v:find("seal of Seal of Fury", 1, true) ~= nil, true, "the seal with his swing at " .. at .. " (" .. v .. ")")
    end
    -- With the Aegis and the spike on, and without: only his blocks' frames change. And xSky7's
    -- Consecration fight (real_fight14.txt: Thorns and Retribution Aura answering ten blows, Holy hits
    -- with no swing near, the aura's with a line) with the same shield on: nothing changes, the
    -- aura's answers waiting for a block are still named as the blow lands (BlockWaitBlow).
    local function run(file, castAt, blocks, buffs)
        BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed, BT.actTimes = nil, nil, nil, nil, nil, nil, nil
        BT.recentBlows, BT.sealWait, BT.blockWait, BT.areaOn, BT.schoolSeen = nil, nil, nil, nil, nil
        BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool = nil, nil, nil, nil, nil
        BT.db.shieldAmounts, BT.shieldCounts, BT.shieldPending = {}, nil, nil
        STATE.buffs = buffs
        fire("PLAYER_REGEN_ENABLED")
        BT:ScanItemShields()
        if not blocks then BT.blockShields = {} end
        BT.db.debug, BT.recorded = true, {}
        replay(file, nil, nil, nil)
        Advance(3)
        local got = verdicts(BT.recorded, castAt)
        BT.db.debug, BT.recorded = false, nil
        return got
    end
    local function changes(before, after)
        local changed = {}
        for key, v in pairs(after) do
            if table.concat(v, " / ") ~= table.concat(before[key] or {}, " / ") then changed[#changed + 1] = key end
        end
        for key in pairs(before) do
            if not after[key] then changed[#changed + 1] = key end
        end
        table.sort(changed)
        return table.concat(changed, ", ")
    end
    local buffs22 = { { name = "Thorns", spellId = 782 }, { name = "Retribution Aura", spellId = 10301 } }
    local before = run("real_fight22.txt", 133.442, false, buffs22)
    local after = run("real_fight22.txt", 133.442, true, buffs22)
    assertEq(changes(before, after), "176.747 nameplate2, 180.797 nameplate2, 186.774 nameplate2",
        "the Aegis and the spike change only his blocks' frames")
    assertEq(table.concat(before["176.747 nameplate2"] or {}, " / "), "seal of Seal of Fury / shown", "(as 1.63.1 had them)")
    before = run("real_fight14.txt", 616.345, false, buffs22)
    after = run("real_fight14.txt", 616.345, true, buffs22)
    assertEq(changes(before, after), "", "xSky7's fight: the same with the Aegis on")
    assertEq(table.concat(after["616.345 nameplate1"] or {}, " / "), "shield of Retribution Aura / shield of Thorns",
        "the aura's answer still named")
    STATE.equipped[17] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
    assertEq(#BT.blockShields, 0, "the shield taken off: nothing answers a block")
    STATE.buffs = {} fire("PLAYER_REGEN_ENABLED")
    BT.areaOn, BT.recentBlows, BT.sealWait, BT.blockWait = nil, nil, nil, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.periodic, BT.seals = nil, nil
    BT:RemakeSpellLists()
    STATE.class, STATE.group = "DRUID", false
    STATE.who = {}
    clear()
end
step("a twenty-fifth real fight: a warrior's Mithril Shield Spike answering his blocks (GitHub #85)")
-- tests/real_fight25.txt (timeba's warrior tank, /btf debug, "My actions", a Mithril Shield Spike on
-- his shield). The game's line for it: "Your Mithril Shield Spike hit Plaguebat 18 Physical." From
-- 188.666 on he only blocks (no swing, no cast): every 2s a Physical hit on his mob with its own
-- "direct" line, 0.30-0.67s ahead of a BLOCK on him, and none ahead of a blow that wasn't blocked
-- (199.390 hit, 201.389 dodge, 205.398 miss). Each showed as a white hit with the weapon icon.
do
    freshFight()
    STATE.class = "WARRIOR"
    local namesBefore = {}
    for id, name in pairs({ [9782] = "Mithril Shield Spike", [2565] = "Shield Block", [2687] = "Bloodrage",
            [6603] = "Attack" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT.periodic, BT.seals = nil, nil
    BT:RemakeSpellLists()
    local function run(spike)
        STATE.equipped[17] = spike and { id = 6214, name = "Heavy Copper Shield", icon = 134955, enchant = 463, lines = {} } or nil
        fire("PLAYER_EQUIPMENT_CHANGED", 17, spike and true or false)
        BT.flying, BT.swings, BT.hands, BT.swungAt, BT.meleeAt, BT.unnamed, BT.actTimes = nil, nil, nil, nil, nil, nil, nil
        BT.recentBlows, BT.sealWait, BT.blockWait, BT.areaOn, BT.schoolSeen = nil, nil, nil, nil, nil
        BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool = nil, nil, nil, nil, nil
        fire("PLAYER_REGEN_ENABLED")
        BT.db.debug, BT.recorded = true, {}
        -- (no nameplates in his log: his target, a second mob under softinteract that dies at 181.330,
        -- and after his target dies at 186.174 the next one, under target and softenemy)
        for _, id in ipairs({ "w25a", "w25b", "w25c" }) do
            STATE.unit[id] = { enemy = true, guid = "Creature-0-1-2-3-425-" .. id, target = "me" }
        end
        local out = replay("real_fight25.txt", nil, function(who)
            local mob = STATE.unit.w25a.dead and "w25b" or "w25a"
            who.target, who.softenemy, who.softinteract = mob, mob, "w25c"
        end)
        Advance(3)
        if os.getenv("DUMP25") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
        BT.db.debug, BT.recorded = false, nil
        for _, id in ipairs({ "w25a", "w25b", "w25c" }) do STATE.unit[id] = nil end
        return out
    end
    local after = run(true)
    assertEq(#BT.blockShields, 1, "the spike on his shield hits back when he blocks")
    assertEq(BT.blockShields[1].name .. " " .. BT.blockShields[1].school, "Mithril Shield Spike 1", "known by its enchant (463)")
    assert(table.concat(BT:ReportGear(), "\n"):find("when you block: Mithril Shield Spike (enchant 463)", 1, true), "/btf gear says so")
    local before = run(false)
    local function spikes(out)
        local n = 0
        for _, text in ipairs(out) do
            if tostring(text):find("Mithril Shield Spike", 1, true) then n = n + 1 end
        end
        return n
    end
    -- (the last one, at 212.754, has no block in the log: it ends there)
    assertEq(spikes(after), 9, "each blocked blow's spike hit named")
    assertEq(spikes(before), 0, "(1.64.0: white hits)")
    -- (nothing else shown or dropped: the last spike hit is still waiting for its block when the log ends)
    assertEq(#after, #before - 1, "nothing else shown or dropped")
    -- Thorium Shield Spike the same way (enchant 1704, its hit 16624)
    STATE.spellNames[16624] = "Thorium Shield Spike"
    STATE.equipped[17] = { id = 6214, name = "Heavy Copper Shield", icon = 134955, enchant = 1704, lines = {} }
    fire("PLAYER_EQUIPMENT_CHANGED", 17, true)
    assertEq(BT.blockShields[1] and (BT.blockShields[1].name .. " " .. BT.blockShields[1].id .. " " .. BT.blockShields[1].school),
        "Thorium Shield Spike 16624 1", "a Thorium Shield Spike, by its enchant (1704)")
    STATE.spellNames[16624] = nil
    STATE.equipped[17] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
    STATE.buffs = {} fire("PLAYER_REGEN_ENABLED")
    BT.areaOn, BT.recentBlows, BT.sealWait, BT.blockWait = nil, nil, nil, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.periodic, BT.seals = nil, nil
    BT:RemakeSpellLists()
    STATE.class = "DRUID"
    STATE.who = {}
    clear()
end
step("a twenty-third real fight: Regrowth's tick just after a Rejuvenation cast (the author, resto druid in a group)")
-- tests/real_fight23.txt (1.63.3, the author's resto druid in a dungeon group, /btf debug, "My actions"
-- coloured by kind; two stretches of it). The game's own combat log file of the same fights: Rejuvenation
-- cast on a friend heals nothing then (SPELL_AURA_APPLIED only), its first tick comes 3s later. Regrowth
-- (cast 79.268 on party1, 249.877 on party4) ticks every 3s. Its ticks at 94.279 (party1, 0.42s after a
-- Rejuvenation cast on them at 93.858) and 258.888 (party4, 0.41s after one at 258.478) were each
-- named "cast of Rejuvenation": a heal on the friend within FRIEND_HEAL_TIME of a cast on them was
-- taken for that cast's own heal.
do
    freshFight()
    STATE.class, STATE.group, STATE.restrictedMap = "DRUID", true, true
    local namesBefore = {}
    for id, name in pairs({ [8910] = "Rejuvenation", [9750] = "Regrowth", [408120] = "Wild Growth" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    fire("PLAYER_REGEN_ENABLED")
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil
    BT.reservedLines, BT.swingLineDue, BT.healLineDue, BT.areaOn, BT.friendHeal = nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    STATE.helpful = { [8910] = true, [9750] = true, [408120] = true }   -- (the game calls them helpful)
    -- (the replay leaves SENT out: each cast went to the friend under the mouse)
    local function sentTo(name, id)
        return function() fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s-" .. GetTime(), id) end
    end
    replay("real_fight23.txt", { { at = 77.263, fn = sentTo("Mate1", 9750) }, { at = 93.858, fn = sentTo("Mate1", 8910) },
            { at = 246.267, fn = sentTo("Mate4", 8910) }, { at = 247.868, fn = sentTo("Mate4", 9750) },
            { at = 258.478, fn = sentTo("Mate4", 8910) } },
            function(who, target)
        for i = 1, 4 do
            STATE.unit["mate" .. i] = STATE.unit["mate" .. i] or { enemy = false, guid = "Player-5555-0MATE0" .. i, name = "Mate" .. i }
            who["party" .. i] = "mate" .. i
        end
        STATE.unit.matepet = STATE.unit.matepet or { enemy = false, guid = "Pet-0-5555-0MATEPET", name = "Matepet" }
        who.partypet1 = "matepet"
    end)
    if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
    local by, offset = {}, nil
    for _, r in ipairs(BT.recorded) do
        local t = r:match("^%s*([%d%.]+)%s+CAST ")
        if t then offset = tonumber(t) - 79.268 break end
    end
    for _, r in ipairs(BT.recorded) do
        local t, unit, what = r:match("^%s*([%d%.]+)%s+(%S+) %(hidden amount%): (.+)$")
        if t and not what:match("^waiting") then
            local key = ("%.3f %s"):format(tonumber(t) - offset, unit)
            by[key] = by[key] or {}
            table.insert(by[key], what)
            table.sort(by[key])
        end
    end
    local function on(at, unit) return table.concat(by[at .. " " .. unit] or {}, " / ") end
    assertEq(on("94.279", "party1"), "tick of Regrowth", "Regrowth's tick 0.42s after Rejuvenation's cast (in 1.63.3: cast of Rejuvenation)")
    assertEq(on("258.888", "party4"), "tick of Regrowth", "and again on party4 (in 1.63.3: cast of Rejuvenation)")
    for _, at in ipairs({ "82.280", "85.281", "88.285", "91.271", "97.273" }) do
        assertEq(on(at, "party1"), "tick of Regrowth", "Regrowth's other ticks, as before, at " .. at)
    end
    assertEq(on("96.857", "party1"), "tick of Rejuvenation", "Rejuvenation's first tick, 3s after its cast")
    assertEq(on("100.279", "party1"), "proc of Bloom / tick of Regrowth", "Regrowth's last tick and its Bloom, as before")
    assertEq(on("258.272", "party4"), "proc of Bloom / tick of Rejuvenation", "Rejuvenation's last tick and its Bloom, as before")
    -- Wild Growth (cast 264.807) ticks on everyone each second, right on its beat; Regrowth on party4
    -- 0.07s after it at 267.882 and 270.876 (its last tick, with its Bloom). In 1.63.3 the first heal took
    -- Regrowth's name (0.08s early, inside TICK_SLACK) and the second Wild Growth's, and no Bloom.
    assertEq(on("267.810", "party4"), "tick of Wild Growth", "Wild Growth's tick on its beat (in 1.63.3: tick of Regrowth)")
    assertEq(on("267.882", "party4"), "tick of Regrowth", "Regrowth's tick on its beat (in 1.63.3: tick of Wild Growth)")
    assertEq(on("270.814", "party4"), "tick of Wild Growth", "again (in 1.63.3: tick of Regrowth)")
    assertEq(on("270.876", "party4"), "proc of Bloom / tick of Regrowth",
        "Regrowth's last tick and its Bloom (in 1.63.3: tick of Wild Growth twice)")
    assertEq(on("264.886", "party4"), "tick of Regrowth", "Regrowth's tick just after Wild Growth's cast, as before")
    for _, at in ipairs({ "265.801", "266.808", "268.813", "269.810", "271.810" }) do
        assertEq(on(at, "party4"), "tick of Wild Growth", "Wild Growth's other ticks, as before, at " .. at)
    end
    BT.db.debug, BT.recorded = false, nil
    STATE.class, STATE.group, STATE.restrictedMap = "DRUID", false, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT:RemakeSpellLists()
    BT.friendHeal, BT.dots, STATE.helpful = nil, nil, nil
    STATE.who = {}
    clear()
end
step("a twenty-fourth real fight: heals on you named by their line's kind (the author, druid in a group)")
-- tests/real_fight24.txt (1.63.4, the author's druid in a dungeon group, /btf debug, "My actions" coloured
-- by kind; three stretches). The game's own combat log file of the same fights: every Regrowth here
-- went to the author, its direct heal in the cast's frame with a "heal" line; Rejuvenation heals nothing
-- as it is cast (96 casts in the files, never a heal) and Thorns heals nothing at all; Thrill of
-- Adventure's heals come with "hot" lines, 2s apart, the first ~2s after a kill. In 1.63.4 Thrill's
-- heals were named Regrowth, Rejuvenation or "no cast of yours", and a heal 0.18s after a Thorns cast
-- could be taken for that cast.
do
    freshFight()
    STATE.class, STATE.group = "DRUID", true
    local namesBefore = {}
    for id, name in pairs({ [8910] = "Rejuvenation", [9750] = "Regrowth", [9756] = "Thorns", [5201] = "Claw",
            [1824] = "Rake", [22827] = "Ferocious Bite", [768] = "Cat Form", [6783] = "Prowl" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    fire("PLAYER_REGEN_ENABLED")
    BT:RemakeSpellLists()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local function run()
        BT.flying, BT.swings, BT.swungAt, BT.thrill, BT.graveHeal, BT.graveHit, BT.healLineAt = nil, nil, nil, nil, nil, nil, nil
        BT.healCasts, BT.healKinds, BT.friendHeal, BT.dots = nil, nil, nil, nil
        BT.db.debug, BT.recorded = true, {}
        BT.hiddenSeen = true
        STATE.helpful = { [8910] = true, [9750] = true, [9756] = true }   -- (the game calls them helpful)
        STATE.buffs = { { name = "Thorns", spellId = 9756 } }
        replay("real_fight24.txt")
        local offset, by, wrap, last = nil, {}, 0, nil
        for _, r in ipairs(BT.recorded) do
            local any = tonumber(r:match("^%s*([%d%.]+)%s") or "")
            if any then   -- (debug times wrap at 1000)
                if last and any + 500 < last then wrap = wrap + 1000 end
                last = any
            end
            local c = r:match("^%s*([%d%.]+)%s+CAST 9750")
            if c and not offset then offset = tonumber(c) + wrap - 1085.395 end
            local t, what = r:match("^%s*([%d%.]+)%s+player heal: (.*)$")
            if t and offset then
                local key = ("%.3f"):format(tonumber(t) + wrap - offset)
                by[key] = by[key] or {}
                table.insert(by[key], what)
                table.sort(by[key])
            end
        end
        if os.getenv("DUMP") then
            local keys = {}
            for k in pairs(by) do keys[#keys + 1] = k end
            table.sort(keys)
            for _, k in ipairs(keys) do io.stderr:write("HEAL ", k, " ", table.concat(by[k], " / "), "\n") end
        end
        return by
    end
    local by = run()
    local function on(at) return table.concat(by[at] or {}, " / ") end
    local R, T = "named Regrowth", "named Thrill of Adventure"
    assertEq(on("1085.395"), R, "Regrowth cast on you, as before")
    assertEq(on("1106.343"), R .. " / " .. T, "Regrowth's heal and Thrill's in one frame (in 1.63.4: Regrowth twice)")
    for _, at in ipairs({ "1108.356", "1110.388", "1112.418", "1114.329", "1279.584", "1298.423" }) do
        assertEq(on(at), T, "Thrill's heal at " .. at)
    end
    assertEq(on("1275.597"), T, "Thrill's heal 0.14s before a Rejuvenation cast (Rejuvenation heals nothing as cast)")
    assertEq(on("1277.563"), T, "Thrill's heal 0.18s after a Thorns cast (Thorns heals nothing)")
    assertEq(on("1296.422"), R .. " / " .. T, "Regrowth's last tick and Thrill's heal in one frame (in 1.63.4: Regrowth twice)")
    assertEq(on("1354.676"), R, "Regrowth cast on you while the target was a mob (in 1.63.4: no cast of yours)")
    -- Lines not coloured: no kinds to go by, but still Rejuvenation's and Thorns' casts heal nothing
    freshFight()
    STATE.class, STATE.group = "DRUID", true
    BT.swingLineSeen, BT.swingHitLine, BT.rangedSwings, BT.tickLines, BT.flushing = nil, nil, nil, nil, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    by = run()
    assertEq(on("1275.597") ~= "named Rejuvenation", true, "uncoloured: Rejuvenation's cast heals nothing (" .. on("1275.597") .. ")")
    assertEq(on("1277.563") ~= "named Thorns", true, "uncoloured: nor Thorns' (" .. on("1277.563") .. ")")
    assertEq(on("1085.395"), R, "uncoloured: Regrowth cast on you, as before")
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    STATE.class, STATE.group, STATE.buffs = "DRUID", false, {}
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT:RemakeSpellLists()
    BT.friendHeal, BT.dots, STATE.helpful, BT.healCasts, BT.healKinds = nil, nil, nil, nil, nil
    BT.swingLineSeen, BT.swingHitLine, BT.rangedSwings, BT.thrill, BT.tickLines = nil, nil, nil, nil, nil
    BT.flushing = nil   -- (the replay ends with a flush still due: its timer never runs here)
    STATE.who = {}
    clear()
end
step("a fifteenth real fight: two kills with no kill line (the author, cat druid)")
-- tests/real_fight15.txt (1.51.0 with kill-check debug lines; times past 999.999 carry on from 1000).
-- Two mobs killed alone, nameplates on. Neither kill has a "You killed" line (PARTY_KILL), hidden or
-- not, so the kill sound and "Killing blow!" never came. Kill 1: the last hit (989.066) comes under
-- nameplate1 only, with the mob already dead. Kill 2: the last hit is a Rake tick (1028.562) on a mob
-- that still reads alive; its nameplate goes 0.28s later (1028.841) with it dead. A nameplate going
-- with its mob alive (1023.539) is no kill. That last Rake tick went unshown in 1.51.0 ("no line of
-- yours with it"): no line had come for 12s, so the ticks the game sends no line for weren't looked for.
do
    for _, grouped in ipairs({ false, true }) do
        freshFight()
        STATE.group = grouped
        fire("PLAYER_REGEN_ENABLED")
        BT.killWatch, BT.killedAt = nil, nil
        BT.db.soundKill, BT.db.nKill = true, true
        STATE.sounds = {}
        BT.db.debug, BT.recorded = true, {}
        local said = {}
        local realNotify = BT.Notify
        BT.Notify = function(self, text, ...)
            said[#said + 1] = text
            return realNotify(self, text, ...)
        end
        replay("real_fight15.txt")
        if os.getenv("DUMP") then for _, r in ipairs(BT.recorded) do io.stderr:write(r, "\n") end end
        BT.Notify = realNotify
        -- Kill 2's last Rake tick: the mob had run from him, and no line had come for 12s (only his
        -- ring's and Thrill's ever do). Alone, a tick on its beat is still named with no lines arriving.
        local by = verdicts(BT.recorded, 973.601)
        if not grouped then
            assertEq(table.concat(by["1025.540 nameplate1"] or {}, " / "), "tick of Rake", "kill 2's first tick")
            assertEq(table.concat(by["1028.562 nameplate1"] or {}, " / "), "tick of Rake",
                "kill 2's last tick, 12s after the last line (in 1.51.0: no line of yours with it)")
        end
        local kills = {}
        for _, r in ipairs(BT.recorded) do
            local what = r:match("^%s*[%d%.]+%s+(KILL .+)$")
            if what then kills[#kills + 1] = what end
        end
        local blows = 0
        for _, t in ipairs(said) do if t == "Killing blow!" then blows = blows + 1 end end
        local killSounds = 0
        for _, kit in ipairs(STATE.sounds) do if kit == 50111 then killSounds = killSounds + 1 end end
        if grouped then
            assertEq(#kills, 0, "in a group: no kill check (whose hit it was can't be told)")
            assertEq(blows + killSounds, 0, "and nothing said or heard")
        else
            assertEq(#kills, 2, "both kills found: " .. table.concat(kills, " / "))
            assertEq(kills[1], "KILL nameplate1 (last hit 0.00s before, yours 0.58s before)",
                "kill 1: the last hit finds it dead")
            assert(kills[2]:find("^KILL nameplate1 %(last hit 0%.28s before"), "kill 2: its nameplate going, 0.28s after the Rake tick: " .. kills[2])
            assertEq(blows, 2, "\"Killing blow!\" twice")
            assertEq(killSounds, 2, "the kill sound twice")
        end
        BT.db.debug, BT.recorded = false, nil
        BT.db.soundKill, BT.db.nKill = false, BT.DEFAULTS.nKill
        STATE.group = false
        STATE.who = {}
        clear()
    end
end
step("a killing auto attack: the kill check counts your swing (GitHub #94, shaman)")
-- tests/real_fight26.txt (the reporter's /btf debug, 1.64.0, from the issue). The killing swing at
-- 517.712 (SWING 0 and its lines) never gets its UNIT_COMBAT: that comes about 0.4s after a swing,
-- and the mob's nameplate goes dead at 518.005. The last hit that did come was 1.20s before, so the
-- kill check (a hit within 0.5s of the death) stayed quiet: no "Killing blow!", no kill sound.
-- Now a melee swing of yours at your target within 0.5s of the death counts as that hit. In a group
-- still nothing; nor when the dead mob isn't your target (your swings only go at your target).
do
    for _, case in ipairs({ "alone", "grouped", "other target" }) do
        freshFight()
        STATE.group = case == "grouped"
        fire("PLAYER_REGEN_ENABLED")
        BT.killWatch, BT.killedAt = nil, nil
        BT.db.soundKill, BT.db.nKill = true, true
        STATE.sounds = {}
        BT.db.debug, BT.recorded = true, {}
        local said = {}
        local realNotify = BT.Notify
        BT.Notify = function(self, text, ...)
            said[#said + 1] = text
            return realNotify(self, text, ...)
        end
        local away = false
        local happenings = {}
        if case == "other target" then
            happenings[1] = { at = 517.9, fn = function() away = true end }
        end
        replay("real_fight26.txt", happenings, function(who)
            if away then who.target, who.softenemy = nil, nil end
        end)
        BT.Notify = realNotify
        local kills = {}
        for _, r in ipairs(BT.recorded) do
            local what = r:match("^%s*[%d%.]+%s+(KILL .+)$")
            if what then kills[#kills + 1] = what end
        end
        local blows, killSounds = 0, 0
        for _, t in ipairs(said) do if t == "Killing blow!" then blows = blows + 1 end end
        for _, kit in ipairs(STATE.sounds) do if kit == 50111 then killSounds = killSounds + 1 end end
        if case == "alone" then
            assertEq(#kills, 1, "the kill found: " .. table.concat(kills, " / "))
            assert(kills[1]:find("^KILL nameplate1 %(your swing 0%.29s before, yours 1%.20s before%)"),
                "by the swing 0.29s before the nameplate went: " .. tostring(kills[1]))
            assertEq(blows, 1, "\"Killing blow!\" once")
            assertEq(killSounds, 1, "the kill sound once")
        else
            assertEq(#kills, 0, case .. ": no kill check by the swing")
            assertEq(blows + killSounds, 0, case .. ": nothing said or heard")
        end
        BT.db.debug, BT.recorded = false, nil
        BT.db.soundKill, BT.db.nKill = false, BT.DEFAULTS.nKill
        STATE.group = false
        STATE.who = {}
        clear()
    end
end
-- Only a melee swing counts (a shot's swing has its own hit, with its line), and only within 0.5s
do
    freshFight()
    local now = GetTime()
    STATE.unit.killSwing = { enemy = true, guid = "Creature-0-1-2-3-301-00000099" }
    STATE.who = { target = "killSwing", nameplate1 = "killSwing" }
    BT.swungAt, BT.meleeAt = now - 0.3, now - 0.3
    assertEq(BT:KillingSwing("nameplate1", now), now - 0.3, "a melee swing at your target 0.3s before")
    BT.swungAt, BT.meleeAt = now - 0.2, now - 0.45
    assertEq(BT:KillingSwing("nameplate1", now), nil, "a ranged swing after the melee one: the shot is the last swing")
    BT.swungAt, BT.meleeAt = now - 0.6, now - 0.6
    assertEq(BT:KillingSwing("nameplate1", now), nil, "0.6s before is too long")
    BT.swungAt, BT.meleeAt = nil, nil
    STATE.unit.killSwing = nil
    STATE.who = {}
    clear()
end
-- A Holy hit on Consecration's beat with no line (none late either), a blow on you just before it that
-- another answer already had, and a blow after it: the aura's answer to that one (in 1.49.4 it was
-- named Consecration at once: 616.472 in his log)
do
    STATE.class = "PALADIN"
    freshFight()
    BT.recentBlows, BT.sealWait, BT.areaOn, BT.actTimes = nil, nil, nil, nil
    STATE.buffs = { { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.hiddenSeen, BT.hiddenAt = true, GetTime()
    BT.db.debug, BT.recorded = true, {}
    STATE.who.target = "mobA"
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons14", 26573)
    Advance(0.5) blow()
    Advance(0.1)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(7), 2)   -- (off the beat: the aura's, that blow's)
    Advance(0.4)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(8), 2)   -- (on the beat, no line)
    Advance(0.5) blow()                                         -- (its blow)
    Advance(1.5)
    local named = {}
    for _, r in ipairs(BT.recorded) do
        local what = r:match("target %\(hidden amount%\): (.+)$")
        if what and not what:match("^waiting") then named[#named + 1] = what end
    end
    assertEq(table.concat(named, " / "), "shield of Retribution Aura / shield of Retribution Aura",
        "the later blow's answer, not a tick")
    BT.db.debug, BT.recorded = false, nil
    STATE.buffs = {} fire("PLAYER_REGEN_ENABLED")
    BT.areaOn, BT.recentBlows, BT.sealWait = nil, nil, nil
    STATE.class = "DRUID"
    STATE.who = {}
    clear()
end
end

step("lines scroll, keep their distance and go away")
log(hit("Claw", 16827, 50))
log(hit("Bite", 17253, 60))
log(hit("Rake", 1822, 70))
local act = BT.areas.outgoing.active
assert(act[2].start > act[1].start and act[3].start > act[2].start, "each line starts after the one before")
Advance(1)
assert(act[1].__pos[2] < 0, "moving down")
assert((act[1].__pos[1] - act[1].edgeX) > 0, "bowing outward")
BT.db.outCurved = false
Advance(0.1)
assertEq((act[1].__pos[1] - act[1].edgeX), 0, "straight when curves are off")
BT.db.outCurved = true
local downY = act[1].__pos[2]
BT.db.outScrollUp = true
BT:Animate(GetTime())
local upY = act[1].__pos[2]
assert(upY < downY, "scrolling up: the line starts low in its area")
Advance(0.5)
assert(act[1].__pos[2] > upY, "and moves up")
assert((act[1].__pos[1] - act[1].edgeX) > 0, "still bowing outward")
-- Each area has its own: Outgoing up, Incoming down
local out = BT:Emit("outgoing", "5", { 1, 1, 1 })
local inc = BT:Emit("incoming", "-30", { 1, 1, 1 })
Advance(0.5)
assert(inc.__pos[2] > -BT:AreaHeight(BT.areas.incoming) / 2, "Incoming still scrolls down from the top")
assert(out.__pos[2] < -BT:AreaHeight(BT.areas.outgoing) / 2, "while Outgoing scrolls up from the bottom")
BT.db.inCurved = false
Advance(0.1)
assertEq((inc.__pos[1] - inc.edgeX), 0, "Incoming straight")
assert((out.__pos[1] - out.edgeX) > 0, "Outgoing still curved")
BT.db.inCurved, BT.db.outScrollUp = true, false
Advance(5)
assertEq(#BT.areas.outgoing.active, 0, "gone after their time")
-- A burst of different things at once: nothing waits long, and no two lines
-- start closer together than a line's height
local function spacing(area)
    local a = BT.areas[area]
    local speed = BT:AreaHeight(a) / BT:ScrollTime(a)
    local starts = {}
    for _, o in ipairs(a.active) do if not o.sticky then starts[#starts + 1] = { o.start, o.size } end end
    table.sort(starts, function(x, y) return x[1] < y[1] end)
    local closest = math.huge
    for i = 2, #starts do
        closest = math.min(closest, (starts[i][1] - starts[i - 1][1]) * speed - math.max(starts[i][2], starts[i - 1][2]))
    end
    return closest, starts[#starts][1] - GetTime()
end
for i = 1, 12 do log(hit("Spell" .. i, 1000 + i, 5)) end
local closest, wait = spacing("outgoing")
assert(closest >= 1.9, "a burst never puts two lines on top of each other (gap " .. closest .. ")")
assert(wait <= 1.21, "and the newest never waits more than a moment (" .. wait .. ")")
clear()
BT.db.sticky = false
log(hit("Claw", 16827, 50))
log(hit("Bite", 17253, 100, "Physical", "(Critical)"))   -- taller text needs more room
log(hit("Rake", 1822, 70))
closest = spacing("outgoing")
assert(closest >= 1.9, "a bigger line gets a bigger gap on both sides (gap " .. closest .. ")")
BT.db.sticky = true
clear()

---------------------------------------------------------------------------
step("notifications")
fire("PLAYER_REGEN_DISABLED")
assertEq(last("notify"), "+Combat", "entering combat")
fire("PLAYER_REGEN_ENABLED")
assertEq(last("notify"), "-Combat", "leaving combat")
log(real("my kill"))
assertEq(last("notify"), "Killing blow!", "killing blow")
log(real("pet's kill"))
assertEq(#lines("notify"), 3, "the pet's kill isn't yours")
-- Experience is off by default since 1.66.2 (the game's own +XP shows again, GitHub #135), and an
-- older save has it turned off once
assertEq(BT.DEFAULTS.nXP, false, "Experience is off by default")
do
    local old = { fontSize = 20, nXP = true }
    BT:MoveOldSettings(old)
    assertEq(old.nXP, false, "an older save: turned off once")
    old.nXP = true
    BT:MoveOldSettings(old)
    assertEq(old.nXP, true, "turned back on by the player: stays on")
end
STATE.xp = 153
fire("PLAYER_XP_UPDATE")
assertEq(last("notify"), "Killing blow!", "off: no +XP line")
BT.db.nXP = true
STATE.xp = 203
fire("PLAYER_XP_UPDATE")
assertEq(last("notify"), "+50 XP", "experience, once switched on")
STATE.xp, STATE.xpMax = 50, 1200   -- levelled up: 797 to finish the level, 50 into the next
fire("PLAYER_XP_UPDATE")
assertEq(last("notify"), "+847 XP", "experience across a level")
clear()
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|rx2.")
assertEq(last("notify"), "+2 |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r", "your loot")
fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r.")
assertEq(last("notify"), "+1 |cnIQ1:|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r", "the newer way the game colours item links")
fire("CHAT_MSG_LOOT", "You create: |cffffffff|Hitem:2840::::::::20:::::|h[Copper Bar]|h|r.")
assertEq(last("notify"), "+1 |cffffffff|Hitem:2840::::::::20:::::|h[Copper Bar]|h|r", "something you made")
fire("CHAT_MSG_LOOT", "Anduin receives loot: |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r.")
assertEq(#lines("notify"), 3, "someone else's loot isn't shown")
-- Minimum quality (GitHub #53): off (Poor) by default, so everything shows as before
assertEq(BT.db.lootQuality, 0, "all loot shows by default")
BT.db.lootQuality = 2   -- Uncommon: green and up
clear()
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:3300::::::::20:::::|h[Rabbit's Foot]|h|r.")
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|rx2.")
fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r.")
assertEq(#lines("notify"), 0, "grey and white loot hidden at Uncommon (old and new link colours)")
fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:9770::::::::20:::::|h[Green Boots]|h|r.")
assertEq(last("notify"), "+1 |cff1eff00|Hitem:9770::::::::20:::::|h[Green Boots]|h|r", "green shows")
fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ4:|Hitem:9771::::::::20:::::|h[Epic Sword]|h|r.")
assertEq(last("notify"), "+1 |cnIQ4:|Hitem:9771::::::::20:::::|h[Epic Sword]|h|r", "epic shows (newer link)")
STATE.itemClass = { [5056] = 12 }
fire("CHAT_MSG_LOOT", "You receive item: |cffffffff|Hitem:5056::::::::20:::::|h[Quest Thing]|h|r")
assertEq(last("notify"), "+1 |cffffffff|Hitem:5056::::::::20:::::|h[Quest Thing]|h|r", "a white quest item still shows")
STATE.itemClass = nil
-- A link with no colour the addon knows: the game's own quality for the item, and shown if none
STATE.itemQuality = { [7001] = 0, [7002] = 3 }
do local before = #lines("notify")
fire("CHAT_MSG_LOOT", "You receive loot: |cff123456|Hitem:7001::::::::20:::::|h[Odd Grey]|h|r.")
assertEq(#lines("notify"), before, "unknown colour, the game says Poor: hidden")
fire("CHAT_MSG_LOOT", "You receive loot: |cff123456|Hitem:7002::::::::20:::::|h[Odd Blue]|h|r.")
fire("CHAT_MSG_LOOT", "You receive loot: |Hitem:7003::::::::20:::::|h[No Idea]|h.")
assertEq(#lines("notify"), before + 2, "the game says Rare: shown; quality unknown: shown")
STATE.itemQuality = nil
BT.db.lootQuality = 4
fire("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:9772::::::::20:::::|h[Blue Ring]|h|r.")
assertEq(#lines("notify"), before + 2, "blue hidden at Epic")
end
BT.db.lootQuality = 0
clear()
fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:3300::::::::20:::::|h[Rabbit's Foot]|h|r.")
assertEq(#lines("notify"), 1, "back to Poor: grey shows again")
clear()
fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|rx2.")
fire("CHAT_MSG_LOOT", "You receive loot: |cnIQ1:|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r.")
fire("CHAT_MSG_LOOT", "You create: |cffffffff|Hitem:2840::::::::20:::::|h[Copper Bar]|h|r.")
-- Six things looted at once all fit, one under the other
for i = 1, 6 do fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:" .. i .. "::::|h[Thing " .. i .. "]|h|r.") end
closest = spacing("notify")
assert(closest >= 1.9, "a pile of loot doesn't land on one spot (gap " .. closest .. ")")
clear()
-- Money you loot: off by default (its own Money setting), "+1g 25s 30c" when on, in any language
SetGameText("GOLD_AMOUNT", "%d Gold"); SetGameText("SILVER_AMOUNT", "%d Silver"); SetGameText("COPPER_AMOUNT", "%d Copper")
BT.moneyPatterns = nil
BT.db.nMoney = false
fire("CHAT_MSG_MONEY", "You loot 1 Gold, 25 Silver, 30 Copper")
assertEq(#lines("notify"), 0, "money is off unless its setting is on (not the Loot setting)")
BT.db.nMoney = true
fire("CHAT_MSG_MONEY", "You loot 1 Gold, 25 Silver, 30 Copper")
assertEq(last("notify"), "+|cFFFFD7001g|r |cFFC0C0C025s|r |cFFCD7F3230c|r", "money looted, gold silver and copper")
fire("CHAT_MSG_MONEY", "Your share of the loot is 12 Silver.")
assertEq(last("notify"), "+|cFFC0C0C012s|r", "a share of money, silver only")
fire("CHAT_MSG_MONEY", "You loot something odd.")
assertEq(last("notify"), "You loot something odd", "a money line it can't read shows as the game wrote it")
fire("CHAT_MSG_MONEY", Secret("You loot 5 Copper"))
assertEq(last("notify"), "You loot something odd", "a hidden money line is skipped")
SetGameText("GOLD_AMOUNT", "%d골드"); SetGameText("SILVER_AMOUNT", "%d실버"); SetGameText("COPPER_AMOUNT", "%d코퍼")
BT.moneyPatterns = nil
fire("CHAT_MSG_MONEY", "전리품 획득: 2골드 3실버 4코퍼")
assertEq(last("notify"), "+|cFFFFD7002g|r |cFFC0C0C03s|r |cFFCD7F324c|r", "Korean money text")
SetGameText("GOLD_AMOUNT", nil); SetGameText("SILVER_AMOUNT", nil); SetGameText("COPPER_AMOUNT", nil)
BT.moneyPatterns, BT.db.nMoney = nil, false
clear()
fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Your reputation with Stormwind has increased by 25.")
assertEq(last("notify"), "Your reputation with Stormwind has increased by 25", "reputation")
fire("CHAT_MSG_SKILL", Secret("Your skill in Swords has increased to 12."))
assertEq(last("notify"), "Your reputation with Stormwind has increased by 25", "hidden chat lines are skipped")
STATE.spellIcons["First Aid"], STATE.spellIcons[2366], BT.iconCache = 135966, 136065, nil
SetIcons(true)
fire("CHAT_MSG_SKILL", "Your skill in First Aid has increased to 12.")
assertEq(last("notify"), "|T135966:0|t Your skill in First Aid has increased to 12", "a skill up, with its spell's icon")
fire("CHAT_MSG_SKILL", "Your skill in Herbalism has increased to 3.")
assertEq(last("notify"), "|T136065:0|t Your skill in Herbalism has increased to 3", "Herbalism, by its spell's ID")
fire("CHAT_MSG_SKILL", "Your skill in Swords has increased to 12.")
assertEq(last("notify"), "Your skill in Swords has increased to 12", "a skill with no icon")
-- A German client numbers the sentence's parts ("%1$s", "%2$d"): no error, and the icon still found
local englishSkill = SKILL_RANK_UP
SetGameText("SKILL_RANK_UP", "Eure Fertigkeit '%1$s' hat sich auf %2$d erhöht.")
BT.skillPattern = nil
STATE.spellIcons["Erste Hilfe"] = 135966
fire("CHAT_MSG_SKILL", "Eure Fertigkeit 'Erste Hilfe' hat sich auf 101 erhöht.")
assertEq(last("notify"), "|T135966:0|t Eure Fertigkeit 'Erste Hilfe' hat sich auf 101 erhöht", "German: the skill up, with its icon")
SetGameText("SKILL_RANK_UP", englishSkill)
BT.skillPattern, STATE.spellIcons["Erste Hilfe"] = nil, nil
SetIcons(false)
fire("CHAT_MSG_SKILL", "Your skill in First Aid has increased to 13.")
assertEq(last("notify"), "Your skill in First Aid has increased to 13", "icons off")
STATE.spellIcons["First Aid"], STATE.spellIcons[2366], BT.iconCache = nil, nil, nil
clear()
fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Your reputation with Stormwind has increased by 25.")
assertEq(last("notify"), "Your reputation with Stormwind has increased by 25", "hidden chat lines are skipped")
-- Quest objectives (GitHub #135): the game's yellow text, by its type's name; off by default
do
    local names = { [291] = "ERR_QUEST_OBJECTIVE_COMPLETE_S", [292] = "ERR_QUEST_UNKNOWN_COMPLETE", [293] = "ERR_QUEST_ADD_KILL_SII",
        [294] = "ERR_QUEST_ADD_FOUND_SII", [295] = "ERR_QUEST_ADD_ITEM_SII", [296] = "ERR_QUEST_ADD_PLAYER_KILL_SII",
        [169] = "ERR_QUEST_COMPLETE_S", [50] = "ERR_ZONE_EXPLORED" }
    local GAME = getmetatable(_G).__index
    GAME.GetGameMessageInfo = function(kind) return names[kind] end
    local before = last("notify")
    assertEq(BT.DEFAULTS.nQuests, false, "quest objectives are off to start with")
    fire("UI_INFO_MESSAGE", 293, "Boar slain: 3/8")
    assertEq(last("notify"), before, "off: nothing")
    BT.db.nQuests = true
    for kind, text in pairs({ [291] = "Find the camp (Complete)", [292] = "Objective Complete", [293] = "Boar slain: 3/8",
            [294] = "Camp found: 1/1", [295] = "Fractured Elemental Shard: 3/10", [296] = "Players slain: 1/5" }) do
        clear()
        fire("UI_INFO_MESSAGE", kind, text)
        assertEq(last("notify"), text, names[kind])
    end
    clear()
    fire("UI_INFO_MESSAGE", 50, "Discovered: Ruins of Thaurissan")
    fire("UI_INFO_MESSAGE", 169, "The Rise of the Machines completed.")
    fire("UI_INFO_MESSAGE", 7, "a type with no name")
    fire("UI_INFO_MESSAGE", 293, Secret("Boar slain: 4/8"))
    fire("UI_INFO_MESSAGE", Secret(293), "Boar slain: 4/8")
    BT.db.enabled = false
    fire("UI_INFO_MESSAGE", 293, "Boar slain: 5/8")
    BT.db.enabled = true
    assertEq(#lines("notify"), 0, "other messages, hidden ones and BattleText off: nothing")
    GAME.GetGameMessageInfo = nil
    fire("UI_INFO_MESSAGE", 293, "Boar slain: 6/8")
    assertEq(#lines("notify"), 0, "a game that can't name the type: nothing")
    BT.db.nQuests = false
    fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Your reputation with Stormwind has increased by 25.")
end
BT.db.nCombat = false
fire("PLAYER_REGEN_DISABLED")
assertEq(last("notify"), "Your reputation with Stormwind has increased by 25", "combat notifications turned off")
BT.db.nCombat = true
clear()

---------------------------------------------------------------------------
step("pet lines, when the Combat Log's filter includes your pet")
log(real("pet's spell"))
assertEq(#lines("outgoing"), 0, "no pet out: someone else's hit")
STATE.pet = true
log(real("pet's spell"))
assertEq(last("outgoing"), "Bite (Pet) 20", "your pet's hit")
log(real("pet's swing"))
assertEq(last("outgoing"), "(Pet) 20", "your pet's swing")
Advance(1)
log(real("swing at the pet"))
assertEq(#lines("outgoing"), 2, "a hit on your pet isn't your pet's hit")
assertEq(last("outgoing"), "(Pet) 20", "and isn't added to one either")
BT.db.outPet = false
log(real("pet's spell"))
assertEq(#lines("outgoing"), 2, "pet turned off")
BT.db.outPet = true
-- Your pet's heal on you comes with "My actions" + Pet: it doesn't mean the log is giving you
-- other people's heals, so their heals still come from UNIT_COMBAT (BT-016)
do
    local PET = "|Hunit:Pet-0-1-2-3-4-000002:Fluffy Zapsu|hFluffy Zapsu|h"
    BT.fromLog = nil
    log(PET .. " |Hspell:27046:0:SPELL_HEAL|h|cffffffffMend Pet|r|h |Haction:SPELL_HEAL|h|cff7f7f7fhealed|r|h "
        .. ME .. "You|h |cffffffff40|r |cffffffffNature|r. ")
    assertEq(BT.fromLog and BT.fromLog.heal, nil, "a pet's heal on you isn't someone else's heal from the log")
    clear()
    fire("UNIT_COMBAT", "player", "HEAL", "", 55, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+55", "so a priest's heal on you still shows from UNIT_COMBAT")
end
STATE.pet = false
clear()

step("debug: what the game sent, in a box it can be copied from")
SlashCmdList.BATTLETEXTFOREVER("copy")
assert(BT.copyWindow.edit:GetText():find("Nothing recorded yet", 1, true), "nothing to copy before debug is on")
SlashCmdList.BATTLETEXTFOREVER("debug")
log(real("spell"))
log(real("cast"))
fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 58, 1)
fire("UNIT_COMBAT", "player", "WOUND", "", Secret(40), 1)
SlashCmdList.BATTLETEXTFOREVER("copy")
local copied = BT.copyWindow.edit:GetText()
assertEq(BT.copyWindow:IsShown(), true, "the window opens")
assert(copied:find("read    ||Hunit:Player-5555-0ABCDEF1:Abla||hYour||h ||Hspell:16827:0:SPELL_DAMAGE||h", 1, true),
    "a line that was shown, with its links readable")
assert(copied:find("skipped ", 1, true) and copied:find("SPELL_CAST_SUCCESS", 1, true), "and one that wasn't")
assert(copied:find("UNIT_COMBAT player WOUND CRITICAL 58 school", 1, true), "what happened to you, with its school")
assert(copied:find("UNIT_COMBAT player WOUND  (hidden amount)", 1, true), "a hidden amount is named, not read")
local _, newlines = copied:gsub("\n", "")
assertEq(newlines, 3, "one line each")
-- With the text hidden: the token, your casts, and each unit's hit with what became of it
STATE.who.target, STATE.who.nameplate1, STATE.who.party1 = "mobA", "mobA", "friend"
Advance(2)
BT.recorded = {}
log("|Ky7|k")
log(Secret("x"))
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-9", 16827)
fire("UNIT_COMBAT", "target", "WOUND", "", 27, 1)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 27, 1)
fire("UNIT_COMBAT", "party1", "WOUND", "CRITICAL", Secret(9), Secret(1))
fire("UNIT_COMBAT", "target", "ENERGIZE", "", 5, 1)
STATE.group = true
Advance(2)
fire("UNIT_COMBAT", "target", "WOUND", "", 28, 1)
log("|Ky8|k")
fire("UNIT_COMBAT", "target", "WOUND", "", 29, 1)
Advance(0.1)
log("|Ky9|k")
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(31), 1)
BT:FlushHits(true)
STATE.group, STATE.who.party1 = false, nil
BT.db.outDamage = false
log("|Ky10|k")   -- (alone with the lines, a hit needs one of yours too)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
BT:FlushHits(true)
BT.db.outDamage = true
SlashCmdList.BATTLETEXTFOREVER("copy")
copied = BT.copyWindow.edit:GetText()
for _, expect in ipairs({
    "hidden  ||Ky7||k",
    "hidden  (a hidden value)",
    "CAST 16827 Claw",
    "UNIT_COMBAT target WOUND  27 school 1\n",
    "  target 27: cast of Claw",
    "UNIT_COMBAT nameplate1 WOUND  27 school 1: same hit, under another name",
    "UNIT_COMBAT party1 WOUND CRITICAL (hidden amount) school (hidden): not an enemy",
    "UNIT_COMBAT target ENERGIZE  5 school 1: not a hit",
    "UNIT_COMBAT target WOUND  28 school 1\n",
    "  target 28: shown",
    "  target 29: no line of yours with it",
    "  target (hidden amount): shown",
    "  target 30: damage is turned off",
}) do
    assert(copied:find(expect, 1, true), "recorded: " .. expect)
end
STATE.who = {}
SlashCmdList.BATTLETEXTFOREVER("debug")
local recordedSoFar = #BT.recorded
log(real("spell"))
fire("UNIT_COMBAT", "player", "WOUND", "", 5, 1)
assertEq(#BT.recorded, recordedSoFar, "nothing is recorded once debug is off")
BT.recorded = {}
for i = 1, 20501 do BT:Record("line " .. i) end
assertEq(#BT.recorded, 20000, "only the last 20000 are kept: a whole play session")
assertEq(BT.recorded[20000]:match("line %d+"), "line 20501", "the newest ones")
-- Saved with the settings while debug is on (the game writes them at /reload and logout), read
-- back at the next load, so it carries on through a /reload (1.64.0)
BT.db.debug = true
BT.recorded = { " 1.000  one", " 2.000  two" }
fire("PLAYER_LOGOUT")
assertEq(type(BattleTextForeverDB.debugLog) == "table" and #BattleTextForeverDB.debugLog, 2, "debug on: its log saved")
BT.recorded = nil
BT:LoadDebugLog(BattleTextForeverDB.debugLog)
assertEq(BT.recorded and BT.recorded[2], " 2.000  two", "and read back")
BT:LoadDebugLog({ "a", 5, "b" })
assertEq(table.concat(BT.recorded, ","), "a,b", "only lines of text are read back")
do
    local many = {}
    for i = 1, 20010 do many[i] = "l" .. i end
    BT:LoadDebugLog(many)
    assertEq(#BT.recorded .. " " .. BT.recorded[1], "20000 l11", "no more than it keeps")
end
BT.db.debug = false
fire("PLAYER_LOGOUT")
assertEq(BattleTextForeverDB.debugLog, nil, "debug off: no log saved")
BT.recorded = {}
-- /btf report: only what looks wrong, by kind, with a count and an example (the author's logs, 1.40.5)
do
    local list = {
        " 727.35  UNIT_COMBAT player HEAL  (hidden amount) school 1",
        " 727.35    player heal: no cast of yours with it",
        " 729.43    player heal: no cast of yours with it",
        " 737.03  SENT 6785 to target [sent a name]",
        " 737.03  SWING 0",
        " 737.03  UNIT_COMBAT nameplate1 WOUND  (hidden amount) school 1",
        " 737.03  CAST 6785 Ravage",
        " 737.03    nameplate1 (hidden amount): shown",
        " 738.45  CAST 1823 Rake",
        " 738.45  UNIT_COMBAT nameplate1 WOUND BLOCK_REDUCED (hidden amount) school 1",
        " 738.45    nameplate1 (hidden amount): cast of Rake",
        " 738.98    nameplate1 (hidden amount): shown",
        " 740.00  CAST 5215 Prowl",
        " 742.78  CAST 3029 Claw",
        " 742.78    nameplate1 (hidden amount): shown",
        " 742.78    nameplate1 (hidden amount): cast of Claw",
        " 745.10    nameplate1 (hidden amount): nothing came for it: shown",
        " 746.00    party1 120: no heal of yours with it",
    }
    local report = table.concat(BT:BuildReport(list), "\n")
    assert(report:find("== Casts of yours whose hit was shown with no name: 1 ==", 1, true), "Ravage's plain hit is found")
    assert(report:find("Ravage x1", 1, true), "by name")
    assert(not report:find("Rake x", 1, true), "Rake's hit was named: not in it")
    assert(not report:find("Prowl", 1, true), "a cast that hits nothing isn't in it")
    assert(not report:find("Claw x", 1, true), "a swing beside a named Claw isn't in it")
    assert(report:find("== Heals on you with no source: 2 ==", 1, true), "the heals with no source, counted")
    assert(report:find("== Hits that waited for a seal, shield or gear, and nothing came: 1 ==", 1, true), "the hit nothing came for")
    assert(report:find("== Hits turned away for want of a line of yours: 1 ==", 1, true), "the heal turned away")
    assert(report:find("737.03  SWING 0", 1, true), "with the lines around an example")
    assert(not report:find("746.00", 1, true) or report:find("746.00    party1", 1, true), "examples are whole lines")
    local clean = table.concat(BT:BuildReport({ " 738.45  CAST 1823 Rake", " 738.45    nameplate1 30: cast of Rake" }), "\n")
    assert(clean:find("Nothing that looks wrong.", 1, true), "a clean log says so")
    -- Lines as /btf debug records them since 1.47.2 (three decimals): the same report
    local ms = {}
    for i, line in ipairs(list) do
        local t, rest = line:match("^%s*(%d+%.%d+)(  .*)$")
        ms[i] = ("%8.3f"):format(tonumber(t)) .. rest
    end
    local msReport = table.concat(BT:BuildReport(ms), "\n")
    assert(msReport:find("Ravage x1", 1, true), "three-decimal times: Ravage's plain hit is still found")
    assert(msReport:find("== Heals on you with no source: 2 ==", 1, true), "and the rest")
    -- /btf mark: a note in the recorded lines; the report lists each with the lines before it
    local marked = {
        " 100.000  CAST 1823 Rake",
        " 103.500    nameplate1 (hidden amount): shown",
        " 106.000  MARK Rake shown white",
        " 106.400  SWING 0",
        " 120.000  CAST 5215 Prowl",
    }
    local mreport = table.concat(BT:BuildReport(marked), "\n")
    assert(mreport:find("== Your marks: 1 ==", 1, true), "marks are counted")
    assert(mreport:find("Mark 1: Rake shown white", 1, true), "with the note")
    assert(mreport:find("103.500    nameplate1", 1, true) and mreport:find("100.000  CAST 1823", 1, true), "and the lines up to 6s before it")
    assert(mreport:find("106.400  SWING 0", 1, true), "and just after")
    assert(not mreport:find("Prowl", 1, true), "but not long after")
    assert(not mreport:find("Nothing that looks wrong.", 1, true), "a log with a mark isn't clean")
    local debugWas = BT.db.debug
    BT.db.debug, BT.recorded = false, {}
    SlashCmdList.BATTLETEXTFOREVER("mark too early")
    assertEq(#BT.recorded, 0, "with debug off, a mark only says to turn debug on")
    BT.db.debug = true
    SlashCmdList.BATTLETEXTFOREVER("mark  Wrong name here ")
    assert(BT.recorded[#BT.recorded]:find("MARK Wrong name here$"), "/btf mark records the note, trimmed")
    SlashCmdList.BATTLETEXTFOREVER("mark")
    assert(BT.recorded[#BT.recorded]:find("MARK %(no note%)$"), "a mark with no note still records")
    BT.db.debug = debugWas
    BT.recorded = list
    SlashCmdList.BATTLETEXTFOREVER("report")
    assert(BT.copyWindow:IsShown(), "/btf report opens it to copy")
    BT.copyWindow:Hide()
    BT.recorded = {}
end
BT.copyWindow:Hide()
clear()

step("moving and turning off")
SlashCmdList.BATTLETEXTFOREVER("unlock")
assertEq(BT.areas.outgoing.mover:IsShown(), true, "boxes to drag")
-- A click picks a box, and the arrow keys nudge it a pixel at a time (a player's ask, 1.43.0)
do
    local a, pos = BT.areas.outgoing, BT.db.areas.outgoing
    local x0, y0 = pos.x, pos.y
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    local keys = BT.nudgeKeys
    assertEq(BT.selectedArea == a and keys.__keyboard, true, "picked: the keys are listened to")
    assertEq(a.mover.selected[1]:IsShown(), true, "with a gold edge")
    keys.__scripts.OnKeyDown(keys, "RIGHT")
    assertEq(keys.__propagate, false, "an arrow is kept from the game")
    keys.__scripts.OnKeyDown(keys, "UP") keys.__scripts.OnKeyDown(keys, "UP")
    assertEq((pos.x - x0) .. "," .. (pos.y - y0), "1,2", "one pixel a press")
    STATE.shift = true
    keys.__scripts.OnKeyDown(keys, "LEFT")
    STATE.shift = nil
    assertEq(pos.x - x0, -9, "ten with Shift")
    keys.__scripts.OnKeyDown(keys, "W")
    assertEq(keys.__propagate, true, "any other key goes on to the game")
    assertEq((pos.x - x0) .. "," .. (pos.y - y0), "-9,2", "and moves nothing")
    -- another box: that one; the same box again: let go
    BT.areas.incoming.mover.__scripts.OnMouseDown(BT.areas.incoming.mover, "LeftButton")
    assertEq(BT.selectedArea == BT.areas.incoming and not a.mover.selected[1]:IsShown(), true, "another box: picked instead")
    BT.areas.incoming.mover.__scripts.OnMouseDown(BT.areas.incoming.mover, "LeftButton")
    assertEq(tostring(BT.selectedArea) .. " " .. tostring(keys.__keyboard), "nil false", "clicked again: let go, the keys are the game's")
    -- a fight starting lets go before the keys can't be given back (also with BattleText off)
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    BT.db.enabled = false
    fire("PLAYER_REGEN_DISABLED")
    BT.db.enabled = true
    assertEq(tostring(BT.selectedArea) .. " " .. tostring(keys.__keyboard), "nil false", "a fight: let go")
    COMBAT = true
    BLOCKED = {}
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    keys.__scripts.OnKeyDown(keys, "RIGHT")
    assertEq(BT.selectedArea == nil and #BLOCKED, 0, "in a fight a click picks nothing, and nothing protected is touched")
    COMBAT = false
    -- locking lets go
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    SlashCmdList.BATTLETEXTFOREVER("lock")
    assertEq(tostring(BT.selectedArea) .. " " .. tostring(keys.__keyboard), "nil false", "locked: let go")
    pos.x, pos.y = x0, y0
    BT:ApplyAreas()
    SlashCmdList.BATTLETEXTFOREVER("unlock")
end
SlashCmdList.BATTLETEXTFOREVER("lock")
assertEq(BT.areas.outgoing.mover:IsShown(), false, "locked again")
-- GitHub #202 (neshrow): "a transparent grid in the background" and "manually specify x,y coordinates"
do
    local screenWas = UIParent.__size
    UIParent.__size = { 1920, 1080 }
    SlashCmdList.BATTLETEXTFOREVER("unlock")
    local g = BT.grid
    assertEq(g ~= nil and g:IsShown(), true, "unlocked: a grid over the screen")
    local gold, faint = 0, 0
    for _, t in ipairs(g.lines) do
        if t:IsShown() then
            if t.__color and t.__color[4] > 0.3 then gold = gold + 1 else faint = faint + 1 end
        end
    end
    assertEq(gold, 2, "the screen's middle in gold, one line each way")
    assertEq(faint > 10, true, "and faint lines around it: " .. faint)
    BT.db.layoutGrid = false
    BT:ApplyAreas()
    assertEq(g:IsShown(), false, "Grid while moving off: none")
    BT.db.layoutGrid = true
    BT:ApplyAreas()
    assertEq(g:IsShown(), true, "on again")
    local step
    for _, t in ipairs(g.lines) do
        if t:IsShown() and t.__point == "BOTTOM" and t.__pos[1] > 0 then step = math.min(step or 999, t.__pos[1]) end
    end
    assertEq(step, 20, "20 pixel squares (1.73.0, smaller than 1.72.0's 40)")
    -- Shift as a box is dropped: its middle snaps to where the grid's lines cross (1.73.0)
    do
        local a, pos = BT.areas.outgoing, BT.db.areas.outgoing
        local x0, y0 = pos.x, pos.y
        a.GetCenter = function() return 113, 47 end
        a.mover.__scripts.OnDragStop(a.mover)
        assertEq(pos.x .. "," .. pos.y, "113,47", "a plain drop stays where it's let go")
        STATE.shift = true
        a.mover.__scripts.OnDragStop(a.mover)
        assertEq(pos.x .. "," .. pos.y, "120,40", "with Shift: snapped to the grid")
        a.GetCenter = function() return -131, -9 end
        a.mover.__scripts.OnDragStop(a.mover)
        assertEq(pos.x .. "," .. pos.y, "-140,0", "either side of the middle")
        -- a crit box snaps on the screen's grid too, kept from its area's top middle
        local box = a.critBox
        box.GetCenter = function() return 527, 291 end
        a.GetCenter = function() return 400, 260 end
        a.GetTop = function() return 383 end
        box.__scripts.OnDragStop(box)
        assertEq(BT.db.critSpots.outgoing.x .. "," .. BT.db.critSpots.outgoing.y, (520 - 400) .. "," .. (300 - 383),
            "a crit box: its middle on the grid")
        STATE.shift = nil
        box.__scripts.OnDragStop(box)
        assertEq(BT.db.critSpots.outgoing.x .. "," .. BT.db.critSpots.outgoing.y, "127,-92", "without Shift: where it was dropped")
        box.GetCenter, a.GetCenter, a.GetTop = nil, nil, nil
        BT.db.critSpots = {}
        pos.x, pos.y = x0, y0
        BT:ApplyAreas()
    end
    -- a picked box shows its X and Y; typing one and Enter moves it there
    local a, pos = BT.areas.outgoing, BT.db.areas.outgoing
    local x0, y0 = pos.x, pos.y
    assertEq(BT.positionBox == nil or not BT.positionBox:IsShown(), true, "nothing picked: no X and Y")
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    local f = BT.positionBox
    assertEq(f:IsShown() and f.__rel == a.mover and f.__point, "TOP", "picked: X and Y under the box")
    assertEq(f.x:GetText() .. "," .. f.y:GetText(), x0 .. "," .. y0, "its place, from the screen's middle")
    f.x:SetText("123")
    f.x.__scripts.OnEnterPressed(f.x)
    assertEq(pos.x .. "," .. pos.y, "123," .. y0, "X typed: moved there, Y kept")
    assertEq(a.__pos[1] .. "," .. a.__pos[2], "123," .. y0, "and the box is there now")
    f.y:SetText("-45.6")
    f.y.__scripts.OnEnterPressed(f.y)
    assertEq(pos.y, -46, "rounded to a whole pixel")
    f.x:SetText("abc")
    f.x.__scripts.OnEnterPressed(f.x)
    assertEq(pos.x .. " " .. f.x:GetText(), "123 123", "not a number: nothing moves, the number comes back")
    f.x:SetText("99999")
    f.x.__scripts.OnEnterPressed(f.x)
    assertEq(pos.x, 4000, "kept on any screen")
    f.x:SetText("200")
    f.x.__scripts.OnEscapePressed(f.x)
    assertEq(pos.x .. " " .. f.x:GetText(), "4000 4000", "Escape: nothing moves, the number comes back")
    local keys = BT.nudgeKeys
    keys.__scripts.OnKeyDown(keys, "LEFT")
    assertEq(f.x:GetText(), "3999", "the arrow keys keep the number up to date")
    -- a crit box's numbers are from its area's top middle, as its nudges
    BT.db.critBox = true
    BT:ApplyAreas()
    a.critBox.__scripts.OnMouseDown(a.critBox, "LeftButton")
    local cx, cy = BT:CritSpot(a)
    assertEq(f.__rel == a.critBox and f.x:GetText() .. "," .. f.y:GetText(), cx .. "," .. cy, "a crit box: its own numbers")
    f.y:SetText("12")
    f.y.__scripts.OnEnterPressed(f.y)
    assertEq(BT.db.critSpots.outgoing.x .. "," .. BT.db.critSpots.outgoing.y, cx .. ",12", "typed: the crit box moves")
    assertEq(pos.x, 3999, "the area stays put")
    a.critBox.__scripts.OnMouseDown(a.critBox, "LeftButton")
    assertEq(f:IsShown(), false, "let go: the numbers hide")
    BT.db.critBox, BT.db.critSpots = false, {}
    a.mover.__scripts.OnMouseDown(a.mover, "LeftButton")
    SlashCmdList.BATTLETEXTFOREVER("lock")
    assertEq(f:IsShown() or g:IsShown(), false, "locked: no numbers, no grid")
    pos.x, pos.y = x0, y0
    BT:ApplyAreas()
    UIParent.__size = screenWas
end
BT.db.areas.outgoing.x = 400
SlashCmdList.BATTLETEXTFOREVER("reset")
assertEq(BT.db.areas.outgoing.x, 305, "positions reset")
-- "Crits in their own box" (1.52.0): each area's crits hold in a box you move like the areas
do
    local a = BT.areas.outgoing
    local box = a.critBox
    SlashCmdList.BATTLETEXTFOREVER("unlock")
    assertEq(box:IsShown(), false, "crit boxes stay hidden until the option is on")
    BT.db.critBox = true
    BT:ApplyAreas()
    assertEq(box:IsShown() and BT.areas.incoming.critBox:IsShown(), true, "on and unlocked: a crit box for each area")
    assertEq(box.__rel == a and box.__point, "CENTER", "it hangs from its area, so moving the area takes it along")
    assertEq(box.__pos[1] .. "," .. box.__pos[2], "0," .. -math.floor(BT:AreaHeight(a) / 2),
        "until it's moved: mid-height, where crits held before")
    BT.db.sticky = false
    BT:ApplyAreas()
    assertEq(box:IsShown(), false, "crits that don't hold have no box")
    BT.db.sticky = true
    BT:ApplyAreas()
    -- dragged: its middle is kept from the area's top middle
    local cx, cy, ax, top = 520, 300, 400, 380
    box.GetCenter = function() return cx, cy end
    a.GetCenter = function() return ax, 260 end
    a.GetTop = function() return top end
    box.__scripts.OnDragStart(box)
    assertEq(box.__moving, true, "it drags")
    box.__scripts.OnDragStop(box)
    assertEq(BT.db.critSpots.outgoing.x .. "," .. BT.db.critSpots.outgoing.y, "120,-80", "where it was dropped")
    assertEq(box.__rel == a and box.__pos[1] .. "," .. box.__pos[2], "120,-80", "and hangs from its area again")
    box.GetCenter, a.GetCenter, a.GetTop = nil, nil, nil
    -- a click picks it; the arrow keys nudge it
    box.__scripts.OnMouseDown(box, "LeftButton")
    assertEq(BT.selectedArea == box and box.selected[1]:IsShown(), true, "picked, with a gold edge")
    local keys = BT.nudgeKeys
    keys.__scripts.OnKeyDown(keys, "LEFT")
    STATE.shift = true
    keys.__scripts.OnKeyDown(keys, "UP")
    STATE.shift = nil
    assertEq(BT.db.critSpots.outgoing.x .. "," .. BT.db.critSpots.outgoing.y, "119,-70", "nudged")
    assertEq(BT.db.areas.outgoing.x, 305, "the area itself stays put")
    BT:SelectArea(nil)
    -- a crit holds in the box: its middle, the next one above
    SlashCmdList.BATTLETEXTFOREVER("lock")
    assertEq(box:IsShown(), false, "locked: the box hides")
    clear()
    log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
    log(hit("Claw", 16827, 110, "Physical", "(Critical)"))
    Advance(0.5)
    local c1, c2 = a.active[1], a.active[2]
    assertEq(c1.inBox and c1.anchor, "CENTER", "a crit lines up on the box's middle")
    assertEq(c1.__point .. " " .. c1.__pos[1] .. "," .. c1.__pos[2], "CENTER 119,-70", "in the box")
    assertEq(c2.__pos[1] .. "," .. c2.__pos[2], "119," .. (-70 + 30 + 4), "the next one just above it")
    -- a normal line keeps scrolling in the area
    log(hit("Claw", 16827, 40))
    assertEq(a.active[3].inBox, false, "a normal hit isn't in the box")
    -- the crit size reaches past 250% now
    clear()
    BT.db.critScale = 400
    log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
    assertEq(a.active[1].text.__font[2], 80, "400% of the text size")
    BT.db.critScale = 150
    -- shared settings: crit spots are places, taken only with positions
    local t = BT:ReadSettings(BT:ExportSettings())
    assertEq(t.critSpots.outgoing.x, 119, "crit spots go along with shared settings")
    local bad = BT:ReadSettings("BTF1:" .. BT.Serialize({ critSpots = { outgoing = { x = "a" }, nowhere = { x = 1, y = 2 }, heal = { x = 5000, y = 3 } } }))
    assertEq(bad.critSpots.outgoing == nil and bad.critSpots.nowhere == nil and bad.critSpots.heal.x, 2000, "and are checked when read")
    BT.db.critSpots = {}
    BT:TakeSettings({ critSpots = { heal = { x = 1, y = 2 } } }, false)
    assertEq(BT.db.critSpots.heal, nil, "not taken without positions")
    BT:TakeSettings({ critSpots = { heal = { x = 1, y = 2 } } }, true)
    assertEq(BT.db.critSpots.heal.y, 2, "taken with them")
    -- reset puts them back
    SlashCmdList.BATTLETEXTFOREVER("reset")
    assertEq(next(BT.db.critSpots), nil, "reset: crit boxes back to their usual spot")
    BT.db.critBox = false
    clear()
    log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
    Advance(0.5)
    assertEq(a.active[1].inBox, false, "off: crits hold where they did before")
    assertEq(a.active[1].__pos[2], -math.floor(BT:AreaHeight(a) / 2), "mid-height")
    clear()
end
-- Lines start at the box's edge (1.43.0; a player: "Pop Left shows on the right"). Saved places
-- from before move by half a box, so the text stays where it was on screen.
do
    local old = { outAlign = "LEFT", inAlign = "RIGHT", healAlign = "LEFT", nAlign = "CENTER",
        areas = { outgoing = { x = 230, y = 20 }, incoming = { x = -230, y = 20 }, heal = { x = 0, y = -190 },
            notify = { x = 0, y = 170 } } }
    BT:MoveOldSettings(old)
    assertEq(old.areas.outgoing.x .. " " .. old.areas.incoming.x .. " " .. old.areas.heal.x .. " " .. old.areas.notify.x,
        "305 -305 110 0", "old places moved by half a box toward the side the lines start on")
    BT:MoveOldSettings(old)
    assertEq(old.areas.outgoing.x, 305, "only once")
    local fresh = {}
    BT:MoveOldSettings(fresh)
    assertEq(fresh.areas, nil, "a new player's places are the new ones")
    local plain = { areas = { outgoing = { x = 230, y = 20 } } }
    BT:MoveOldSettings(plain)
    assertEq(plain.areas.outgoing.x, 305, "an alignment never changed counts as the area's own (Left)")
    -- Left: the line starts at the box's left edge and runs right; Right: ends at its right edge
    clear()
    local half = BT:AreaWidth(BT.areas.outgoing) / 2
    BT.db.outAlign = "LEFT"
    local l = BT:Emit("outgoing", "12", { 1, 1, 1 })
    BT.db.outAlign = "RIGHT"
    local r = BT:Emit("outgoing", "34", { 1, 1, 1 })
    BT.db.outCurved = false
    Advance(0.5)
    assertEq(l.anchor .. " " .. l.__pos[1], "LEFT " .. -half, "Left: at the box's left edge")
    assertEq(r.anchor .. " " .. r.__pos[1], "RIGHT " .. half, "Right: at the box's right edge")
    -- Pop from a side edge lands inside the box
    BT.db.outStyle = "pop"
    for i = 1, 20 do
        BT.db.outAlign = i % 2 == 0 and "LEFT" or "RIGHT"
        local o = BT:Emit("outgoing", tostring(i), { 1, 1, 1 })
        assert(o.px * o.inward >= 0, "Pop goes into the box, never out of it")
    end
    BT.db.outStyle, BT.db.outAlign, BT.db.outCurved = "scroll", "LEFT", true
    clear()
end
SlashCmdList.BATTLETEXTFOREVER("off")
assertEq(STATE.filteredEvents, false, "turned off: the lines are left the way the game has them")
Advance(3.1)
assertEq(STATE.filteredEvents, false, "and stay that way")
STATE.filteredEvents = true   -- (say you're looking at the Combat Log)
log(hit("Claw", 16827, 50))
assertEq(#lines("outgoing"), 0, "nothing while turned off")
assertEq(start:IsShown(), false, "no Start button while turned off")
BT.db.minDamage = 40
SlashCmdList.BATTLETEXTFOREVER("test")
Advance(2.6)
assert(#lines("outgoing") >= 4 and #lines("incoming") > 0 and #lines("notify") > 0,
    "sample text shows even when off, whatever \"Hide hits below\" says")
assertEq(BT.db.minDamage, 40, "and your settings are untouched")
BT.db.minDamage = 0
SlashCmdList.BATTLETEXTFOREVER("on")
assertEq(STATE.filteredEvents, true, "back on")
clear()

step("the game's XP text, with an empty font")
-- GitHub #135: the only way that hides it in game without drawing it huge (which crashed the PTR)
do
    local GAME = getmetatable(_G).__index
    local GAMES, BLANK = "Fonts\\FRIZQT__.TTF", "Interface\\AddOns\\BattleTextForever\\Media\\Blank.ttf"
    assert(toc:find("## LoadSavedVariablesFirst: 1", 1, true), "the saved settings come before the files")
    assert(read_file(ADDON_DIR .. "/Media/Blank.ttf"):find("^%z\1%z%z"), "the empty font is there")
    assertEq(BT.DEFAULTS.hideXP, false, "off unless you turn it on")
    assertClean("before the XP text")
    BT:BlankGameFont()
    assertEq(DAMAGE_TEXT_FONT, GAMES, "off: the game's font is left alone")
    local dbWas, sharedWas, charWas = BT.db, BattleTextForeverDB, BattleTextForeverCharDB
    -- What's saved, before the settings are read: the shared ones, or this character's own
    local function Loads(shared, char)
        GAME.DAMAGE_TEXT_FONT = GAMES
        BT.db, BT.gameFontBlank, BattleTextForeverDB, BattleTextForeverCharDB = nil, nil, shared, char
        BT:BlankGameFont()
        for i = #VIOLATIONS, 1, -1 do
            assertEq(VIOLATIONS[i], "assigned the game's global DAMAGE_TEXT_FONT", "nothing else is touched")
            VIOLATIONS[i] = nil
        end
        return DAMAGE_TEXT_FONT
    end
    assertEq(Loads(nil, nil), GAMES, "a first login: left alone")
    assertEq(Loads({ hideXP = true }, nil), BLANK, "on: the empty font")
    assertEq(BT.gameFontBlank, true, "and known")
    assertEq(Loads({ hideXP = true, enabled = false }, nil), GAMES, "BattleText off: left alone, or no numbers would show at all")
    assertEq(Loads({ hideXP = "yes" }, nil), GAMES, "a broken save: left alone")
    assertEq(Loads({ hideXP = true }, { own = true, settings = { hideXP = false } }), GAMES, "this character's own say no")
    assertEq(Loads({}, { own = true, settings = { hideXP = true } }), BLANK, "or yes")
    assertEq(Loads({}, { settings = { hideXP = true } }), GAMES, "its own aren't used: the shared ones count")
    GAME.DAMAGE_TEXT_FONT, BT.gameFontBlank = GAMES, nil
    BT.db, BattleTextForeverDB, BattleTextForeverCharDB = dbWas, sharedWas, charWas
    assert(not BT:ExportSettings():find("hideXP", 1, true), "not in shared settings: it needs a restart")
end

step("the game's own numbers")
BT.db.hideBlizzard = true
BT:ApplySettings()
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "0", "turned off")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "0", "Forever's numbers over the mobs you hit too")
assertEq(STATE.cvars.floatingCombatTextCombatHealing_v2, "0", "and over the units you heal")
assertEq(STATE.cvars.floatingCombatTextPetMeleeDamage_v2, "0", "and your pet's")
assertEq(BT.db.inPower, false, "(Power gains off)")
assertEq(STATE.cvars.floatingCombatTextEnergyGains_v2, "0", "and with Power gains off, the game's own +mana, rage and energy")
assertEq(STATE.cvars.floatingCombatTextPeriodicEnergyGains_v2, "0", "over time too")
BT.db.inPower = true
BT:ApplySettings()
assertEq(STATE.cvars.floatingCombatTextEnergyGains_v2, "1", "but with Power gains on, the game's +mana stays (some never reach BattleText)")
BT.db.inPower = false
BT:ApplySettings()
assertEq(STATE.cvars.floatingCombatTextCombatLogPeriodicSpells_v2, nil, "a setting the game doesn't have is left alone")
-- The game's "+XP" in the world is no longer hidden by drawing the world text huge: that crashed the
-- Hardcore PTR on a kill (GitHub #135)
assertEq(STATE.cvars.WorldTextScale_v2, "1", "the world text's size is left alone")
assertEq(STATE.cvars.WorldTextScale, nil, "the old name too")
SlashCmdList.BATTLETEXTFOREVER("off")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "1", "BattleText off: Forever's come back too")
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "1", "BattleText off: the game's numbers come back")
assertEq(STATE.cvars.floatingCombatTextEnergyGains_v2, "1", "its +mana too")
SlashCmdList.BATTLETEXTFOREVER("on")
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "0", "and go again")
-- GitHub #50: logging out (and /reload) put them back on, undoing a player's own "off" and
-- showing them until BattleText hid them again (a whole fight after a /reload in one)
fire("PLAYER_LOGOUT")
do
    -- Line kinds: "My actions" is set to colour each kind of line in its own colour as you log out
    local mine = Blizzard_CombatLog_Filters.filters[1]
    assertEq(mine.settings and mine.settings.lineColorPriority, 3, "logging out: My actions colours lines by event type")
    assertEq(mine.settings.lineColoring, true, "whole lines")
    assertEq(mine.colors.eventColoring.SWING_DAMAGE.r, 0.85, "a white hit's colour")
    assertEq(#BT:KindPalette(mine), 13, "every kind can be told apart")
    assertEq(Blizzard_CombatLog_Filters.filters[2].settings, nil, "the other filters are left alone")
    assertEq(BT:ColourLinesByKind(), false, "written once: already done")
    -- (the rest of the tests are on an uncoloured "My actions")
    mine.settings, mine.colors = nil, nil
end
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "0", "logging out or /reload leaves them hidden")
assertEq(BT.db.savedCVars.floatingCombatTextCombatDamage, "1", "what to put back is still kept")
BT:ApplySettings()   -- (logging back in)
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "0", "hidden next time too")
assertEq(BT.db.savedCVars.floatingCombatTextCombatDamage, "1", "and the note of what they were isn't lost")
-- Something else turns one back on (the game, the player's options, /console)
STATE.cvars.floatingCombatTextCombatDamage_v2 = "1"
fire("CVAR_UPDATE", "floatingCombatTextCombatDamage_v2", "1")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "0", "turned on by something else: hidden again")
COMBAT = true
STATE.cvars.floatingCombatTextCombatDamage_v2 = "1"
fire("CVAR_UPDATE", "floatingCombatTextCombatDamage_v2", "1")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "1", "(not in a fight)")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "0", "but when it ends")
fire("CVAR_UPDATE", "floatingCombatTextCombatDamage_v2", "0")
assertEq(BT.db.savedCVars.floatingCombatTextCombatDamage_v2, "1", "its hidden value isn't taken for the one to put back")
fire("CVAR_UPDATE", "nameplateShowAll", "1")
assertEq(BT.db.savedCVars.nameplateShowAll, nil, "a setting BattleText doesn't hide is left alone")
BT.db.hideBlizzard = false
BT:ApplySettings()
assertEq(STATE.cvars.floatingCombatTextCombatDamage, "1", "option off: put back as it was")
assertEq(BT.db.savedCVars, nil, "nothing left over")
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "1", "Forever's put back too")
STATE.cvars.floatingCombatTextCombatDamage_v2 = "0"   -- someone who had already turned it off by hand
BT.db.hideBlizzard = true
BT:ApplySettings()
BT.db.hideBlizzard = false
BT:ApplySettings()
assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "0", "keeps it off when the option goes off again")
STATE.cvars.floatingCombatTextCombatDamage_v2 = "1"
STATE.cvars.enableFloatingCombatText = "0"   -- one of them was off already
BT.db.hideBlizzard = true
BT:ApplySettings()
BT.db.hideBlizzard = false
BT:ApplySettings()
assertEq(STATE.cvars.enableFloatingCombatText, "0", "one you had off stays off")
assertEq(STATE.cvars.floatingCombatTextCombatHealing, "1", "the others come back")
STATE.cvars.enableFloatingCombatText = "1"
-- An older BattleText left the world text drawn too big to see (GitHub #135): it goes back to the size
-- saved before, or the game's default when nothing (or the hidden size itself) was saved
do
    local GAME = getmetatable(_G).__index
    local cvarWas = GAME.C_CVar
    GAME.C_CVar = { GetCVarDefault = function(name) return name == "WorldTextScale_v2" and "1" or nil end }
    BT.db.hideBlizzard = true
    BT:ApplySettings()
    STATE.cvars.WorldTextScale_v2 = "1000"
    BT.db.savedCVars.WorldTextScale_v2 = "1.2"
    BT:ApplySettings()
    assertEq(STATE.cvars.WorldTextScale_v2, "1.2", "the player's own size, as saved before it was hidden")
    assertEq(BT.db.savedCVars and BT.db.savedCVars.WorldTextScale_v2, nil, "and no longer kept to put back")
    STATE.cvars.WorldTextScale_v2 = "1000"
    BT:ApplySettings()
    assertEq(STATE.cvars.WorldTextScale_v2, "1000", "nothing saved: the player's own choice (GitHub #172)")
    BT:OnCVarChanged("WorldTextScale_v2", "1000")
    BT:ApplySettings()
    assertEq(STATE.cvars.WorldTextScale_v2, "1000", "still left alone after the player sets it again")
    STATE.cvars.WorldTextScale_v2 = "1000"
    BT.db.savedCVars.WorldTextScale_v2 = "1000"
    BT:ApplySettings()
    assertEq(STATE.cvars.WorldTextScale_v2, "1", "the hidden size saved (after a crash): the game's own")
    STATE.cvars.WorldTextScale_v2 = "0.8"
    BT:ApplySettings()
    assertEq(STATE.cvars.WorldTextScale_v2, "0.8", "a size the player picked is left alone")
    BT.db.hideBlizzard = false
    BT:ApplySettings()
    STATE.cvars.WorldTextScale_v2 = "1"
    GAME.C_CVar = cvarWas
end

step("combat lockdown")
-- As after a /reload: not started, and you're already fighting
BT.started = nil
STATE.filterApplied, STATE.filteredEvents = false, false
COMBAT, BLOCKED = true, {}
BT:UpdateStartButton()
BT:SetStartMacro()
BT:ApplySettings()
fire("UNIT_COMBAT", "player", "WOUND", "", 23, 1)
Advance(1)
assertEq(#BLOCKED, 0, "protected frame touched in combat: " .. table.concat(BLOCKED, ", "))
assertEq(start:IsShown(), false, "the Start button can't appear mid-fight")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
assertEq(start:IsShown(), true, "it appears when the fight ends")
-- With "act on key down" set, the click works on the press instead of the release
STATE.useKeyDown = true
ClickButton(start)
STATE.useKeyDown = false
assertEq(STATE.filterApplied, true, "the click works with key-down casting too")
assertEq(start:IsShown(), false, "started")
assertEq(log(swing(27)), true, "lines arrive")
-- Clicked in the middle of a fight: it works, and the button goes when the fight ends
BT.started = nil
STATE.filterApplied, STATE.filteredEvents = false, false
BT:UpdateStartButton()
assertEq(start:IsShown(), true, "shown again")
COMBAT, BLOCKED = true, {}
ClickTab(ChatFrame3Tab)   -- you change chat tab mid-fight: the button can't be told until the fight ends
ClickButton(start)
assertEq(STATE.filterApplied, true, "the click works in combat")
assertEq(log(swing(27)), true, "lines arrive in combat")
assertEq(#BLOCKED, 0, "protected frame touched in combat: " .. table.concat(BLOCKED, ", "))
assertEq(start:IsShown(), true, "the button waits for the fight to end")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
assertEq(start:IsShown(), false, "then goes")
clear()

step("options window")
BT:OpenConfig()
assertEq(BT.config:IsShown(), true, "opens")
assertEq(UISpecialFrames[#UISpecialFrames], "BattleTextForeverOptions", "Escape closes it")
-- The shared look: header with the logo, tabs down the left, no Blizzard templates
local win = BT.config
assertEq(win.logo.__texture, "Interface\\AddOns\\BattleTextForever\\Media\\Icon", "the logo in the header")
assertEq(win.title:GetText(), "BattleText Forever", "the name beside it")
local tabNames = {}
for _, t in ipairs(BT.CONFIG_TABS) do
    tabNames[#tabNames + 1] = t.label
    assert(win.pages[t.key] and win.tabButtons[t.key], "a tab and its page: " .. t.label)
end
assertEq(table.concat(tabNames, ", "), "General, Text, Motion, Crits, Outgoing, Incoming, Healing, Notifications, Sounds, Layout, Spells, Colors", "the tabs")
do   -- (1.58.0: twelve tabs) the last one still fits down the side, above the footer
    local W = ns.Theme.WINDOW
    local last = win.tabButtons[BT.CONFIG_TABS[#BT.CONFIG_TABS].key]
    assert(-last.__pos[2] + last.__size[2] <= W.H - W.HEADER - W.FOOTER, "the last tab fits down the side")
end
assertEq(win.currentTab, "general", "it opens on General")
-- Every page's cards fit above the footer
for _, t in ipairs(BT.CONFIG_TABS) do
    local body = win.pages[t.key].body
    for _, f in ipairs(ALL_FRAMES) do
        if f.__parent == body and f.__size and f.__pos then
            local bottom = -f.__pos[2] + f.__size[2]
            assert(bottom <= ns.Theme.WINDOW.BODY_H, ("%s: a card reaches %d, below the page's %d"):format(
                t.label, bottom, ns.Theme.WINDOW.BODY_H))
        end
    end
end
win:ShowTab("healing")
assertEq(win.pages.healing:IsShown(), true, "a tab shows its page")
assertEq(win.pages.general:IsShown(), false, "and only its page")
win:ShowTab("general")
local function inWindow(f)
    while f do if f == win then return true end f = f.__parent end
    return false
end
for _, f in ipairs(ALL_FRAMES) do
    if inWindow(f) then assertEq(f.__template, nil, "no Blizzard template in the window: " .. tostring(f.__kind)) end
    assert(not (inWindow(f) and f.__kind == "CheckButton"), "switches, not checkboxes")
end
-- Click every switch twice: nothing errors, and the settings end where they began
local before = {}
for k, v in pairs(BT.db) do before[k] = v end
local switches = 0
for _, f in ipairs(ALL_FRAMES) do
    if f.isSwitch and f.key and inWindow(f) then
        switches = switches + 1
        assertEq(f:IsOn(), f.key == "locked" and not BT.db.locked or (f.key ~= "locked" and BT.db[f.key] == true),
            "a switch shows its setting: " .. f.key)
        local changed = false
        f.__scripts.OnClick(f)
        for k, v in pairs(before) do
            if type(v) == "boolean" and BT.db[k] ~= v then changed = true end
        end
        if f.disabled then
            assert(not changed, "a greyed-out switch can't be clicked: " .. f.key)
        else
            assert(changed, "a switch that changes no setting: " .. f.key)
            f.__scripts.OnClick(f)
        end
    end
end
assertEq(switches, 83, "the switches are there (Grid while moving, GitHub #202; Auto attack icons, GitHub #198; Mana and rage from spells, Buffs during fights, 1.71.0; Quest objectives, GitHub #135; Hide the game's XP text, GitHub #135; All rage and energy gains, GitHub #156; Ask me to share data, 1.65.0; Show Windfury hits separately, GitHub #89; Low health and Low mana on both Incoming and Sounds, 1.58.0; Show pet name and Pet in its own color, 1.59.0; Show hit notes, GitHub #82)")
do   -- The two copies of a switch show the same setting
    local copies = {}
    for _, f in ipairs(ALL_FRAMES) do
        if f.isSwitch and f.key == "warnHealth" and inWindow(f) then copies[#copies + 1] = f end
    end
    assertEq(#copies, 2, "Low health on two tabs")
    local was = BT.db.warnHealth
    copies[1].__scripts.OnClick(copies[1])
    assertEq(copies[2]:IsOn(), BT.db.warnHealth, "clicking one turns the other with it")
    assert(BT.db.warnHealth ~= was, "(and the setting changed)")
    copies[2].__scripts.OnClick(copies[2])
    assertEq(copies[1]:IsOn(), was, "and back from the other tab")
    assertEq(BT.db.warnHealth, was, "(setting back too)")
end
-- A switch's label is part of it: its click area stretches over the text
for _, f in ipairs(ALL_FRAMES) do
    if f.isSwitch and f.key and inWindow(f) then
        local reach = -f.__hitRect[2]
        assert(reach >= 8 + STUB_LETTERS(f.label:GetText()) * 7, "the label can be clicked: " .. f.key)
    end
end
-- Controls that do nothing with the settings as they are, are greyed out
local function control(key)
    for _, f in ipairs(ALL_FRAMES) do if f.key == key and inWindow(f) then return f end end
end
local savedLook = { merge = BT.db.merge, outStyle = BT.db.outStyle, outDamage = BT.db.outDamage,
    routeOutHeals = BT.db.routeOutHeals, routeInHeals = BT.db.routeInHeals }
BT.db.merge, BT.db.outStyle, BT.db.outDamage = true, "scroll", true
BT.db.routeOutHeals, BT.db.routeInHeals = "heal", "heal"
BT:RefreshConfig()
assertEq(control("tickMerge").disabled, false, "the tick window, with Add up rapid hits on")
assertEq(control("outScrollUp").disabled, false, "Scroll upward, with Scroll movement")
assertEq(control("healSize").disabled, false, "the Healing area's look, with its own area")
BT.db.merge, BT.db.outStyle, BT.db.outDamage = false, "pop", false
BT.db.routeOutHeals, BT.db.routeInHeals = "outgoing", "incoming"   -- (nothing left in the Healing area)
BT:RefreshConfig()
assertEq(control("tickMerge").disabled, true, "greyed out with Add up rapid hits off")
assertEq(control("tickMerge").__alpha, 0.4, "and looks it")
assertEq(control("outScrollUp").disabled and control("outCurved").disabled, true, "Scroll upward and Curved, with Pop")
assertEq(control("healSize").disabled and control("healStyle").disabled, true, "the Healing area's look, without it")
assertEq(control("minDamage").disabled and control("outSeals").disabled, true, "Hide hits below and seals, with Damage off")
assertEq(control("inScrollUp").disabled, false, "each area on its own")
for k, v in pairs(savedLook) do BT.db[k] = v end
BT:RefreshConfig()
-- 0 reads Off where 0 turns a setting off
BT.db.minDamage = 0
BT:RefreshConfig()
assertEq(control("minDamage").valueText:GetText(), "Off", "Hide hits below at 0")
BT.db.minDamage = 25
BT:RefreshConfig()
assertEq(control("minDamage").valueText:GetText(), "25", "and its number otherwise")
BT.db.minDamage = 0
assertEq(control("fontSize").valueText:GetText(), "20", "a size never reads Off")
-- Hiding the game's numbers in a fight waits for the fight to end, and says so
COMBAT = true
control("hideBlizzard").__scripts.OnClick(control("hideBlizzard"))
assert(LOG[#LOG]:find("when this fight ends", 1, true), "said in chat")
control("hideBlizzard").__scripts.OnClick(control("hideBlizzard"))
COMBAT = false
-- Hiding the game's XP text says it needs a restart, and nothing changes until then
do
    LOG = {}
    control("hideXP").__scripts.OnClick(control("hideXP"))
    assertEq(BT.db.hideXP, true, "Hide the game's XP text on")
    assert((LOG[#LOG] or ""):find("start it again", 1, true), "said in chat")
    assertEq(DAMAGE_TEXT_FONT, "Fonts\\FRIZQT__.TTF", "not before the restart")
    LOG = {}
    control("hideXP").__scripts.OnClick(control("hideXP"))
    assertEq(tostring(BT.db.hideXP) .. #LOG, "false0", "back to how the game started: nothing to say")
    BT.gameFontBlank = true
    LOG = {}
    BT.db.hideXP = true
    BT:RefreshConfig()
    control("hideXP").__scripts.OnClick(control("hideXP"))
    assert((LOG[#LOG] or ""):find("start it again", 1, true), "turning it off needs the restart too")
    BT.gameFontBlank = nil
    LOG = {}
end
-- Show sample text, Reset positions and Reset all are in the footer beside Close (a player's ask,
-- 1.43.0: test the look from any tab), and Close looks unlike them
for _, name in ipairs({ "sampleButton", "resetButton", "resetAllButton" }) do
    assertEq(win[name].__parent, win.footer, name .. ": in the footer")
end
assertEq(win.resetAllButton.__rel, win.closeButton, "beside Close")
assertEq(win.closeButton.look, "close", "Close looks different")
win.sampleButton.__scripts.OnClick(win.sampleButton)
Advance(3)
assert(#BT.areas.outgoing.active + #BT.areas.notify.active > 0, "Show sample text works from any tab")
clear()
-- Reset positions asks first
BT.db.areas.notify.x = 77
win.resetButton.__scripts.OnClick(win.resetButton)
assertEq(BT.db.areas.notify.x, 77, "Reset positions asks first")
BT.confirmWindow.yes.__scripts.OnClick(BT.confirmWindow.yes)
assertEq(BT.db.areas.notify.x, 0, "then moves them back")
for k, v in pairs(before) do
    if type(v) ~= "table" then assertEq(BT.db[k], v, "setting unchanged: " .. k) end
end
-- Reset all: asks first, then every setting is as it started, and the game's numbers'
-- originals are kept (BT-028)
do
    local function deep(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and deep(v) or v end return c end
    local saved, cvarsSaved = deep(BT.db), deep(STATE.cvars)
    BT.db.fontSize, BT.db.colors.heal = 33, { 0, 0, 1 }
    BT.db.spellRules, BT.rulesByName = { { name = "Claw", hide = true } }, nil
    BT.db.learnedBuffs = { ["Power Word: Fortitude"] = true }
    BT.db.hideBlizzard = true
    BT:ApplySettings()
    assertEq(STATE.cvars.floatingCombatTextCombatDamage, "0", "(the game's numbers hidden)")
    win.resetAllButton.__scripts.OnClick(win.resetAllButton)
    assertEq(BT.db.fontSize, 33, "Reset all asks first")
    assert(BT.confirmWindow.text:GetText():find("every setting", 1, true), "saying what it resets")
    BT.confirmWindow.yes.__scripts.OnClick(BT.confirmWindow.yes)
    assertEq(BT.db.fontSize, BT.DEFAULTS.fontSize, "then the text size is as it started")
    assertEq(BT.db.colors.heal, nil, "the colors")
    assertEq(#BT.db.spellRules .. tostring(BT:SpellRule("Claw")), "0nil", "the Spells list")
    assertEq(BT.db.learnedBuffs, nil, "and what was learned")
    local hidden = BT.DEFAULTS.hideBlizzard and BT.DEFAULTS.enabled
    assertEq(STATE.cvars.floatingCombatTextCombatDamage, hidden and "0" or "1", "the game's numbers follow the reset")
    if hidden then
        assertEq(BT.db.savedCVars.floatingCombatTextCombatDamage, "1", "with what they were before BattleText kept")
    end
    LOG = {}
    SlashCmdList.BATTLETEXTFOREVER("resetall")
    assertEq(BT.confirmWindow:IsShown(), true, "/btf resetall asks too")
    BT.confirmWindow.no.__scripts.OnClick(BT.confirmWindow.no)
    -- (back to the settings the rest of the tests use)
    BT:ApplyBlizzardText(true)
    for k in pairs(BT.db) do BT.db[k] = nil end
    for k, v in pairs(saved) do BT.db[k] = v end
    for k, v in pairs(cvarsSaved) do STATE.cvars[k] = v end
    BT.rulesByName = nil
    BT:ApplySettings()
    BT:RefreshConfig()
end
-- Every slider writes the setting it's labelled with
local sliders = 0
for _, f in ipairs(ALL_FRAMES) do
    if f.__kind == "Slider" and f.key and f.__scripts.OnValueChanged then
        sliders = sliders + 1
        local snapshot = {}
        for k, v in pairs(BT.db) do snapshot[k] = v end
        local target = BT.db[f.key] == f.__max and f.__min or f.__max
        f.__scripts.OnValueChanged(f, target)
        local moved = {}
        for k, v in pairs(snapshot) do
            if type(v) == "number" and BT.db[k] ~= v then moved[#moved + 1] = k end
        end
        assertEq(#moved, 1, "a slider changes exactly one setting")
        do
            assertEq(BT.db[moved[1]], target, "slider set " .. moved[1])
            assert(f.label and f.label:lower():find(({ fontSize = "text size", critScale = "crit size",
                scrollTime = "time on screen", height = "area height", minDamage = "hide hits below", minHeal = "hide heals below",
                outSize = "size", inSize = "size", healSize = "size", nSize = "size",
                outAlpha = "opacity", inAlpha = "opacity", healAlpha = "opacity", nAlpha = "opacity",
                tickMerge = "ticks and area hits", minCrit = "smallest crit", lowManaAt = "low mana at", plateX = "left and right", plateY = "up and down", soundVolume = "sound volume", stealthSize = "size" })[moved[1]], 1, true),
                "slider label matches its setting: " .. tostring(f.label) .. " -> " .. moved[1])
            f.__scripts.OnValueChanged(f, snapshot[moved[1]])
        end
    end
end
assertEq(sliders, 20, "twenty sliders: twelve, and each area's size and opacity")
for k, v in pairs(before) do
    if type(v) ~= "table" then assertEq(BT.db[k], v, "setting unchanged after the sliders: " .. k) end
end
-- The Stealthed sign's look: Notifications -> Style opens a small window (1.53.0, the author picked B of 4)
do
    local b = BT.config.stealthStyleButton
    assert(b, "a Style button beside Stealthed")
    b.__scripts.OnClick(b)
    local f = BT.stealthStyle
    assertEq(f and f:IsShown(), true, "it opens the sign's style window")
    local was = { BT.db.stealthSize, BT.db.stealthFont, BT.db.stealthClassColor }
    local seen = {}
    for _, w in ipairs(ALL_FRAMES) do
        local p = w
        while p and p ~= f do p = p.__parent or (p.GetParent and p:GetParent()) end
        if p == f and w.key then seen[w.key] = w end
    end
    assert(seen.stealthSize and seen.stealthFont and seen.stealthClassColor and seen.stealth,
        "size, font, class color and color are in it")
    local s = seen.stealthSize
    s.__scripts.OnValueChanged(s, 18)
    assertEq(BT.db.stealthSize, 18, "the size slider sets the sign's size")
    local sw = seen.stealthClassColor
    BT.db.nStealth = true
    BT:RefreshConfig()
    sw.__scripts.OnClick(sw)
    assertEq(BT.db.stealthClassColor, not was[3], "the class color switch")
    BT.db.stealthSize, BT.db.stealthFont, BT.db.stealthClassColor, BT.db.nStealth = was[1], was[2], was[3], false
    BT:ApplySettings()
    f:Hide()
end
-- Fonts: every one in the list is a file that ships (or one of the game's own)
local bundled = 0
for i, font in ipairs(BT.FONTS) do
    if i == 1 then
        assertEq(font.name, "Default", "the game's own font comes first")
        assertEq(font.path, nil, "and has no file")
    elseif font.path:find("^Fonts\\") then
        assert(i <= 5, "the game's fonts come before the bundled ones")
    else
        bundled = bundled + 1
        local file = font.path:match("^Interface\\AddOns\\BattleTextForever\\(Fonts\\[%w%-]+%.ttf)$")
        assert(file, "a bundled font's path is inside the addon: " .. font.path)
        local fh = assert(io.open(ADDON_DIR .. "/" .. file:gsub("\\", "/"), "rb"), "font file is missing: " .. file)
        local head = fh:read(4) fh:close()
        assertEq(head, "\0\1\0\0", "a TrueType file: " .. file)
        local family = file:match("\\([%a%d]+)%-")
        assert(io.open(ADDON_DIR .. "/Fonts/Licenses/" .. family .. "-OFL.txt")
            or io.open(ADDON_DIR .. "/Fonts/Licenses/" .. family .. "-UFL.txt")
            or io.open(ADDON_DIR .. "/Fonts/Licenses/" .. family .. "-Apache.txt"), "its licence ships with it: " .. family)
    end
end
assertEq(bundled, 18, "eighteen bundled fonts")
assertEq(#BT.FONTS, 23, "twenty-three fonts to choose from")
for _, name in ipairs({ "Cinzel Decorative", "Metamorphous", "New Rocker" }) do
    local found
    for _, font in ipairs(BT.FONTS) do if font.name == name then found = font end end
    assert(found, "a font in the style of Diablo: " .. name)
end
local names = {}
for _, font in ipairs(BT.FONTS) do
    assert(not names[font.name], "font listed twice: " .. font.name)
    names[font.name] = true
end
local pkgmeta = read_file(ADDON_DIR .. "/.pkgmeta")
assert(not pkgmeta:find("Fonts", 1, true), "the Fonts folder isn't left out of the download")

-- The font dropdown, in the shared look: it shows the font in use and opens a menu of them all
local dropdown = BT.config.fontDropdown
-- Its list is a frame of our own: the game's menus are shared with its unit
-- menus, and opening one from an addon got the raid markers blocked (issue #9)
local List = ns.Theme.List
local function openMenu(d)
    if List():IsShown() then List():Hide() end
    d.__scripts.OnClick(d)
    assertEq(List():IsShown(), true, "the dropdown's list opens")
    assertEq(List().owner, d, "under that dropdown")
    assertClean("opening a dropdown")
    return List().items
end
assertEq(dropdown:GetText(), "Default", "it shows the font in use")
local menu = openMenu(dropdown)
assertEq(#menu, 23, "every font is in the list")
assertEq(List().visible, 12, "a long list shows twelve rows and scrolls")
assertEq(List().rows[1].label:GetText(), BT.FONTS[1].name, "the first row shows the first font")
List().__scripts.OnMouseWheel(List(), -1)
assertEq(List().rows[1].label:GetText(), BT.FONTS[4].name, "the mouse wheel scrolls it")
for _ = 1, 10 do List().__scripts.OnMouseWheel(List(), -1) end
assertEq(List().rows[12].label:GetText(), BT.FONTS[23].name, "to the last font and no further")
assertEq(List().rows[12]:IsShown(), true, "every row in use")
dropdown.__scripts.OnClick(dropdown)
assertEq(List():IsShown(), false, "a second click on the dropdown closes it")
openMenu(dropdown)
List().catcher.__scripts.OnClick(List().catcher)
assertEq(List():IsShown(), false, "so does a click anywhere else")
openMenu(dropdown)
BT.config:Hide()
List().__scripts.OnUpdate(List())
assertEq(List():IsShown(), false, "and closing the options window")
BT.config:Show()
openMenu(dropdown)
local row = List().rows[2]
row.__scripts.OnClick(row)
assertEq(BT.db.font, BT.FONTS[2].name, "clicking a row picks it")
assertEq(List():IsShown(), false, "and closes the list")
assertClean("picking from a dropdown")
BT.db.font = "Default"
BT:RefreshConfig()
menu = openMenu(dropdown)
for i, row in ipairs(menu) do
    assertEq(row.text, BT.FONTS[i].name, "in order")
    assertEq(row.isSelected(), i == 1, "only the font in use is ticked")
end
clear()
menu[13].pick()
assertEq(BT.db.font, "Lato", "picking one sets the font")
assertEq(dropdown:GetText(), "Lato", "the dropdown says so")
assertEq(BT:FontPath(), "Interface\\AddOns\\BattleTextForever\\Fonts\\Lato-Bold.ttf", "its file")
assertEq(last("notify"), "Lato", "and shows a line in it straight away")
assertEq(BT.areas.notify.active[1].text.__font[1], BT:FontPath(), "in that font")
assertEq(menu[13].isSelected(), true, "it's the ticked one now")
assertEq(menu[1].isSelected(), false, "and the old one isn't")
SlashCmdList.BATTLETEXTFOREVER("off")
menu[2].pick()
assertEq(last("notify"), "Friz Quadrata", "the sample shows even with BattleText turned off")
SlashCmdList.BATTLETEXTFOREVER("on")
BT.db.font = "Morpheus"
BT:RefreshConfig()
assertEq(dropdown:GetText(), "Morpheus", "it follows the setting")
BT.db.font = "A font that's gone"
assertEq(BT:FontPath(), STANDARD_TEXT_FONT, "an unknown font falls back to the game's")
BT.db.font = "Default"
BT:RefreshConfig()
clear()

-- The outlines: normal lines and crits each have their own
assertEq(BT.DEFAULTS.outline, "OUTLINE", "a thin outline by default")
assertEq(BT.DEFAULTS.critOutline, "OUTLINE", "for crits too")
for _, k in ipairs({ "outScrollUp", "inScrollUp", "healScrollUp", "nScrollUp" }) do
    assertEq(BT.DEFAULTS[k], false, "lines scroll down by default: " .. k)
end
assertEq(BT.DEFAULTS.outCurved and BT.DEFAULTS.inCurved, true, "and the side areas curve")
-- The old one-for-all settings become each area's own
local old = { scrollUp = true, curved = false, inCurved = true }
BT:MoveOldSettings(old)
assertEq(old.outScrollUp and old.inScrollUp and old.healScrollUp and old.nScrollUp, true, "scroll upward, in every area")
assertEq(old.outCurved, false, "curves off")
assertEq(old.inCurved, true, "never over a setting already made")
assertEq(old.scrollUp, nil, "the old settings go")
assertEq(old.curved, nil, "both")
local outlineDropdown, critDropdown = BT.config.outlineDropdown, BT.config.critOutlineDropdown
assertEq(outlineDropdown:GetText(), "Thin", "it shows the outline in use")
local outlineMenu, critMenu = openMenu(outlineDropdown), openMenu(critDropdown)
assertEq(#outlineMenu, 4, "none, thin, thick, shadow")
assertEq(outlineMenu[1].text .. outlineMenu[2].text .. outlineMenu[3].text .. outlineMenu[4].text,
    "NoneThinThickShadow", "named for people")
clear()
critMenu[3].pick()
assertEq(BT.db.critOutline, "THICKOUTLINE", "picking Thick sets the crits' outline")
assertEq(critDropdown:GetText(), "Thick", "the dropdown says so")
assertEq(BT.db.outline, "OUTLINE", "and leaves the normal one")
assertEq(last("notify"), "Crit", "a sample crit shows straight away")
assertEq(BT.areas.notify.active[1].text.__font[3], "THICKOUTLINE", "with the thick outline")
assertEq(critMenu[3].isSelected(), true, "it's the ticked one now")
clear()
outlineMenu[1].pick()
assertEq(BT.db.outline, "", "picking None takes the outline away")
assertEq(last("notify"), "Normal", "a sample line shows straight away")
assertEq(BT.areas.notify.active[1].text.__font[3], "", "with no outline")
clear()
BT:Emit("outgoing", "12", { 1, 1, 1 })
BT:Emit("outgoing", "34", { 1, 1, 1 }, { crit = true })
local fonts = {}
for _, o in ipairs(BT.areas.outgoing.active) do fonts[o.text:GetText()] = o.text.__font[3] end
assertEq(fonts["12"], "", "a normal line uses the normal outline")
assertEq(fonts["34"], "THICKOUTLINE", "a crit uses the crits' outline")
BT.db.outline = "SOMETHING ODD"
assertEq(BT:OutlineFlags(false), "OUTLINE", "an unknown outline falls back to thin")
-- The sound lists on the Notifications tab
local critSounds = openMenu(BT.config.critSoundDropdown)
assertEq(#critSounds, #BT.SOUNDS, "every sound in the list")
assertEq(BT.config.critSoundDropdown:GetText(), "Crafting crit", "the crit sound to start with")
assertEq(BT.config.killSoundDropdown:GetText(), "Boss defeated", "and the kill sound")
STATE.sounds = {}
for _, item in ipairs(critSounds) do if item.text == "Cheers" then item.pick() end end
assertEq(BT.db.critSound, "UI_MISSION_SUCCESS_CHEERS", "picking one sets it")
assertEq(BT.config.critSoundDropdown:GetText(), "Cheers", "the list shows it")
BT.db.critSound = BT.DEFAULTS.critSound
clear()
outlineMenu[4].pick()
assertEq(BT.db.outline, "SHADOW", "picking Shadow")
local shadowed = BT.areas.notify.active[1].text
assertEq(shadowed.__font[3], "", "a shadow instead of an outline")
assertEq(shadowed.__shadow[1] > 0 and shadowed.__shadow[2] < 0, true, "down and to the right")
clear()
outlineMenu[2].pick()
assertEq(BT.areas.notify.active[1].text.__shadow[1], 0, "an outlined line has no shadow")
BT.db.outline, BT.db.critOutline = "OUTLINE", "OUTLINE"
BT:RefreshConfig()
clear()

-- Closing the window locks the text areas again
local moveSwitch
for _, f in ipairs(ALL_FRAMES) do
    if f.isSwitch and f.key == "locked" and inWindow(f) then moveSwitch = f end
end
assert(moveSwitch, "the Move the text areas switch")
assertEq(moveSwitch.label:GetText(), "Move the text areas", "named for what it does")
moveSwitch.__scripts.OnClick(moveSwitch)
assertEq(BT.db.locked, false, "on: unlocked")
assertEq(BT.areas.outgoing.mover:IsShown(), true, "with boxes to drag")
assertEq(BT.areas.outgoing.mover.header.text:GetText(), "Outgoing", "each with the header bar and its name")
assertEq(BT.areas.outgoing.mover.header.logo.__texture, BT.ICON, "and the logo")
BT:OpenConfig()
assertEq(BT.config:IsShown(), false, "closes")
assertEq(BT.db.locked, true, "closing the window locks the text areas")
assertEq(BT.areas.outgoing.mover:IsShown(), false, "the boxes go")
BT:OpenConfig()
assertEq(moveSwitch:IsOn(), false, "and the switch is off when it opens again")
moveSwitch.__scripts.OnClick(moveSwitch)
BT.config:Hide()   -- Escape, or the X
assertEq(BT.db.locked, true, "however it's closed")
SlashCmdList.BATTLETEXTFOREVER("unlock")
assertEq(BT.db.locked, false, "/btf unlock still works with the window closed")
SlashCmdList.BATTLETEXTFOREVER("lock")
clear()

step("area damage on mobs that aren't after you")
STATE.group = false
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "friend" }
STATE.unit.mobC = { enemy = true, guid = "Creature-0-1-2-3-100-00000C" }
STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = "mobA", "mobA", "mobB", "mobC"
freshFight()
-- Fire Nova: every mob around you is hit in the same instant, with the same school
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 4)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 40, 4)   -- (your target again, under its nameplate)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 41, 4)   -- after someone else
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 42, 4)   -- not after anyone yet
assertEq(table.concat(lines("outgoing"), " / "), "40 / 41 / 42", "every mob your area spell hit")
clear()
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 41, 4)
assertEq(#lines("outgoing"), 0, "a hit on someone else's mob, on its own, isn't yours")
Advance(1)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 41, 4)
assertEq(table.concat(lines("outgoing"), " / "), "40", "nor one of another school in the same instant")
clear()
-- With a cast in the frame, they're all named after it, and add up
STATE.spellNames[1449] = "Arcane Explosion"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ae", 1449)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 64)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 31, 64)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 32, 64)
assertEq(last("outgoing"), "Arcane Explosion 93 |cffb0b0b0(x3)|r", "named after the spell, added up")
clear()
-- Hidden amounts (as players see them now) can't be added up, but they still share one line
-- (a player's log: one cast, two mobs, each also seen as the target and the soft target)
STATE.who.softenemy = "mobA"
local function newestShown() local a = BT.areas.outgoing.active return a[#a].text.__shown end
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ae2", 1449)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", Secret(30), 64)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(31), 64)
fire("UNIT_COMBAT", "target", "WOUND", "", Secret(31), 64)
fire("UNIT_COMBAT", "softenemy", "WOUND", "", Secret(31), 64)
assertEq(#lines("outgoing"), 1, "hidden hits of one area cast share one line")
assertEq(newestShown(), "Arcane Explosion <secret> |cffb0b0b0(2 hits)|r", "the last hit, and how many: not a total")
-- The next cast, a moment later, adds to it too (the same as read amounts)
Advance(0.3)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ae3", 1449)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", Secret(30), 64)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(31), 64)
assertEq(#lines("outgoing"), 1, "a quick second cast adds to the line")
assertEq(newestShown(), "Arcane Explosion <secret> |cffb0b0b0(4 hits)|r", "four hits now")
-- A read amount never joins a hidden line
Advance(0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ae4", 1449)
fire("UNIT_COMBAT", "target", "WOUND", "", 30, 64)
assertEq(#lines("outgoing"), 2, "a read hit starts its own line")
clear()
BT.db.merge = false
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ae5", 1449)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", Secret(30), 64)
fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(31), 64)
assertEq(#lines("outgoing"), 2, "with \"Add up rapid hits\" off, each hit has its own line")
BT.db.merge = true
STATE.who.softenemy = nil
clear()
-- In a group, each still needs a line of yours
STATE.group, STATE.who.party1 = true, "friend"
BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
BT:NoteHiddenLine(GetTime())
BT:NoteHiddenLine(GetTime())
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 4)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 41, 4)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 42, 4)
assertEq(table.concat(lines("outgoing"), " / "), "40 / 41", "two lines: two hits")
STATE.group, STATE.who.party1 = false, nil
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = nil, nil, nil
freshFight()

step("the killing blow on a mob that wasn't your target")
STATE.group = false
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "me" }
STATE.unit.mobC = { enemy = true, guid = "Creature-0-1-2-3-100-00000C", dead = true }
STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = "mobA", "mobA", "mobB", "mobC"
freshFight()
BT.fought = nil
-- You hit the second mob (it's after you; your target is the first one)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 30, 1)
assertEq(last("outgoing"), "30", "a hit on a mob that's after you")
Advance(1.5)
-- It dies from your next hit: by the time the hit arrives it has let go of you
STATE.unit.mobB.target, STATE.unit.mobB.dead = nil, true
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 31, 1)
assertEq(last("outgoing"), "31", "the killing blow still shows")
Advance(1)
-- A dead mob you never hit isn't yours
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 32, 1)
assertEq(last("outgoing"), "31", "someone else's kill isn't yours")
-- Nor one you last hit long ago
clear()
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 33, 1)
assertEq(#lines("outgoing"), 0, "nor a hit long after yours")
-- A living mob you just hit that has turned to someone else isn't yours either
STATE.unit.mobB.dead, STATE.unit.mobB.target = nil, "me"
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 20, 1)
assertEq(last("outgoing"), "20", "your hit")
Advance(1)
STATE.unit.mobB.target = "friend"
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 34, 1)
assertEq(last("outgoing"), "20", "a mob that turned to someone else")
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = nil, nil, nil
STATE.unit.mobB, STATE.unit.mobC = nil, nil
freshFight()

step("a spell on its way makes its mob yours: the opener of a pull, and the overkill")
STATE.spellNames[1326079] = "Arcane Wrath"
STATE.group = false
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B" }   -- not after you yet
STATE.unit.mobC = { enemy = true, guid = "Creature-0-1-2-3-100-00000C" }
STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = "mobB", "mobA", "mobB", "mobC"
freshFight()
BT.fought, BT.flying = nil, nil
SetIcons(false)
-- Cast to open the pull, then on to the next mob before it lands: the mob isn't after you
-- yet and isn't your target
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-aw1", 1326079)
STATE.who.target = "mobA"
Advance(0.9)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 900, 64)
assertEq(last("outgoing"), "Arcane Wrath 900", "the opener lands on a mob that isn't after you yet")
-- It kills the mob: dead, no target, and not yours the moment it lands
clear()
STATE.who.target = "mobC"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-aw2", 1326079)
STATE.unit.mobC.dead = true
STATE.who.target = nil
Advance(1.0)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 1500, 64)
assertEq(last("outgoing"), "Arcane Wrath 1,500", "the overkill on a mob it killed still shows")
-- Only a hit of its school, while it can still be on its way
clear()
STATE.unit.mobC.dead = nil
STATE.who.target = "mobC"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-aw3", 1326079)
STATE.who.target = nil
Advance(0.5)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 40, 4)
assertEq(#lines("outgoing"), 0, "a fire hit on that mob isn't yours")
Advance(2.2)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 41, 64)
assertEq(#lines("outgoing"), 0, "nor an arcane hit long after the cast")
-- And when it needs no time to land, the hit in the cast's own frame is it
STATE.who.target = "mobA"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-aw4", 1326079)
fire("UNIT_COMBAT", "target", "WOUND", "", 950, 64)
assertEq(last("outgoing"), "Arcane Wrath 950", "in its cast's frame")
-- Frostfire Bolt too (CurseForge, xnmd: the opener and the overkill didn't show)
clear()
STATE.unit.mobC.dead = nil
STATE.who.target = "mobC"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ffb1", 1237313)
STATE.who.target = "mobA"
Advance(1.1)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 310, 20)
assertEq(last("outgoing"), "Frostfire Bolt 310", "a Frostfire Bolt opening the pull")
STATE.who.target = "mobC"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ffb2", 1237313)
STATE.unit.mobC.dead = true
STATE.who.target = nil
Advance(1.1)
fire("UNIT_COMBAT", "nameplate3", "WOUND", "", 320, 20)
assertEq(last("outgoing"), "Frostfire Bolt 320", "and its overkill")
STATE.unit.mobC.dead = nil
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = nil, nil, nil
STATE.unit.mobB, STATE.unit.mobC = nil, nil
BT.flying = nil
freshFight()

step("a paladin's seals")
STATE.spellNames[21084], STATE.spellNames[20375], STATE.spellNames[20271] = "Seal of Righteousness", "Seal of Command", "Judgement"
STATE.spellIcons[21084] = 132325
STATE.group, STATE.who.target = false, "mobA"
STATE.buffs = {}
fire("UNIT_AURA", "player")
BT.seal = nil
freshFight()
SetIcons(false)
local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-seal", id) end
cast(21084)
assertEq(last("notify"), "+Seal of Righteousness", "putting a seal on says so")
assert(isColor(BT.areas.notify.active[#BT.areas.notify.active], BT.TEXT_COLORS.seal), "in the seals' color")
Advance(1)
-- Its damage, landing with your swing on the same mob, is named after it
wound(30, 1)
wound(12, 2)
assertEq(table.concat(lines("outgoing"), " / "), "30 / Seal of Righteousness 12", "the seal's hit beside your swing")
Advance(1)
wound(13, 2)
assertEq(last("outgoing"), "Seal of Righteousness 12", "a Holy hit alone waits a moment for a swing")
Advance(1.3)
assertEq(last("outgoing"), "13", "a Holy hit without a swing isn't taken for the seal")
-- The swing's hit comes up to a second after its line; the seal's comes with its own line,
-- so it can be ahead of the swing (a player's report: plain yellow numbers on each swing)
clear()
cast(21084)   -- (renewed: it's been on a while)
Advance(1)
wound(11, 2)
assertEq(#lines("outgoing"), 0, "the seal's hit ahead of the swing waits for it")
Advance(0.6)
wound(31, 1)
assertEq(table.concat(lines("outgoing"), " / "), "31 / Seal of Righteousness 11", "and is named when the swing lands")
Advance(2)
assertEq(#lines("outgoing"), 2, "shown once")
clear()
wound(32, 1)
Advance(0.3)
wound(10, 2)
assertEq(table.concat(lines("outgoing"), " / "), "32 / Seal of Righteousness 10", "a seal's hit just after the swing")
clear()
Advance(1)
wound(9, 2)
BT.struck = {}
fire("UNIT_COMBAT", "nameplate4", "WOUND", "", 30, 1)
Advance(1.3)
assertEq(lines("outgoing")[1], "9", "a swing on another mob doesn't name it")
cast(21084)   -- (renewed again)
clear()
Advance(1)
BT.db.outSeals = false
Advance(1)
wound(30, 1)
wound(14, 2)
assertEq(last("outgoing"), "14", "Seal damage turned off: a plain number")
BT.db.outSeals = true
-- On Forever Judgement leaves the seal on (issue #7: "-Seal" showed at Judgement, then
-- "+Seal" at the next reading of your buffs, though you hadn't cast it)
clear()
cast(20271)
assertEq(last("notify"), nil, "Judgement doesn't take the seal off")
assertEq(BT.seal and BT.seal.name, "Seal of Righteousness", "the seal is still on")
Advance(1)
wound(30, 1)
wound(12, 2)
assertEq(last("outgoing"), "Seal of Righteousness 12", "and its hits are still named after it")
STATE.buffs = { { name = "Seal of Righteousness", spellId = 21084 } }
fire("UNIT_AURA", "player")
assertEq(last("notify"), nil, "a reading of your buffs after Judgement: no new +Seal")
STATE.buffs = {}
fire("UNIT_AURA", "player")
assertEq(last("notify"), "-Seal of Righteousness", "it's gone when your buffs say so")
Advance(1)
wound(30, 1)
wound(12, 2)
assertEq(last("outgoing"), "12", "and with no seal on, nothing is named after it")
clear()
-- A new seal replaces the old one; one that runs out goes after its 30 seconds
cast(21084)
Advance(1)
cast(20375)
local notices = lines("notify")
assertEq(table.concat(notices, " / "), "+Seal of Righteousness / -Seal of Righteousness / +Seal of Command", "one seal for another")
clear()                -- (8 seconds)
Advance(21.5)
assertEq(BT.seal and BT.seal.name, "Seal of Command", "still on just before its 30 seconds")
Advance(1)
assertEq(last("notify"), "-Seal of Command", "the seal runs out after 30 seconds")
clear()
cast(21084)
Advance(20)
cast(21084)
assertEq(last("notify"), nil, "put on again: no line, it was only renewed")
Advance(15)
assertEq(BT.seal and BT.seal.name, "Seal of Righteousness", "it lasts 30 seconds from then")
Advance(15.5)
assertEq(last("notify"), "-Seal of Righteousness", "and runs out 30 seconds after that")
clear()
-- Out of a fight, your buffs say so directly
STATE.buffs = { { name = "Seal of Righteousness", spellId = 21084 } }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "+Seal of Righteousness", "a seal seen among your buffs")
fire("UNIT_AURA", "player")
assertEq(#lines("notify"), 1, "only once")
STATE.buffs = {}
fire("UNIT_AURA", "player")
assertEq(last("notify"), "-Seal of Righteousness", "and gone when it's gone")
clear()
-- In a fight the buffs are hidden: nothing changes until a cast or the time says so
cast(21084)
STATE.buffsHidden = true
fire("UNIT_AURA", "player")
assertEq(#lines("notify"), 1, "hidden buffs don't take the seal off")
STATE.buffsHidden = false
-- Turned off
clear()
BT.db.nSeals = false
cast(20375)
assertEq(#lines("notify"), 0, "no lines with Seals turned off")
assertEq(BT.seal and BT.seal.name, "Seal of Command", "though the seal is still followed")
BT:LoseSeal(true)
BT.db.nSeals = true
SetIcons(true)
cast(21084)
assertEq(last("notify"), "|T132325:0|t +Seal of Righteousness", "with its icon when icons are on")
BT:LoseSeal(true)
-- How long a seal lasts is taken from your buffs: when it runs out, and how long it
-- lasts for the next time it's cast in a fight (Forever's may not be Classic's 30s)
clear()
STATE.buffs = { { name = "Seal of Command", spellId = 20375, duration = 45, expirationTime = GetTime() + 40 } }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "+Seal of Command", "a seal seen among your buffs")
Advance(35)
assertEq(BT.seal and BT.seal.name, "Seal of Command", "still on: the game says it runs out in 40 seconds")
STATE.buffsHidden = true
Advance(5.5)
assertEq(last("notify"), "-Seal of Command", "and it runs out then")
clear()
cast(20375)
Advance(44)
assertEq(BT.seal and BT.seal.name, "Seal of Command", "cast in a fight: it lasts what the game said, 45 seconds")
Advance(1.5)
assertEq(last("notify"), "-Seal of Command", "then runs out")
STATE.buffsHidden = false
STATE.buffs = {}
BT.db.sealTimes = nil
-- Forever's Seal of Fury (1.35.0, CurseForge): Holy damage with each swing, named like the others
STATE.spellNames[1311649] = "Seal of Fury"
BT.periodic = nil
clear()
cast(1311649)
assertEq(last("notify"), "+Seal of Fury", "putting Seal of Fury on says so")
Advance(1)
wound(40, 1)
wound(6, 2)
assertEq(table.concat(lines("outgoing"), " / "), "40 / Seal of Fury 6", "its Holy hit beside your swing is named")
Advance(31)
SetIcons(false)
-- A German game (GitHub #36): seals show by the game's name for them, not the English one
BT.seals = nil
STATE.locale, STATE.spellNames[20375] = "deDE", "Siegel des Befehls"
clear()
cast(20375)
assertEq(last("notify"), "+Siegel des Befehls", "German: putting a seal on says its German name")
Advance(1)
wound(40, 1)
wound(9, 2)
assertEq(table.concat(lines("outgoing"), " / "), "40 / Siegel des Befehls 9", "and its hit is named in German")
BT:LoseSeal(true)
clear()
STATE.buffs = { { name = "Siegel des Befehls", spellId = 20375, duration = 30, expirationTime = GetTime() + 20 } }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "+Siegel des Befehls", "a German seal seen among your buffs")
STATE.buffs = {}
BT:LoseSeal(true)
BT.db.sealTimes = nil
STATE.locale, STATE.spellNames[20375] = "enUS", "Seal of Command"
BT.seals = nil
clear()
cast(20375)
assertEq(last("notify"), "+Seal of Command", "English: still the English name")
BT:LoseSeal(true)
STATE.who.target = nil
clear()

step("spells that fly to their target")
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "me" }
STATE.group, STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2 = false, "mobA", "mobA", "mobB"
freshFight()
BT.flying = nil
SetIcons(false)
BT.db.merge = false
local function fly(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fly", id) end
local function on(unit, amount, school, action, flag)
    fire("UNIT_COMBAT", unit, action or "WOUND", flag or "", amount, school)
end
-- A Fireball lands a moment after the cast, and leaves the mob burning
fly(133)
assertEq(#lines("outgoing"), 0, "nothing lands with the cast")
Advance(0.8)
wound(60, 4)
assertEq(last("outgoing"), "Fireball 60", "the fire hit that lands after it is the Fireball")
assert(isColor(newest(), BT:SchoolColor("Fire")), "fire-colored")
Advance(0.4)
wound(61, 4)
assertEq(last("outgoing"), "61", "one hit for one cast")
Advance(1.6)
wound(3, 4)
assertEq(last("outgoing"), "Fireball 3", "its burn ticks two seconds after it landed")
Advance(1.1)
wound(3, 4)
assertEq(last("outgoing"), "3", "off the beat: not a tick")
clear()
-- Forever's Frostfire Bolt: Frostfire (Fire and Frost, 20), and a burn ticking every 3 seconds
-- for 9 (CurseForge, xnmd: its hit and burn had no name or icon)
-- Forever's Ice Lance: a frost hit landing just after the cast (GitHub #90: no name or icon)
fly(1240044)
Advance(0.3)
wound(61, 16)
assertEq(last("outgoing"), "Ice Lance 61", "the frost hit that lands after Ice Lance is Ice Lance")
clear()
fly(1237313)
Advance(1.2)
wound(300, 20)
assertEq(last("outgoing"), "Frostfire Bolt 300", "the frostfire hit that lands after it is the Frostfire Bolt")
Advance(3)
wound(19, 20)
assertEq(last("outgoing"), "Frostfire Bolt 19", "its burn ticks three seconds after it landed")
Advance(1.4)
wound(19, 20)
assertEq(last("outgoing"), "19", "off the beat: not a tick")
clear()
BT.flying, BT.dots = nil, nil   -- (no Fireball still on its way from the steps before)
fly(1237313)
Advance(1)
wound(280, 4)
assertEq(last("outgoing"), "280", "a Fire hit isn't its own: its hit is always Frostfire (GitHub #120, 116 of 116)")
wound(281, 20)
assertEq(last("outgoing"), "Frostfire Bolt 281", "its own Frostfire hit after it")
Advance(3)
wound(18, 16)
assertEq(last("outgoing"), "Frostfire Bolt 18", "or a tick Frost")
fly(1237313)
Advance(1)
wound(280, 8)
assertEq(last("outgoing"), "280", "but a nature hit isn't it")
BT.flying = nil
clear()
-- GitHub #120 (a Frost mage's share): Frostfire Bolt finished and Ice Lance cast in the same frame; the
-- Frost crit 0.3s later was named Frostfire Bolt, the Frostfire hit 0.13s after that went unnamed
fly(1237313)
fly(1240044)
Advance(0.3)
wound(90, 16)
assertEq(last("outgoing"), "Ice Lance 90", "the Frost hit is Ice Lance's, though the bolt was cast first")
Advance(0.13)
wound(300, 20)
assertEq(last("outgoing"), "Frostfire Bolt 300", "and the Frostfire hit the bolt's")
BT.flying, BT.dots = nil, nil
clear()
-- A hunter's Multi-Shot (CurseForge, feuerbanane on 1.30.0: "Multi-Shot also prints out no
-- text"): a physical shot that flies. Its hit is named, and shows with "Auto attacks" off.
BT.db.outSwings = false
fly(2643)
Advance(0.4)
wound(85, 1)
assertEq(last("outgoing"), "Multi-Shot 85", "Multi-Shot's hit is named, with auto attacks off")
fly(19434)
Advance(0.5)
wound(140, 1)
assertEq(last("outgoing"), "Aimed Shot 140", "and Aimed Shot's")
BT.db.outSwings = true
clear()
-- Only a hit of its school, on the mob it was cast at, while it can still be on its way
fly(116)   -- Frostbolt
Advance(0.4)
wound(27, 1)
assertEq(last("outgoing"), "27", "a swing landing meanwhile isn't the Frostbolt")
on("target", 0, 1, "DODGE")
assertEq(last("outgoing"), "Dodge", "nor is a swing that's dodged")
Advance(0.5)
on("nameplate2", 50, 16)
assertEq(last("outgoing"), "50", "nor a frost hit on another mob")
wound(52, 16)
assertEq(last("outgoing"), "Frostbolt 52", "the frost hit on the mob it was cast at")
fly(116)
Advance(2.6)
wound(53, 16)
assertEq(last("outgoing"), "53", "too long after the cast: something else")
fly(116)
Advance(0.9)
on("target", 0, 16, "RESIST")
assertEq(last("outgoing"), "Frostbolt Resist", "a resist is the spell's")
fly(116)
Advance(0.9)
on("target", 0, 1, "WOUND", "RESIST")
assertEq(last("outgoing"), "Frostbolt Resist", "a resist is the spell's, whatever school the game gives it")
clear()
-- The mob it was cast at, even once you've moved to another
fly(116)
STATE.who.target = "mobB"
Advance(0.7)
on("nameplate1", 51, 16)
assertEq(last("outgoing"), "Frostbolt 51", "it lands on the mob it was cast at")
STATE.who.target = "mobA"
-- Two on their way: they land in turn
fly(133)
Advance(0.3)
fly(133)
Advance(0.6)
wound(70, 4)
Advance(0.3)
wound(71, 4)
assertEq(table.concat(lines("outgoing"), " / "):match("Fireball 70 / Fireball 71$"), "Fireball 70 / Fireball 71",
    "each cast names one hit")
BT.dots = nil
clear()
-- In its cast's own frame: a swing isn't it; its own hit, when it needs no time to land, is
fly(116)
wound(27, 1)
assertEq(last("outgoing"), "27", "a swing landing with the cast isn't the Frostbolt, even the first time")
Advance(0.5)
wound(54, 16)
assertEq(last("outgoing"), "Frostbolt 54", "the Frostbolt still lands after")
fly(5176)   -- Wrath
wound(40, 8)
assertEq(last("outgoing"), "Wrath 40", "a hit of its school with the cast is the cast's")
Advance(0.5)
wound(41, 8)
assertEq(last("outgoing"), "41", "and it isn't waited for again")
fly(5176)
on("target", 0, 1, "DODGE")
assertEq(last("outgoing"), "Dodge", "a swing dodged with the cast isn't the Wrath")
Advance(0.5)
wound(42, 8)
assertEq(last("outgoing"), "Wrath 42", "the Wrath still lands")
clear()
-- With a tick of yours of the same school: the tick on its beat, unless its amount says otherwise
BT.flying, BT.dots = nil, nil
fly(5570)   -- Insect Swarm: nature, every 2 seconds
Advance(2)
wound(9, 8)
assertEq(last("outgoing"), "Insect Swarm 9", "its first tick")
Advance(1.5)
fly(5176)
Advance(0.5)
wound(45, 8)
assertEq(last("outgoing"), "Wrath 45", "a Wrath landing on the swarm's beat, for more than its ticks: the Wrath")
Advance(2)
wound(9, 8)
assertEq(last("outgoing"), "Insect Swarm 9", "the next tick")
Advance(1.5)
fly(5176)
Advance(0.5)
wound(9, 8)
assertEq(last("outgoing"), "Insect Swarm 9", "a tick for what its ticks hit for, while a Wrath is on its way: the tick")
Advance(0.6)
wound(44, 8)
assertEq(last("outgoing"), "Wrath 44", "and then the Wrath")
BT.dots = nil
clear()
-- Something much smaller of its school landing meanwhile (a mage's Ignite) isn't it, once it's been seen to land
BT.flying, BT.flightLeast = nil, nil
fly(133)
Advance(0.8)
wound(300, 4)
assertEq(last("outgoing"), "Fireball 300", "a Fireball lands")
BT.dots = nil
fly(133)
Advance(0.5)
wound(60, 4)
assertEq(last("outgoing"), "60", "an Ignite tick for a fifth of it, while the next is on its way: not the Fireball")
Advance(0.3)
wound(280, 4)
assertEq(last("outgoing"), "Fireball 280", "the Fireball, for about what it hit for before")
fly(133)
Advance(0.8)
wound(120, 4, "RESIST")
assertEq(last("outgoing"), "Fireball 120 |cffb0b0b0(resisted)|r", "partly resisted, it's still the Fireball")
STATE.spellNames[143] = "Fireball"
fly(143)   -- a lower rank of it
Advance(0.8)
wound(40, 4)
assertEq(last("outgoing"), "Fireball 40", "a lower rank hits for less, and goes by its own amounts")
STATE.spellNames[143] = nil
BT.dots = nil
clear()
-- Landing in the frame of an instant cast of the same school: one hit on the mob is the cast's, the other the Fireball's
BT.flightLeast = nil
fly(133)
Advance(0.8)
fly(2136)   -- Fire Blast
wound(80, 4)
wound(300, 4)
assertEq(table.concat(lines("outgoing"), " / "), "Fire Blast 80 / Fireball 300", "the cast's hit, and the Fireball")
BT.dots = nil
clear()
hidden(70)
fly(133)
Advance(0.8)
hidden(71) fly(2136) hidden(72) wound(81, 4) hidden(73) wound(301, 4)
assertEq(table.concat(lines("outgoing"), " / "), "Fire Blast 81 / Fireball 301", "the same with the combat lines arriving")
Advance(0.5)
hidden(74) fly(2136) hidden(75) wound(82, 4)
assertEq(last("outgoing"), "Fire Blast 82", "with nothing on its way, the cast's hit as before")
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots = nil, nil, nil, nil
clear()
-- A Holy hit with your swing is your seal's, even with a Hammer of Wrath on its way
STATE.spellNames[24275] = "Hammer of Wrath"
BT.seal = nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-seal", 21084)
fly(24275)
Advance(0.3)
wound(30, 1)
wound(12, 2)
assertEq(table.concat(lines("outgoing"), " / "), "30 / Seal of Righteousness 12", "the seal's hit beside your swing")
Advance(0.4)
wound(250, 2)
assertEq(last("outgoing"), "Hammer of Wrath 250", "and then the Hammer of Wrath")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-seal", 20271)
BT.seal = nil
clear()
-- In a group, a hit is yours only with a line of yours: someone else's doesn't use yours up
STATE.group = true
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.flightLeast = true, nil, nil, nil
fly(133)
Advance(0.5)
wound(55, 4)
assertEq(#lines("outgoing"), 0, "a fire hit with no line of yours isn't yours")
Advance(0.3)
hidden(60)
wound(62, 4)
assertEq(last("outgoing"), "Fireball 62", "yours, with its line, is still the Fireball")
STATE.group = false
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.flying = nil, nil, nil, nil, nil
-- Forgotten once they can't land any more
fly(116)
Advance(5)
fire("PLAYER_REGEN_ENABLED")
assertEq(#BT.flying, 0, "a spell that never landed is forgotten")
-- Debug says what a hit was taken for
BT.db.debug, BT.recorded = true, {}
fly(116)
Advance(0.5)
wound(56, 16)
BT:FlushHits(true)
assert(table.concat(BT.recorded, "\n"):find("cast of Frostbolt", 1, true), "debug names the spell")
BT.db.debug = false
BT.db.merge = true
clear()

step("explosives you throw (issue #6)")
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "me" }
STATE.unit.mobC = { enemy = true, guid = "Creature-0-1-2-3-100-00000C" }   -- not after you
STATE.group, STATE.who.target = false, "mobA"
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = "mobA", "mobB", "mobC"
STATE.spellNames[4054], STATE.spellNames[13241], STATE.spellNames[19821] = "Rough Dynamite", "Goblin Sapper Charge", "Arcane Bomb"
STATE.spellIcons[4054] = 133714
freshFight()
BT.thrown = nil
SetIcons(false)
BT.db.merge = false
local function throw(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-throw", id) end
local function on(unit, amount, school, action, flag)
    fire("UNIT_COMBAT", unit, action or "WOUND", flag or "", amount, school)
end
-- Dynamite goes off a moment after the throw, on every mob where it lands
throw(4054)
assertEq(#lines("outgoing"), 0, "nothing lands with the throw")
Advance(0.9)
on("target", 30, 4)
on("nameplate2", 28, 4)
on("nameplate3", 27, 4)
assertEq(table.concat(lines("outgoing"), " / "), "Rough Dynamite 30 / Rough Dynamite 28 / Rough Dynamite 27",
    "every mob it hits, your target or not, gets its name")
Advance(0.3)
on("target", 31, 4)
assertEq(last("outgoing"), "31", "it went off: a fire hit after that is something else")
clear()
-- With its icon, as your spells have
SetIcons(true)
throw(4054)
Advance(0.8)
on("nameplate2", 29, 4)
assertEq(last("outgoing"), "|T133714:0|t Rough Dynamite 29", "with the dynamite's icon")
SetIcons(false)
clear()
-- Only a hit of its school, while it can still be on its way
throw(4054)
Advance(0.5)
wound(25, 1)
assertEq(last("outgoing"), "25", "a swing landing meanwhile isn't the dynamite")
on("target", 0, 1, "DODGE")
assertEq(last("outgoing"), "Dodge", "nor is a dodged swing")
Advance(0.4)
on("target", 0, 4, "RESIST")
assertEq(last("outgoing"), "Rough Dynamite Resist", "a resist is the dynamite's")
throw(4054)
Advance(2.6)
on("target", 30, 4)
assertEq(last("outgoing"), "30", "too long after the throw: something else")
clear()
-- A Sapper Charge goes off at once, in the frame of its use
throw(13241)
on("target", 300, 4)
on("nameplate2", 290, 4)
assertEq(table.concat(lines("outgoing"), " / "), "Goblin Sapper Charge 300 / Goblin Sapper Charge 290",
    "a charge that goes off at once names its hits")
Advance(0.5)
on("target", 31, 4)
assertEq(last("outgoing"), "31", "and it's done after that")
clear()
-- Each explosive has its school: an Arcane Bomb's hit is arcane
throw(19821)
Advance(0.7)
on("target", 40, 4)
assertEq(last("outgoing"), "40", "a fire hit isn't an Arcane Bomb")
on("target", 41, 64)
assertEq(last("outgoing"), "Arcane Bomb 41", "an arcane one is")
-- Never landed: forgotten when the fight ends
throw(4054)
Advance(5)
fire("PLAYER_REGEN_ENABLED")
assertEq(#BT.thrown, 0, "a throw that never hit anything is forgotten")
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = nil, nil, nil
STATE.unit.mobC = nil
BT.db.merge = true
clear()

step("spells that keep hitting: channels and area spells")
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.unit.mobB = { enemy = true, guid = "Creature-0-1-2-3-100-00000B", target = "me" }
STATE.unit.mobC = { enemy = true, guid = "Creature-0-1-2-3-100-00000C" }   -- not after you
STATE.group, STATE.who.target = false, "mobA"
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = "mobA", "mobB", "mobC"
STATE.spellNames[10], STATE.spellNames[5143], STATE.spellNames[26573] = "Blizzard", "Arcane Missiles", "Consecration"
STATE.spellIcons[10] = 135857
freshFight()
BT.areaOn = nil
SetIcons(false)
BT.db.merge = false
local function on(unit, amount, school, action, flag)
    fire("UNIT_COMBAT", unit, action or "WOUND", flag or "", amount, school)
end
local function channel(id) fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-ch", id) end
local function stop(id) fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-ch", id) end
-- Blizzard: every mob in it, each time it hits, while you channel
channel(10)
Advance(1)
on("target", 40, 16)
on("nameplate2", 41, 16)
on("nameplate3", 39, 16)
assertEq(table.concat(lines("outgoing"), " / "), "Blizzard 40 / Blizzard 41 / Blizzard 39",
    "each mob it hits, your target or not, gets its name")
Advance(1)
on("target", 42, 16)
assertEq(last("outgoing"), "Blizzard 42", "and the next wave too")
Advance(0.5)
on("nameplate3", 38, 16)
assertEq(last("outgoing"), "Blizzard 38", "a mob that isn't after you, hit on its own")
on("target", 30, 4)
assertEq(last("outgoing"), "30", "a hit of another school isn't the Blizzard")
SetIcons(true)
Advance(1)
on("target", 43, 16)
assertEq(last("outgoing"), "|T135857:0|t Blizzard 43", "with its icon")
SetIcons(false)
on("target", 0, 16, "RESIST")
assertEq(last("outgoing"), "Blizzard Resist", "a resist is the Blizzard's")
stop(10)
Advance(0.5)
on("target", 44, 16)
assertEq(last("outgoing"), "Blizzard 44", "what was already falling as you stopped still lands")
Advance(0.6)
on("target", 45, 16)
assertEq(last("outgoing"), "45", "after you stopped channeling: something else")
clear()
-- With hidden amounts and "Add up rapid hits" on: one wave is one line, counted
BT.db.merge = true
channel(10)
Advance(1)
on("target", Secret(40), 16)
on("nameplate2", Secret(41), 16)
on("nameplate3", Secret(39), 16)
assertEq(#lines("outgoing"), 1, "a hidden Blizzard wave on three mobs: one line")
assertEq(BT.areas.outgoing.active[1].text.__shown, "Blizzard <secret> |cffb0b0b0(3 hits)|r",
    "the last hit, and how many")
stop(10)
BT.db.merge = false
clear()
-- The longest it can last, without a stop
channel(10)
Advance(8.5)
on("target", 46, 16)
assertEq(last("outgoing"), "Blizzard 46", "a moment after its 8 seconds: still landing")
Advance(0.6)
on("target", 47, 16)
assertEq(last("outgoing"), "47", "past its time and the slack: something else")
clear()
-- Arcane Missiles: only the mob you channel at
channel(5143)
Advance(0.6)
on("nameplate2", 20, 64)
assertEq(last("outgoing"), "20", "an arcane hit on another mob isn't the missiles")
on("target", 21, 64)
assertEq(last("outgoing"), "Arcane Missiles 21", "the one you channel at")
STATE.who.target = "mobB"
Advance(0.6)
on("nameplate1", 22, 64)
assertEq(last("outgoing"), "Arcane Missiles 22", "even once you've moved your target")
STATE.who.target = "mobA"
stop(5143)
clear()
-- Starshards (a Night Elf priest's, 1.35.0, CurseForge): Arcane ticks on the mob you channel at
STATE.spellNames[10797] = "Starshards"
channel(10797)
Advance(2)
on("target", 34, 64)
assertEq(last("outgoing"), "Starshards 34", "a Starshards tick is named")
on("nameplate2", 19, 64)
assertEq(last("outgoing"), "19", "an arcane hit on another mob isn't Starshards")
stop(10797)
Advance(1.1)
on("target", 35, 64)
assertEq(last("outgoing"), "35", "after the channel: not Starshards")
clear()
-- Wrack (Forever's Affliction talent): a channel on the mob you aim it at, Shadow every second,
-- with its icon. While it lasts your Corruption there ticks twice as fast (every 1.5s).
STATE.spellNames[1316697], STATE.spellNames[172] = "Wrack", "Corruption"
STATE.spellIcons[1316697] = 136163
BT.periodic, BT.dots = nil, nil
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cor", 172)
Advance(3)
on("target", 30, 32)
assertEq(last("outgoing"), "Corruption 30", "Corruption ticks on its 3s beat")
channel(1316697)
SetIcons(true)
Advance(1)
on("target", 60, 32)
assertEq(last("outgoing"), "|T136163:0|t Wrack 60", "a Wrack tick, named and with its icon")
SetIcons(false)
Advance(0.5)
on("target", 31, 32)
assertEq(last("outgoing"), "Corruption 31", "under Wrack, Corruption ticks 1.5s after its last tick")
Advance(0.5)
on("target", 61, 32)
assertEq(last("outgoing"), "Wrack 61", "and Wrack's next second is Wrack's")
on("nameplate2", 25, 32)
assertEq(last("outgoing"), "25", "a shadow hit on another mob isn't Wrack")
Advance(1)
on("target", 32, 32)
assertEq(last("outgoing"), "Corruption 32", "Corruption again 1.5s on")
on("target", 0, 32, "RESIST")
assertEq(last("outgoing"), "Wrack Resist", "a resist while you channel is Wrack's")
stop(1316697)
Advance(1.1)
on("target", 62, 32)
assertEq(last("outgoing"), "62", "after you stopped channeling: not Wrack")
Advance(1.9)
on("target", 33, 32)
assertEq(last("outgoing"), "Corruption 33", "with Wrack over, Corruption is back to every 3s")
BT.dots = nil
clear()
-- Consecration: lasts its 8 seconds whatever you do
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons", 26573)
Advance(1)
on("target", 12, 2)
on("nameplate3", 12, 2)
assertEq(table.concat(lines("outgoing"), " / "), "Consecration 12 / Consecration 12", "it burns every mob on it")
-- each mob once a second from the cast: a Holy hit half way between isn't its tick
Advance(0.5)
on("target", 9, 2)
assertEq(last("outgoing"), "9", "off its beat: not Consecration")
Advance(5.5)
on("target", 13, 2)
assertEq(last("outgoing"), "Consecration 13", "for its 8 seconds")
-- "DoTs and area spells" off: its ticks are hidden
BT.db.outTicks = false
Advance(1)
local before = #lines("outgoing")
on("target", 13, 2)
assertEq(#lines("outgoing"), before, "turned off: Consecration's ticks are hidden")
BT.db.outTicks = true
Advance(2.1)
on("target", 14, 2)
assertEq(last("outgoing"), "14", "and no longer")
on("nameplate3", 15, 2)
assertEq(last("outgoing"), "14", "a mob that isn't after you, with nothing of yours there: not shown")
clear()
-- Consecration's tick with Retribution Aura on and no line of yours with it (the mob dying in
-- that moment: a player's screenshot, a bare "6" under "7 Retribution Aura"). It waited for a
-- blow on you as the aura's answer, none came, and it was shown with no name.
do
    local wasClassCons = STATE.class
    STATE.class = "PALADIN"
    STATE.buffs = { { name = "Retribution Aura", spellId = 10301 } }
    fire("PLAYER_REGEN_ENABLED")
    BT.db.shieldAmounts = {}
    BT.db.debug, BT.recorded = true, {}
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cons2", 26573)
    Advance(1)
    hidden(30) on("target", 6, 2)
    Advance(1)
    on("target", Secret(6), 2)   -- (the game sent no line for it)
    Advance(1.5)
    local why
    for _, r in ipairs(BT.recorded) do why = r:match("target %(hidden amount%): (.+)$") or why end
    assertEq(why, "tick of Consecration (nothing else came for it)", "named as Consecration's tick")
    -- a blow on you just before, answered by the aura: the extra hit is still the tick
    BT.recorded = {}
    blow() on("target", Secret(7), 2)
    Advance(0.5)   -- (Consecration's beat: 4s after its cast)
    on("target", Secret(6), 2)
    Advance(1.5)
    local named = {}
    for _, r in ipairs(BT.recorded) do
        local what = r:match("target %(hidden amount%): (.+)$")
        if what and not what:match("^waiting") then named[#named + 1] = what end
    end
    assertEq(table.concat(named, " / "), "shield of Retribution Aura / tick of Consecration (nothing else came for it)",
        "the aura answers the blow, the other hit is Consecration's")
    -- Consecration over: a lone Holy hit is shown as it is, as before
    Advance(6)
    BT.recorded = {}
    on("target", Secret(6), 2)
    Advance(1.5)
    why = nil
    for _, r in ipairs(BT.recorded) do why = r:match("target %(hidden amount%): (.+)$") or why end
    assertEq(why, "nothing came for it: shown", "no spell of yours burning there: shown as it is")
    BT.db.debug, BT.recorded = false, nil
    STATE.buffs = {}
    fire("PLAYER_REGEN_ENABLED")
    BT.areaOn = nil
    clear()
    STATE.class = wasClassCons
end
STATE.who.nameplate1, STATE.who.nameplate2, STATE.who.nameplate3 = nil, nil, nil
STATE.unit.mobC = nil
BT.areaOn = nil

step("weapon and gear procs")
STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
freshFight()
STATE.equipped[16] = { name = "Shadowfang", icon = 135315,
    lines = { "Chance on hit: Shadow bolt the enemy for 30 Shadow damage." } }
STATE.equipped[17] = { name = "Quel'Serrar", icon = 135349, lines = { "Fiery Weapon" } }
STATE.equipped[18] = { name = "Ice Barbed Spear", icon = 135130,
    lines = { "Chance on hit: Blasts a target for 95 to 105 Frost damage." } }
STATE.equipped[13] = { name = "Hand of Justice", lines = { "Equip: 2% chance on hit to gain an extra attack." } }
fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
assertEq(#BT.itemProcs, 3, "three procs read from your gear (an extra attack does no damage of its own)")
assertEq(BT.itemProcs[1].name .. " " .. BT.itemProcs[1].school .. " " .. BT.itemProcs[1].most, "Shadowfang 32 30",
    "Shadowfang, Shadow, up to 30")
local function on(unit, amount, school, action, flag)
    fire("UNIT_COMBAT", unit, action or "WOUND", flag or "", amount, school)
end
-- With your swing, in the same frame
SetIcons(true)
wound(55, 1)
on("target", 30, 32)
assertEq(table.concat(lines("outgoing"), " / "), "|T135315:0|t 55 / |T135315:0|t Shadowfang 30",
    "the proc beside your swing is named after the weapon, with its icon (and the swing has the weapon's)")
SetIcons(false)
Advance(1)
on("target", 29, 32)
assertEq(last("outgoing"), "Shadowfang 29", "a moment after the swing, it still is")
Advance(2)
on("target", 28, 32)
assertEq(last("outgoing"), "28", "with no swing of yours just before: not the proc")
wound(55, 1)
on("target", 80, 32)
assertEq(last("outgoing"), "80", "too big for it: something else")
on("target", 40, 4)
assertEq(last("outgoing"), "Fiery Weapon 40", "an enchant's: named after the enchant")
on("target", 104, 16)
assertEq(last("outgoing"), "Ice Barbed Spear 104", "one that hits for a range: up to its most")
on("target", 150, 16, "WOUND", "")
assertEq(last("outgoing"), "150", "over its most: not it")
-- An Equip line in other words, named by the item's own spell (GitHub #199, a rogue's /btf gear:
-- Heart of Wyrmthalak, "-> not understood", so its Flame Lash hits showed unnamed and the Spells
-- tab couldn't hide them)
do
STATE.equipped[16], STATE.equipped[17], STATE.equipped[18] = nil, nil, nil
STATE.equipped[14] = { name = "Heart of Wyrmthalak", id = 22321, icon = 135123, lines = {
    "Equip: Melee and Ranged attacks have a chance to deal 112 to 168 Fire damage. Deals 3 times as much damage to Orcs." } }
STATE.itemQuality, STATE.itemSpells = { [22321] = 3 }, { [22321] = 27656 }
STATE.spellNames[27656] = "Flame Lash"
fire("PLAYER_EQUIPMENT_CHANGED", 14, true)
local lash = BT.itemProcs[1]
assertEq(lash and (lash.name .. " " .. lash.school .. " " .. lash.most), "Flame Lash 4 504",
    "a \"chance to deal\" Equip line is a proc, named by the item's spell, up to 3 times its most (Orcs)")
Advance(1)
wound(55, 1)
on("target", 140, 4)
assertEq(last("outgoing"), "Flame Lash 140", "its Fire hit beside your swing is named Flame Lash")
local report = {}
BT:ScanItemShields(report)
local said
for _, r in ipairs(report) do if r:find("chance to deal", 1, true) then said = r end end
assertEq(said and said:match("%-> (.+)$"), "chance on hit: Fire, up to 504 (Flame Lash)", "/btf gear says what it was taken for")
STATE.itemSpells = nil
fire("PLAYER_EQUIPMENT_CHANGED", 14, true)
assertEq(BT.itemProcs[1] and BT.itemProcs[1].name, "Heart of Wyrmthalak", "no spell known for it: named after the item")
STATE.equipped[14], STATE.itemQuality, STATE.spellNames[27656] = nil, nil, nil
end
STATE.equipped[16], STATE.equipped[17], STATE.equipped[18], STATE.equipped[13] = nil, nil, nil, nil
fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
Advance(0.5)
wound(55, 1)
on("target", 30, 32)
assertEq(last("outgoing"), "30", "the weapon taken off: no proc")
STATE.who.nameplate1 = nil
BT.struck = nil
BT.db.merge = true
clear()

step("rogue poisons: Instant, Wound and Deadly Poison on your weapons")
-- CurseForge (TheFarbod, 1.24.0): poison damage showed as plain numbers. A poison's tooltip line
-- has its rank and time left ("Instant Poison III (30 min)"), so it never matched an enchant's
-- name; and Deadly Poison ticks every 3s for 12s, long after the blow that put it on.
do
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    freshFight()
    BT.struck = nil
    BT.db.merge = false
    STATE.spellNames[8680], STATE.spellNames[13218], STATE.spellNames[2818] = "Instant Poison", "Wound Poison", "Deadly Poison"
    STATE.spellIcons[8680], STATE.spellIcons[2818], STATE.spellIcons[13218] = 132273, 132290, 134197
    local function on(amount, school) fire("UNIT_COMBAT", "target", "WOUND", "", amount, school) end
    -- Instant Poison alone, on the main hand
    STATE.equipped[16] = { name = "Kingsfall", icon = 135662, lines = { "Instant Poison III (30 min)" } }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    local p1 = BT.itemProcs[1]
    assertEq(p1 and (p1.name .. " " .. p1.school .. " " .. p1.id), "Instant Poison 8 8680",
        "the poison's line is read past its rank and time left")
    wound(60, 1)
    on(25, 8)
    assertEq(last("outgoing"), "Instant Poison 25", "Instant Poison beside your blow is named")
    SetIcons(true)
    wound(60, 1)
    on(26, 8)
    assertEq(last("outgoing"), "|T132273:0|t Instant Poison 26", "with the poison's icon")
    SetIcons(false)
    Advance(3)
    on(27, 8)
    assertEq(last("outgoing"), "27", "with no blow of yours just before: not the poison")
    -- Wound Poison, any rank, with charges in its line too
    STATE.equipped[16].lines = { "Wound Poison IV (12 min) (40 charges)" }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    wound(60, 1)
    on(20, 8)
    assertEq(last("outgoing"), "Wound Poison 20", "Wound Poison's line, rank, time and charges: named")
    -- Instant Poison on the main hand, Deadly Poison on the off hand (both Nature)
    STATE.equipped[16].lines = { "Instant Poison VI (29 min)" }
    STATE.equipped[17] = { name = "Gutgore Ripper", icon = 135651, lines = { "Deadly Poison V (30 min)" } }
    fire("PLAYER_EQUIPMENT_CHANGED", 17, true)
    assertEq(#BT.itemProcs, 2, "a poison on each hand")
    Advance(5)
    wound(60, 1)
    on(110, 8)
    assertEq(last("outgoing"), "Instant Poison 110", "beside your blow, in its frame: Instant Poison")
    Advance(3)
    on(30, 8)
    assertEq(last("outgoing"), "Deadly Poison 30", "3s after your blow, alone: a Deadly Poison tick")
    Advance(1.8)
    wound(60, 1)
    Advance(0.4)
    on(30, 8)
    assertEq(last("outgoing"), "Deadly Poison 30",
        "a moment after your blow, not in its frame: Deadly's tick (its first one has no beat to go by)")
    Advance(3)
    wound(60, 1)
    on(115, 8)
    assertEq(last("outgoing"), "Instant Poison 115", "in your blow's own frame: Instant Poison")
    Advance(3)
    on(31, 8)
    Advance(3)
    on(32, 8)
    assertEq(last("outgoing"), "Deadly Poison 32", "it keeps ticking after you stop swinging")
    Advance(10)
    on(33, 8)
    assertEq(last("outgoing"), "33", "long after your last blow on it: not Deadly Poison")
    -- Instant Poison alone keeps the moment after your blow (its hit can come a frame late)
    STATE.equipped[17] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
    wound(60, 1)
    Advance(0.4)
    on(105, 8)
    assertEq(last("outgoing"), "Instant Poison 105", "Instant alone: a moment after your blow is still its")
    -- A weapon's own Nature "Chance on hit" on the other hand: the poison goes off far more often
    -- (on the main hand, read first; the poison on the off hand)
    local poisoned = STATE.equipped[16]
    STATE.equipped[16] = { name = "Electrocutioner Leg", icon = 135650,
        lines = { "Chance on hit: Blasts your enemy with lightning, dealing 10 to 20 Nature damage." } }
    STATE.equipped[17] = poisoned
    fire("PLAYER_EQUIPMENT_CHANGED", 17, true)
    Advance(2)
    wound(60, 1)
    on(15, 8)
    assertEq(last("outgoing"), "Instant Poison 15", "a poison comes before a weapon's own Nature proc")
    STATE.equipped[16], STATE.equipped[17] = poisoned, nil
    fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
    -- Deadly Poison alone: its ticks are its, and "DoT ticks" off hides them
    STATE.equipped[16] = nil
    STATE.equipped[17] = { name = "Gutgore Ripper", icon = 135651, lines = { "Deadly Poison V (30 min)" } }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
    wound(60, 1)
    Advance(3)
    on(30, 8)
    assertEq(last("outgoing"), "Deadly Poison 30", "Deadly Poison alone: its tick is named")
    BT.db.outTicks = false
    Advance(3)
    local before = #lines("outgoing")
    on(30, 8)
    assertEq(#lines("outgoing"), before, "a Deadly Poison tick is a DoT tick: hidden with ticks off")
    BT.db.outTicks = true
    -- The game colors the poison's line, and putting a poison on fires UNIT_INVENTORY_CHANGED, a
    -- moment before the tooltip has it (CurseForge, TheFarbod, 1.24.1)
    STATE.equipped[17] = nil
    STATE.equipped[16] = { name = "Kingsfall", icon = 135662 }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    assertEq(#BT.itemProcs, 0, "no poison on yet")
    fire("UNIT_INVENTORY_CHANGED", "player")
    STATE.equipped[16].lines = { "|cff00ff00Instant Poison VI (30 min) (60 charges)|r" }
    STATE.weaponEnchants = { [0] = { { hasEnchant = true, enchantType = 0, timeLeft = 1800000, charges = 60,
        enchantID = 625 } } }
    Advance(0.1)
    fire("UNIT_INVENTORY_CHANGED", "player")
    Advance(0.2)
    assertEq(#BT.itemProcs, 0, "the gear is read a moment after the last change, not at once")
    Advance(0.2)
    assertEq(BT.itemProcs[1] and BT.itemProcs[1].name, "Instant Poison",
        "read after the poison went on, past its color codes, charges and time left")
    -- Looting fires UNIT_INVENTORY_CHANGED too: with nothing you wear changed, the tooltips aren't
    -- read again (a player's report: a small hitch with each item looted). Not even when the
    -- poison's time and charges ran down.
    do
        local reads, realGet = 0, C_TooltipInfo.GetInventoryItem
        C_TooltipInfo.GetInventoryItem = function(...) reads = reads + 1 return realGet(...) end
        STATE.weaponEnchants[0][1].timeLeft, STATE.weaponEnchants[0][1].charges = 1700000, 55
        for _ = 1, 3 do fire("UNIT_INVENTORY_CHANGED", "player") Advance(0.5) end
        assertEq(reads, 0, "a loot: the gear isn't read again")
        STATE.weaponEnchants[0][1].enchantID = 626
        fire("UNIT_INVENTORY_CHANGED", "player") Advance(0.5)
        assertEq(reads, 19, "another poison on the weapon: read again")
        reads = 0
        STATE.equipped[11] = { name = "Ring", id = 999 }
        fire("UNIT_INVENTORY_CHANGED", "player") Advance(0.5)
        assertEq(reads, 19, "a new piece put on: read again")
        STATE.equipped[11] = nil
        C_TooltipInfo.GetInventoryItem = realGet
        fire("UNIT_INVENTORY_CHANGED", "player") Advance(0.5)
    end
    -- No icon from the poison's spell: the one the game shows for the weapon's poison
    STATE.weaponEnchants = { [0] = { { hasEnchant = true, enchantType = 0, timeLeft = 1800000, charges = 60,
        enchantID = 625, enchantIconID = 136007 } } }
    STATE.spellIcons[8680], BT.iconCache = nil, nil
    fire("UNIT_INVENTORY_CHANGED", "player")
    Advance(0.5)
    SetIcons(true)
    Advance(2)
    wound(60, 1)
    on(90, 8)
    assertEq(last("outgoing"), "|T136007:0|t Instant Poison 90", "with the icon the game shows for the weapon's poison")
    SetIcons(false)
    STATE.weaponEnchants = nil
    STATE.equipped[16] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 16, false)
    -- A poison's name on another slot (a trinket called that) is not a poison on your weapon
    STATE.equipped[17] = nil
    STATE.equipped[13] = { name = "Odd Trinket", lines = { "Instant Poison" } }
    fire("PLAYER_EQUIPMENT_CHANGED", 13, true)
    assertEq(#BT.itemProcs, 0, "only a weapon carries a poison")
    STATE.equipped[13] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 13, false)
    BT.struck = nil
    STATE.who.nameplate1 = nil
    BT.db.merge = true
    clear()
end

step("Serpent Sting: its ticks are timed from when the shot lands")
-- CurseForge (1.24.1): "Serpent Sting for Hunters is only showing a number. No name or icon." The
-- sting is a shot: it lands a moment after the cast, and its ticks were off the beat counted
-- from the cast, so none was ever named.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    STATE.spellNames[1978], STATE.spellIcons[1978] = "Serpent Sting", 132204
    BT.periodic = nil
    local function on(amount) fire("UNIT_COMBAT", "target", "WOUND", "", amount, 8) end
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sting", 1978)
    Advance(3.8)   -- (landed 0.8s after the cast)
    on(12)
    assertEq(last("outgoing"), "Serpent Sting 12", "its first tick, late by the shot's flight: named")
    SetIcons(true)
    Advance(3)
    on(12)
    assertEq(last("outgoing"), "|T132204:0|t Serpent Sting 12", "then on its own beat, with its icon")
    SetIcons(false)
    Advance(1.5)
    on(40)
    assertEq(last("outgoing"), "40", "a Nature hit off its beat isn't it")
    BT.dots = nil
    clear()
end

step("gear that adds a set amount to every hit: Cursed Murloc Eye, and Hide hits below")
-- CurseForge (1.21.5): "Cursed Murloc Eye still shows the 2 shadow damage even you hide hits below
-- 5". The Eye adds 2 Shadow to every spell and attack; the game hides its number in a fight, and
-- a hidden number always showed. It's named now, and its amount is known, so the setting hides it.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    STATE.equipped[13] = { name = "Cursed Murloc Eye", icon = 133884,
        lines = { "Equip: Spells and attacks deal 2 Shadow damage. Deals 4 times as much damage to Murlocs." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 13, true)
    local eye = BT.itemProcs[1]
    assertEq(eye and (eye.name .. " " .. eye.school .. " " .. eye.amount .. " x" .. eye.times .. " " .. eye.versus),
        "Cursed Murloc Eye 32 2 x4 Murloc", "read from the trinket: 2 Shadow, 4 times as much to Murlocs")
    local function hiddenOn(n, school) fire("UNIT_COMBAT", "target", "WOUND", "", Secret(n), school) end
    -- Beside your swing, hidden: named after the trinket, its number still drawn by the game
    wound(40, 1)
    hiddenOn(2, 32)
    assertEq(#lines("outgoing"), 2, "your swing and the Eye's hit")
    BT:FlushHits(true)
    local a = BT.areas.outgoing.active
    assertEq(a[#a].text.__shown, "Cursed Murloc Eye <secret>", "the hidden hit is the Eye's")
    clear()
    -- Hide hits below 5: the Eye's 2 goes, hidden number or not; your swing stays
    BT.db.minDamage = 5
    wound(40, 1)
    hiddenOn(2, 32)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "hidden hits below 5: the Eye's hidden 2 isn't shown")
    Advance(2)
    wound(41, 1)
    fire("UNIT_COMBAT", "target", "WOUND", "", 2, 32)
    assertEq(last("outgoing"), "41", "nor a readable one")
    -- With a Frost spell's hit too (spells, not only attacks)
    Advance(2)
    fire("UNIT_COMBAT", "target", "WOUND", "", 120, 16)
    hiddenOn(2, 32)
    assertEq(last("outgoing"), "120", "beside a spell's hit it's hidden too")
    -- CurseForge (OdysseaLUL, on 1.30.0): "it still shows some random damages from the cursed
    -- murloc eye... might be from the skills". The Eye's hit can come a moment before or after a
    -- spell's or ability's hit, not in the same frame: it waited for a swing that never came.
    Advance(2)
    hiddenOn(2, 32)
    Advance(0.4)
    fire("UNIT_COMBAT", "target", "WOUND", "", 120, 16)
    Advance(1.3)
    assertEq(table.concat(lines("outgoing"), " / "), "120", "the Eye's hit just before a spell's: hidden below 5")
    clear()
    Advance(2)
    fire("UNIT_COMBAT", "target", "WOUND", "", 120, 16)
    Advance(0.2)
    hiddenOn(2, 32)
    Advance(1.3)
    assertEq(table.concat(lines("outgoing"), " / "), "120", "the Eye's hit just after a spell's: hidden below 5")
    clear()
    -- (a Frost hit of the Eye's own school isn't the point: an ability's physical hit works too, a
    -- hidden one as well)
    Advance(2)
    hiddenOn(2, 32)
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(55), 1)
    Advance(1.3)
    assertEq(#lines("outgoing"), 1, "the Eye's hit before a hidden ability hit: only the ability shows")
    clear()
    -- GitHub #58 (1.53.2, OdysseaLUL, an Undead rogue): Touch of the Grave made every Shadow hit
    -- "may be a spell of yours", so the Eye's hit just before or after a spell's hit (Instant
    -- Poison, Nature) still showed as "2". The racial's drain comes with its heal on you in the
    -- same frame: with none, it's the Eye's
    do
        local wasClass = STATE.class
        STATE.class, STATE.race = "ROGUE", "Scourge"
        Advance(2)
        hiddenOn(2, 32)
        Advance(0.3)
        fire("UNIT_COMBAT", "target", "WOUND", "", 55, 8)
        Advance(1.3)
        assertEq(#lines("outgoing"), 1, "an Undead rogue: the Eye's hit before Instant Poison is hidden below 5")
        clear()
        Advance(2)
        fire("UNIT_COMBAT", "target", "WOUND", "", 55, 8)
        Advance(0.2)
        hiddenOn(2, 32)
        Advance(1.3)
        assertEq(#lines("outgoing"), 1, "and just after it")
        clear()
        STATE.class, STATE.race = wasClass, nil
    end
    -- (a warlock's hidden Shadow hit next to an Immolate may be a Shadow spell of theirs: shown)
    do
        local wasClass = STATE.class
        STATE.class = "WARLOCK"
        Advance(2)
        fire("UNIT_COMBAT", "target", "WOUND", "", 120, 4)
        Advance(0.2)
        hiddenOn(300, 32)
        Advance(1.3)
        assertEq(#lines("outgoing"), 2, "a warlock's hidden Shadow hit after a Fire hit isn't taken for the Eye")
        clear()
        Advance(2)
        hiddenOn(300, 32)
        Advance(0.3)
        fire("UNIT_COMBAT", "target", "WOUND", "", 120, 4)
        Advance(1.3)
        assertEq(#lines("outgoing"), 2, "nor one before it")
        STATE.class = wasClass
        clear()
    end
    -- A Shadow hit of 2 on its own, with nothing of yours beside it: it waits a moment for your
    -- swing, and when none comes it isn't the Eye's: shown
    Advance(3)
    hiddenOn(2, 32)
    assertEq(#lines("outgoing"), 0, "a hidden Shadow hit alone waits for your swing")
    Advance(1.3)
    assertEq(#lines("outgoing"), 1, "a hidden Shadow hit with no hit of yours beside it still shows")
    clear()
    -- GitHub #25 (1.24.3): with the combat lines on, the Eye's hit comes with its line, up to a
    -- second ahead of your swing's hit. It waits for the swing, then is the Eye's and is hidden.
    do
        local was = { STATE.filterApplied, STATE.filteredEvents }
        STATE.filterApplied, STATE.filteredEvents = true, true
        Advance(3)
        hidden(1)
        hiddenOn(2, 32)
        Advance(0.4)
        fire("PLAYER_SWING", 2.6, 0)
        hidden(2)
        wound(40, 1)
        Advance(1.3)
        assertEq(table.concat(lines("outgoing"), " / "), "40", "the Eye's hit ahead of your swing: hidden below 5")
        clear()
        BT.db.minDamage = 0
        Advance(3)
        hidden(1)
        hiddenOn(2, 32)
        Advance(0.4)
        fire("PLAYER_SWING", 2.6, 0)
        hidden(2)
        wound(40, 1)
        BT:FlushHits(true)
        local shown = {}
        for _, l in ipairs(BT.areas.outgoing.active) do shown[#shown + 1] = l.text.__shown end
        assertEq(table.concat(shown, " / "), "40 / Cursed Murloc Eye <secret>", "and named after the trinket, shown at 0 (once your swing lands)")
        BT.db.minDamage = 5
        STATE.filterApplied, STATE.filteredEvents = was[1], was[2]
        BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.swings = nil, nil, nil, nil
        clear()
    end
    -- A Murloc takes 8: with Hide hits below 5 it shows; below 10 it doesn't
    STATE.unit.mobA.creature = "Murloc"
    wound(40, 1)
    hiddenOn(8, 32)
    assertEq(#lines("outgoing"), 2, "on a Murloc it does 8, more than 5: shown")
    clear()
    BT.db.minDamage = 10
    wound(40, 1)
    hiddenOn(8, 32)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "and hidden below 10")
    STATE.unit.mobA.creature = nil
    clear()
    -- Two hidden Shadow hits side by side (a Shadow Bolt and the Eye) can't be told apart: neither
    -- is taken for the Eye, so a big one is never hidden by mistake
    BT.db.minDamage = 5
    local wasClass = STATE.class
    STATE.class = "WARLOCK"
    hiddenOn(300, 32)
    hiddenOn(2, 32)
    assertEq(#lines("outgoing"), 2, "two hidden Shadow hits together (a warlock): both shown")
    clear()
    -- GitHub #25 (1.27.1, a shaman's log): Stormstrike and its swing in one frame, each with the
    -- Eye's hidden Shadow hit. A shaman has no Shadow spells: both are the Eye's, hidden below 5.
    STATE.class = "SHAMAN"
    Advance(3)
    wound(40, 1)
    hiddenOn(2, 32)
    hiddenOn(2, 32)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "a shaman's two hidden Shadow hits beside a blow: both the Eye's")
    clear()
    -- (but not two on their own: they wait for a swing, and none comes)
    Advance(3)
    hiddenOn(2, 32)
    hiddenOn(2, 32)
    Advance(1.3)
    assertEq(#lines("outgoing"), 2, "two hidden Shadow hits with no blow of yours: shown")
    clear()
    -- An Undead shaman has Touch of the Grave (Shadow): with a heal on you in the frame (the
    -- racial's drain and its heal land together), the two are still in doubt
    STATE.race = "Scourge"
    Advance(3)
    wound(40, 1)
    hiddenOn(300, 32)
    hiddenOn(2, 32)
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(300), 1)
    Advance(1.3)
    assertEq(#lines("outgoing"), 3, "an Undead's two hidden Shadow hits with a heal on them: both shown")
    clear()
    -- GitHub #58 (1.53.2, an Undead rogue): with no heal on you, neither can be the racial's.
    -- Two blows' Eye hits in one frame were in doubt and showed as "2" with "Hide hits below" at 5
    Advance(3)
    wound(40, 1)
    hiddenOn(2, 32)
    hiddenOn(2, 32)
    Advance(1.3)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "an Undead's two Eye hits, no heal: both hidden below 5")
    STATE.race = nil
    STATE.class = wasClass
    clear()
    -- GitHub #25 (1.27.1): on a Russian client the tooltip isn't English, so the Eye was never
    -- read and its 2 always showed. It's known by its item ID, named by the tooltip's first line.
    STATE.equipped[13] = { id = 273840, name = "Проклятый глаз мурлока", icon = 133884,
        lines = { "Если на персонаже: заклинания и атаки наносят 2 ед. урона от темной магии." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 13, true)
    local ru = BT.itemProcs[1]
    assertEq(ru and (ru.name .. " " .. ru.school .. " " .. ru.amount .. " x" .. ru.times),
        "Проклятый глаз мурлока 32 2 x4", "a Russian Eye known by its ID")
    assertEq(#BT.itemProcs, 1, "once")
    Advance(3)
    wound(40, 1)
    hiddenOn(2, 32)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "a Russian client's Eye hidden below 5")
    clear()
    -- (the English tooltip read, with its ID too: still once)
    STATE.equipped[13] = { id = 273840, name = "Cursed Murloc Eye", icon = 133884,
        lines = { "Equip: Spells and attacks deal 2 Shadow damage. Deals 4 times as much damage to Murlocs." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 13, true)
    assertEq(#BT.itemProcs, 1, "an English Eye with its ID: read once")
    -- Russian Thorncursed Grips, by ID: melee only, Nature
    STATE.equipped[13] = nil
    STATE.equipped[10] = { id = 274159, name = "Терновые перчатки", icon = 132939,
        lines = { "Если на персонаже: ваши атаки оружием ближнего боя наносят 2 ед. урона от сил природы." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 10, true)
    local gr = BT.itemProcs[1]
    assertEq(gr and (gr.name .. " " .. gr.school .. " " .. gr.amount .. " " .. tostring(gr.melee)),
        "Терновые перчатки 8 2 true", "Russian Grips known by their ID")
    Advance(3)
    wound(40, 1)
    hiddenOn(2, 8)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "the Russian Grips' 2 hidden below 5")
    clear()
    -- Thorncursed Grips (GitHub #25): "Your melee weapon attacks deal 2 Nature damage to both you
    -- and your target". Only beside a weapon blow: a Nature hit of 2 beside a spell isn't theirs.
    STATE.equipped[13] = nil
    STATE.equipped[10] = { name = "Thorncursed Grips", icon = 132939,
        lines = { "Equip: Your melee weapon attacks deal 2 Nature damage to both you and your target." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 10, true)
    local grips = BT.itemProcs[1]
    assertEq(grips and (grips.name .. " " .. grips.school .. " " .. grips.amount .. " " .. tostring(grips.melee)),
        "Thorncursed Grips 8 2 true", "read from the gloves: 2 Nature, melee only")
    Advance(3)
    wound(40, 1)
    hiddenOn(2, 8)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "the Grips' hidden 2 beside your swing: hidden below 5")
    Advance(3)
    fire("UNIT_COMBAT", "target", "WOUND", "", 120, 16)
    hiddenOn(2, 8)
    Advance(1.3)
    assertEq(#lines("outgoing"), 2, "beside a Frost spell's hit only (and no swing after it), a Nature hit isn't the Grips'")
    clear()
    -- GitHub #25 (1.28.3, a shaman's log): with Lightning Shield on, the Grips' own 2 on you came
    -- as a "blow" and Windfury's three Nature hits (in doubt: a shaman has Nature spells) were named
    -- Lightning Shield. The Grips' hit on you is no blow, and it vouches for their hit on the mob.
    local wasClass = STATE.class
    STATE.class = "SHAMAN"
    BT.buffShields = { ["Lightning Shield"] = { name = "Lightning Shield", id = 324, school = 8 } }
    BT.db.debug, BT.recorded = true, {}
    local function gripsOnYou() fire("UNIT_COMBAT", "player", "WOUND", "", Secret(2), 8) end
    Advance(3)
    wound(40, 1)
    for _ = 1, 3 do hiddenOn(2, 8) gripsOnYou() end
    Advance(1.3)
    assertEq(table.concat(lines("outgoing"), " / "), "40", "Windfury's three Grips hits: all hidden below 5")
    for _, r in ipairs(BT.recorded) do
        assertEq(r:find("shield of", 1, true), nil, "none named Lightning Shield: " .. r)
    end
    assertEq(BT.lastBlow == nil or GetTime() - BT.lastBlow > 2, true, "the Grips' hit on you is no blow")
    clear()
    -- GitHub #25: Sporid Cape (its tooltip unread on a Russian client) answers the same blow as
    -- Lightning Shield. The shield names one hit; the other isn't the shield's again.
    BT.recorded = {}
    BT.db.minDamage = 0
    Advance(3)
    blow()
    hiddenOn(13, 8)
    hiddenOn(1, 8)
    assertEq(#lines("outgoing"), 2, "both shown")
    local named = 0
    for _, r in ipairs(BT.recorded) do
        if r:find("shield of Lightning Shield", 1, true) then named = named + 1 end
    end
    assertEq(named, 1, "one blow: Lightning Shield named once")
    -- Two blows close together: each one's answer is the shield's
    clear()
    BT.recorded = {}
    blow()
    Advance(0.3)
    blow()
    hiddenOn(13, 8)
    hiddenOn(13, 8)
    assertEq(#lines("outgoing"), 2, "both shown")
    named = 0
    for _, r in ipairs(BT.recorded) do
        if r:find("shield of Lightning Shield", 1, true) then named = named + 1 end
    end
    assertEq(named, 2, "two blows: two of Lightning Shield's")
    BT.db.debug, BT.recorded, BT.buffShields = false, nil, nil
    BT.db.minDamage = 5
    STATE.class = wasClass
    clear()
    BT.db.minDamage = 0
    STATE.equipped[10] = nil
    fire("PLAYER_EQUIPMENT_CHANGED", 10, false)
    BT.struck, BT.db.merge = nil, true
    clear()
end

step("gear read in any language (1.29.0): hits back, chance on hit, poisons, /btf gear")
-- GitHub #25 and others: gear was read from English tooltip text only, so on a Russian client
-- Sporid Cape, procs and poisons were unknown. The game marks the effect lines (their type, or
-- its translated label), numbers are the same everywhere, and a word per language says the school.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge, BT.db.minDamage = false, 0
    STATE.locale = "ruRU"
    ITEM_SPELL_TRIGGER_ONEQUIP = "Если на персонаже:"
    ITEM_SPELL_TRIGGER_ONPROC = "Вероятность при попадании:"
    -- Gear that hits back: an Equip line naming the attacker, one number and the school
    STATE.equipped[15] = { name = "Спороносный плащ", icon = 133762,
        lines = { "Если на персонаже: При получении удара в бою наносит атакующему 1 ед. урона от сил природы." } }
    -- Not one: a spell power line (a school and one number, but no attacker)
    STATE.equipped[11] = { name = "Кольцо", lines = { "Если на персонаже: Увеличивает урон от заклинаний сил природы на 12." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 15, true)
    local cape = BT.itemShields[1]
    assertEq(cape and (cape.name .. " " .. cape.amount .. " " .. cape.school), "Спороносный плащ 1 8", "a Russian cape hits back for 1 Nature")
    assertEq(#BT.itemShields, 1, "the spell power ring isn't one")
    Advance(3)
    fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1)
    fire("UNIT_COMBAT", "target", "WOUND", "", 1, 8)
    assertEq(last("outgoing"), "Спороносный плащ 1", "its hit is named after it")
    clear()
    -- Chance on hit, by the game's line type alone (no label to go by), with the Russian school word
    STATE.equipped[15], STATE.equipped[11] = nil, nil
    STATE.equipped[16] = { name = "Огненный меч", icon = 135271,
        lines = { { text = "Наносит цели от 95 до 105 ед. урона от огня.", type = 46 } } }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    local proc = BT.itemProcs[1]
    assertEq(proc and (proc.name .. " " .. proc.school .. " " .. proc.most), "Огненный меч 4 105", "a Russian Fire proc, up to 105")
    -- Two schools on one line: not taken
    STATE.equipped[16].lines = { "Вероятность при попадании: 20 ед. урона от огня и 20 ед. урона от магии льда." }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    assertEq(#BT.itemProcs, 0, "a line with two schools is left alone")
    -- A poison, by its spell's name in the game's language
    STATE.spellNames[8680] = "Мгновенный яд"
    STATE.equipped[16] = { name = "Кинжал", icon = 135641, lines = { "|cff00ff00Мгновенный яд III (30 мин)|r" } }
    fire("PLAYER_EQUIPMENT_CHANGED", 16, true)
    local poison = BT.itemProcs[1]
    assertEq(poison and (poison.name .. " " .. poison.id .. " " .. tostring(poison.poison)), "Мгновенный яд 8680 true",
        "a Russian Instant Poison")
    -- German: the school is part of the word ("Naturschaden")
    STATE.locale = "deDE"
    ITEM_SPELL_TRIGGER_ONEQUIP = "Anlegen:"
    STATE.equipped[16] = nil
    STATE.equipped[11] = { name = "Stachelring", lines = { "Anlegen: Fügt dem Angreifer 2 Naturschaden zu, wenn Ihr im Nahkampf getroffen werdet." } }
    fire("PLAYER_EQUIPMENT_CHANGED", 11, true)
    local ring = BT.itemShields[1]
    assertEq(ring and (ring.amount .. " " .. ring.school), "2 8", "a German ring hits back for 2 Nature")
    -- English isn't changed: the English text is still what's read there
    STATE.locale = "enUS"
    fire("PLAYER_EQUIPMENT_CHANGED", 11, true)
    assertEq(#BT.itemShields, 0, "on an English client a German line means nothing")
    -- /btf gear: what each item's lines were taken for, ready to copy
    STATE.locale = "ruRU"
    ITEM_SPELL_TRIGGER_ONEQUIP = "Если на персонаже:"
    STATE.equipped[11] = nil
    STATE.equipped[15] = { id = 6629, name = "Спороносный плащ", icon = 133762,
        lines = { "Если на персонаже: При получении удара в бою наносит атакующему 1 ед. урона от сил природы." } }
    STATE.equipped[13] = { id = 273840, name = "Глаз", lines = { "Если на персонаже: непонятная строка 2." } }
    local report = table.concat(BT:ReportGear(), "\n")
    assertEq(report:find("game language ruRU", 1, true) ~= nil, true, "the language")
    assertEq(report:find("slot 15: Спороносный плащ (item 6629)", 1, true) ~= nil, true, "each item with its ID")
    assertEq(report:find("-> hits back: 1 Nature", 1, true) ~= nil, true, "what its line was taken for")
    assertEq(report:find("непонятная строка 2. -> not understood", 1, true) ~= nil, true, "a line it couldn't read says so")
    assertEq(report:find("every hit (known by its item ID)", 1, true) ~= nil, true, "gear known by its ID")
    assertEq(#BT.recorded > 0, true, "ready for /btf copy")
    STATE.locale, ITEM_SPELL_TRIGGER_ONEQUIP, ITEM_SPELL_TRIGGER_ONPROC = nil, nil, nil
    STATE.spellNames[8680] = nil
    STATE.equipped = {}
    fire("PLAYER_EQUIPMENT_CHANGED", 15, false)
    BT.recorded = nil
    clear()
end

step("a hunter's pet and other hits while you shoot don't show your melee weapon (CurseForge)")
-- Tinter: "any damage not from my ranged weapon on hunter outputs with a symbol of my melee weapon.
-- Including pet/hawk damage." A physical hit nothing named got the main hand's icon. While you're
-- shooting (a ranged swing lately and no melee swing), it isn't your weapon's: with your pet on
-- that mob it's your pet's, marked (Pet); otherwise it gets the plain Attack icon.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    SetIcons(true)
    STATE.spellNames[75], STATE.spellIcons[75], STATE.spellIcons[6603] = "Auto Shot", 132369, 135274
    BT.iconCache = nil
    STATE.equipped[16] = { name = "Axe", icon = 132400, lines = {} }
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying = nil, nil, nil, nil
    -- Shooting: ranged swings (swingType 2)
    fire("PLAYER_SWING", 2.8, 2)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-as", 75)
    Advance(0.4)
    wound(70, 1)
    assertEq(last("outgoing"), "|T132369:0|t Auto Shot 70", "your Auto Shot, named")
    Advance(0.3)
    wound(33, 1)
    assertEq(last("outgoing"), "|T135274:0|t 33", "a physical hit with no pet: the Attack icon, not the axe")
    -- Your pet on the mob: its hits are your pet's
    STATE.pet = true
    STATE.unit.mobA.target = "pet"
    Advance(0.3)
    wound(21, 1)
    assertEq(last("outgoing"), "(Pet) 21", "your pet's hit: marked (Pet), no weapon icon")
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    assertEq(last("outgoing"), "(Pet) Dodge", "and its dodged attack")
    BT.db.outPet = false
    Advance(0.3)
    wound(22, 1)
    assertEq(last("outgoing"), "(Pet) Dodge", "\"Pet\" off hides them")
    BT.db.outPet = true
    clear()
    -- In melee (a main hand swing lately), your hit is your axe's as before. A hit no swing of yours
    -- matched is your pet's when it's on that mob (GitHub #195), the axe's only with no pet on it.
    fire("PLAYER_SWING", 2.6, 0)
    Advance(0.4)
    wound(50, 1)
    assertEq(last("outgoing"), "|T132400:0|t 50", "your own melee swing: the axe")
    Advance(0.5)
    wound(51, 1)
    assertEq(last("outgoing"), "(Pet) 51", "and while you're in melee, a hit with no swing on your pet's mob is your pet's")
    STATE.unit.mobA.target = "me"
    Advance(0.3)
    wound(52, 1)
    assertEq(last("outgoing"), "|T132400:0|t 52", "with no pet on it, a hit with no swing is still the axe's")
    STATE.pet, STATE.unit.mobA.target = false, "me"
    STATE.equipped[16] = nil
    SetIcons(false)
    BT.hands, BT.meleeAt, BT.swungAt = nil, nil, nil
    BT.db.merge = true
    clear()
end

step("wanding doesn't show your melee weapon (GitHub #40)")
-- A priest wanding saw their main hand's icon. A wand's miss (or resist) of its school was taken
-- for a swing; and a swing in the same moment as Shoot's cast is that shot, whatever hand the
-- game gives it.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    SetIcons(true)
    STATE.spellNames[5019], STATE.spellIcons[5019], STATE.spellIcons[6603] = "Shoot", 135463, 135274
    BT.iconCache = nil
    STATE.equipped[16] = { name = "Mace", icon = 133476, lines = {} }
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying = nil, nil, nil, nil
    -- the game calls the wand's swing a main hand one (0), in the frame of Shoot's cast
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w1", 5019)
    fire("PLAYER_SWING", 1.6, 0)
    assertEq(BT.meleeAt, nil, "the swing with Shoot's cast isn't a melee one")
    Advance(0.5)
    wound(25, 32)
    assertEq(last("outgoing"), "|T135463:0|t Shoot 25", "the wand's bolt, named")
    Advance(1.1)
    fire("PLAYER_SWING", 1.6, 0)   -- (the other way round: the swing first)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w2", 5019)
    assertEq(BT.meleeAt, nil, "nor one just before it")
    Advance(0.5)
    fire("UNIT_COMBAT", "target", "MISS", "", 0, 32)
    assertEq(last("outgoing"):find("133476", 1, true), nil, "the wand's miss: not the mace's icon")
    Advance(0.5)
    fire("UNIT_COMBAT", "target", "RESIST", "", 0, 32)
    assertEq((last("outgoing") or ""):find("133476", 1, true), nil, "nor a resist")
    -- In melee the mace is still yours
    clear()
    Advance(3)
    fire("PLAYER_SWING", 2.6, 0)
    Advance(0.4)
    wound(50, 1)
    assertEq(last("outgoing"), "|T133476:0|t 50", "a real melee swing: the mace")
    -- a miss of a magic school with nothing flying is still not a swing, even right after one
    fire("PLAYER_SWING", 2.6, 0)
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "MISS", "", 0, 32)
    assertEq((last("outgoing") or ""):find("133476", 1, true), nil, "a magic miss: not the mace's")
    STATE.equipped[16] = nil
    SetIcons(false)
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying = nil, nil, nil, nil
    BT.db.merge = true
    clear()
end

step("your pet's name instead of (Pet), and your hawk's hits on their own (CurseForge)")
-- Tinter: "Is there a way to separate damage coming from your hawk on hunter? And also a way to
-- add your pets name instead of just (pet)". Summon Hawk (Forever's Beast Mastery talent) sends
-- a hawk at your target: it dives (a physical hit) and keeps attacking for 18s, and its hits come
-- with no name, like your pet's.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    SetIcons(true)
    STATE.spellNames[75], STATE.spellIcons[75], STATE.spellIcons[6603] = "Auto Shot", 132369, 135274
    STATE.spellNames[1293241], STATE.spellIcons[1293241] = "Summon Hawk", 132172
    BT.iconCache, BT.periodic = nil, nil
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying, BT.hawks, BT.petName = nil, nil, nil, nil, nil, nil
    fire("PLAYER_SWING", 2.8, 2)
    -- Your pet, by its name
    STATE.pet, STATE.unit.pet = true, { name = "Fluffy" }
    STATE.unit.mobA.target = "pet"
    Advance(0.3)
    wound(21, 1)
    assertEq(last("outgoing"), "(Fluffy) 21", "your pet's hit, with its name")
    -- Its name hidden (a dungeon): the one read before stays
    STATE.unit.pet.secretName = true
    Advance(0.3)
    wound(22, 1)
    assertEq(last("outgoing"), "(Fluffy) 22", "a hidden name: the last one read")
    BT.petName = nil
    Advance(0.3)
    wound(23, 1)
    assertEq(last("outgoing"), "(Pet) 23", "never read: (Pet)")
    STATE.unit.pet.secretName = nil
    -- A readable line of your pet's has its name too
    log(real("pet's spell"))
    assertEq(last("outgoing"), "Bite (Fluffy) 20", "a pet's line, with its name")
    -- The hawk, with your pet on another mob
    STATE.unit.mobA.target = "me"
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hawk", 1293241)
    Advance(0.5)
    wound(120, 1)
    assertEq(last("outgoing"), "|T132172:0|t Summon Hawk 120", "the hawk's dive: named Summon Hawk")
    Advance(1.5)
    wound(30, 1)
    assertEq(last("outgoing"), "(Hawk) 30", "the hawk's next hit: (Hawk)")
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    assertEq(last("outgoing"), "(Hawk) Dodge", "and its dodged attack")
    -- Your pet on that mob too: the game doesn't say which of the two hit
    STATE.unit.mobA.target = "pet"
    Advance(1)
    wound(31, 1)
    assertEq(last("outgoing"), "(Fluffy) 31", "pet and hawk both on it: your pet's name")
    BT.db.outPet = false
    Advance(0.3)
    wound(32, 1)
    assertEq(last("outgoing"), "(Fluffy) 31", "\"Pet\" off hides them")
    STATE.unit.mobA.target = "me"
    Advance(0.3)
    wound(35, 1)
    assertEq(last("outgoing"), "(Fluffy) 31", "and the hawk's hits too")
    STATE.unit.mobA.target = "pet"
    BT.db.outPet = true
    -- 18s after the cast the hawk has gone
    Advance(15)
    wound(33, 1)
    assertEq(last("outgoing"), "(Fluffy) 33", "the hawk gone: your pet's again")
    STATE.unit.mobA.target = "me"
    Advance(0.3)
    wound(34, 1)
    assertEq(last("outgoing"), "|T135274:0|t 34", "and with no pet on it, the Attack icon as before")
    -- Two hawks at most: a third cast lets the oldest go
    BT.flying = nil
    BT:SendHawk("x1")
    BT:SendHawk("x2")
    BT:SendHawk(BT.hawks[1].key)
    assertEq(#BT.hawks, 2, "two hawks out at most")
    STATE.pet, STATE.unit.pet, STATE.unit.mobA.target = false, nil, "me"
    SetIcons(false)
    BT.hands, BT.meleeAt, BT.swungAt, BT.hawks, BT.petName, BT.flying = nil, nil, nil, nil, nil, nil
    BT.db.merge = true
    clear()
end

step("your pet's hits right after a melee swing of yours (GitHub #195)")
-- A hunter's share: once in melee, the pet's hits for the next 6s showed the hunter's weapon icon
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    SetIcons(true)
    STATE.spellIcons[6603] = 135274
    BT.iconCache = nil
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying, BT.hawks, BT.petName = nil, nil, nil, nil, nil, nil
    STATE.pet, STATE.unit.pet = true, { name = "Fluffy" }
    STATE.unit.mobA.target = "pet"
    fire("PLAYER_SWING", 2.8, 0)
    Advance(0.3)
    wound(40, 1)
    assert(not last("outgoing"):find("Fluffy"), "the hit with your swing is yours")
    Advance(0.4)
    wound(12, 1)
    assertEq(last("outgoing"), "(Fluffy) 12", "the next one, no swing of yours with it: your pet's")
    Advance(3)
    wound(13, 1)
    assertEq(last("outgoing"), "(Fluffy) 13", "and 3s later")
    -- no pet on it: as before, your weapon's icon so soon after a melee swing
    STATE.unit.mobA.target = "me"
    Advance(0.3)
    wound(14, 1)
    assert(not last("outgoing"):find("Fluffy"), "no pet on the mob: not your pet's")
    STATE.pet, STATE.unit.pet, STATE.unit.mobA.target = false, nil, "me"
    SetIcons(false)
    BT.hands, BT.meleeAt, BT.swungAt, BT.hawks, BT.petName, BT.flying = nil, nil, nil, nil, nil, nil
    BT.db.merge = true
    clear()
end

step("your pet's hits without its name, and in a color of their own (GitHub #76)")
-- vitamanic: "the ability to disable having the (pet) and (hawk) text in front of their damage ...
-- and INSTEAD differentiate it through its own custom color."
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    STATE.spellNames[75] = "Auto Shot"
    STATE.spellNames[1293241] = "Summon Hawk"
    BT.iconCache, BT.periodic = nil, nil
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying, BT.hawks, BT.petName = nil, nil, nil, nil, nil, nil
    fire("PLAYER_SWING", 2.8, 2)
    STATE.pet, STATE.unit.pet = true, { name = "Fluffy" }
    STATE.unit.mobA.target = "pet"
    local function color()
        last("outgoing")   -- (shows what's waiting first)
        local a = BT.areas.outgoing.active
        return table.concat(a[#a].text.__color, ",")
    end
    local PET_C = table.concat(BT.TEXT_COLORS.pet, ",")
    local MELEE_C = table.concat(BT.TEXT_COLORS.melee, ",")
    -- As before: with its name, in the usual color
    Advance(0.3)
    wound(21, 1)
    assertEq(last("outgoing"), "(Fluffy) 21", "your pet's hit, with its name (as before)")
    assertEq(color(), MELEE_C, "in the usual color (as before)")
    -- Show pet name off
    BT.db.petTag = false
    local counted, realCount = {}, BT.CountSpell
    BT.CountSpell = function(self, name, ...) counted[#counted + 1] = name return realCount(self, name, ...) end
    Advance(0.3)
    wound(22, 1)
    assertEq(last("outgoing"), "22", "Show pet name off: just the hit")
    log(real("pet's spell"))
    assertEq(last("outgoing"), "Bite 20", "and a readable line of your pet's: no name either")
    log(real("pet's swing"))
    assertEq(last("outgoing"), "20", "its readable swing")
    -- (the fight summary still says whose it was)
    BT.CountSpell = realCount
    assertEq(table.concat(counted, "|"), "(Fluffy) Auto attack|(Fluffy) Bite|(Fluffy) Auto attack",
        "the fight summary keeps the pet's name")
    -- Pet in its own color
    BT.db.petColor = true
    Advance(0.3)
    wound(23, 1)
    assertEq(last("outgoing") .. " " .. color(), "23 " .. PET_C, "Pet in its own color: an unnamed hit of your pet's")
    log(real("pet's swing"))
    assertEq(color(), PET_C, "a readable swing of your pet's")
    log(real("pet's spell"))
    assertEq(color(), PET_C, "a readable spell of your pet's, over its school's color")
    -- A color the Spells tab gives the spell still wins
    BT.db.spellRules = { { name = "Bite", color = { 0.1, 0.2, 0.3 } } }
    BT.rulesByName = nil
    log(real("pet's spell"))
    assertEq(color(), "0.1,0.2,0.3", "the Spells tab's color for Bite wins")
    BT.db.spellRules, BT.rulesByName = {}, nil
    -- Your own hits keep theirs
    STATE.unit.mobA.target = "me"
    Advance(1.5)
    wound(50, 1, true)
    assert(color() ~= PET_C, "your own swing isn't in the pet color")
    -- The hawk: no "(Hawk)", in the pet color, its dodge too
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hawk", 1293241)
    Advance(0.5)
    wound(120, 1)
    Advance(1.5)
    wound(30, 1)
    assertEq(last("outgoing"), "30", "the hawk's hit: no (Hawk)")
    assertEq(color(), PET_C, "in the pet color")
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    assertEq(last("outgoing"), "Dodge", "its dodged attack: no (Hawk)")
    assertEq(color(), PET_C, "in the pet color too")
    -- Name on and color on together
    BT.db.petTag = true
    Advance(0.3)
    wound(31, 1)
    assertEq(last("outgoing"), "(Hawk) 31", "Show pet name back on: (Hawk)")
    assertEq(color(), PET_C, "and the color stays")
    BT.db.petColor = false
    Advance(0.3)
    wound(32, 1)
    assertEq(last("outgoing") .. " " .. color(), "(Hawk) 32 " .. MELEE_C, "Pet in its own color off: the usual color")
    STATE.pet, STATE.unit.pet, STATE.unit.mobA.target = false, nil, "me"
    BT.hands, BT.meleeAt, BT.swungAt, BT.hawks, BT.petName, BT.flying = nil, nil, nil, nil, nil, nil
    BT.db.merge = true
    clear()
end

step("your hawk's hits show once the combat log lines are arriving (GitHub #72)")
-- Morales15, BM hunter on 1.56: "see no dmg from hawk". The hawk is a guardian, and "My actions"
-- only has lines for what you do yourself (source COMBATLOG_FILTER_MINE, not MY_PET), so its blows
-- never come with one. Once the lines were arriving, alone on a mob your pet wasn't on, each of
-- its blows was dropped: "no line of yours with it". Only the dive showed.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    STATE.spellNames[75] = "Auto Shot"
    STATE.spellNames[1293241] = "Summon Hawk"
    BT.hands, BT.meleeAt, BT.swungAt, BT.flying, BT.hawks, BT.petName, BT.credits = nil, nil, nil, nil, nil, nil, nil
    fire("PLAYER_SWING", 2.8, 2)
    BT.hiddenSeen = true
    STATE.unit.mobA.target = "me"
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hawk", 1293241)
    Advance(0.5)
    wound(120, 1)
    assertEq(last("outgoing"), "Summon Hawk 120", "the dive: Summon Hawk")
    Advance(1.5)
    wound(30, 1)
    assertEq(last("outgoing"), "(Hawk) 30", "the hawk's next blow, with no line: (Hawk)")
    Advance(1.5)
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    assertEq(last("outgoing"), "(Hawk) Dodge", "and its dodged attack")
    -- A spell's hit with no line is still not taken for the hawk's
    Advance(1.5)
    local before = #lines("outgoing")
    wound(40, 4)
    assertEq(#lines("outgoing"), before, "a fire hit with no line: not the hawk's")
    -- A shot of yours, with its line, is still yours
    Advance(1.5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-shot", 75)
    hidden(31)
    Advance(0.3)
    wound(50, 1)
    assertEq(last("outgoing"), "Auto Shot 50", "your shot with its line: Auto Shot")
    -- Your pet on that mob too: your pet's name, as before
    STATE.pet, STATE.unit.pet = true, { name = "Fluffy" }
    STATE.unit.mobA.target = "pet"
    Advance(1.5)
    wound(31, 1)
    assertEq(last("outgoing"), "(Fluffy) 31", "pet and hawk both on it: your pet's name")
    STATE.pet, STATE.unit.pet = false, nil
    STATE.unit.mobA.target = "me"
    -- In a group, a hit with no line of yours could be anyone's: still not shown
    STATE.group = true
    STATE.who.party1 = "friend"
    fire("GROUP_ROSTER_UPDATE")
    Advance(1.5)
    local before = #lines("outgoing")
    wound(32, 1)
    assertEq(#lines("outgoing"), before, "in a group: not taken for the hawk's")
    STATE.group = false
    STATE.who.party1 = nil
    fire("GROUP_ROSTER_UPDATE")
    -- A mob someone else tagged: their hits aren't your hawk's
    STATE.unit.mobA.tapDenied, STATE.unit.mobA.target = true, "friend"
    Advance(1.5)
    local before = #lines("outgoing")
    wound(33, 1)
    assertEq(#lines("outgoing"), before, "someone else's mob: not taken for the hawk's")
    STATE.unit.mobA.tapDenied, STATE.unit.mobA.target = nil, "me"
    -- 18s after the cast the hawk has gone: a hit with no line is nobody's again
    Advance(9)
    local before = #lines("outgoing")
    wound(34, 1)
    assertEq(#lines("outgoing"), before, "the hawk gone: a hit with no line isn't shown")
    BT.hiddenSeen, BT.hawks, BT.flying, BT.credits = nil, nil, nil, nil
    BT.hands, BT.meleeAt, BT.swungAt, BT.petName = nil, nil, nil, nil
    BT.db.merge = true
    clear()
end

step("wand hits show when their line comes a frame late (CurseForge)")
-- ModsAndAddonsAreGreat: wand damage didn't show consistently. With the "My actions" lines on,
-- 1.21.4 let only a line in the hit's own frame vouch for a hit, and a wand hit's line can come a
-- frame after it: that hit was dropped as "no line of yours with it". The shot's own line, from
-- your cast, now vouches for its hit.
do
    STATE.who.target = "mobA"
    freshFight()
    BT.db.merge = false
    STATE.spellNames[5019] = "Shoot"
    BT.flying, BT.flightLeast = nil, nil
    BT.hiddenSeen, BT.credits = true, nil
    local shown = 0
    for k = 1, 4 do
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w" .. k, 5019)
        hidden(100 + k)   -- (the shot's line)
        Advance(0.4)
        fire("UNIT_COMBAT", "target", "WOUND", "", Secret(20), 32)
        BT:FlushHits(true)
        shown = shown + #BT.areas.outgoing.active
        Advance(0.02)
        hidden(200 + k)   -- (its hit's line, a frame later)
        Advance(1.2)
        clear()
    end
    assertEq(shown, 4, "every wand hit shows")
    -- Someone else's wand hit with no shot of yours on its way still isn't yours
    STATE.group = true
    Advance(2)
    hidden(300)
    Advance(0.5)
    fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
    assertEq(#lines("outgoing"), 0, "a party member's wand hit isn't yours")
    STATE.group = false
    BT.hiddenSeen, BT.credits, BT.flying = nil, nil, nil
    BT.db.merge = true
    clear()
end

step("icons for swings and ranged attacks (issue #8)")
STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
freshFight()
BT.flying = nil
BT.db.merge = false
STATE.spellNames[75], STATE.spellNames[3018], STATE.spellNames[2764], STATE.spellNames[5019] =
    "Auto Shot", "Shoot", "Throw", "Shoot"
STATE.spellIcons[75], STATE.spellIcons[3018], STATE.spellIcons[2764], STATE.spellIcons[5019] = 132369, 132222, 135427, 135463
STATE.spellIcons[6603] = 135274
BT.iconCache = nil
local namesWere = BT.db.outNames
local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ranged", id) end
SetIcons(true)
BT.db.outNames = true
-- A swing has your main hand weapon's icon, or the game's Attack with nothing in your hands
wound(55, 1)
assertEq(last("outgoing"), "|T135274:0|t 55", "a swing, bare handed: the Attack icon")
STATE.equipped[16] = { name = "Sword", icon = 135321, lines = {} }
Advance(2)
wound(56, 1)
assertEq(last("outgoing"), "|T135321:0|t 56", "with a sword: the sword's icon")
STATE.offSpeed = 1.4
Advance(2)
wound(57, 1)
assertEq(last("outgoing"), "|T135274:0|t 57", "two weapons: which hand isn't known, so the Attack icon")
STATE.offSpeed = nil
wound(0, 1, "DODGE")
assertEq(last("outgoing"), "|T135321:0|t Dodge", "a swing dodged, too")
-- Issue #15: the game's swing timer says which hand swung (PLAYER_SWING's swingType: 0 main,
-- 1 off), so each white hit shows the weapon that made it. The off hand's speed is secret where
-- unit stats are restricted, so the hand comes from the swing, not UnitAttackSpeed.
STATE.equipped[17] = { name = "Dagger", icon = 135641, lines = {} }
fire("PLAYER_EQUIPMENT_CHANGED", 17, true)
BT.hands = nil
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.5)
wound(60, 1)
assertEq(last("outgoing"), "|T135321:0|t 60", "a main hand swing: the sword's icon")
Advance(0.2)
fire("PLAYER_SWING", 1.8, 1)
Advance(0.5)
wound(30, 1)
assertEq(last("outgoing"), "|T135641:0|t 30", "an off hand swing: the dagger's icon, not the sword's")
Advance(0.2)
fire("PLAYER_SWING", 1.8, 1)
Advance(0.4)
fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
assertEq(last("outgoing"), "|T135641:0|t Dodge", "the off hand's swing dodged: the dagger's icon too")
-- Both hands swinging before either lands: the hits come in the order swung
Advance(2)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.1)
fire("PLAYER_SWING", 1.8, 1)
Advance(0.4)
wound(61, 1)
wound(31, 1)
assertEq(table.concat(lines("outgoing"), " / ", #lines("outgoing") - 1), "|T135321:0|t 61 / |T135641:0|t 31",
    "a main hand then an off hand swing: sword, then dagger")
-- A hit on another mob doesn't take your swing's hand (auto attacks only go at your target)
STATE.who.nameplate2 = "mobB"
Advance(2)
fire("PLAYER_SWING", 1.8, 1)
Advance(0.3)
fire("UNIT_COMBAT", "nameplate2", "WOUND", "", 25, 1)
wound(32, 1)
assertEq(last("outgoing"), "|T135641:0|t 32", "the off hand swing is still there for the hit on your target")
STATE.who.nameplate2 = nil
-- No swing to match (it came too long ago): with two weapons, the neutral Attack icon,
-- even though the off hand's speed can't be read (STATE.offSpeed nil)
Advance(2)
wound(62, 1)
assertEq(last("outgoing"), "|T135274:0|t 62", "two weapons, hand not known: the Attack icon")
-- A ranged swing (swingType 2) isn't a hand: it doesn't take the place of the main hand swing after it
fire("PLAYER_SWING", 3.0, 2)
Advance(0.1)
fire("PLAYER_SWING", 2.6, 0)
Advance(0.3)
wound(63, 1)
assertEq(last("outgoing"), "|T135321:0|t 63", "a ranged swing doesn't say a hand")
-- Off hand taken off: back to the main hand's icon
STATE.equipped[17] = nil
fire("PLAYER_EQUIPMENT_CHANGED", 17, false)
Advance(2)
wound(64, 1)
assertEq(last("outgoing"), "|T135321:0|t 64", "one weapon again: the sword's icon")
-- "Auto attack icons" off (Outgoing tab, GitHub #198): white hits and their misses with no icon,
-- spells and abilities keep theirs
BT.db.outSwingIcons = false
Advance(2)
wound(66, 1)
assertEq(last("outgoing"), "66", "Auto attack icons off: a white hit with no icon")
wound(0, 1, "DODGE")
assertEq(last("outgoing"), "Dodge", "and its dodge with none")
BT:ShowCombat({ kind = "damage", fromMe = true, melee = true, amount = 27, unit = "Physical" })
assertEq(last("outgoing"), "27", "a white hit from a readable line, with none")
Advance(1)
log(hit("Claw", 16827, 52))
assertEq(last("outgoing"), "|T132140:0|t Claw 52", "a spell keeps its icon")
BT.db.outSwingIcons = true
Advance(2)
wound(67, 1)
assertEq(last("outgoing"), "|T135321:0|t 67", "Auto attack icons on again: the sword's icon")
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 4)
assertEq(last("outgoing"), "40", "a hit nothing named of another school: no icon (not a swing)")
log(swing(27))
assertEq(last("outgoing"), "|T135321:0|t 27", "a swing read from the combat log, too")
-- In Bear or Cat Form a druid fights with claws: the form's icon, not the weapon's
-- (for the form you're in, the game gives the stance bar's "on" star, not the form's icon)
STATE.spellIcons[5487], STATE.spellIcons[768] = 132276, 132115
STATE.form = { icon = 136116, spellId = 5487 }
Advance(2)
wound(28, 1)
assertEq(last("outgoing"), "|T132276:0|t 28", "Bear Form: the form's icon, not the star")
STATE.form = { icon = 136116, spellId = 768 }
Advance(2)
wound(29, 1)
assertEq(last("outgoing"), "|T132115:0|t 29", "Cat Form too")
STATE.form = { icon = 136116, spellId = 24858 }
Advance(2)
wound(30, 1)
assertEq(last("outgoing"), "|T135321:0|t 30", "another form (Moonkin) swings the weapon")
STATE.form = nil
clear()
-- Ranged attacks fly to the target: the hit that lands after one is it
Advance(2)
cast(75)
Advance(0.5)
wound(70, 1)
assertEq(last("outgoing"), "|T132369:0|t Auto Shot 70", "Auto Shot, by name and icon")
Advance(2)
wound(71, 1)
assertEq(last("outgoing"), "|T135321:0|t 71", "one hit for one shot: the next is a swing")
cast(3018)
Advance(0.6)
wound(30, 1, "CRITICAL")
assertEq(last("outgoing"), "|T132222:0|t Shoot 30", "a bow's Shoot")
cast(2764)
Advance(0.6)
wound(0, 1, "DODGE")
assertEq(last("outgoing"), "|T135427:0|t Throw Dodge", "a Throw dodged")
-- A wand's Shoot is of the wand's school: anything but physical
cast(5019)
Advance(0.6)
wound(20, 1)
assertEq(last("outgoing"), "|T135321:0|t 20", "a physical hit isn't the wand's")
fire("UNIT_COMBAT", "target", "WOUND", "", 21, 32)
assertEq(last("outgoing"), "|T135463:0|t Shoot 21", "a shadow wand's")
clear()
-- They're auto attacks: the "Auto attacks" switch hides them with the swings
BT.db.outSwings = false
Advance(2)
cast(75)
Advance(0.5)
wound(72, 1)
wound(57, 1)
assertEq(#lines("outgoing"), 0, "Auto Shot and the swing are hidden")
log(hit("Auto Shot", 75, 44))
assertEq(#lines("outgoing"), 0, "Auto Shot read from the combat log too")
log(hit("Claw", 16827, 50))
assertEq(last("outgoing"), "|T132140:0|t Claw 50", "a spell still shows")
BT.db.outSwings = true
STATE.equipped[16] = nil
STATE.who.nameplate1 = nil
BT.flying = nil
BT.db.merge = true
SetIcons(false)
BT.db.outNames = namesWere
clear()

step("dispels: what you took off, from the Combat Log line or from the cast")
assertEq(BT.DEFAULTS.nDispels, true, "on to start with")
BT.db.nDispels = true
BT.dispelLineAt = nil
clear()
log(real("cleanse a friend"))
assertEq(last("notify"), "Dispelled Corruption", "a debuff taken off a friend, by its name")
log(real("cleanse myself"))
assertEq(last("notify"), "Dispelled Corruption", "and off yourself")
log(real("dispel"))
assertEq(last("notify"), "Purged Power Word: Fortitude", "an enemy's buff")
log(real("spell steal"))
assertEq(last("notify"), "Stole Power Word: Fortitude", "Spellsteal")
local dispelCount = #lines("notify")
log(real("my buff is dispelled"))
assertEq(#lines("notify"), dispelCount, "someone else's dispel isn't yours")
BT.db.nDispels = false
log(real("cleanse a friend"))
assertEq(#lines("notify"), dispelCount, "off: nothing")
BT.db.nDispels = true
local rule = BT:AddSpellRule("Cleanse")
BT:SetSpellRule(rule, "hide", true)
log(real("cleanse a friend"))
assertEq(#lines("notify"), dispelCount, "hidden on the Spells tab: nothing")
BT:RemoveSpellRule(#BT.db.spellRules)
BT.db.nIcons = true
STATE.spellIcons[172] = 136118
log(real("cleanse a friend"))
assert(last("notify"):find("136118", 1, true) and last("notify"):find("Dispelled Corruption$"),
    "with icons on, the icon of what came off: " .. last("notify"))
SetIcons(false)
-- No "Dispelled" lines (the box isn't ticked): the cast shows by itself
BT.dispelLineAt = nil
STATE.spellNames[4987], STATE.spellIcons[4987] = "Cleanse", 135949
clear()
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dsp1", 4987)
assertEq(#lines("notify"), 0, "the cast waits for its line")
Advance(0.6)
assertEq(last("notify"), "Cleanse", "no line came: the cast shows")
clear()
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dsp2", 635)
Advance(0.6)
assertEq(#lines("notify"), 0, "a spell that takes nothing off says nothing")
BT.db.nDispels = false
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dsp3", 4987)
Advance(0.6)
assertEq(#lines("notify"), 0, "off: no cast either")
BT.db.nDispels = true
-- The line comes with the cast: only the line shows, and from then on casts wait for lines
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dsp4", 4987)
log(real("cleanse a friend"))
Advance(0.6)
assertEq(table.concat(lines("notify"), " / "), "Dispelled Corruption", "the line, not the cast as well")
clear()
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dsp5", 4987)
Advance(0.6)
assertEq(#lines("notify"), 0, "lines are arriving: a cast with no line took nothing off")
BT.dispelLineAt = nil
clear()

step("ability alerts: Overpower, Revenge, Riposte")
STATE.comboHidden = true   -- (with the points hidden a dodge says it; with them, OnComboPoints below)
assertEq(BT.DEFAULTS.nAlerts, true, "on to start with")
BT.db.nAlerts = true
BT.reactAt = nil
STATE.class, STATE.level = "WARRIOR", 20
-- Every alert shown since the last clear() (a notification can scroll away before it's looked at)
local shownAlerts = {}
local notifyWas = BT.Notify
BT.Notify = function(self, text, ...)
    if text:find("!$") then shownAlerts[#shownAlerts + 1] = text end
    return notifyWas(self, text, ...)
end
local clearWas = clear
clear = function() clearWas() shownAlerts = {} end
local function alerts() BT:FlushHits(true) return table.concat(shownAlerts, " / ") end
on("target", 0, 1, "DODGE")
assertEq(last("outgoing"), "Dodge", "your attack was dodged")
assertEq(alerts(), "Overpower!", "a warrior is told Overpower is open")
assert(isColor(BT.areas.notify.active[#BT.areas.notify.active], BT.TEXT_COLORS.alert), "in the alerts' color")
assertEq(BT.areas.notify.active[#BT.areas.notify.active].sticky, true, "and it stands out, like a crit")
Advance(0.5)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "Overpower!", "not again straight away")
Advance(0.6)
on("target", 0, 1, "WOUND", "DODGE")
assertEq(alerts(), "Overpower! / Overpower!", "again a moment later")
on("target", 0, 1, "PARRY")
assertEq(alerts(), "Overpower! / Overpower!", "a parry doesn't open Overpower")
clear()
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "Revenge!", "you parried: Revenge")
assertEq(last("incoming"), "Parry", "and the parry still shows")
Advance(1.1)
fire("UNIT_COMBAT", "player", "WOUND", "BLOCK_REDUCED", 20, 1)
assertEq(alerts(), "Revenge! / Revenge!", "a blow you partly blocked: Revenge")
Advance(1.1)
fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1)
fire("UNIT_COMBAT", "player", "MISS", "", 0, 1)
assertEq(alerts(), "Revenge! / Revenge!", "a blow that lands, or misses you, doesn't")
clear()
-- CurseForge (Quarnok, an Arms warrior): "I'm also getting Revenge procs... any thoughts on a
-- way to suppress those?" and "sometimes I'm getting procs when the button is not available"
STATE.spellNames[71], STATE.spellNames[2457] = "Defensive Stance", "Battle Stance"
STATE.spellNames[6572], STATE.spellNames[7384] = "Revenge", "Overpower"
STATE.form = { spellId = 2457 }   -- Battle Stance
Advance(1.1)
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "", "in Battle Stance a parry doesn't say Revenge (it needs Defensive Stance)")
STATE.form = { spellId = 71 }
Advance(1.1)
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "Revenge!", "in Defensive Stance it does")
Advance(1.1)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "Revenge! / Overpower!", "Overpower in any stance (warriors switch to Battle Stance for it)")
clear()
-- Overpower on its cooldown: no alert (the global cooldown doesn't count)
STATE.cooldowns = { Overpower = { startTime = 1, duration = 5, isEnabled = true, isActive = true, modRate = 1 } }
Advance(1.1)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "", "Overpower on its cooldown: no alert")
STATE.cooldowns = { Overpower = { startTime = 1, duration = 1.5, isEnabled = true, isActive = true, isOnGCD = true,
    modRate = 1 } }
Advance(1.1)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "Overpower!", "only the global cooldown: it shows")
STATE.cooldowns = nil
clear()
-- Hidden on the Spells tab: no alert for it, the others still come
BT:AddSpellRule("Revenge")
BT:SetSpellRule(BT:SpellRule("Revenge"), "hide", true)
Advance(1.1)
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "Overpower!", "Revenge hidden on the Spells tab: not announced")
BT:RemoveSpellRule(#BT.db.spellRules)
STATE.form = nil
BT.reactAt = nil
Advance(2)
clear()
-- With the combat lines readable, your dodged swing comes from its line
assert(flowing(), "(the combat lines are arriving)")
BT.reactAt = nil
log(real("swing fails: DODGE"))
assertEq(alerts(), "Overpower!", "a dodge in the combat lines")
Advance(2)
clear()
-- Sample text in a fight: its dodge opens nothing, and its numbers aren't the fight's (BT-009)
do
    clear()
    Advance(2)
    BT.fight = { start = GetTime(), damage = 0, heal = 0 }
    SlashCmdList.BATTLETEXTFOREVER("test")
    Advance(4)
    assertEq(alerts(), "Killing blow!", "the sample dodge doesn't say Overpower (the sample killing blow is all)")
    assertEq(BT.fight.damage .. "/" .. BT.fight.heal, "0/0", "and the fight's totals have none of the samples")
    assertEq(BT.fight.spells, nil, "nor its spells")
    BT.fight = nil
    clear()
end
-- Not a warrior, too low a level, or turned off
STATE.level = 10
BT.reactAt = nil
on("target", 0, 1, "DODGE")
assertEq(alerts(), "", "not before Overpower is learned (level 12)")
fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
assertEq(alerts(), "", "nor Revenge (level 14)")
STATE.level = 20
BT.db.nAlerts = false
on("target", 0, 1, "DODGE")
assertEq(alerts(), "", "Ability alerts turned off")
BT.db.nAlerts = true
STATE.class = "ROGUE"
Advance(1.1)
on("target", 0, 1, "DODGE")
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "", "a rogue without the talent: nothing")
STATE.knownSpells[14251] = true
Advance(1.1)
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "Riposte!", "with Riposte: when you parry")
fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1)
assertEq(alerts(), "Riposte!", "only a parry")
-- Without the game's deprecation fallbacks there's no IsPlayerSpell: C_SpellBook knows (BT-013)
do
    local isPlayerSpell, spellBook, enum = IsPlayerSpell, C_SpellBook, Enum.SpellBookSpellBank
    local GAME = getmetatable(_G).__index
    GAME.IsPlayerSpell = nil   -- (the game's globals, changed as the game would have them)
    local bank
    GAME.C_SpellBook = { IsSpellKnown = function(id, b) bank = b return STATE.knownSpells[id] == true end }
    Enum.SpellBookSpellBank = { Player = 0, Pet = 1 }
    Advance(1.1)
    fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
    assertEq(alerts(), "Riposte! / Riposte!", "the talent is known from C_SpellBook")
    assertEq(bank, 0, "asked about your own spells")
    GAME.IsPlayerSpell, GAME.C_SpellBook, Enum.SpellBookSpellBank = isPlayerSpell, spellBook, enum
    table.remove(shownAlerts)   -- (the checks below count from before this one)
end
STATE.knownSpells[14251] = nil
STATE.class = "HUNTER"
STATE.knownSpells[19306] = true
Advance(1.1)
fire("UNIT_COMBAT", "player", "PARRY", "", 0, 1)
assertEq(alerts(), "Riposte! / Counterattack!", "a hunter with Counterattack")
STATE.knownSpells[19306] = nil
clear()
-- In a group, a dodge with no line of yours could be anyone's
STATE.class = "WARRIOR"
STATE.group = true
BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.reactAt = true, nil, nil, nil
on("target", 0, 1, "DODGE")
assertEq(alerts(), "", "someone else's attack dodged: no Overpower")
Advance(0.1)
hidden(61)
on("target", 0, 1, "DODGE")
assertEq(alerts(), "Overpower!", "yours, with its line")
STATE.group = false
BT.hiddenSeen, BT.hiddenAt, BT.credits = nil, nil, nil
-- With icons
SetIcons(true)
STATE.spellIcons[7384] = 132223
Advance(1.1)
on("target", 0, 1, "DODGE")
assertEq(last("notify"), "|T132223:0|t Overpower!", "with its icon when icons are on")
SetIcons(false)
STATE.comboHidden = nil
STATE.class = "DRUID"
STATE.who.target, STATE.who.nameplate1, STATE.who.nameplate2 = nil, nil, nil
clear()
BT.Notify, clear = notifyWas, clearWas

step("ability alerts: Execute, Hammer of Wrath, lit-up spells")
do
    local shown = {}
    local notifyWas = BT.Notify
    BT.Notify = function(self, text, ...)
        if text:find("!$") then shown[#shown + 1] = text end
        return notifyWas(self, text, ...)
    end
    local function alerts()
        local s = table.concat(shown, " / ")
        shown = {}
        return s
    end
    local function usable(name, yes, noPower) STATE.usable[name] = { yes, noPower or false } end
    local function check() fire("SPELL_UPDATE_USABLE") Advance(0.05) end   -- (looked at once the frame is over)
    BT.reactAt, BT.usableNow, BT.usableLearned = nil, nil, nil
    STATE.class, STATE.level = "WARRIOR", 30
    STATE.unit.mobE = { enemy = true, guid = "Creature-0-1-2-3-100-0000E1", target = "me" }
    STATE.unit.mobF = { enemy = true, guid = "Creature-0-1-2-3-100-0000F1", target = "me" }
    STATE.who.target = "mobE"
    usable("Execute", true)
    check()
    assertEq(alerts(), "", "usable from the start: the game's answer may not depend on the target, so no alert yet")
    usable("Execute", false)
    check()
    assertEq(alerts(), "", "not usable with rage to spare: the target is too healthy")
    usable("Execute", true)
    fire("UNIT_HEALTH", "target") Advance(0.05)
    assertEq(alerts(), "Execute!", "it turns usable: Execute!")
    -- A burst of the game's "usable" events (crafting, bags changing): one look, once the frame is over
    local asked, realUsable = 0, C_Spell.IsSpellUsable
    C_Spell.IsSpellUsable = function(...) asked = asked + 1 return realUsable(...) end
    for _ = 1, 20 do fire("SPELL_UPDATE_USABLE") end
    assertEq(asked, 0, "nothing asked while the burst arrives")
    Advance(0.05)
    assertEq(asked, 1, "one look for twenty events")
    STATE.class = "MAGE"
    asked = 0
    for _ = 1, 20 do fire("SPELL_UPDATE_USABLE") end
    Advance(0.05)
    assertEq(asked, 0, "a class with no such ability isn't asked at all")
    STATE.class = "WARRIOR"
    C_Spell.IsSpellUsable = realUsable
    alerts()
    assert(isColor(BT.areas.notify.active[#BT.areas.notify.active], BT.TEXT_COLORS.alert), "in the alerts' color")
    Advance(2)
    check()
    assertEq(alerts(), "", "once, not every time the game asks")
    usable("Execute", false, true)
    check()
    usable("Execute", true)
    Advance(2)
    check()
    assertEq(alerts(), "", "rage spent and back on the same mob: not again")
    -- A new target that's already low
    Advance(2)
    STATE.who.target = "mobF"
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "Execute!", "a new target that's already low")
    -- Low, but not enough rage: the alert waits until it can be pressed
    Advance(2)
    STATE.who.target = "mobE"
    usable("Execute", false, true)
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "not enough rage yet")
    usable("Execute", true)
    check()
    assertEq(alerts(), "Execute!", "the rage is there: now")
    -- Victory Rush (GitHub #83, Wowhead Forever 402927): usable for 20 sec after a kill, with the
    -- dead mob as your target or none at all
    Advance(2)
    usable("Execute", false)
    STATE.knownSpells[402927] = true
    STATE.spellNames[402927] = "Victory Rush"
    usable("Victory Rush", false)
    check()
    assertEq(alerts(), "", "Victory Rush not usable yet")
    STATE.unit.mobE.dead = true
    usable("Victory Rush", true)
    check()
    assertEq(alerts(), "Victory Rush!", "a kill opens Victory Rush, the dead mob still targeted")
    Advance(2)
    STATE.who.target = "mobF"
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "a new target while it's still open: not again")
    usable("Victory Rush", false)
    check()
    STATE.who.target = nil
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    Advance(2)
    usable("Victory Rush", true)
    check()
    assertEq(alerts(), "Victory Rush!", "the next kill, with no target left")
    usable("Victory Rush", false)
    check()
    STATE.knownSpells[402927] = nil
    STATE.unit.mobE.dead = nil
    STATE.who.target = "mobE"
    Advance(2)
    -- Not on a friend or nothing, not before level 24, not turned off, not other classes
    Advance(2)
    STATE.who.target = nil
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "no target")
    STATE.unit.friend = { enemy = false, guid = "Player-1-0000F0" }
    STATE.who.target = "friend"
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "a friendly target")
    STATE.who.target = "mobE"
    STATE.level = 20
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "not learned yet (level 24)")
    STATE.level = 30
    BT.db.nAlerts = false
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "Ability alerts turned off")
    BT.db.nAlerts = true
    STATE.class, STATE.level = "PALADIN", 50
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "a paladin has no Execute")
    usable("Hammer of Wrath", false)
    check()
    usable("Hammer of Wrath", true)
    check()
    assertEq(alerts(), "Hammer of Wrath!", "and has Hammer of Wrath")
    -- A hidden answer is no answer
    Advance(2)
    STATE.usable["Hammer of Wrath"] = { Secret(true), Secret(false) }
    fire("PLAYER_TARGET_CHANGED") Advance(0.05)
    assertEq(alerts(), "", "the game hides it: nothing")
    STATE.usable = {}

    -- Procs and lit-up buttons
    STATE.class, STATE.level = "DRUID", 30
    clear()
    shown = {}
    fire("SPELL_ACTIVATION_OVERLAY_SHOW", 16870)
    assertEq(alerts(), "Clearcasting!", "a proc's overlay")
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 5221)
    assertEq(alerts(), "", "the button it lights up at the same moment says nothing more")
    Advance(0.5)
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 5221)
    assertEq(alerts(), "Shred!", "a button lighting up on its own")
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 5221)
    assertEq(alerts(), "", "not twice in a second")
    fire("SPELL_ACTIVATION_OVERLAY_SHOW", Secret(16870))
    fire("SPELL_ACTIVATION_OVERLAY_SHOW", 999999)
    assertEq(alerts(), "", "a hidden or unknown spell: nothing")
    BT.db.nAlerts = false
    Advance(2)
    fire("SPELL_ACTIVATION_OVERLAY_SHOW", 16870)
    assertEq(alerts(), "", "turned off")
    BT.db.nAlerts = true
    -- Procs the game doesn't light up, by the buff they put on you (CurseForge, xnmd: Missile
    -- Barrage, Revelation), when the game lets the buff be read
    STATE.class = "MAGE"
    Advance(2)
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "no proc yet")
    STATE.buffs = { { name = "Missile Barrage", spellId = 400589, duration = 15 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "Missile Barrage!", "Missile Barrage comes up")
    Advance(2)
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "once while it lasts")
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    Advance(2)
    STATE.buffs = { { name = "Missile Barrage", spellId = 400589, duration = 15 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "Missile Barrage!", "again once it's been used up")
    -- In a fight: a buff the game hides says nothing (and isn't taken as gone), one it shows does
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    Advance(2)
    COMBAT, STATE.buffsHidden = true, true
    STATE.buffs = { { name = "Revelation", spellId = 1248806, duration = 15 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "a hidden buff: nothing")
    STATE.openBuffs = { Revelation = true }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "Revelation!", "Revelation, when the game shows it")
    STATE.openBuffs = nil
    Advance(2)
    fire("UNIT_AURA", "player")
    STATE.openBuffs = { Revelation = true }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "hidden for a moment isn't gone: the same Revelation says nothing again")
    STATE.openBuffs = nil
    Advance(2)
    STATE.buffs = { { name = "Missile Barrage", spellId = 400589, duration = 15 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "Missile Barrage hidden: nothing")
    -- The fight ends with it still on: it isn't new any more, so nothing
    COMBAT, STATE.buffsHidden = false, false
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "not after the fight")
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    BT.db.nAlerts = false
    Advance(2)
    STATE.buffs = { { name = "Hot Streak", spellId = 48108, duration = 10 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "turned off with the other alerts")
    BT.db.nAlerts = true
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    -- A mage's procs aren't looked for on another class (Revelation, a weapon enchant, is)
    STATE.class = "WARRIOR"
    Advance(2)
    STATE.buffs = { { name = "Hot Streak", spellId = 48108, duration = 10 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "", "a warrior: no Hot Streak")
    STATE.buffs = { { name = "Revelation", spellId = 1248806, duration = 15 } }
    fire("UNIT_AURA", "player")
    assertEq(alerts(), "Revelation!", "but Revelation, on any class")
    STATE.buffs = {}
    fire("UNIT_AURA", "player")
    -- Overpower from a dodge and from its button lighting up: once
    STATE.class, STATE.level = "WARRIOR", 30
    Advance(2)
    STATE.comboHidden = true
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    BT:FlushHits(true)
    fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 7384)
    assertEq(alerts(), "Overpower!", "a dodge and the button lighting up: one Overpower")
    STATE.comboHidden = nil
    STATE.class = "DRUID"
    STATE.who.target = nil
    BT.Notify = notifyWas
    clear()
end

step("combo points")
do
    assertEq(BT.DEFAULTS.nCombo, true, "on to start with")
    local function cp(n, kind)
        STATE.combo = n
        fire("UNIT_POWER_UPDATE", "player", kind or "COMBO_POINTS")
        return table.concat(lines("notify"), " / ")
    end
    BT.combo = nil
    assertEq(cp(1), "1 CP", "the first one")
    assert(isColor(BT.areas.notify.active[1], BT.TEXT_COLORS.combo), "in the combo points' color")
    assertEq(cp(2), "1 CP / 2 CP", "the next")
    assertEq(cp(5), "1 CP / 2 CP / 5 CP: Finish it!", "all five: finish it")
    assertEq(BT.areas.notify.active[3].sticky, true, "and that one stands out, like a crit")
    assertEq(cp(0), "1 CP / 2 CP / 5 CP: Finish it!", "spending them shows nothing")
    clear()
    assertEq(cp(1), "1 CP", "building again")
    STATE.combo = 3
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    assertEq(table.concat(lines("notify"), " / "), "1 CP", "energy isn't combo points")
    STATE.comboHidden = true
    assertEq(cp(4), "1 CP", "hidden by the game: nothing")
    STATE.comboHidden = nil
    BT.db.nCombo = false
    assertEq(cp(4), "1 CP", "turned off")
    BT.db.nCombo = true
    assertEq(cp(4), "1 CP", "turned back on: the count was kept, so the same 4 doesn't show")
    assertEq(cp(5), "1 CP / 5 CP: Finish it!", "and the next one does")
    -- Back to a target that still has its points: no gain to show (BT-030)
    cp(0)   -- (on another target, with none)
    clear()
    STATE.combo = 3
    fire("PLAYER_TARGET_CHANGED")   -- back to the one with three
    assertEq(cp(3), "", "switching back to points already on a target says nothing")
    assertEq(cp(4), "4 CP", "the next real one does")
    STATE.combo, BT.combo = 0, 0
    clear()
    -- A warrior's combo point is Overpower's charge (GitHub #73: Bloodthrill opens Overpower with
    -- no combat line). Forever's hidden "Overpower" spell gives the point after a dodge and on a proc.
    STATE.class, STATE.level = "WARRIOR", 40
    STATE.spellNames[7384] = "Overpower"
    BT.reactAt = nil
    assertEq(cp(1), "Overpower!", "a warrior's combo point: Overpower is open, not \"1 CP\"")
    assertEq(cp(0), "Overpower!", "used or gone: nothing")
    Advance(1.1)
    assertEq(cp(1), "Overpower! / Overpower!", "opened again")
    clear()
    Advance(1.1)
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    BT:FlushHits(true)
    cp(0) cp(1)
    assertEq(table.concat(lines("notify"), " / "):gsub("Dodge / ", ""), "Overpower!", "a dodge and its combo point: one Overpower")
    clear()
    -- (GitHub #177: a dodge that brings no point leaves Overpower unusable)
    Advance(1.1)
    cp(0)
    clear()
    STATE.who.target = "mobE"
    on("target", 0, 1, "DODGE")
    BT:FlushHits(true)
    assertEq(last("outgoing"), "Dodge", "the dodge is yours")
    assertEq(table.concat(lines("notify"), " / "), "", "a dodge with no combo point: Overpower isn't open")
    assertEq(cp(1), "Overpower!", "its point a moment later: now it is")
    STATE.who.target = nil
    clear()
    Advance(1.1)
    cp(0)
    STATE.cooldowns = { Overpower = { startTime = 1, duration = 5, isEnabled = true, isActive = true, modRate = 1 } }
    assertEq(cp(1), "", "Overpower on its cooldown: no alert")
    STATE.cooldowns = {}
    cp(0)
    Advance(1.1)
    STATE.comboHidden = true
    assertEq(cp(1), "", "hidden by the game: nothing")
    STATE.comboHidden = nil
    cp(0)
    Advance(1.1)
    BT.db.nAlerts = false
    assertEq(cp(1), "", "Ability alerts off: nothing (and never \"1 CP\")")
    BT.db.nAlerts = true
    cp(0)
    Advance(1.1)
    STATE.level = 10
    assertEq(cp(1), "", "before Overpower is learned: nothing")
    -- /btf debug notes the points and what the game says about Overpower
    BT.db.debug, BT.recorded = true, {}
    cp(2)
    STATE.usable = { Overpower = { false, true } }
    fire("SPELL_UPDATE_USABLE")
    STATE.usable = { Overpower = { true, false } }
    fire("SPELL_UPDATE_USABLE")
    fire("SPELL_UPDATE_USABLE")
    local noted = {}
    for _, t in ipairs(BT.recorded) do
        if t:find("CP warrior") or t:find("USABLE Overpower") then noted[#noted + 1] = t:match("^%s*[%d.]+%s+(.*)$") end
    end
    assertEq(table.concat(noted, " | "), "CP warrior 2 (was 1) | USABLE Overpower no (power) | USABLE Overpower yes",
        "debug lines for warriors, each change once")
    BT.db.debug = false
    STATE.usable = {}
    STATE.class, STATE.level = "DRUID", 30
    STATE.combo, BT.combo = 0, 0
    clear()
end

step("hide or recolor a spell")
do
    STATE.unit.mobR = { enemy = true, guid = "Creature-0-1-2-3-100-0000R1", target = "me" }
    STATE.who.target = "mobR"
    assertEq(#BT.DEFAULTS.spellRules, 0, "nothing on the list to start with")
    assert(flowing(), "(the combat lines are arriving)")
    local rule = assert(BT:AddSpellRule("  Claw "), "added")
    assertEq(rule.name, "Claw", "without the spaces round it")
    assertEq(select(2, BT:AddSpellRule("claw")), "claw is already on the list", "once only, whatever the case")
    assertEq(select(2, BT:AddSpellRule("   ")), "type a spell's name first", "a name is needed")
    log(hit("Claw", 16827, 50))
    assertEq(last("outgoing"), "Claw 50", "on the list but nothing chosen: as usual")
    BT:SetSpellRule(rule, "hide", true)
    log(hit("Claw", 16827, 51))
    log(swing(30))
    assertEq(table.concat(lines("outgoing"), " / "), "Claw 50 / 30", "hidden: its hits don't show, others do")
    -- From UNIT_COMBAT, named by the cast
    clear()
    BT:SetSpellRule(rule, "hide", false)
    BT:SetSpellRule(rule, "color", { 0.1, 0.2, 0.3 })
    log(hit("Claw", 16827, 52))
    assert(isColor(newest(), { 0.1, 0.2, 0.3 }), "its own color")
    log(hit("Shred", 5221, 70))
    assert(not isColor(newest(), { 0.1, 0.2, 0.3 }), "other spells keep theirs")
    log(hit("Claw", 16827, 1, "Physical", "(Critical)"))
    assert(isColor(newest(), { 0.1, 0.2, 0.3 }), "crits too")
    clear()
    -- A heal
    local heal = assert(BT:AddSpellRule("Healing Touch"))
    BT:SetSpellRule(heal, "hide", true)
    log(healMe("Healing Touch", 5185, 250))
    assertEq(#lines("heal"), 0, "a hidden heal on you")
    -- Hidden hits still count in the fight
    fire("PLAYER_REGEN_DISABLED")
    BT:SetSpellRule(rule, "hide", true)
    log(hit("Claw", 16827, 60))
    log(healMe("Healing Touch", 5185, 100))
    Advance(10)
    fire("PLAYER_REGEN_ENABLED")
    assertEq(last("notify"), "60 damage (6 DPS), 100 healed in 10s", "hidden, but counted in the summary")
    -- Shared with Export and Import, checked on the way in
    local text = BT:ExportSettings()
    local t = assert(BT:ReadSettings(text))
    assertEq(#t.spellRules, 2, "both spells go with the settings")
    assertEq(t.spellRules[1].name .. " " .. tostring(t.spellRules[1].hide) .. " " .. t.spellRules[1].color[3],
        "Claw true 0.3", "with what was chosen")
    local junk = BT.Serialize({ spellRules = { { name = "Fireball", color = { 5, -1, 0.5 } }, { hide = true },
        "Frostbolt", { name = string.rep("x", 80) } } })
    t = assert(BT:ReadSettings("BTF1:" .. junk))
    assertEq(#t.spellRules, 1, "only real entries come in")
    assertEq(table.concat(t.spellRules[1].color, ","), "1,0,0.5", "a color kept to its range")
    assertEq(t.spellRules[1].hide, false, "hide only when it says so")
    -- The Spells tab
    BT:RemoveSpellRule(2)
    BT:RemoveSpellRule(1)
    clear()
    BT:OpenConfig()
    local win = BT.config
    win:ShowTab("spells")
    assertEq(win.spellRows[1] == nil or not win.spellRows[1]:IsShown(), true, "an empty list")
    win.spellBox:SetText("Rake")
    win.spellAdd.__scripts.OnClick(win.spellAdd)
    assertEq(BT.db.spellRules[1].name, "Rake", "typed and added")
    assertEq(win.spellBox:GetText(), "", "the box empties")
    local row = win.spellRows[1]
    assertEq(row.name:GetText(), "Rake", "on the list")
    -- (the author's screenshot, 1.40.2: "Usual color" ran under Remove; it stops short of it now)
    assertEq(row.swatch.label.__point == "RIGHT" and row.swatch.label.__rel == row.remove, true,
        "the color label ends at Remove")
    assertEq(row.hide:IsOn(), false, "not hidden yet")
    row.hide.__scripts.OnClick(row.hide)
    assertEq(BT.db.spellRules[1].hide, true, "Hide switched on")
    assertEq(row.hide:IsOn(), true, "and it shows")
    STATE.picked = { 0.4, 0.5, 0.6 }
    row.swatch.__scripts.OnClick(row.swatch, "LeftButton")
    ColorPickerFrame.info.swatchFunc()
    assertEq(table.concat(BT.db.spellRules[1].color, ","), "0.4,0.5,0.6", "a color picked")
    row.swatch.__scripts.OnClick(row.swatch, "RightButton")
    assertEq(BT.db.spellRules[1].color, nil, "right-click: its usual color again")
    win.spellBox:SetText("rake")
    win.spellAdd.__scripts.OnClick(win.spellAdd)
    assertEq(#BT.db.spellRules, 1, "the same spell isn't added twice")
    row.remove.__scripts.OnClick(row.remove)
    assertEq(#BT.db.spellRules, 0, "removed")
    assertEq(row:IsShown(), false, "and off the list")
    for i = 1, 14 do BT:AddSpellRule("Spell " .. i) end
    BT:RefreshConfig()
    assertEq(win.spellRows[14]:IsShown(), true, "a long list scrolls")
    wipe(BT.db.spellRules)
    BT.rulesByName = nil
    BT:RefreshConfig()
    win:Hide()
    STATE.who.target = nil
    clear()
end

step("the last fight, spell by spell")
do
    STATE.unit.mobL = { enemy = true, guid = "Creature-0-1-2-3-100-0000L1", target = "me" }
    STATE.who.target = "mobL"
    BT.lastFight = nil
    local f = BT:OpenLastFight()
    assertEq(f.title:GetText(), "Last fight", "before any fight")
    assert(f.shown[1].note:find("No fight yet", 1, true), "says so")
    f:Hide()
    fire("PLAYER_REGEN_DISABLED")
    log(hit("Claw", 16827, 50, "Physical", "(Critical)"))
    Advance(1)
    log(hit("Claw", 16827, 30))
    log(swing(20))
    BT:ShowUnitHit({ kind = "damage", n = 15, school = 4, unit = "target" }, "hit", nil)   -- a fire hit nothing names
    log(healMe("Healing Touch", 5185, 200))
    Advance(9)
    fire("PLAYER_REGEN_ENABLED")
    local rows, fight = BT:FightBreakdown()
    local got = {}
    for _, r in ipairs(rows) do
        got[#got + 1] = ("%s %d %d %d %d %d%%"):format(r.name, r.hits, r.crits, r.total, r.biggest, r.share)
    end
    assertEq(table.concat(got, " / "), "Claw 2 1 80 50 70% / Auto attack 1 0 20 20 17% / Unnamed Fire 1 0 15 15 13%"
        .. " / Healing Touch 1 0 200 200 100%", "by spell: damage first, biggest first, then heals")
    assertEq(fight.damage, 115, "the fight's damage")
    SlashCmdList.BATTLETEXTFOREVER("last")
    f = BT.lastWindow
    assertEq(f:IsShown(), true, "/btf last opens it")
    assertEq(f.title:GetText(), "Last fight: 115 damage (12 DPS), 200 healed in 10s", "with the fight's line")
    assertEq(#f.shown, 6, "a heading for damage and one for healing, and four spells")
    assertEq(f.rows[2].cells[1]:GetText(), "|T132140:0|t Claw", "the spell, with its icon")
    assertEq(f.rows[2].cells[4]:GetText(), "80", "its total")
    assertEq(f.rows[2].cells[5]:GetText(), "70%", "its share")
    assertEq(f.rows[5].cells[1]:GetText(), "Healing", "heals after damage")
    -- A fight with nothing done keeps the one before
    fire("PLAYER_REGEN_DISABLED")
    Advance(3)
    fire("PLAYER_REGEN_ENABLED")
    assertEq(BT.lastFight, fight, "an empty fight doesn't replace it")
    -- With the summary off, it's still kept
    BT.db.nSummary = false
    fire("PLAYER_REGEN_DISABLED")
    log(swing(40))
    fire("PLAYER_REGEN_ENABLED")
    assertEq(BT.lastFight.damage, 40, "kept with the summary off")
    BT:OpenLastFight()
    assertEq(f.rows[3].cells[1]:IsShown(), false, "fewer rows: the old ones are hidden")
    BT.db.nSummary = true
    f:Hide()
    STATE.who.target = nil
    clear()
end

step("/btf verify: the game's own lines beside BattleText's picks")
do
    STATE.unit.mobV = { enemy = true, guid = "Creature-0-1-2-3-100-0000V1", target = "me" }
    STATE.who.target = "mobV"
    BT.db.debug = false
    SlashCmdList.BATTLETEXTFOREVER("verify")
    local f = BT.verifyWindow
    assertEq(BT.verifyOn, true, "/btf verify turns it on")
    assertEq(BT.db.debug, true, "with debug on (its picks are debug lines)")
    assertEq(f:IsShown(), true, "and opens its window")
    log("|Ky42|k")
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-v", 16827)
    fire("UNIT_COMBAT", "target", "WOUND", "", 30, 1)
    BT:FlushHits(true)
    Advance(2)
    log("|Ky42|k")
    log("|Ky43|k")
    BT:DrawVerify()
    local got = {}
    for _, row in ipairs(f.rows) do
        if row.entry then got[#got + 1] = row.meta:GetText() .. "=" .. row.text:GetText() end
    end
    assertEq(got[1], "#42=|Ky42|k", "a hidden line, with its number, goes to the game to draw as it came")
    assert(got[2]:find("CAST 16827", 1, true), "then your cast: " .. tostring(got[2]))
    assert(got[3]:find("target 30: cast of Claw", 1, true), "then what the hit was taken for: " .. tostring(got[3]))
    assertEq(got[4], "#42 x2 +2.00s=|Ky42|k", "the same number again: how often, and how long since the last")
    assertEq(got[5], "#43=|Ky43|k", "a new number")
    SlashCmdList.BATTLETEXTFOREVER("verify")
    assertEq(BT.verifyOn, nil, "again: off")
    assertEq(BT.db.debug, false, "debug back as it was")
    assertEq(f:IsShown(), false, "the window closes")
    -- Closing the window turns it off too
    SlashCmdList.BATTLETEXTFOREVER("verify")
    BT.verifyWindow:Hide()
    assertEq(BT.verifyOn, nil, "closing the window stops it")
    assertEq(BT.db.debug, false, "and puts debug back")
    BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool = nil, nil, nil, nil, nil
    STATE.who.target = nil
    clear()
end

step("buffs gained and lost")
local INTELLECT = { name = "Arcane Intellect", spellId = 1459, icon = 135932, duration = 1800 }
local MOTW = { name = "Mark of the Wild", spellId = 1126, icon = 136078, duration = 1800 }
SetIcons(true)
STATE.buffs = {}
fire("UNIT_AURA", "player")
clear()
assertEq(BT.db.nBuffs, false, "off to begin with")
STATE.buffs = { INTELLECT }
fire("UNIT_AURA", "player")
assertEq(last("notify"), nil, "nothing while it's off")
BT.db.nBuffs = true
STATE.buffs = { INTELLECT, MOTW }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "|T136078:0|t +Mark of the Wild", "a buff gained, with its icon")
assert(isColor(BT.areas.notify.active[#BT.areas.notify.active], BT.TEXT_COLORS.buff), "in the buffs' color")
STATE.buffs = { MOTW }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "|T135932:0|t -Arcane Intellect", "and one lost")
fire("UNIT_AURA", "player")
assertEq(#lines("notify"), 2, "nothing when nothing changed")
clear()
-- Left out: food and drink, buffs with no time limit, and seals (they have their own lines)
STATE.buffs = { MOTW, { name = "Drink", spellId = 430, duration = 18 }, { name = "Brown Horse", spellId = 458, duration = 0 },
    { name = "Seal of Righteousness", spellId = 21084, duration = 30 } }
fire("UNIT_AURA", "player")
assertEq(table.concat(lines("notify"), " / "), "|T132325:0|t +Seal of Righteousness", "only the seal's own line")
STATE.buffs = { MOTW }
fire("UNIT_AURA", "player")
clear()
-- In a fight the buffs are hidden; what changed shows when it ends
fire("PLAYER_REGEN_DISABLED")
STATE.buffsHidden = true
STATE.buffs = { MOTW, INTELLECT }
fire("UNIT_AURA", "player")
assertEq(#lines("notify"), 1, "nothing in the fight (only +Combat)")
STATE.buffsHidden = false
fire("PLAYER_REGEN_ENABLED")
assertEq(table.concat(lines("notify"), " / "), "+Combat / -Combat / |T135932:0|t +Arcane Intellect", "the fight's changes, once it's over")
clear()
-- A buff you put on yourself in a fight shows as you cast it (the game says it's one);
-- when it ran out shows after the fight
STATE.spellNames[5171], STATE.spellIcons[5171] = "Slice and Dice", 132306
STATE.spellNames[16827] = "Claw"
STATE.buffs = { MOTW, INTELLECT }
fire("UNIT_AURA", "player")
clear()
fire("PLAYER_REGEN_DISABLED")
COMBAT, STATE.buffsHidden = true, true
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-snd", 5171)
assertEq(last("notify"), "|T132306:0|t +Slice and Dice", "Slice and Dice shows in the fight, as it's cast")
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-claw", 16827)
assertEq(last("notify"), "|T132306:0|t +Slice and Dice", "an attack isn't a buff")
STATE.spellNames[4321], STATE.selfBuffs = "Ice Barrier", { [4321] = true }
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ib", 4321)
assertEq(last("notify"), "+Ice Barrier", "a spell the game calls a buff on you only")
STATE.selfBuffs = nil
COMBAT, STATE.buffsHidden = false, false
fire("PLAYER_REGEN_ENABLED")   -- it ran out during the fight
local ended = table.concat(lines("notify"), " / ")
assert(ended:find("-Slice and Dice", 1, true) and ended:find("-Ice Barrier", 1, true), "and their end shows once the fight is over: " .. ended)
clear()
fire("PLAYER_REGEN_DISABLED")
COMBAT, STATE.buffsHidden = true, true
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-snd2", 5171)
COMBAT, STATE.buffsHidden = false, false
STATE.buffs = { MOTW, INTELLECT, { name = "Slice and Dice", spellId = 5171, icon = 132306, duration = 21 } }
fire("PLAYER_REGEN_ENABLED")   -- still on after the fight
assertEq(table.concat(lines("notify"), " / "), "+Combat / |T132306:0|t +Slice and Dice / -Combat", "no second line for it")
STATE.buffs = { MOTW, INTELLECT }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "|T132306:0|t -Slice and Dice", "and when it runs out out of the fight, that shows")
clear()
-- Without the game's word for it, a buff seen turning up as you cast its spell is learned
STATE.spellNames[1234] = "Battle Trance"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-bt", 1234)
STATE.buffs = { MOTW, INTELLECT, { name = "Battle Trance", spellId = 1234, duration = 10 } }
fire("UNIT_AURA", "player")
assertEq(BT.db.learnedBuffs["Battle Trance"], true, "learned out of a fight")
STATE.buffs = { MOTW, INTELLECT }
fire("UNIT_AURA", "player")
-- A buff cast on a friend that you happen to get too isn't learned as yours alone (BT-012)
do
    STATE.spellNames[1243] = "Power Word: Fortitude"
    STATE.unit.friendA = STATE.unit.friendA or { enemy = false }
    local was = STATE.who.target
    STATE.who.target = "friendA"
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pwf", 1243)
    STATE.buffs = { MOTW, INTELLECT, { name = "Power Word: Fortitude", spellId = 1243, duration = 1800 } }
    fire("UNIT_AURA", "player")
    assertEq(BT.db.learnedBuffs["Power Word: Fortitude"], nil, "cast with a friend targeted: not learned")
    -- And one learned earlier isn't shown when it's cast on a friend in a fight
    BT.db.learnedBuffs["Power Word: Fortitude"] = true
    clear()
    fire("PLAYER_REGEN_DISABLED")
    COMBAT, STATE.buffsHidden = true, true
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pwf2", 1243)
    assertEq(table.concat(lines("notify"), " / "), "+Combat", "learned, but cast on a friend: not your buff")
    STATE.who.target = was
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pwf3", 1243)
    assertEq(last("notify"), "+Power Word: Fortitude", "with no friend targeted, it is")
    COMBAT, STATE.buffsHidden = false, false
    fire("PLAYER_REGEN_ENABLED")
    BT.db.learnedBuffs["Power Word: Fortitude"] = nil
    STATE.buffs = { MOTW, INTELLECT }
    fire("UNIT_AURA", "player")
    clear()
end
clear()
fire("PLAYER_REGEN_DISABLED")
COMBAT, STATE.buffsHidden = true, true
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-bt2", 1234)
assertEq(last("notify"), "+Battle Trance", "and shown as it's cast in the next fight")
COMBAT, STATE.buffsHidden = false, false
fire("PLAYER_REGEN_ENABLED")
clear()
STATE.buffs = { INTELLECT }
fire("UNIT_AURA", "player")
STATE.buffs = {}
fire("UNIT_AURA", "player")
clear()

-- Dying drops your buffs: no wall of lines
STATE.dead = true
STATE.buffs = {}
fire("UNIT_AURA", "player")
assertEq(#lines("notify"), 0, "nothing when you die")
STATE.dead = false
STATE.buffs = { INTELLECT }
fire("UNIT_AURA", "player")
assertEq(last("notify"), "|T135932:0|t +Arcane Intellect", "buffs after you're back are new again")
STATE.buffs = {}
fire("UNIT_AURA", "player")
BT.db.nBuffs = false
SetIcons(false)
clear()

step("colors, each area's look, short numbers")
BT.db.healArea = true
-- Colors: a change shows on the next line, and Reset puts them back
local colorSwatch
for _, f in ipairs(ALL_FRAMES) do if f.key == "heal" and f.fill then colorSwatch = f end end
assert(colorSwatch, "a swatch for heals")
STATE.picked = { 0.1, 0.2, 0.9 }
colorSwatch.__scripts.OnClick(colorSwatch)
assert(ColorPickerFrame.shown, "clicking it opens the game's color picker")
ColorPickerFrame.info.swatchFunc()
assertEq(BT.db.colors.heal[3], 0.9, "the pick is saved")
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(0.3)
local healed = BT.areas.heal.active[#BT.areas.heal.active]
assert(isColor(healed, { 0.1, 0.2, 0.9 }), "and a heal shows in it")
ColorPickerFrame.info.cancelFunc()
assertEq(BT.db.colors.heal, nil, "cancel puts back what it was")
assertEq(BT.TEXT_COLORS.heal[2], BT.DEFAULT_COLORS.heal[2], "the starting color")
BT:SetColor("inDamage", 0.5, 0.5, 0.5)
assertEq(BT.TEXT_COLORS.inDamage[1], 0.5, "any color can change")
for _, f in ipairs(ALL_FRAMES) do
    if f.__kind == "Button" and f:GetText() == "Reset colors" and f ~= BT.confirmWindow.yes then f.__scripts.OnClick(f) end
end
assertEq(BT.db.colors.inDamage ~= nil, true, "Reset colors asks first")
assert(BT.confirmWindow.text:GetText():find("text color", 1, true), "what it's asking")
BT.confirmWindow.yes.__scripts.OnClick(BT.confirmWindow.yes)
assertEq(next(BT.db.colors), nil, "Reset colors forgets them all")
assertEq(BT.TEXT_COLORS.inDamage[1], BT.DEFAULT_COLORS.inDamage[1], "back to how they started")
clear()
-- Each area's own size and opacity
BT.db.healSize, BT.db.healAlpha = 50, 40
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 8)
Advance(1)
local healLine = BT.areas.heal.active[#BT.areas.heal.active]
assertEq(healLine.size, math.floor(BT.db.fontSize * 0.5 + 0.5), "the Healing area's text at half size")
assert(healLine.__alpha <= 0.4 + 1e-9, "and at its opacity (got " .. tostring(healLine.__alpha) .. ")")
fire("UNIT_COMBAT", "player", "WOUND", "", 30, 1)
Advance(1)
assertEq(BT.areas.incoming.active[#BT.areas.incoming.active].size, BT.db.fontSize, "other areas keep theirs")
BT.db.healSize, BT.db.healAlpha = 100, 100
clear()
-- Short numbers
BT.db.shortNumbers = true
fire("UNIT_COMBAT", "player", "WOUND", "", 12345, 1)
assertEq(last("incoming"), "-12.3k", "12,345 in short")
fire("UNIT_COMBAT", "player", "WOUND", "", 2000000, 1)
assertEq(last("incoming"), "-2m", "a round million without the .0")
fire("UNIT_COMBAT", "player", "WOUND", "", 9999, 1)
assertEq(last("incoming"), "-9,999", "under ten thousand stays as it is")
BT.db.shortNumbers = false
clear()

step("who you healed")
STATE.who.target = "friend"
STATE.unit.friend.name = "Mage"
local whoN = 0
local function healedWho(...)
    whoN = whoN + 1
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-w-" .. whoN, 5185)
    fire("UNIT_COMBAT", ...)
end
local namesWas, iconsWas = BT.db.healNames, BT.db.healIcons
BT.db.healNames, BT.db.healIcons = false, false
healedWho("target", "HEAL", "", 120, 2)
assertEq(last("heal"), "+120 |cffc9f7ccMage|r", "the name after a heal you do")
STATE.unit.friend.secretName = true
healedWho("target", "HEAL", "", 121, 2)
assertEq(last("heal"), "+121", "a hidden name is left out")
STATE.unit.friend.secretName = nil
-- A heal of yours from a line the game lets you read says who too (BT-029)
do
    local guidWas = STATE.unit.friend.guid
    STATE.unit.friend.guid = "Player-5555-0FRIEND1"
    local FRIEND = "|Hunit:Player-5555-0FRIEND1:Mage|hMage|h"
    if log(ME .. "Your|h |Hspell:5185:0:SPELL_HEAL|h|cffffffffHealing Touch|r|h |Haction:SPELL_HEAL|h|cff7f7f7fhealed|r|h "
            .. FRIEND .. " |cffffffff150|r |cffffffffNature|r. ") then
        assertEq(last("heal"), "+150 |cffc9f7ccMage|r", "a read heal on your target, named")
    else
        error("(the combat lines should be arriving here)")
    end
    STATE.unit.friend.guid = guidWas
    -- Mend Pet from a line: the pet's name (GitHub #49)
    STATE.pet, STATE.unit.pet, BT.petName = true, { name = "Fluffy" }, nil
    local PET = "|Hunit:Pet-0-1-2-3-4-000002:Fluffy|hFluffy|h"
    assert(log(ME .. "Your|h |Hspell:136:0:SPELL_PERIODIC_HEAL|h|cffffffffMend Pet|r|h |Haction:SPELL_PERIODIC_HEAL|h|cff7f7f7fhealed|r|h "
        .. PET .. " |cffffffff40|r |cffffffffPhysical|r. "), "(the combat lines should be arriving here)")
    assertEq(last("heal"), "+40 |cffc9f7ccFluffy|r", "a read heal on your pet, with its name")
    STATE.pet, STATE.unit.pet, BT.petName = false, nil, nil
end
BT.db.healWho = false
healedWho("target", "HEAL", "", 122, 2)
assertEq(last("heal"), "+122", "and none when it's turned off")
BT.db.healWho = true
STATE.unit.friend.name = nil
STATE.who.target = nil
BT.db.healArea = false
clear()

step("heals on someone else are yours only when you healed them")
-- A player you're targeting heals by some means of their own (the game says "+7" on them, not who did it)
BT.db.healNames, BT.db.healIcons = true, false
STATE.who.target = "friend"
STATE.unit.friend.name = "Invisibly"
fire("UNIT_COMBAT", "target", "HEAL", "", 7, 1)
assertEq(#lines("outgoing") + #lines("heal"), 0, "someone else's heal on your target isn't yours")
-- Your heal-over-time on them: its ticks are yours
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-r-1", 774)
Advance(3)
fire("UNIT_COMBAT", "target", "HEAL", "", 40, 8)
assertEq(last("outgoing"), "Rejuvenation +40 |cffc9f7ccInvisibly|r", "your Rejuvenation's tick, named")
Advance(0.5)
fire("UNIT_COMBAT", "target", "HEAL", "", 7, 1)
assertEq(last("outgoing"), "Rejuvenation +40 |cffc9f7ccInvisibly|r", "but not another heal between its ticks")
Advance(2.5)
fire("UNIT_COMBAT", "target", "HEAL", "", 41, 1)
assertEq(last("outgoing"), "Rejuvenation +41 |cffc9f7ccInvisibly|r",
    "its tick with Physical as its school (the game doesn't always give a heal its school)")
Advance(3)
fire("UNIT_COMBAT", "target", "HEAL", "", 42, 2)
assert(not tostring(last("outgoing")):find("Rejuvenation +42", 1, true), "a Holy heal on its beat isn't it")
-- A shaman's Riptide on them (GitHub #59: its ticks never showed): a heal over time with no heal
-- as it lands, 3s beat, Nature (Wowhead Forever 408521, ranks 1239242/1239243)
Advance(50)   -- (Rejuvenation's gone: its beat is 3s too)
STATE.spellNames[408521], STATE.spellNames[1239243] = "Riptide", "Riptide"
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rt-1", 1239243)
Advance(3)
fire("UNIT_COMBAT", "target", "HEAL", "", 191, 8)
assertEq(last("outgoing"), "Riptide +191 |cffc9f7ccInvisibly|r", "your Riptide's tick on a friend, named (GitHub #59)")
Advance(3)
fire("UNIT_COMBAT", "target", "HEAL", "", 192, 1)
assertEq(last("outgoing"), "Riptide +192 |cffc9f7ccInvisibly|r", "its next tick, Physical as its school")
Advance(1.5)
fire("UNIT_COMBAT", "target", "HEAL", "", 7, 8)
assertEq(last("outgoing"), "Riptide +192 |cffc9f7ccInvisibly|r", "a heal off its beat isn't it")
Advance(50)
-- Tranquility's heals the same way
do
    local now = GetTime()
    BT.areaOn = { Tranquility = { id = 740, name = "Tranquility", at = now, ends = now + 10, heal = true, school = 8 } }
    assertEq(BT:AreaFor({ kind = "heal", school = 1, time = now + 2 }) ~= nil, true, "Tranquility's heal with Physical")
    assertEq(BT:AreaFor({ kind = "heal", school = 2, time = now + 2 }), nil, "not a Holy one")
    assertEq(BT:AreaFor({ kind = "damage", school = 1, time = now + 2 }), nil, "nor a swing")
    BT.areaOn = nil
end
STATE.unit.friend.name = nil
STATE.who.target = nil
BT.db.healNames, BT.db.healIcons = namesWas, iconsWas
clear()

step("settings for this character only")
assertEq(BT:OwnSettings(), false, "shared settings to begin with")
local shared = BattleTextForeverDB
BT.db.fontSize = 22
BT:SetOwnSettings(true)
assertEq(BattleTextForeverCharDB.own, true, "this character has its own now")
assert(BT.db ~= shared, "in a table of its own")
assertEq(BT.db.fontSize, 22, "starting from a copy of the shared ones")
BT.db.fontSize = 30
assertEq(shared.fontSize, 22, "changing them leaves the shared ones alone")
BT.db.areas.heal.x = 99
assertEq(shared.areas.heal.x, 0, "even inside tables")
BT:SetOwnSettings(false)
assert(BT.db == shared, "turned off: back to the shared ones")
assertEq(BT.db.fontSize, 22, "as they were")
BT:SetOwnSettings(true)
assertEq(BT.db.fontSize, 30, "turning it on again brings back this character's own")
assertEq(BT.db.areas.heal.x, 99, "all of them")
BT:SetOwnSettings(false)
shared.fontSize = 20
BT:ApplySettings()
assertClean("after switching settings")
step("reset all and the settings switch wait for the fight to end (GitHub #62)")
do
    local saved = { nameplateShowFriendlyPlayers = "0" }
    BT.db.friendPlatesSet, BT.db.savedPlateCVars = true, saved
    BT.db.fontSize = 33
    COMBAT = true
    assertEq(BT:ResetAll(), false, "Reset all is turned away in a fight")
    assertEq(BT.db.fontSize, 33, "nothing was reset")
    assert(BT.db.savedPlateCVars == saved and BT.db.friendPlatesSet, "the friendly-names setting to put back is kept")
    assertEq(BT:SetOwnSettings(true), false, "the character switch is turned away too")
    assertEq(BT:OwnSettings(), false, "still the shared settings")
    assert(BT.db == shared, "the same table")
    COMBAT = false
    BT.db.friendPlatesSet, BT.db.savedPlateCVars = nil, nil
    BT.db.fontSize = 20
end


step("/btf check")
-- Names as Forever has them (from a /btf check in game, 1.8.0)
local periodicNames = BT:SpellLists()
assert(periodicNames["Bane of Agony"], "a warlock's Bane of Agony ticks are known by Forever's name")
assert(BT:SelfBuffList()["Sweeping Strikes"], "Sweeping Strikes is a buff on you only")
LOG = {}
local problems, report = BT:CheckGameData()
assert(#report > 20, "it checks every spell, skill, text and icon (" .. #report .. ")")
local missing = 0
for _, l in ipairs(report) do if l:find("^PROBLEM") then missing = missing + 1 end end
assertEq(problems, missing, "the count matches the report")
assert(table.concat(LOG, "\n"):find("/btf copy", 1, true) or problems == 0, "it says where the full report is")
STATE.missingFiles = { ["Interface\\Icons\\Spell_Holy_Heal"] = true }
local before2 = problems
problems, report = BT:CheckGameData()
assertEq(problems, before2 + 1, "a missing icon is a problem")
assert(table.concat(report, "\n"):find("PROBLEM icon Interface\\Icons\\Spell_Holy_Heal", 1, true), "named in the report")
STATE.missingFiles = nil
assert(BT.recorded and #BT.recorded == #report, "/btf copy shows the report")

step("resting when idle, and nothing left behind")
clear()
Advance(0.1)
assertEq(BT.driver:IsShown(), false, "with no text on screen, the animation rests")
BT:Emit("outgoing", "12", { 1, 1, 1 })
assertEq(BT.driver:IsShown(), true, "a new line wakes it")
Advance(0.5)
assert(BT.areas.outgoing.active[1].__pos[2] < 0, "and the line moves")
clear()
Advance(0.1)
assertEq(BT.driver:IsShown(), false, "it rests again once the line is gone")
-- A line that can be added to is forgotten once it's gone
BT:Emit("outgoing", "Claw 50", { 1, 1, 1 }, { key = "cast:1", amount = 50, format = function(t) return "Claw " .. t end })
assert(BT.areas.outgoing.recent["cast:1"], "remembered while it's showing")
clear()
assertEq(BT.areas.outgoing.recent["cast:1"], nil, "forgotten when it's gone")
-- Damage-over-time spells are forgotten after a fight, mob and all
STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
STATE.who.target = "mobA"
BT:OnSpellcast(1822)   -- Rake
assert(BT.dots and BT.dots["Creature-0-1-2-3-100-00000A"], "Rake remembered on the mob")
Advance(50)
fire("PLAYER_REGEN_ENABLED")
assertEq(BT.dots["Creature-0-1-2-3-100-00000A"], nil, "forgotten once it's long over")
STATE.who.target = nil
clear()

step("broken combat log lines")
-- Lines cut short or garbled never cause an error, and plain words aren't hits
local made = 0
for _, entry in ipairs(REAL) do
    local raw = entry.raw
    for cut = 1, #raw, 7 do
        local ok, info = pcall(Parser.Parse, Parser, raw:sub(1, cut))
        assert(ok, "a line cut short doesn't break the parser: " .. tostring(info))
        if info and info.amount ~= nil then assert(type(info.amount) == "number", "an amount is a number") end
        made = made + 1
    end
end
assert(made > 1000, "a good many tried (" .. made .. ")")
for _, junk in ipairs({ "|H", "|Hunit:|h", "|Haction:SPELL_DAMAGE|hhit|h", "|Hspell:abc:0:X|h|h |h", "||||", "|c|r|T|t",
    "You hit nothing for nothing.", string.rep("|Hunit:x|h", 50), "\0\1\2" }) do
    local ok, info = pcall(Parser.Parse, Parser, junk)
    assert(ok, "garbage doesn't break the parser: " .. junk)
    assert(not (info and info.kind == "damage" and info.amount), "and isn't read as a hit: " .. junk)
end

step("each side area lines up left, centered or right")
clear()
assertEq(BT.DEFAULTS.outAlign .. "," .. BT.DEFAULTS.inAlign, "LEFT,RIGHT", "as before to start with")
BT.db.outAlign = "RIGHT"
BT:Emit("outgoing", "12", { 1, 1, 1 })
BT:Emit("outgoing", "34", { 1, 1, 1 }, { crit = true })
local byText = {}
for _, o in ipairs(BT.areas.outgoing.active) do byText[o.text:GetText()] = o end
assertEq(byText["12"].anchor, "RIGHT", "Right: lines line up on the right")
assertEq(byText["12"].text.__justify, "RIGHT", "and the text with them")
assertEq(byText["34"].anchor, "RIGHT", "a crit that stays in place lines up with them too (xSky7)")
Advance(0.5)
do
local half = BT:AreaWidth(BT.areas.outgoing) / 2
assertEq(byText["34"].__pos[1], half, "ending at the box's right edge, not running off the screen")
clear()
BT.db.outAlign = "LEFT"
BT:Emit("outgoing", "78", { 1, 1, 1 }, { crit = true })
Advance(0.5)
local held = BT.areas.outgoing.active[1]
assertEq(held.anchor .. " " .. held.__pos[1], "RIGHT " .. (-half - 14), "Left: the crit grows from the left edge toward you")
clear()
BT.db.inAlign = "LEFT"
BT:Emit("incoming", "-9", { 1, 1, 1 }, { crit = true })
Advance(0.5)
held = BT.areas.incoming.active[1]
assertEq(held.anchor .. " " .. held.__pos[1], "LEFT " .. -half, "Incoming on Left: the crit lines up on the left edge")
clear()
BT.db.inAlign = "RIGHT"
BT:Emit("incoming", "-9", { 1, 1, 1 }, { crit = true })
Advance(0.5)
held = BT.areas.incoming.active[1]
assertEq(held.anchor .. " " .. held.__pos[1], "LEFT " .. (half + 14), "Incoming on Right: grows from the right edge toward you")
end
clear()
BT.db.outAlign = "CENTER"
BT:Emit("outgoing", "56", { 1, 1, 1 }, { crit = true })
assertEq(BT.areas.outgoing.active[1].anchor, "CENTER", "Center: crits too")
clear()
BT.db.inAlign = "SIDEWAYS"
BT:Emit("incoming", "-7", { 1, 1, 1 })
assertEq(BT.areas.incoming.active[1].anchor, "RIGHT", "an unknown setting: the area's own")
BT.db.outAlign, BT.db.inAlign = "LEFT", "RIGHT"
clear()

step("fonts other addons share (LibSharedMedia)")
local shared = { ["Avant Garde"] = "Interface\\AddOns\\SomeUI\\Fonts\\AvantGarde.ttf",
    ["Friz Quadrata"] = "Fonts\\FRIZQT__.TTF" }
local callback
local lib = {
    List = function(_, kind)
        if kind == "sound" then return { "None", "Air Horn" } end
        return { "Friz Quadrata", "Avant Garde" }
    end,
    Fetch = function(_, kind, name)
        if kind == "sound" then return name == "Air Horn" and "Interface\\AddOns\\SomeUI\\Sounds\\AirHorn.ogg" or nil end
        return kind == "font" and shared[name] or nil
    end,
    RegisterCallback = function(_, _, fn) callback = fn end,
}
rawset(_G, "LibStub", function(name, silent) return name == "LibSharedMedia-3.0" and lib or nil end)
local before = #BT.FONTS
BT:AddSharedFonts()
assertEq(#BT.FONTS, before + 1, "a shared font is added, one BattleText has already isn't twice")
assertEq(BT.FONTS[#BT.FONTS].name, "Avant Garde", "under the name it's shared as")
local keys = BT.config.fontDropdown.keys
assertEq(keys[#keys], "Avant Garde", "and it's in the font list")
BT.db.font = "Avant Garde"
assertEq(BT:FontPath(), shared["Avant Garde"], "picking it uses that addon's file")
-- And sounds: at the end of the crit and kill sound lists, played from their file
assertEq(BT.SOUNDS[#BT.SOUNDS].name, "Air Horn", "a shared sound is in the sound list")
for _, snd in ipairs(BT.SOUNDS) do assert(snd.key ~= "lsm:None", "LibSharedMedia's \"None\" isn't") end
local soundKeys = BT.config.critSoundDropdown.keys
assertEq(soundKeys[#soundKeys], "lsm:Air Horn", "the crit sound list has it")
assertEq(BT.config.killSoundDropdown.keys[#BT.config.killSoundDropdown.keys], "lsm:Air Horn", "and the kill sound list")
STATE.soundFiles = {}
BT:SetAlertSound("crit", "lsm:Air Horn")
assertEq(STATE.soundFiles[1], "Interface\\AddOns\\SomeUI\\Sounds\\AirHorn.ogg", "picking it plays its file")
BT.db.critSound = BT.DEFAULTS.critSound
table.remove(BT.SOUNDS) table.remove(soundKeys)
shared["Later Font"] = "Interface\\AddOns\\SomeUI\\Fonts\\Later.ttf"
lib.List = function() return { "Avant Garde", "Later Font" } end
callback(nil, "font", "Later Font")
assertEq(BT.FONTS[#BT.FONTS].name, "Later Font", "a font shared later is added when it's shared")
BT.db.font = "Default"
assertEq(BT.config.critFontDropdown.keys[#BT.config.critFontDropdown.keys], "Later Font",
    "the Crit font list has shared fonts too")
while #BT.FONTS > before do
    table.remove(BT.FONTS) table.remove(keys) table.remove(BT.config.critFontDropdown.keys)
end
rawset(_G, "LibStub", nil)
BT.sharedFontsHooked = nil

step("Masque: icons on lines follow the player's Masque skin")
;(function()
clear()
local added = {}
local addedSize
local masqueGroup = { AddButton = function(_, b, regions)
    added[#added + 1] = { b = b, regions = regions }
    addedSize = b.__size and b.__size[1]
end }
local masque = { Group = function(_, addon) masqueGroup.addon = addon return masqueGroup end }
rawset(_G, "LibStub", function(name, silent) return name == "Masque" and masque or nil end)
BT.masque = nil
local blank = "|T" .. BT.ICON_BLANK .. ":0|t"
local o = BT:Emit("outgoing", "+250 |T135920:0|t Holy Light", { 1, 1, 1 })
assertEq(masqueGroup.addon, "BattleText Forever", "one Masque group, under BattleText's name")
assertEq(o.text:GetText(), "+250 " .. blank .. " Holy Light", "the icon in the text is a blank of its size")
assertEq(o.icons[1].Icon.__texture, 135920, "a Masque icon shows the spell's icon instead")
assertEq(o.icons[1]:IsShown(), true, "and it's shown")
local scale = o.fontSize / 36
assertEq(o.icons[1].__pos[1], #"+250 " * 7 / scale, "over the blank: as far in as the text before it is wide (in the icon's scale)")
assertEq(o.icons[1].__size[1], 36, "Masque's own size, when it's added: Masque sizes the skin once, by that")
assertEq(o.icons[1].__scale, scale, "then scaled to the line's font size, so the skin shrinks with it")
assert(addedSize == 36, "the icon is 36 before Masque skins it")
assertEq(#added, 1, "the icon is added to the Masque group")
assertEq(added[1].regions.Icon, o.icons[1].Icon, "with its icon texture as Masque's Icon")
local two = BT:Emit("outgoing", "|T135315:0:0:0:0:64:64:5:59:5:59|t 55 / |T135315:0|t Shadowfang 30", { 1, 1, 1 })
assertEq(two.text:GetText(), blank .. " 55 / " .. blank .. " Shadowfang 30", "every icon in a line, zoomed or not")
assertEq(two.icons[1].__pos[1], 0, "the first at the start")
assertEq(two.icons[2].__pos[1], #(blank .. " 55 / ") * 7 / (two.fontSize / 36), "the second after the text before it")
clear()
local plain
for _ = 1, 4 do plain = BT:Emit("outgoing", "Dodge", { 1, 1, 1 }) end
for _, line in ipairs(BT.areas.outgoing.active) do
    for _, b in ipairs(line.icons or {}) do assertEq(b:IsShown(), false, "a line without icons shows none from before") end
end
local count = #added
BT:Emit("outgoing", "|T132140:0|t Claw 51", { 1, 1, 1 })
assert(#added - count <= 1, "a line from the pool keeps its Masque icons")
clear()
rawset(_G, "LibStub", nil)
BT.masque = nil
local without = BT:Emit("outgoing", "+250 |T135920:0|t Holy Light", { 1, 1, 1 })
assertEq(without.text:GetText(), "+250 |T135920:0|t Holy Light", "without Masque, the icon stays in the text")
clear()
BT.masque = nil
end)()

step("Layout: each kind of text in the area you pick")
clear()
local wasRoutes = {}
for _, r in ipairs(BT.ROUTES) do wasRoutes[r.key] = BT.db["route" .. r.key] end
local healWas = BT.db.healArea
BT.db.healArea = nil
-- To start with: as before
assertEq(BT:Area("OutDamage") .. "," .. BT:Area("InDamage") .. "," .. BT:Area("OutHeals") .. "," .. BT:Area("Notify"),
    "outgoing,incoming,heal,notify", "each in its usual area")
-- The player's own wish: heals with damage, notifications in the Outgoing area
BT.db.routeOutHeals, BT.db.routeInHeals, BT.db.routeNotify = "outgoing", "incoming", "outgoing"
fire("UNIT_COMBAT", "player", "HEAL", "", 120, 2)
Advance(0.3)
assertEq(last("incoming"), "+120", "heals you get, in the Incoming area")
assertEq(#lines("heal"), 0, "none in the Healing area")
BT:Notify("+103 XP", BT.TEXT_COLORS.xp)
assertEq(last("outgoing"), "+103 XP", "notifications where they were sent")
assertEq(#lines("notify"), 0, "and not in their usual area")
fire("UNIT_COMBAT", "player", "WOUND", "", 40, 1)
assertEq(last("incoming"), "-40", "damage you take stays where it was")
clear()
BT.db.routeInDamage = "notify"
fire("UNIT_COMBAT", "player", "WOUND", "", 41, 1)
assertEq(last("notify"), "-41", "any kind can go to any area")
BT.db.routeInDamage = "nowhere"
fire("UNIT_COMBAT", "player", "WOUND", "", 42, 1)
assertEq(last("incoming"), "-42", "an area that doesn't exist: the usual one")
clear()
-- The Layout tab: a dropdown for each kind
local dropdowns = BT.config.routeDropdowns
assertEq(dropdowns.OutDamage:GetText(), "Outgoing (right)", "areas named for where they start")
local menu = openMenu(dropdowns.InPower)
for _, item in ipairs(menu) do if item.text == "Notifications (top)" then item.pick() end end
assertEq(BT.db.routeInPower, "notify", "picking one sets it")
-- An area nothing is sent to: its look greyed out, saying why
BT:RefreshConfig()
for _, f in ipairs(ALL_FRAMES) do
    if f.key == "healSize" then assertEq(f.disabled, true, "the Healing area's look, with nothing sent there") end
end
-- Saved settings from before 1.16.0: "Own area for heals" off becomes heals with damage
local old = { healArea = false }
BT:MoveOldSettings(old)
assertEq(old.routeOutHeals .. "," .. old.routeInHeals, "outgoing,incoming", "the old setting carries over")
assertEq(old.healArea, nil, "and goes")
-- Shared settings: only real areas are taken
BT:ImportSettings('BTF1:{routeOutDamage="notify",routeInDamage="sideways"}')
assertEq(BT.db.routeOutDamage, "notify", "a route is shared")
assertEq(BT.db.routeInDamage, "nowhere", "one to an area that doesn't exist isn't taken")
for k, v in pairs(wasRoutes) do BT.db["route" .. k] = v end
BT.db.healArea = healWas
BT:RefreshConfig()
clear()

local function newestOf(area) BT:FlushHits(true) local a = BT.areas[area].active return a[#a] end
---------------------------------------------------------------------------
step("cooldowns ready: \"Kick ready\" when a spell of yours comes off its cooldown")
do
    clear()
    assertEq(BT.DEFAULTS.nCooldowns, true, "on to start with")
    BT.db.nCooldowns, BT.db.enabled = true, true
    BT.cooling, BT.cdCast = nil, nil
    STATE.spellNames[1766], STATE.spellNames[1752], STATE.spellNames[1784] = "Kick", "Sinister Strike", "Stealth"
    STATE.spellNames[8643] = "Kidney Shot"
    STATE.cooldowns = {}
    local function notifyText()
        local out = {}
        for _, l in ipairs(lines("notify")) do out[#out + 1] = l end
        return table.concat(out, " / ")
    end
    local function cast(id, cd)
        STATE.cooldowns[id] = cd
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-cd" .. id, id)
        fire("SPELL_UPDATE_COOLDOWN")
        Advance(0.2)
    end
    -- Kick: a cooldown of its own
    cast(1766, { duration = 10, isEnabled = true, isActive = true, isOnGCD = false })
    Advance(1)
    assertEq(notifyText(), "", "nothing while it's cooling")
    STATE.cooldowns[1766] = nil
    Advance(0.3)
    assertEq(notifyText(), "Kick ready", "Kick ready when it's over")
    assert(isColor(newestOf("notify"), BT.TEXT_COLORS.alert), "in the alerts' color")
    Advance(0.6)
    assertEq(notifyText(), "Kick ready", "once")
    clear()
    -- Only the global cooldown: nothing
    cast(1752, { duration = 1.5, isEnabled = true, isActive = true, isOnGCD = true })
    STATE.cooldowns[1752] = nil
    Advance(1)
    assertEq(notifyText(), "", "a spell with only the global cooldown isn't announced")
    cast(1752, { duration = Secret(1.5), isEnabled = true, isActive = true, isOnGCD = true })
    STATE.cooldowns[1752] = nil
    Advance(1)
    assertEq(notifyText(), "", "nor when the game hides how long the global cooldown is")
    -- A short cooldown: nothing
    cast(1766, { duration = 6, isEnabled = true, isActive = true, isOnGCD = false })
    STATE.cooldowns[1766] = nil
    Advance(1)
    assertEq(notifyText(), "", "nor one shorter than 8 seconds")
    -- In a fight the game hides how long: it's announced all the same
    cast(8643, { duration = Secret(20), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(19.6)
    assertEq(notifyText(), "", "a hidden length: still cooling")
    STATE.cooldowns[8643] = nil
    Advance(0.3)
    assertEq(notifyText(), "Kidney Shot ready", "and ready when the game says it's over")
    clear()
    -- GitHub #34: in a fight the game hid both isOnGCD and the length of Concussion Blow (12809),
    -- so its cooldown was never watched
    STATE.spellNames[12809] = "Concussion Blow"
    cast(12809, { duration = Secret(45), startTime = Secret(1), isEnabled = true, isActive = true })
    Advance(44.6)
    assertEq(notifyText(), "", "isOnGCD and length hidden: still cooling")
    STATE.cooldowns[12809] = nil
    Advance(0.3)
    assertEq(notifyText(), "Concussion Blow ready", "and ready when it's over (GitHub #34)")
    clear()
    cast(1752, { duration = Secret(1.5), startTime = Secret(1), isEnabled = true, isActive = true })
    Advance(1.1)
    STATE.cooldowns[1752] = nil
    Advance(1)
    assertEq(notifyText(), "", "the global cooldown alone with isOnGCD hidden isn't announced")
    -- CurseForge (1.21.5): "Shoot ready" after every wand shot. Shoot, Auto Shot and Throw repeat
    -- on their own (their cooldown is the weapon's speed, its length hidden in a fight)
    STATE.spellNames[5019], STATE.spellNames[75] = "Shoot", "Auto Shot"
    cast(5019, { duration = Secret(1.6), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(1.2)
    STATE.cooldowns[5019] = nil
    Advance(0.3)
    cast(5019, { duration = Secret(1.6), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(1.2)
    STATE.cooldowns[5019] = nil
    Advance(0.3)
    cast(5019, { duration = Secret(1.6), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(1.2)
    STATE.cooldowns[5019] = nil
    Advance(0.3)
    cast(75, { duration = Secret(2.8), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(2.6)
    STATE.cooldowns[75] = nil
    Advance(0.3)
    assertEq(notifyText(), "", "no \"Shoot ready\" or \"Auto Shot ready\" after each shot")
    -- Nor any short cooldown whose length the game hides: it's timed from the cast
    STATE.spellNames[9999] = "Quick Jab"
    cast(9999, { duration = Secret(4), startTime = Secret(1), isEnabled = true, isActive = true, isOnGCD = false })
    Advance(3.6)
    STATE.cooldowns[9999] = nil
    Advance(0.3)
    assertEq(notifyText(), "", "a hidden cooldown over within 8 seconds isn't announced")
    -- (a spell the game says repeats on its own isn't watched at all)
    STATE.autoRepeat = { [9998] = true }
    STATE.spellNames[9998] = "Odd Shot"
    cast(9998, { duration = 10, isEnabled = true, isActive = true, isOnGCD = false })
    Advance(9.6)
    STATE.cooldowns[9998] = nil
    Advance(0.3)
    assertEq(notifyText(), "", "an auto repeat spell isn't announced")
    STATE.autoRepeat = nil
    clear()
    -- Held until you come out (Stealth): it starts later
    cast(1784, { duration = 0, isEnabled = false, isActive = false })
    Advance(3)
    assertEq(notifyText(), "", "held: not ready while it hasn't started")
    STATE.cooldowns[1784] = { duration = 0, isEnabled = true, isActive = false }
    Advance(0.3)
    assertEq(notifyText(), "", "nor as it's let go, before it has started")
    STATE.cooldowns[1784] = { duration = 0, isEnabled = false, isActive = false }
    Advance(0.3)
    STATE.cooldowns[1784] = { duration = 10, isEnabled = true, isActive = true, isOnGCD = false }
    Advance(2)
    assertEq(notifyText(), "", "started: cooling")
    STATE.cooldowns[1784] = nil
    Advance(0.3)
    assertEq(notifyText(), "Stealth ready", "ready when it's over")
    clear()
    -- Hidden on the Spells tab, or turned off
    BT.db.spellRules = { { name = "Kick", hide = true } }
    BT.rulesByName = nil
    cast(1766, { duration = 10, isEnabled = true, isActive = true, isOnGCD = false })
    STATE.cooldowns[1766] = nil
    Advance(0.5)
    assertEq(notifyText(), "", "a spell hidden on the Spells tab")
    BT.db.spellRules = {}
    BT.rulesByName = nil
    BT.db.nCooldowns = false
    cast(1766, { duration = 10, isEnabled = true, isActive = true, isOnGCD = false })
    STATE.cooldowns[1766] = nil
    Advance(0.5)
    assertEq(notifyText(), "", "Cooldowns ready turned off")
    BT.db.nCooldowns = true
    STATE.cooldowns = nil
    clear()
end

---------------------------------------------------------------------------
step("interrupts: \"Interrupted Frostbolt\" when you stop an enemy's cast")
do
    clear()
    assertEq(BT.DEFAULTS.nInterrupts, true, "on to start with")
    BT.db.nInterrupts = true
    BT.kick, BT.interrupted = nil, nil
    STATE.spellNames[1766] = "Kick"
    local whoWas, unitWas, petWas = STATE.who, STATE.unit, STATE.pet
    STATE.who = { target = "caster", nameplate4 = "caster", nameplate5 = "other" }
    STATE.unit = { caster = { enemy = true, guid = "Creature-0-1-2-3-4-000099" },
        other = { enemy = true, guid = "Creature-0-1-2-3-4-000098" } }
    local ME_GUID = "Player-5555-0ABCDEF1"
    local function said()
        local out = {}
        for _, l in ipairs(lines("notify")) do out[#out + 1] = l end
        return table.concat(out, " / ")
    end
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c1", 116, ME_GUID)
    fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate4", "Cast-c1", 116, ME_GUID)
    assertEq(said(), "Interrupted Frostbolt", "yours, shown once though the game says it for each name")
    assertEq(newestOf("notify").sticky, true, "and it stands out")
    fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate5", "Cast-c2", 116, "Player-5555-0FFFFFF2")
    assertEq(said(), "Interrupted Frostbolt", "someone else's interrupt isn't shown")
    fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-c3", 116, "Creature-0-1-2-3-4-000099")
    assertEq(said(), "Interrupted Frostbolt", "your own cast being stopped isn't")
    clear()
    -- Your pet's
    STATE.pet = true
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c4", 116, "Pet-0-1-2-3-4-000002")
    assertEq(said(), "(Pet) Interrupted Frostbolt", "your pet's interrupt")
    STATE.pet = petWas
    clear()
    -- The game hides who: an interrupt of yours just before your target's cast stopped
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c5", 116, Secret(ME_GUID))
    assertEq(said(), "", "hidden, with no interrupt of yours: nothing")
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-k5", 1766)
    Advance(0.1)
    fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate5", "Cast-c6", 116, Secret(ME_GUID))
    assertEq(said(), "", "hidden, on a mob that isn't your target: nothing")
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c7", 116, Secret(ME_GUID))
    assertEq(said(), "Interrupted Frostbolt", "hidden, just after your Kick: yours")
    clear()
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-k8", 1766)
    Advance(0.8)
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c8", Secret(116), nil)
    assertEq(said(), "", "too long after your Kick")
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-k9", 1766)
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", Secret("Cast-c9"), Secret(116), nil)
    assertEq(said(), "Interrupted!", "the stopped spell hidden too: just Interrupted!")
    clear()
    BT.db.nInterrupts = false
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c10", 116, ME_GUID)
    assertEq(said(), "", "Interrupts turned off")
    BT.db.nInterrupts = true
    -- Bash (druid, a stun on Forever) stopping your target's cast, the game hiding who (GitHub #78)
    STATE.spellNames[5211] = "Bash"
    BT.kick = nil
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-b1", 5211)
    Advance(0.2)
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c11", 116, Secret(ME_GUID))
    assertEq(said(), "Interrupted Frostbolt", "hidden, just after your Bash: yours")
    clear()
    -- /btf debug records each stopped cast, and what the game said about who (GitHub #78)
    ;(function()
    local debugWas = BT.db.debug
    BT.db.debug, BT.recorded = true, {}
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-k12", 1766)
    Advance(0.12)
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c12", 116, Secret(ME_GUID))
    local rec = table.concat(BT.recorded, "\n")
    assert(rec:find("INTERRUPTED target spell 116 by hidden %[your target, your Kick 0%.1%ds ago%]"), "hidden who, recorded: " .. rec)
    BT.recorded = {}
    fire("UNIT_SPELLCAST_INTERRUPTED", "nameplate5", "Cast-c13", Secret(116), "Player-5555-0FFFFFF2")
    rec = table.concat(BT.recorded, "\n")
    assert(rec:find("INTERRUPTED nameplate5 spell hidden by someone else [not your target, no interrupt of yours]", 1, true), "someone else's, recorded: " .. rec)
    BT.recorded = {}
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c14", 116, ME_GUID)
    assert(table.concat(BT.recorded, "\n"):find(" by you [", 1, true), "yours, recorded")
    BT.recorded = {}
    BT.db.debug = false
    fire("UNIT_SPELLCAST_INTERRUPTED", "target", "Cast-c15", 116, ME_GUID)
    assertEq(#BT.recorded, 0, "nothing recorded with debug off")
    BT.db.debug = debugWas
    -- /btf report lists them (not someone else's)
    local report = table.concat(BT:BuildReport({
        " 200.000  CAST 5211 Bash",
        " 200.150  INTERRUPTED target spell 116 by hidden [your target, your Bash 0.15s ago]",
        " 230.000  INTERRUPTED nameplate5 spell 116 by someone else [not your target, no interrupt of yours]",
    }), "\n")
    assert(report:find("== Enemy casts stopped near you (by who, as the game says): 1 ==", 1, true), "report counts them: " .. report)
    assert(report:find("hidden x1", 1, true), "by who")
    end)()
    STATE.who, STATE.unit = whoWas, unitWas
    clear()
end

---------------------------------------------------------------------------
step("smallest crit: a small crit shows as a normal line")
do
    clear()
    assertEq(BT.DEFAULTS.minCrit, 0, "off to start with: every crit stands out")
    BT.db.minCrit, BT.db.sticky = 100, true
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 40, 1)
    local small = newestOf("incoming")
    assertEq(small.sticky, false, "a crit for 40 doesn't hold in place")
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 150, 1)
    assertEq(newestOf("incoming").sticky, true, "a crit for 150 still does")
    assert(newestOf("incoming").size > small.size, "and is bigger")
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", Secret(40), 1)
    assertEq(newestOf("incoming").sticky, true, "a hidden number keeps the crit's look")
    clear()
    -- No crit sound for a small one
    BT.db.soundCrit = true
    STATE.sounds = {}
    BT.alertAt = nil
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082,
        amount = 40, crit = true })
    assertEq(#STATE.sounds, 0, "a small crit plays no crit sound")
    Advance(1)
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082,
        amount = 150, crit = true })
    assertEq(#STATE.sounds, 1, "a big one does")
    BT.db.soundCrit, BT.db.minCrit = false, 0
    clear()
end

---------------------------------------------------------------------------
step("Holy Shock heals while the lines flow (a CurseForge comment: 9 in 10 went missing)")
do
    clear()
    local whoWas, unitWas, helpfulWas = STATE.who, STATE.unit, STATE.helpful
    STATE.who = { target = "friend" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1" }, ally = { guid = "Player-5555-0FRIEND2" },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000097", target = "me" } }
    STATE.group = false
    STATE.spellNames[1311606], STATE.spellIcons[1311606] = "Holy Shock", 135972
    STATE.spellNames[9999901], STATE.spellIcons[9999901] = "Holy Shock", 135972   -- (the heal the server casts for it: its ID on Forever isn't known)
    STATE.helpful = { [9999901] = true }
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    Advance(1)
    -- Holy Shock's cast, and the heal the server casts for it, in the frame its heal lands
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs1", 1311606)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs2", 9999901)
    hidden(31)
    fire("UNIT_COMBAT", "target", "HEAL", "", 112, 2)
    assertEq(last("outgoing"), "Holy Shock +112", "the cast and its heal share a name: one cast, and the heal is named")
    Advance(1)
    -- The heal a frame after the cast
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs3", 1311606)
    Advance(0.05)
    hidden(32)
    fire("UNIT_COMBAT", "target", "HEAL", "", 114, 2)
    assertEq(last("outgoing"), "Holy Shock +114", "a heal a moment after your cast on that friend is still yours")
    Advance(1)
    fire("UNIT_COMBAT", "target", "HEAL", "", 7, 1)
    assertEq(last("outgoing"), "Holy Shock +114", "but not someone else's heal on them later")
    -- On an enemy it hurts: the two casts are still one, and its hit is named
    STATE.who.target = "mob"
    Advance(1)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs4", 1311606)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs5", 9999901)
    hidden(33)
    fire("UNIT_COMBAT", "target", "WOUND", "", 133, 2)
    assertEq(last("outgoing"), "Holy Shock 133", "Holy Shock's damage, named")
    fire("UNIT_COMBAT", "player", "HEAL", "", 50, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+50", "and someone's heal on you then isn't your Holy Shock")
    -- On yourself (no friend targeted): the game may not call it helpful, it's still your heal
    STATE.who.target = nil
    STATE.helpful = {}
    Advance(1)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs6", 1311606)
    fire("UNIT_COMBAT", "player", "HEAL", "", 116, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+116 Holy Shock", "Holy Shock on yourself, named")
    clear()

    -- Light's Vigil: on a party member, then your Holy Shock on them heals them and their party
    STATE.helpful = { [9999901] = true, [1310911] = true }
    STATE.spellNames[1310911], STATE.spellIcons[1310911] = "Light's Vigil", 236251
    STATE.group, STATE.who = true, { target = "friend", party1 = "friend", party2 = "ally" }
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-lv1", 1310911)
    fire("UNIT_COMBAT", "player", "HEAL", "", 40, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+40", "Light's Vigil heals nothing as it's cast")
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs7", 1311606)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs8", 9999901)
    hidden(34) fire("UNIT_COMBAT", "target", "HEAL", "", 115, 2)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 115, 2)   -- (the same heal under its other name)
    hidden(35) fire("UNIT_COMBAT", "target", "HEAL", "", 330, 2)
    hidden(36) fire("UNIT_COMBAT", "party2", "HEAL", "", 331, 2)
    fire("UNIT_COMBAT", "player", "HEAL", "", 332, 2)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Holy Shock +115 / Light's Vigil +330 / Light's Vigil +331",
        "Holy Shock's heal, then the Vigil's on them and on the rest of the party")
    assertEq(last("incoming"), "+332 Light's Vigil", "and on you")
    Advance(1)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 333, 2)
    assertEq(last("outgoing"), "Light's Vigil +331", "a heal on the party later is someone else's")
    clear()
    -- The Vigil is set off only by your Holy Shock on the one who has it
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-lv2", 1310911)
    Advance(2)
    STATE.who.target = "ally"
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs9", 1311606)
    hidden(37) fire("UNIT_COMBAT", "target", "HEAL", "", 117, 2)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 117, 2)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 334, 2)
    assertEq(table.concat(lines("outgoing"), " / "), "Holy Shock +117",
        "a Holy Shock on someone else leaves the Vigil waiting, and a heal on its friend isn't yours")
    STATE.group = false
    STATE.who, STATE.unit, STATE.helpful = whoWas, unitWas, helpfulWas
    BT.db.healWho = true
    clear()
end

---------------------------------------------------------------------------
step("Life Tap: the health it costs and the mana it gives (issue #26)")
do
    -- The game sends only the cast: no combat log line, no UNIT_COMBAT. The mana is read off the bar.
    local function tap(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-lt", id or 1456) end
    local function mana(n) STATE.mana = n fire("UNIT_POWER_UPDATE", "player", "MANA") end
    STATE.spellNames[1456], STATE.spellNames[11689] = "Life Tap", "Life Tap"
    STATE.mana, STATE.manaMax = 500, 2000
    fire("UNIT_POWER_UPDATE", "player", "MANA")
    local powerWas = BT.db.inPower
    BT.db.inPower = true
    clear()
    Advance(1)
    tap()
    mana(700)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap / +200 Mana Life Tap",
        "the mana it gave, and the same in health")
    clear()
    -- The mana can come in just before the cast's event, in the same frame
    Advance(1)
    mana(900)
    tap(11689)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap / +200 Mana Life Tap", "either way round")
    clear()
    -- Or a moment after
    Advance(1)
    tap()
    Advance(0.2)
    mana(1100)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap / +200 Mana Life Tap", "a frame or two late")
    clear()
    -- Or well after it, the server being slow (1.27.0 waited only 0.5s: issue #26, no mana in game)
    Advance(1)
    tap()
    Advance(1.1)
    mana(1150)
    assertEq(table.concat(lines("incoming"), " / "), "-50 Life Tap / +50 Mana Life Tap", "a second late")
    clear()
    -- Or a few frames before the cast's own event
    Advance(1)
    mana(1300)
    Advance(0.15)
    tap()
    assertEq(table.concat(lines("incoming"), " / "), "-150 Life Tap / +150 Mana Life Tap", "the mana ahead of the cast")
    clear()
    -- With no mana event at all, the bar itself is read
    Advance(1)
    tap()
    STATE.mana = 1350
    Advance(0.3)
    assertEq(table.concat(lines("incoming"), " / "), "-50 Life Tap / +50 Mana Life Tap", "no event: the bar says")
    mana(1350)
    clear()
    -- The game's quicker mana event counts too
    Advance(1)
    tap()
    STATE.mana = 1400
    fire("UNIT_POWER_FREQUENT", "player", "MANA")
    assertEq(table.concat(lines("incoming"), " / "), "-50 Life Tap / +50 Mana Life Tap", "UNIT_POWER_FREQUENT")
    mana(1350)
    clear()
    -- /btf debug writes down what the mana did around it
    BT.db.debug, BT.recorded = true, {}
    Advance(1)
    tap()
    Advance(0.2)
    mana(1400)
    local said = table.concat(BT.recorded, " | ")
    assert(said:find("LIFE TAP mana 1350/2000", 1, true), said)
    assert(said:find("MANA 1350 -> 1400", 1, true), said)
    assert(said:find("LIFE TAP mana event: mana 50", 1, true), said)
    BT.db.debug, BT.recorded = false, {}
    mana(1300)
    clear()
    -- Regen and drinking aren't Life Tap
    Advance(1)
    mana(1150)
    Advance(1)
    tap()
    Advance(2)
    mana(1200)
    assertEq(table.concat(lines("incoming"), " / "), "", "mana long before or after it isn't its")
    clear()
    -- Mana nearly full: the gain is cut short, so the health is the description's number
    STATE.spellDescriptions[1456] = "Converts 200 health into 200 mana."
    mana(1900)
    Advance(1)
    tap()
    mana(2000)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap / +100 Mana Life Tap", "capped at full mana")
    clear()
    -- Already full: no mana, but the health still went
    Advance(1)
    tap()
    Advance(2)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap", "full mana: only the health")
    clear()
    -- ...and with no description to read, nothing is made up
    STATE.spellDescriptions[1456] = nil
    tap()
    Advance(2)
    assertEq(table.concat(lines("incoming"), " / "), "", "no number to show")
    -- Hidden mana (as in game, issue #26: "LIFE TAP mana hidden" on every cast): the description
    -- says both, right away
    mana(1000)
    Advance(1)
    STATE.manaHidden = true
    STATE.spellDescriptions[1456] = "Converts |cffffffff315|r health into |cffffffff315|r mana."
    tap()
    assertEq(table.concat(lines("incoming"), " / "), "-315 Life Tap / +315 Mana Life Tap",
        "while the game hides your mana")
    mana(1200)
    Advance(2)
    assertEq(table.concat(lines("incoming"), " / "), "-315 Life Tap / +315 Mana Life Tap", "and only once")
    clear()
    STATE.spellDescriptions[1456] = nil
    tap()
    Advance(2)
    assertEq(table.concat(lines("incoming"), " / "), "", "hidden and no description: nothing made up")
    STATE.manaHidden = nil
    mana(1200)
    -- Power gains off (as it starts): only the health
    BT.db.inPower = false
    Advance(1)
    tap()
    mana(1400)
    assertEq(table.concat(lines("incoming"), " / "), "-200 Life Tap", "the mana follows Power gains")
    clear()
    -- If the game does send its own line for the mana, that one shows instead
    BT.db.inPower = true
    Advance(1)
    tap()
    fire("UNIT_COMBAT", "player", "ENERGIZE", "", 200, 0)
    mana(1600)
    assertEq(table.concat(lines("incoming"), " / "), "+200 / -200 Life Tap", "not twice")
    BT.db.inPower = powerWas
    STATE.spellNames[1456], STATE.spellNames[11689] = nil, nil
    STATE.mana, STATE.manaMax = 1000, 1000
    fire("UNIT_POWER_UPDATE", "player", "MANA")
    clear()
end

---------------------------------------------------------------------------
step("Penance and Renew on a friend in a group (issue #29)")
do
    clear()
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    STATE.who = { target = "friend", softfriend = "friend", nameplate1 = "mob" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1" },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000129", target = "me" } }
    STATE.group = true
    STATE.spellNames[6077], STATE.spellIcons[6077] = "Renew", 135953
    STATE.spellNames[402174], STATE.spellIcons[402174] = "Penance", 237545
    STATE.spellNames[402289], STATE.spellIcons[402289] = "Penance", 237545
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    BT.areaOn, BT.dots = nil, nil
    Advance(1)
    -- Renew on the friend; its tick lands in the same frame as a party member's hit on a mob
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rn1", 6077)
    hidden(40)
    Advance(3)
    fire("UNIT_COMBAT", "nameplate1", "WOUND", "", 70, 1)
    fire("UNIT_COMBAT", "target", "HEAL", "", 45, 1)
    fire("UNIT_COMBAT", "softfriend", "HEAL", "", 45, 1)
    hidden(41)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Renew +45",
        "the tick takes its line first: the party member's hit isn't yours, your Renew is")
    -- The next tick's line comes a frame late: it still vouches for the tick
    Advance(2.7)
    fire("UNIT_COMBAT", "target", "HEAL", "", 46, 1)
    Advance(0.02)
    hidden(47)
    Advance(0.3)
    assertEq(last("outgoing"), "Renew +46", "a tick whose line comes a frame late")
    -- With no line with it (only an older one, of something else), a heal on the beat isn't yours
    Advance(2.18)
    hidden(48)
    Advance(0.5)
    fire("UNIT_COMBAT", "target", "HEAL", "", 47, 1)
    Advance(0.3)
    assert(not table.concat(lines("outgoing"), " / "):find("+47", 1, true),
        "a heal on the beat with no line of yours isn't your tick")
    clear()
    -- Penance on the friend: two casts of the same name, its heals land a moment later and each second
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn1", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn2", 402289)
    hidden(42)
    Advance(0.34)
    fire("UNIT_COMBAT", "target", "HEAL", "", 50, 1)
    fire("UNIT_COMBAT", "softfriend", "HEAL", "", 50, 1)
    hidden(43)
    Advance(1)
    fire("UNIT_COMBAT", "target", "HEAL", "", 51, 2)
    hidden(44)
    Advance(1)
    fire("UNIT_COMBAT", "target", "HEAL", "", 52, 1)
    hidden(45)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Penance +50 / Penance +51 / Penance +52", "Penance's heals, named")
    clear()
    -- Long after the channel, someone else's heal on the friend isn't yours
    Advance(4)
    fire("UNIT_COMBAT", "target", "HEAL", "", 60, 1)
    Advance(0.3)
    assertEq(#lines("outgoing"), 0, "nor is a heal after Penance has ended")
    -- On an enemy it hurts
    STATE.who = { target = "mob", nameplate1 = "mob" }
    Advance(2)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn3", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn4", 402289)
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "WOUND", "", 80, 2)
    hidden(46)
    Advance(0.3)
    assertEq(last("outgoing"), "Penance 80", "Penance's damage, named")
    clear()
    -- On yourself (nothing targeted): its heals on you are named
    STATE.who = {}
    STATE.group = false
    Advance(4)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn5", 402174)
    Advance(0.35)
    fire("UNIT_COMBAT", "player", "HEAL", "", 55, 1)
    Advance(0.3)
    assertEq(last("incoming"), "+55 Penance", "Penance on yourself, named")
    Advance(4)
    fire("UNIT_COMBAT", "player", "HEAL", "", 56, 1)
    Advance(0.3)
    assertEq(last("incoming"), "+56", "and not a heal on you after it ended")
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    BT.areaOn, BT.dots = nil, nil
    clear()
end

step("heals cast with a mouseover macro (CurseForge: Renew, Penance, Prayer of Mending)")
;(function()   -- (a function: the file is near Lua's limit of locals)
    clear()
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    -- A boss targeted; the healer heals the party with the mouse over their frames
    STATE.who = { target = "mob", nameplate1 = "mob", party1 = "friend", party2 = "buddy" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo" },
        buddy = { guid = "Player-5555-0BUDDY01", name = "Buddy" },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000129", target = "friend", name = "Boss" } }
    STATE.group = true
    STATE.spellNames[6077], STATE.spellIcons[6077] = "Renew", 135953
    STATE.spellNames[402174], STATE.spellIcons[402174] = "Penance", 237545
    STATE.spellNames[402289], STATE.spellIcons[402289] = "Penance", 237545
    STATE.spellNames[33076], STATE.spellIcons[33076] = "Prayer of Mending", 135944
    STATE.spellNames[2061], STATE.spellIcons[2061] = "Flash Heal", 135907
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    local function mouse(id) STATE.who.mouseover = id end
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    Advance(1)
    -- Renew on the friend under the mouse: the mouse has moved on when it finishes (an instant here)
    mouse("friend")
    sent("Friendo", 6077)
    mouse(nil)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rn1", 6077)
    hidden(40)
    assertEq(BT.selfHots and BT.selfHots.Renew, nil, "it isn't taken as a Renew on yourself")
    Advance(3)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 45, 2)
    hidden(41)
    Advance(0.3)
    assertEq(last("outgoing"), "Renew +45", "its tick on the friend is yours, named")
    Advance(2.7)
    fire("UNIT_COMBAT", "player", "HEAL", "", 30, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+30", "and a heal on you on its beat isn't your Renew")
    clear()
    -- Penance on the friend under the mouse, with the boss targeted: heals, not damage
    Advance(2)
    mouse("friend")
    sent("Friendo", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn1", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn2", 402289)
    mouse(nil)
    hidden(42)
    Advance(0.34)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 50, 2)
    hidden(43)
    Advance(1)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 51, 2)
    hidden(44)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Penance +50 / Penance +51", "Penance's heals on the friend, named")
    Advance(0.3)
    fire("UNIT_COMBAT", "player", "HEAL", "", 20, 2)
    Advance(0.3)
    assertEq(last("incoming"), "+20", "and it isn't healing you")
    clear()
    -- A friend targeted, the mouse over another: the cast goes where the game says, to the mouse's
    STATE.who.target = "buddy"
    Advance(2)
    mouse("friend")
    sent("Friendo", 6077)
    mouse(nil)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rn2", 6077)
    hidden(45)
    Advance(3)
    fire("UNIT_COMBAT", "target", "HEAL", "", 60, 2)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 60, 2)
    Advance(0.3)
    assert(not table.concat(lines("outgoing"), " / "):find("Renew", 1, true), "a heal on your target isn't that Renew")
    clear()
    -- The game hides names: a friend under the mouse while a boss is targeted is who it went to
    STATE.who.target = "mob"
    BT.dots = nil
    Advance(2)
    mouse("buddy")
    sent(Secret("Buddy"), 6077)
    mouse(nil)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rn3", 6077)
    hidden(46)
    Advance(3)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 47, 2)
    hidden(47)
    Advance(0.3)
    assertEq(last("outgoing"), "Renew +47", "with the name hidden, the friend under the mouse")
    clear()
    -- A spell sent to no one (an empty name) and no friend targeted: on you, as before
    BT.dots, BT.selfHots = nil, nil
    Advance(2)
    mouse("friend")
    sent("", 6077)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rn4", 6077)
    mouse(nil)
    assert(BT.selfHots and BT.selfHots.Renew, "an empty name changes nothing: Renew on yourself")
    BT.selfHots = nil
    clear()
    -- Flash Heal under the mouse with no target: its heal a frame later on the friend is yours
    STATE.who.target = nil
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[2061] = true
    Advance(2)
    mouse("friend")
    sent("Friendo", 2061)
    mouse(nil)
    Advance(1.5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fh1", 2061)
    hidden(48)
    Advance(0.05)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 300, 2)
    Advance(0.3)
    assertEq(last("outgoing"), "Flash Heal +300", "a heal landing a frame after its cast on the mouse's friend")
    clear()
    -- Prayer of Mending on the friend: it heals them when they're hurt, then jumps
    STATE.who.target = "mob"
    Advance(2)
    mouse("friend")
    sent("Friendo", 33076)
    mouse(nil)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pm1", 33076)
    hidden(49)
    Advance(0.3)
    assertEq(#lines("outgoing"), 0, "casting it heals nothing")
    Advance(3)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 70, 2)
    hidden(50)
    Advance(0.3)
    assertEq(#lines("outgoing"), 0, "its first heal is on the friend it was put on, not anyone")
    Advance(4)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 80, 2)
    hidden(51)
    Advance(0.3)
    assertEq(last("outgoing"), "Prayer of Mending +80", "its heal on the friend, named")
    Advance(5)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 81, 2)
    hidden(52)
    Advance(0.3)
    assert(not table.concat(lines("outgoing"), " / "):find("+81", 1, true), "it has jumped: not the same friend again")
    Advance(5)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 82, 2)
    Advance(0.6)
    assert(not table.concat(lines("outgoing"), " / "):find("+82", 1, true), "a heal with no line of yours isn't it")
    Advance(1)
    fire("UNIT_COMBAT", "party2", "HEAL", "", 83, 2)
    hidden(53)
    Advance(0.3)
    assertEq(last("outgoing"), "Prayer of Mending +83", "its jump to another group member, named")
    Advance(1)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 84, 8)
    hidden(54)
    Advance(0.3)
    assert(not table.concat(lines("outgoing"), " / "):find("+84", 1, true), "a Nature heal isn't it")
    Advance(31)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 85, 2)
    hidden(55)
    Advance(0.3)
    assert(not table.concat(lines("outgoing"), " / "):find("+85", 1, true), "nor a heal after it has faded")
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    clear()
end)()

step("mouseover heals when the game hides names (GitHub #29: Penance on a party member)")
;(function()   -- (a function: the file is near Lua's limit of locals)
    clear()
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    -- In a dungeon the game hides every unit's name: SENT names the friend, but nothing can be
    -- matched to it (the player's log: "SENT 402174 to ?", every Penance heal on party1 dropped)
    STATE.who = { nameplate1 = "mob", party1 = "friend", party2 = "buddy" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo", secretName = true },
        buddy = { guid = "Player-5555-0BUDDY01", name = "Buddy", secretName = true },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000129", target = "friend", name = "Boss", secretName = true } }
    STATE.group = true
    STATE.spellNames[402174], STATE.spellIcons[402174] = "Penance", 237545
    STATE.spellNames[402289], STATE.spellIcons[402289] = "Penance", 237545
    STATE.spellNames[9474], STATE.spellIcons[9474] = "Flash Heal", 135907
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[9474] = true
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    local function mouse(id) STATE.who.mouseover = id end
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    local function heal(unit, n, crit) fire("UNIT_COMBAT", unit, "HEAL", crit and "CRITICAL" or "", n, 1) end
    Advance(1)
    -- 1. Penance with the mouseover macro on party1, nothing targeted (the log, 958.30 on)
    mouse("friend")
    sent("Friendo", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn1", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn2", 402289)
    assertEq(BT.sent and BT.sent.unit, "party1", "with the names hidden, the friend under the mouse is who it went to")
    mouse(nil)
    Advance(0.55)
    heal("party1", 50, true)
    hidden(6)
    Advance(0.3)
    assertEq(last("outgoing"), "Penance +50", "its first heal (a crit), named")
    Advance(0.17)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn3", 402289)
    Advance(0.5)
    heal("party1", 51)
    hidden(7)
    Advance(0.53)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn4", 402289)
    Advance(0.45)
    heal("party1", 52)
    hidden(7)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Penance +51 / Penance +52",
        "and its next heals, named")
    assertEq(#lines("incoming"), 0, "and none of it is shown as healing you")
    clear()
    -- 2. Flash Heal on yourself, no target and no mouseover: the heal comes before the cast, in one frame
    Advance(2)
    sent("Me", 9474)
    Advance(1.33)
    heal("player", 300)
    hidden(8)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fh1", 9474)
    Advance(0.3)
    assertEq(last("incoming"), "+300 Flash Heal", "Flash Heal on yourself, named")
    clear()
    -- 3. Flash Heal on party1, targeted
    STATE.who.target, STATE.who.softfriend = "friend", "friend"
    Advance(5)
    sent("Friendo", 9474)
    Advance(1.36)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fh2", 9474)
    heal("party1", 400)
    heal("target", 400)
    heal("softfriend", 400)
    hidden(9)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Flash Heal +400", "Flash Heal on your target, named once")
    clear()
    -- A friend targeted and another under the mouse, names hidden: it can't be told, so your target
    BT.dots = nil
    Advance(5)
    mouse("buddy")
    local debugWas = BT.db.debug
    BT.db.debug, BT.recorded = true, {}
    sent("Buddy", 402174)
    BT.db.debug = debugWas
    assertEq(BT.sent, nil, "with a friend targeted, the mouse doesn't decide it")
    assert(BT.recorded[1]:find("SENT 402174 to ? (names hidden, mouse on a friend, target a friend)", 1, true),
        "the debug log says why: " .. tostring(BT.recorded[1]))
    mouse(nil)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn5", 402174)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn6", 402289)
    -- 4. (Penance on the targeted friend, as in the log at 975.86)
    Advance(0.44)
    heal("party1", 60)
    heal("target", 60)
    heal("softfriend", 60)
    hidden(7)
    Advance(0.3)
    assertEq(last("outgoing"), "Penance +60", "Penance on your target, named")
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    clear()
end)()

step("mouseover heals when SENT's name matches no one (GitHub #29, open world, Penance 1240720)")
;(function()   -- (a function: the file is near Lua's limit of locals)
    clear()
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    STATE.who = { party1 = "friend", party2 = "buddy" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo" },
        buddy = { guid = "Player-5555-0BUDDY01", name = "Buddy" } }
    STATE.group = true
    STATE.spellNames[1240720], STATE.spellIcons[1240720] = "Penance", 237545
    STATE.spellNames[1240723], STATE.spellIcons[1240723] = "Penance", 237545
    STATE.spellNames[9474], STATE.spellIcons[9474] = "Flash Heal", 135907
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[9474] = true
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    local function mouse(id) STATE.who.mouseover = id end
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    local function heal(unit, n) fire("UNIT_COMBAT", unit, "HEAL", "", n, 1) end
    Advance(1)
    -- The log (528.80): "SENT 1240720 to ? (no name match, mouse on a friend, target not a friend)"
    mouse("friend")
    sent("Somethingelse", 1240720)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn1", 1240720)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn2", 1240723)
    assertEq(BT.sent and BT.sent.unit, "party1", "a name that matches no one: the friend under the mouse")
    mouse(nil)
    Advance(0.24)
    heal("party1", 50)
    hidden(9)
    Advance(0.75)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn3", 1240723)
    Advance(0.26)
    heal("party1", 51)
    hidden(7)
    Advance(0.73)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pn4", 1240723)
    Advance(0.3)
    heal("party1", 52)
    hidden(7)
    Advance(0.3)
    assertEq(table.concat(lines("outgoing"), " / "), "Penance +50 / Penance +51 / Penance +52",
        "Penance's heals on the friend under the mouse, named")
    assertEq(#lines("incoming"), 0, "and none on you")
    clear()
    -- Flash Heal on yourself (535.92): the heal before the cast, in one frame
    Advance(2)
    sent("Somethingelse", 9474)
    Advance(1.32)
    heal("player", 300)
    hidden(14)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-fh1", 9474)
    Advance(0.3)
    assertEq(last("incoming"), "+300 Flash Heal", "Flash Heal on yourself, named")
    clear()
    -- Names the game might send another way: with the realm, in another case, or as a GUID
    for _, name in ipairs({ "Buddy-Realm", "buddy", "Player-5555-0BUDDY01" }) do
        mouse("friend")
        sent(name, 9474)
        mouse(nil)
        assertEq(BT.sent and BT.sent.unit, "party2", "SENT's " .. name .. " is the buddy, not the mouse's friend")
        Advance(7)
    end
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent = nil, nil, nil, nil, nil
    clear()
end)()

step("heals on a player outside your group (GitHub #29: mouseover Penance on a stranger)")
;(function()   -- (a function: the file is near Lua's limit of locals)
    clear()
    local whoWas, unitWas, groupWas, classWas = STATE.who, STATE.unit, STATE.group, STATE.class
    STATE.who = {}
    STATE.unit = { stranger = { guid = "Player-5555-0STRANG1", name = "Strangey" } }
    STATE.group, STATE.class = false, "PRIEST"
    STATE.spellNames[1240720], STATE.spellIcons[1240720] = "Penance", 237545
    STATE.spellNames[1240723], STATE.spellIcons[1240723] = "Penance", 237545
    STATE.spellNames[1243], STATE.spellIcons[1243] = "Power Word: Fortitude", 135987
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[1243] = true
    BT.db.healNames, BT.db.healIcons, BT.db.healWho, BT.db.healArea = true, false, false, false
    BT.hiddenSeen, BT.hiddenAt, BT.credits = true, GetTime(), {}
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent, BT.strangerHeal = nil, nil, nil, nil, nil, nil
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. id, id) end
    local function penance(plate)
        -- The player's log (708.65 on): SENT and both casts in one frame, then each tick's cast, and
        -- 0.12 to 0.24s later its hidden line (with a nameplate, UNIT_COMBAT in the line's frame)
        STATE.who.mouseover = "stranger"
        sent("Strangey", 1240720)
        cast(1240720)
        cast(1240723)
        assertEq(BT.sent and BT.sent.unit, "mouseover", "a stranger has no lasting name: the mouse's")
        STATE.who.mouseover = nil
        for i, wait in ipairs({ 0.24, 0.12, 0.14 }) do
            if i > 1 then cast(1240723) end
            Advance(wait)
            if plate then fire("UNIT_COMBAT", "nameplate1", "HEAL", "", 49 + i, 1) end
            hidden(147 + i)
            Advance(1 - wait)
        end
    end
    Advance(1)
    -- 1. No nameplate: the game sends nothing but the locked lines. They show, as they are.
    penance(false)
    assertEq(table.concat(lines("outgoing"), " / "), "|Ky148|k / |Ky149|k / |Ky150|k",
        "each tick's combat log line, shown as the game wrote it")
    assertEq(#lines("incoming"), 0, "and nothing on you")
    clear()
    -- With icons on, Penance's icon before it
    BT.db.healIcons = true
    penance(false)
    assert(last("outgoing"):find("^|T.-|t ?|Ky150|k$"), "the spell's icon, then the line: " .. tostring(last("outgoing")))
    BT.db.healIcons = false
    clear()
    -- 2. With their nameplate up: the game's heals come, named as before, and no line is shown
    STATE.who.nameplate1 = "stranger"
    penance(true)
    assertEq(table.concat(lines("outgoing"), " / "), "Penance +50 / Penance +51 / Penance +52",
        "the nameplate's heals, named, and no line twice")
    STATE.who.nameplate1 = nil
    clear()
    -- 3. Not a heal (a buff on them): its line isn't shown
    STATE.who.mouseover = "stranger"
    sent("Strangey", 1243)
    cast(1243)
    STATE.who.mouseover = nil
    Advance(0.15)
    hidden(160)
    Advance(0.5)
    assertEq(#lines("outgoing"), 0, "a buff's line isn't a heal")
    -- 4. A line long after the cast isn't the heal's
    STATE.who.mouseover = "stranger"
    sent("Strangey", 1240720)
    cast(1240720)
    cast(1240723)
    STATE.who.mouseover = nil
    Advance(0.8)
    hidden(161)
    Advance(0.5)
    assertEq(#lines("outgoing"), 0, "a line 0.8s after the cast isn't its heal")
    clear()
    -- 5. Heals you do turned off: nothing
    BT.db.outHeals = false
    penance(false)
    assertEq(#lines("outgoing"), 0, "heals you do off: no lines")
    BT.db.outHeals = true
    clear()
    STATE.who, STATE.unit, STATE.group, STATE.class = whoWas, unitWas, groupWas, classWas
    BT.areaOn, BT.dots, BT.selfHots, BT.mending, BT.sent, BT.strangerHeal = nil, nil, nil, nil, nil, nil
end)()

step("healers get the names over friendly players (GitHub #29)")
;(function()
    local cv = STATE.cvars
    local classWas = STATE.class
    local P, N = "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits"
    local function fresh(on, names)
        cv[P], cv[N] = on, names
        BT.db.friendPlatesSet, BT.db.savedPlateCVars, BT.db.friendPlates = nil, nil, true
        BT.db.friendPlatesOffered = nil
    end
    STATE.class = "PRIEST"
    fresh("0", "0")
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "11", "a priest gets friendly player nameplates, names only")
    assertEq(BT.db.friendPlatesSet, true, "once")
    -- The player turns them off again (Shift-V): they stay off
    cv[P] = "0"
    BT:ApplySettings()
    assertEq(cv[P], "0", "turned off by the player: left off")
    -- Turning the option off puts back what BattleText changed
    fresh("0", "0")
    BT:ApplySettings()
    BT.db.friendPlates = false
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "00", "the option off: the nameplate settings as they were")
    assertEq(BT.db.friendPlatesSet, nil, "the option off: nothing left to put back")
    -- Turning the option back on in the options asks for them again
    BT:SetFriendPlates(true)
    assertEq(cv[P] .. cv[N], "11", "the switch turned on again: offered again")
    -- 1.57.1: hidden by the player, then BattleText off and on again: they stay hidden
    fresh("0", "0")
    BT:ApplySettings()
    cv[P] = "0"   -- (Shift-V)
    BT.db.enabled = false
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "00", "BattleText off after the player hid them: still hidden, names-only put back")
    BT.db.enabled = true
    BT:ApplySettings()
    assertEq(cv[P], "0", "and on again: not turned back on")
    BT.db.outHeals = false
    BT:ApplySettings()
    BT.db.outHeals = true
    BT:ApplySettings()
    assertEq(cv[P], "0", "\"Heals you do\" off and on: not turned back on either")
    -- The player shows health bars on them later: the option off leaves that alone too
    fresh("0", "1")
    BT:ApplySettings()
    cv[N] = "0"
    BT.db.friendPlates = false
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "00", "the option off: the player's health bars stay (only what BattleText left is put back)")
    -- A save from before 1.57.1 (set, never marked offered) counts as offered
    fresh("0", "0")
    cv[P], cv[N] = "1", "1"
    BT.db.friendPlatesSet, BT.db.savedPlateCVars = true, { [P] = "0", [N] = "0" }
    BT:ApplySettings()
    assertEq(BT.db.friendPlatesOffered, true, "an older save: marked offered")
    -- Already on, with health bars: the player's look is left alone, and so is it when the option goes off
    fresh("1", "0")
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "10", "already showing: unchanged")
    BT.db.friendPlates = false
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "10", "and still unchanged with the option off")
    -- BattleText turned off: put back too
    fresh("0", "0")
    BT:ApplySettings()
    BT.db.enabled = false
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "00", "BattleText off: put back")
    BT.db.enabled = true
    -- Not a healer: nothing changes
    STATE.class = "WARRIOR"
    fresh("0", "0")
    BT:ApplySettings()
    assertEq(cv[P] .. cv[N], "00", "a warrior's nameplates are left alone")
    -- In a fight it waits for the fight to end (nameplate settings can't change then)
    STATE.class = "DRUID"
    fresh("0", "0")
    COMBAT = true
    BT:ApplySettings()
    assertEq(cv[P], "0", "not in a fight")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    assertEq(cv[P] .. cv[N], "11", "after it")
    -- Reset all puts them back first (then turns them on again, as a new start would)
    BT.db.friendPlates = false
    BT:ApplySettings()
    cv[P], cv[N] = nil, nil
    BT.db.friendPlatesSet, BT.db.savedPlateCVars, BT.db.friendPlates = nil, nil, true
    BT:ApplySettings()
    assertEq(BT.db.friendPlatesSet, nil, "a game without the setting: nothing done")
    STATE.class = classWas
end)()

step("a font of their own for crits")
-- CurseForge (beefsupreme3954, a healer): "it would be great to select a separate font for crits"
;(function()
    local function newestIn(area) local act = BT.areas[area].active return act[#act] end
    local was = { BT.db.font, BT.db.critFont }
    BT.db.font = "Default"
    assertEq(BT.db.critFont, "", "crits use the same font as other lines at first")
    local d = BT.config.critFontDropdown
    assert(d, "the Text tab has a Crit font list")
    assertEq(d.keys[1], "", "its first choice is the same font as other lines")
    assertEq(d:GetText(), "Same as other lines", "and it says so")
    local inList = {}
    for _, k in ipairs(d.keys) do inList[k] = true end
    for _, f in ipairs(BT.FONTS) do assert(inList[f.name], "every font is a crit font choice: " .. f.name) end
    assertEq(#d.keys, #BT.FONTS + 1, "and nothing else")
    clear()
    BT:SetCritFont("Bangers")
    assertEq(BT.db.critFont, "Bangers", "picked")
    local crit = newestIn("notify")
    assertEq(crit.text:GetText(), "Crit", "picking one shows a crit")
    assert(crit.fontPath:find("Bangers%-Regular%.ttf$"), "in that font")
    BT:RefreshConfig()
    assertEq(d:GetText(), "Bangers", "and the list shows it")
    clear()
    BT:Emit("outgoing", "120", BT.TEXT_COLORS.spell, { crit = true })
    assert(newestIn("outgoing").fontPath:find("Bangers%-Regular%.ttf$"), "crits use the crit font")
    BT:Emit("outgoing", "40", BT.TEXT_COLORS.spell)
    assertEq(newestIn("outgoing").fontPath, BT:FontPath(), "other lines keep the font")
    assert(not BT:FontPath():find("Bangers", 1, true), "(which isn't the crit font)")
    BT.db.font = "Lato"
    assert(BT:FontPath():find("Lato%-Bold%.ttf$"), "changing the font changes other lines")
    assert(BT:FontPath(true):find("Bangers%-Regular%.ttf$"), "but not crits")
    BT.db.critFont = ""
    assertEq(BT:FontPath(true), BT:FontPath(), "back to the same as other lines")
    -- It goes through settings sharing like any other choice
    assertEq(BT:Choices("critFont")["Bangers"], true, "a font name is a crit font choice")
    assertEq(BT:Choices("critFont")[""], true, "and so is the same as other lines")
    assertEq(BT:Choices("critFont")["Comic Sans"], nil, "a font BattleText doesn't have isn't")
    BT.db.font, BT.db.critFont = was[1], was[2]
    clear()
end)()

step("translations: the addon's own text in the player's language")
;(function()   -- (a function: the file is near Lua's limit of locals)
    -- The language files list every line the addon writes, and are up to date
    -- (lua5.1 tests/tools/make_locales.lua writes them)
    MAKE_LOCALES_LIBRARY = true
    local M = dofile(ADDON_DIR .. "/tests/tools/make_locales.lua")
    MAKE_LOCALES_LIBRARY = nil
    local keys = M.Keys()
    assert(#keys > 300, "the options, chat and on-screen text are all translatable (" .. #keys .. " lines)")
    local codes = M.Locales()
    assertEq(table.concat(codes, " "), "deDE esES esMX frFR itIT koKR ptBR ruRU zhCN zhTW",
        "a file for each language the game comes in (but English)")
    for _, code in ipairs(codes) do
        local found, order, src = M.Read(code)
        assertEq(src, M.Make(code), "Locales/" .. code .. ".lua is up to date: run lua5.1 tests/tools/make_locales.lua")
        assertEq(#order, #keys, code .. " has every line")
        -- A translation keeps the %s and %d of its English (or the line breaks in game)
        for english, text in pairs(found) do
            if text ~= "" then
                assertEq(M.Codes(text), M.Codes(english), code .. ": the %s and %d codes in " .. english)
                -- (and its line breaks: GitHub #154's file had "\\n", which shows a \n on screen)
                assertEq(select(2, text:gsub("\n", "")), select(2, english:gsub("\n", "")), code .. ": the line breaks in " .. english)
                assertEq(text:find("\\n", 1, true), nil, code .. ": no written-out \\n in " .. english)
            end
        end
    end
    assertEq(M.Codes("%s damage (%s DPS), 50%% %d"), "%s %s %d", "codes are read in order, %% isn't one")

    -- A language file does nothing in another language
    local function runLocale(code, locale)
        local wrote = 0
        local chunk = assert(loadstring(read_file(ADDON_DIR .. "/Locales/" .. code .. ".lua")))
        setfenv(chunk, setmetatable({ GetLocale = function() return locale end }, { __index = _G }))
        chunk(ADDON, { L = setmetatable({}, { __newindex = function() wrote = wrote + 1 end }) })
        return wrote
    end
    assertEq(runLocale("koKR", "enUS"), 0, "the Korean file is skipped in an English game")
    assertEq(runLocale("koKR", "koKR"), #keys, "and read in a Korean one")

    -- L: the English when there's no translation, or it's still ""
    local L = ns.L
    assertEq(L["Some text nobody translated"], "Some text nobody translated", "untranslated: the English")
    L["Crit"] = ""
    assertEq(L["Crit"], "Crit", "an empty translation shows the English")
    assertEq(rawget(L, "Crit"), nil, "and isn't kept")

    -- A translation shows on screen, in chat and with its numbers filled in
    L["Crit"] = "치명타"
    L["%s damage (%s DPS)"] = "피해 %s (초당 %s)"
    L["%s in %ss"] = "%s, %s초"
    clear()
    BT:SetOutline("critOutline", BT.db.critOutline)
    assertEq(last("notify"), "치명타", "the sample crit line, translated")
    assertEq(BT:FightLine({ damage = 4820, heal = 0, secs = 38 }), "피해 4,820 (초당 127), 38초", "the fight summary, translated")
    rawset(L, "Crit", nil)
    rawset(L, "%s damage (%s DPS)", nil)
    rawset(L, "%s in %ss", nil)
    assertEq(BT:FightLine({ damage = 4820, heal = 0, secs = 38 }), "4,820 damage (127 DPS) in 38s", "and English again")
    clear()
end)()

step("German fits the options window (buttons grow, controls make room for long labels)")
;(function()
    -- The German file, read into L for a second options window
    local found = {}
    local chunk = assert(loadstring(read_file(ADDON_DIR .. "/Locales/deDE.lua")))
    setfenv(chunk, setmetatable({ GetLocale = function() return "deDE" end }, { __index = _G }))
    chunk(ADDON, { L = setmetatable({}, { __newindex = function(_, k, v) found[k] = v end }) })
    local L = ns.L
    for k, v in pairs(found) do L[k] = v end
    local english = BT.config
    BT.config = nil
    BT:BuildConfig()
    local win = BT.config
    -- Buttons are as wide as their text, never narrower than in English
    for _, name in ipairs({ "sampleButton", "resetButton", "resetAllButton", "exportButton", "importButton" }) do
        local b = win[name]
        assert(b.__size[1] >= b:GetTextWidth() + 16, name .. " fits " .. tostring(b.__text))
    end
    assertEq(win.resetButton.__text, "Positionen zurücksetzen", "(in German)")
    -- The footer: the buttons stay inside it, and the hint makes way when there's no room for it
    local left = (ns.Theme.WINDOW.W - 2) - 14 - win.closeButton:GetWidth() - 16 - win.resetAllButton:GetWidth() - 8
        - win.resetButton:GetWidth() - 8 - win.sampleButton:GetWidth()
    assert(left >= 14, "the footer buttons fit (" .. left .. ")")
    local hintW = win.footerHint:GetStringWidth()
    assertEq(win.footerHint:IsShown(), 14 + hintW + 12 <= left, "the hint shows only with room for it")
    assert(win.resetButton.__size[1] > 120, "so it grew")
    assertEq(english.exportButton.__size[1], 90, "a short word keeps the usual width (English)")
    -- A sound list starts after its switch's label, keeping its right edge
    local function after(d, swX, label)
        local labelRight = swX + 38 + STUB_LETTERS(label) * 7
        assert(d.__pos[1] >= labelRight + 8, label .. ": the list starts after it (" .. tostring(d.__pos[1]) .. ")")
        assertEq(d.__pos[1] + d.__size[1], swX + 244, label .. ": and ends where it always does")
    end
    after(win.lowHealthDropdown, 12, "Wenig Gesundheit")
    after(win.killSoundDropdown, 270, "Todesstoß-Sound")
    assertEq(win.lowManaDropdown.__pos[1], 270 + 118, "a short label keeps the list in its place")
    BT.config = nil
    -- With long notes that run off the page, the share note goes on the buttons' tooltips
    local heightWas = STUB_METHODS.GetStringHeight
    STUB_METHODS.GetStringHeight = function() return 90 end
    BT:BuildConfig()
    STUB_METHODS.GetStringHeight = heightWas
    local share = BT.config.shareCard
    assertEq(BT.config.knowCard.__size[2], 134, "Good to know grows with its text")
    assertEq(BT.config.shareNote:IsShown(), false, "the share note is left out")
    assert(-share.__pos[2] + share.__size[2] <= ns.Theme.WINDOW.BODY_H, "so the page still fits")
    -- Back to English
    for k in pairs(found) do rawset(L, k, nil) end
    BT.config = english
    clear()
end)()

step("Spanish fits the options window (GitHub #42, Javat00), and card titles are upper case in any language")
;(function()
    local Upper = ns.Theme.Upper
    assertEq(Upper("Opciones básicas"), "OPCIONES BÁSICAS", "Spanish: accented letters too (string.upper leaves them)")
    assertEq(Upper("Añadir un hechizo"), "AÑADIR UN HECHIZO", "and ñ")
    assertEq(Upper("Größe"), "GRÖßE", "German")
    assertEq(Upper("Здоровье ёж"), "ЗДОРОВЬЕ ЁЖ", "Russian")
    assertEq(Upper("a ÷ b"), "A ÷ B", "a sign stays as it is")
    -- The Spanish file, read into L for a second options window (Latin American Spanish is the same file)
    assertEq(read_file(ADDON_DIR .. "/Locales/esMX.lua"):match("\n\n%-%- Core.*"),
        read_file(ADDON_DIR .. "/Locales/esES.lua"):match("\n\n%-%- Core.*"), "esMX has the same lines as esES")
    local found = {}
    local chunk = assert(loadstring(read_file(ADDON_DIR .. "/Locales/esES.lua")))
    setfenv(chunk, setmetatable({ GetLocale = function() return "esES" end }, { __index = _G }))
    chunk(ADDON, { L = setmetatable({}, { __newindex = function(_, k, v) found[k] = v end }) })
    local L = ns.L
    for k, v in pairs(found) do L[k] = v end
    local english = BT.config
    BT.config = nil
    BT:BuildConfig()
    local win = BT.config
    assertEq(english.critOutlineDropdown.__pos[1], 110, "English: the Crits tab's lists at their usual place")
    local labelRight = 12 + STUB_LETTERS("Contorno de críticos") * 7
    assert(win.critOutlineDropdown.__pos[1] >= labelRight + 8, "Spanish: they start after \"Contorno de críticos\"")
    assertEq(win.critFontDropdown.__pos[1], win.critOutlineDropdown.__pos[1], "both crit lists line up")
    assertEq(win.fontDropdown.__pos[1], 110, "the Text tab's lists keep their place (short Spanish labels)")
    assert(win.critOutlineDropdown.__pos[1] + 220 <= ns.Theme.WINDOW.PAGE_W - 12, "and stay inside the card")
    -- A sound list with a long label: the label goes on two lines instead of being cut short
    local kill = win.killSoundDropdown
    assertEq(kill.__size[1], 80, "the kill sound list keeps its least width")
    local killLabel = found["Kill sound"]
    assertEq(killLabel, "Sonido de golpe de gracia", "(in Spanish)")
    local wrapped = false
    for _, f in ipairs(ALL_FRAMES) do
        if f.__text == killLabel and f.__wrap == true then wrapped = true end
    end
    assert(wrapped, "the label wraps")
    for k in pairs(found) do rawset(L, k, nil) end
    BT.config = english
    clear()
end)()

step("Russian fits the options window: long labels wrap and push what's under them down (GitHub #203)")
;(function()
    local found = {}
    local chunk = assert(loadstring(read_file(ADDON_DIR .. "/Locales/ruRU.lua")))
    setfenv(chunk, setmetatable({ GetLocale = function() return "ruRU" end }, { __index = _G }))
    chunk(ADDON, { L = setmetatable({}, { __newindex = function(_, k, v) found[k] = v end }) })
    local L = ns.L
    local english = BT.config
    local function y(o) return select(5, o:GetPoint(1)) end
    local function inside(f, win)
        while f do if f == win then return true end f = f.__parent end
        return false
    end
    local function find(win, test)
        for _, f in ipairs(ALL_FRAMES) do if inside(f, win) and test(f) then return f end end
    end
    -- English: nothing wraps, nothing moves, the window keeps its size
    assertEq(english.grownBy, 0, "English: every page fits as it is")
    local enTicks = find(english, function(f) return f.key == "tickMerge" and f.valueText end)
    local enHide = find(english, function(f) return f.key == "minDamage" and f.valueText end)
    assertEq(y(enHide), -168 - 18, "English: a slider's bar where it always is")
    assertEq(enHide.title.__wrap, nil, "and its label on one line")
    assertEq(find(english, function(f) return f.key == "outNotes" and f.label end).label.__wrap, nil,
        "English: a switch label on one line")

    for k, v in pairs(found) do L[k] = v end
    BT.config = nil
    BT:BuildConfig()
    local win = BT.config
    -- Motion tab: "Ticks and area hits add up for" wraps before its number, its bar moves down
    -- under it, the switch beside it stays in its row, and the note under both moves down
    local ticks = find(win, function(f) return f.key == "tickMerge" and f.valueText end)
    local title = ticks.title
    assertEq(title.__wrap, true, "the long slider label wraps")
    assert(title.__size[1] <= 244 - ticks.numberRoom - 8, "before its number at its longest (" .. title.__size[1] .. ")")
    assertEq(ticks.numberRoom, STUB_LETTERS(found[" sec"] and ("3.0" .. found[" sec"]) or "3.0 sec") * 7, "(\"3.0 сек.\")")
    local extra = title:GetStringHeight() - 14
    assert(extra >= 14, "on two lines or more")
    assertEq(y(ticks), -116 - 18 - extra, "its bar moves down under it")
    local split = find(win, function(f) return f.key == "splitExtra" and f.label end)
    assertEq(y(split), -116, "the switch beside it keeps its row")
    assertEq(split.label.__wrap, true, "and its own long label wraps")
    assert(270 + 38 + split.label.__size[1] <= ns.Theme.WINDOW.PAGE_W - 12, "inside the card")
    local card = ticks.__parent
    local enCard = enTicks.__parent
    local enExtra = enTicks.title.__wrap and enTicks.title:GetStringHeight() - 14 or 0
    assertEq(card.__size[2] - extra, enCard.__size[2] - enExtra, "the card grows by as much")
    -- Outgoing: "Show hit notes" wraps before the second column; the rows under it move down,
    -- and the Appearance card under the first moves down by as much as the first grew
    local notes = find(win, function(f) return f.key == "outNotes" and f.label end)
    assertEq(notes.label.__wrap, true, "a switch label wraps")
    assert(12 + 38 + notes.label.__size[1] <= 270 - 8, "before the second column")
    local enNotes = find(english, function(f) return f.key == "outNotes" and f.label end)
    local enMin = find(english, function(f) return f.key == "minDamage" and f.valueText end)
    local minHit = find(win, function(f) return f.key == "minDamage" and f.valueText end)
    assert(y(minHit) <= y(enMin) - (notes.label:GetStringHeight() - 14), "the next row moves down under it")
    local look = find(win, function(f) return f.key == "outSize" and f.valueText end).__parent
    local enLook = find(english, function(f) return f.key == "outSize" and f.valueText end).__parent
    local outCard = notes.__parent
    assertEq(y(look) - y(enLook), -(outCard.__size[2] - enNotes.__parent.__size[2]), "the card under it moves down as much")
    assertEq(y(outCard), 0, "the first card stays where it is")
    -- "Line order": the box moves along after the long label instead of wrapping it
    local order = find(win, function(f) return f.__text == found["Line order"] and f.flows end)
    assertEq(order.__wrap, nil, "the Line order label stays on one line")
    -- The window grows just enough for the tallest page, and every card fits it
    assert(win.grownBy > 0 and win.grownBy <= 60, "the window grows a little (" .. win.grownBy .. ")")
    assertEq(win.__size[2], english.__size[2] + win.grownBy, "by that much")
    for _, page in pairs(win.pages) do
        for _, f in ipairs({ page.body:GetChildren() }) do
            if f.reflow then
                assert(-y(f) + f.__size[2] <= ns.Theme.WINDOW.BODY_H + win.grownBy, "a card fits the taller window")
            end
        end
    end
    -- No label runs past the next thing on its row or out of its card
    for _, f in ipairs(ALL_FRAMES) do
        if inside(f, win) and f.label and f.__parent and f.__parent.reflow and f.label.__wrap then
            local x = select(4, f:GetPoint(1))
            assert(x + 38 + f.label.__size[1] <= f.__parent.__size[1] - 12, "a wrapped label stays in its card")
        end
    end
    -- The window style box in the header is wide enough for the longest Russian name
    -- ("Классическая рамка"), and stays 130 in English
    local function lookBox(w) return find(w, function(f) return f.menuTitle and f.keys and f.__size and f.__size[1] >= 130 and f.__parent == w.header end) end
    assertEq(lookBox(english).__size[1], 130, "English: the window style box keeps its width")
    local longest = 0
    for _, k in ipairs(ns.Theme.STYLE_KEYS) do
        local name = ({ current = "Current", hairline = "Hairline gold", slate = "Slate", ivory = "Ivory page",
            smoke = "Smoke glass", pixel = "Pixel tight", classic = "Classic frame" })[k]
        longest = math.max(longest, STUB_LETTERS(found[name] or name) * 7)
    end
    assert(lookBox(win).__size[1] - 28 >= longest, "Russian: every style name fits its box (" .. lookBox(win).__size[1] .. ")")
    for k in pairs(found) do rawset(L, k, nil) end
    BT.config = english
    clear()
end)()

step("Minimum quality list beside Loot (Notifications tab, GitHub #53)")
;(function()
    if not BT.config then BT:BuildConfig() end
    local d = BT.config.lootQualityDropdown
    assert(d, "the list is there")
    assertEq(d.__pos[1], 270 + 118, "after the Loot label, like the kill sound list")
    assert(d.__pos[1] + d.__size[1] <= ns.Theme.WINDOW.PAGE_W - 12, "inside the card")
    assertEq(d:GetText(), "All items", "all loot by default")
    d.Choose(2)
    assertEq(BT.db.lootQuality, 2, "picking Uncommon saves it")
    assertEq(d:GetText(), "|cff1eff00Uncommon+|r", "\"Uncommon+\" in green")
    BT.db.nLoot = false
    BT:RefreshConfig()
    assert(d.disabled, "greyed out while Loot is off")
    BT.db.nLoot, BT.db.lootQuality = true, 0
    BT:RefreshConfig()
    assert(not d.disabled, "and back on")
    -- Shared settings text keeps it, in range
    local t = assert(BT:ReadSettings("BTF1:" .. BT.Serialize({ lootQuality = 9 })))
    assertEq(t.lootQuality, 4, "shared settings keep it in range (Epic at most)")
end)()

step("spell lists made again once in another language, if a name was missing at login (review L6)")
;(function()
    local names = STATE.spellNames
    STATE.locale = "deDE"
    STATE.spellNames = setmetatable({}, { __index = names })
    STATE.spellNames[1079] = false
    BT.periodic, BT.seals, BT.listsMissing, BT.listsRemade = nil, nil, nil, nil
    BT:SpellLists()
    assertEq(BT.periodic["Zerfetzen"], nil, "no German name for Rip at login")
    STATE.spellNames[1079] = "Zerfetzen"
    fire("PLAYER_REGEN_DISABLED")
    assert(BT.periodic["Zerfetzen"], "made again as the fight starts: Rip by its German name")
    assert(BT.periodic["Rip"], "and its English one")
    fire("PLAYER_REGEN_ENABLED")
    STATE.spellNames, STATE.locale = names, nil
    BT.periodic, BT.seals, BT.listsMissing = nil, nil, nil
    clear()
end)()

step("the lines stop after they've started (review L1), and heals on the group with none of yours going (P1)")
;(function()
    clear()
    BT.startHidden, BT.startNeeded, BT.startButton.wanted = nil, nil, nil
    BT.db.debug = false
    local wasOn, setOn = STATE.filteredEvents, C_CombatLog.SetFilteredEventsEnabled
    local function swings(n) for _ = 1, n do fire("PLAYER_SWING", 2.6, 0) Advance(3) end end
    local function fight(n)   -- a fight with n swings 3 seconds apart and no line
        COMBAT = true
        fire("PLAYER_REGEN_DISABLED")
        swings(n)
        COMBAT = false
        fire("PLAYER_REGEN_ENABLED")
    end
    -- 1.53.1 (GitHub #57, #60): the lines on, just none for your own hits (a druid's attacks mostly
    -- send none: tests/real_fight15.txt has 11 casts and swings in a row with no line). Not a stop.
    STATE.filteredEvents = true
    BT:NoteHiddenLine(GetTime())
    BT.started = true
    BT.db.debug, BT.recorded = true, {}
    fight(12)
    assert(BT.hiddenSeen, "12 swings over 36 seconds with no line, the game's lines on: nothing has stopped")
    assertEq(BT.started, true, "still started")
    assertEq(BT.startButton:IsShown(), false, "and no Start button after the fight")
    assert(table.concat(BT.recorded, "\n"):find("NO LINE for 8 casts and swings, but the game has the lines on", 1, true),
        "debug says why: " .. table.concat(BT.recorded, " | "))
    BT.db.debug = false
    -- Off (something turned them off) and turned back on: nothing lost
    COMBAT = true
    fire("PLAYER_REGEN_DISABLED")
    swings(7)
    STATE.filteredEvents = false
    swings(1)
    assertEq(STATE.filteredEvents, true, "turned back on")
    assert(BT.hiddenSeen and BT.started, "and BattleText carries on as it was")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    assertEq(BT.startButton:IsShown(), false, "no Start button")

    -- From here the game won't turn them back on
    C_CombatLog.SetFilteredEventsEnabled = function() end
    STATE.filteredEvents = false
    -- A stretch is counted within one fight: 7 swings at the end of one and 7 at the start of the
    -- next (with time between them) are no reason
    fight(7)
    Advance(60)
    fight(7)
    assert(BT.hiddenSeen and BT.started, "7 + 7 swings in two fights: each fight counted on its own")
    -- Any new line, readable or not, starts the count again
    COMBAT = true
    fire("PLAYER_REGEN_DISABLED")
    swings(7)
    fire("COMBAT_LOG_MESSAGE", swing(27), 1, 1, 1, Enum.CombatLogMessageOrder.Newest)
    swings(7)
    assert(BT.hiddenSeen and BT.started, "a readable line counts as a line")
    -- but not an old one the Combat Log window refills with
    fire("COMBAT_LOG_MESSAGE", swing(27), 1, 1, 1, Enum.CombatLogMessageOrder.Oldest)
    swings(1)
    assertEq(BT.hiddenSeen, nil, "an old line replayed isn't one: 8 swings over 21 seconds, the lines off and staying off: stopped")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    BT:NoteHiddenLine(GetTime())
    fire("COMBAT_LOG_MESSAGE", Secret("a line"), nil, nil, nil, 0)
    BT.started = true
    COMBAT = true
    for i = 1, 7 do
        fire("PLAYER_SWING", 2.6, 0)
        Advance(3)
    end
    assert(BT.hiddenSeen, "7 swings over 21 seconds with no line: not enough to say")
    fire("PLAYER_SWING", 2.6, 0)
    assertEq(BT.hiddenSeen, nil, "8 casts and swings over 20 seconds in a fight with no line, the lines off: they have stopped")
    assertEq(BT.started, nil, "and BattleText isn't started any more")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    assertEq(BT.startButton:IsShown(), true, "the Start button shows after the fight")
    C_CombatLog.SetFilteredEventsEnabled, STATE.filteredEvents = setOn, wasOn
    BT:NoteHiddenLine(GetTime())
    fire("COMBAT_LOG_MESSAGE", Secret("a line"), nil, nil, nil, 0)
    assert(BT.hiddenSeen and BT.started, "the next line puts it back")
    assertEq(BT.startButton:IsShown(), false, "and the button goes")
    COMBAT = true
    for i = 1, 12 do
        fire("PLAYER_SWING", 2.6, 0)
        if i % 4 == 0 then BT:NoteHiddenLine(GetTime()) end
        Advance(3)
    end
    assert(BT.started, "a line now and then: the lines are still flowing")
    COMBAT = false
    -- Out of a fight, nothing is counted
    for i = 1, 10 do fire("PLAYER_SWING", 2.6, 0) Advance(3) end
    assert(BT.hiddenSeen, "out of a fight: not counted")

    -- A heal on a party member with no helpful cast of yours in the last 45 seconds: turned away at once
    STATE.group = true
    STATE.unit.healMate = { friend = true, guid = "Player-1-0000000F" }
    STATE.who.party1 = "healMate"
    BT.healsLiveAt = nil
    BT.db.debug = true
    BT.recorded = {}
    fire("UNIT_COMBAT", "party1", "HEAL", "", 300, 2)
    assert(table.concat(BT.recorded, "\n"):find("no heal of yours going", 1, true), "a heal on the group, none of yours going")
    BT.healsLiveAt = GetTime() - 46
    BT.recorded = {}
    fire("UNIT_COMBAT", "party1", "HEAL", "", 300, 2)
    assert(table.concat(BT.recorded, "\n"):find("no heal of yours going", 1, true), "your last helpful cast 46 seconds ago")
    BT.healsLiveAt = GetTime() - 40
    BT.recorded = {}
    fire("UNIT_COMBAT", "party1", "HEAL", "", 300, 2)
    assert(not table.concat(BT.recorded, "\n"):find("no heal of yours going", 1, true), "40 seconds ago: it may be your heal over time")
    BT.db.debug = false
    STATE.group = false
    STATE.who.party1 = nil
    BT:FlushHits(true)
    clear()
end)()

step("a hit for nothing never shows as \"Heroic Strike 0\" (the author, in game)")
;(function()
    STATE.group = false
    STATE.unit.hsMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000HS", target = "me" }
    STATE.who.target = "hsMob"
    freshFight()
    BT.db.merge = true
    SetIcons(false)
    local function newest() local a = BT.areas.outgoing.active return a[#a] and a[#a].text.__shown end
    STATE.spellNames[78] = "Heroic Strike"
    -- Hidden amounts: the game writes the number, and a 0 is left blank, the whole line with it
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs1", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(0), 1)
    BT:FlushHits(true)
    Advance(0.4)   -- (an attack on the next swing waits for a second part: see below)
    assertEq(newest(), "", "a hidden 0 writes nothing: not \"Heroic Strike 0\"")
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs2", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(57), 1)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(newest(), "Heroic Strike <secret>", "a hidden hit still shows its number")
    -- Heroic Strike comes in two parts on Forever: a hit for nothing, then the attack (the author's /btf
    -- debug). Mostly in one frame; sometimes the attack comes a frame later, with its lines.
    local function shownSince(n)
        local out, a = {}, BT.areas.outgoing.active
        for k = n + 1, #a do out[#out + 1] = a[k].text.__shown end
        return table.concat(out, " / ")
    end
    clear()
    Advance(5)
    hidden(140)   -- (the lines are flowing)
    fire("PLAYER_SWING", 2.6, 0)
    Advance(0.4)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(13), 1)   -- a white hit
    BT:FlushHits(true)
    assertEq(shownSince(0), "<secret>", "the swing before it")
    -- In one frame (782.71): cast, the part for nothing, the swing, the line, the attack
    Advance(2)
    clear()
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs3", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(0), 1)
    fire("PLAYER_SWING", 2.6, 0)
    hidden(141)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(25), 1)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(shownSince(0), "Heroic Strike <secret>", "one frame: the attack named, the part for nothing left out")
    -- Split (832.59 / 832.74): the attack and its lines come 0.15s after the cast
    Advance(2)
    clear()
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs4", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(0), 1)
    fire("PLAYER_SWING", 2.6, 0)
    BT:FlushHits(true)
    Advance(0.15)
    hidden(154)
    hidden(155)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(25), 1)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(shownSince(0), "Heroic Strike <secret>",
        "split: the late attack is Heroic Strike, not a swing, and the part for nothing isn't shown")
    -- No second part comes: the one hit was the attack
    Advance(2)
    clear()
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hs5", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(25), 1)
    fire("PLAYER_SWING", 2.6, 0)
    hidden(160)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(shownSince(0), "Heroic Strike <secret>", "alone, it's shown after the wait")
    -- A swing well after it is a swing again
    Advance(2)
    clear()
    fire("PLAYER_SWING", 2.6, 0)
    hidden(161)
    Advance(0.4)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(13), 1)
    BT:FlushHits(true)
    assertEq(shownSince(0), "<secret>", "the next white hit")
    -- A hidden 0 joining a line keeps the hits before it (the count goes on)
    Advance(5)
    clear()
    BT:Emit(BT:Area("OutDamage"), "Whirlwind ", { 1, 1, 1 }, { key = "ww", secret = Secret(40) })
    BT:Emit(BT:Area("OutDamage"), "Whirlwind ", { 1, 1, 1 }, { key = "ww", secret = Secret(0) })
    assertEq(newest(), "Whirlwind  |cffb0b0b0(2 hits)|r", "the line stays, with no 0 in it")
    BT:Emit(BT:Area("OutDamage"), "Whirlwind ", { 1, 1, 1 }, { key = "ww", secret = Secret(41) })
    assertEq(newest(), "Whirlwind <secret> |cffb0b0b0(3 hits)|r", "and the next hit's number shows")
    -- A readable line "for 0" is a miss: absorbed, blocked or resisted when the line says so
    Advance(5)
    clear()
    log(hit("Heroic Strike", 78, 0, "Physical"))
    assertEq(last("outgoing"), "Heroic Strike Miss", "0 with nothing said: a miss")
    Advance(1)
    log(hit("Heroic Strike", 78, 0, "Physical", "(57 Absorbed)"))
    assertEq(last("outgoing"), "Heroic Strike Absorb", "all of it absorbed")
    Advance(1)
    log(hit("Heroic Strike", 78, 0, "Physical", "(57 Blocked)"))
    assertEq(last("outgoing"), "Heroic Strike Block", "all of it blocked")
    Advance(1)
    log(hit("Heroic Strike", 78, 12, "Physical"))
    assertEq(last("outgoing"), "Heroic Strike 12", "a real hit is a hit")
    SetIcons(true)
    STATE.who.target = nil
    clear()
end)()

-- Fonts and the game's language (1.35.0, CurseForge, Barmy): most of the bundled fonts have no
-- Russian letters, so Russian names showed blank. A Russian game is offered only the fonts that
-- have them, the game's fonts switch to their Cyrillic copies, and Korean and Chinese games get Default.
;(function()
    local dropdown = BT.config.fontDropdown
    local function has(list, name)
        for _, n in ipairs(list) do if n == name then return true end end
        return false
    end
    BT.fontPathCache = nil
    STATE.locale = "enUS"
    assertEq(#BT:FontNames(), #BT.FONTS, "an English game is offered every font")
    STATE.locale = "ruRU"
    local names = BT:FontNames()
    assertEq(table.concat(names, ", "), "Default, Friz Quadrata, Arial Narrow, Morpheus, Skurri, Fira Sans, Lato, "
        .. "Press Start 2P, PT Sans Narrow, Russo One, Ubuntu", "a Russian game: only the fonts with Russian letters")
    BT.db.font = "Friz Quadrata"
    assertEq(BT:FontPath(), "Fonts\\FRIZQT___CYR.TTF", "the game's Friz Quadrata is its Cyrillic copy")
    BT.db.font = "Skurri"
    assertEq(BT:FontPath(), "Fonts\\SKURRI_CYR.TTF", "Skurri too")
    BT.db.font = "Lato"
    assertEq(BT:FontPath(), "Interface\\AddOns\\BattleTextForever\\Fonts\\Lato-Bold.ttf", "a bundled font with the letters is itself")
    BT.db.font = "Bangers"
    assertEq(BT:FontPath(), STANDARD_TEXT_FONT, "one without them draws in the game's font")
    BT:RefreshConfig()
    assertEq(dropdown:GetText(), "Default", "and the options say Default")
    assertEq(BT.db.font, "Bangers", "the setting itself is kept")
    BT.db.critFont = "Anton"
    assertEq(BT:FontPath(true), STANDARD_TEXT_FONT, "the crit font too")
    BT:RefreshConfig()
    assertEq(BT.config.critFontDropdown:GetText(), "Default", "and its option says Default")
    STATE.locale = "koKR"
    assertEq(table.concat(BT:FontNames(), ", "), "Default", "a Korean game: none of the fonts have its letters")
    BT.db.font = "Lato"
    assertEq(BT:FontPath(), STANDARD_TEXT_FONT, "so lines are in the game's font")
    STATE.locale = "zhCN"
    assertEq(has(BT:FontNames(), "Friz Quadrata"), false, "Chinese the same")
    BT.FONTS[#BT.FONTS + 1] = { name = "A shared font", path = "Interface\\AddOns\\Pack\\Font.ttf", shared = true }
    assertEq(has(BT:FontNames(), "A shared font"), true, "fonts other addons share are always offered")
    table.remove(BT.FONTS)
    STATE.locale = "enUS"
    BT.db.font = "Friz Quadrata"
    assertEq(BT:FontPath(), "Fonts\\FRIZQT__.TTF", "an English game keeps the usual file")
    BT.db.font, BT.db.critFont = "Default", ""
    BT:RefreshConfig()
    clear()
end)()

step("line order: {icon} {damage} {name} (CurseForge, xSky7)")
;(function()
    clear()
    local I = "|Tx:0|t "   -- (an icon as BT:IconTag writes it, space and all)
    local function parts(key, icon, name, pet) return table.concat({ BT:LineParts(key, icon, name, pet) }, "#") end
    assertEq(BT.db.outFormat, "{icon} {name} {damage}", "the usual order to start with")
    assertEq(parts("outFormat", I, "Fireball"), "|Tx:0|t Fireball #", "as before: icon, name, number")
    assertEq(parts("outFormat", "", nil), "#", "a swing with nothing to name it: just the number")
    assertEq(parts("outFormat", I, nil), "|Tx:0|t #", "names off: no gap")
    assertEq(parts("outFormat", "", "Claw", "(Fluffy) "), "Claw (Fluffy) #", "your pet's mark goes with the name")
    assertEq(parts("outFormat", "", nil, "(Fluffy) "), "(Fluffy) #", "a pet's swing")
    BT.db.outFormat = "{icon} {damage} {name}"
    assertEq(parts("outFormat", I, "Fireball"), "|Tx:0|t # Fireball", "the number before the name")
    assertEq(parts("outFormat", I, nil), "|Tx:0|t #", "names off: no space left after the number")
    assertEq(parts("outFormat", "", nil), "#", "nor with neither")
    BT.db.outFormat = "{DAMAGE} - {name}"
    assertEq(parts("outFormat", I, "Fireball"), "# - Fireball", "words between parts stay; any case")
    BT.db.outFormat = "{icon} {name}"
    assertEq(parts("outFormat", I, "Fireball"), "|Tx:0|t Fireball #", "no {damage}: the number goes at the end")
    BT.db.outFormat = "{damage} {damage} {name}"
    assertEq(parts("outFormat", "", "Fireball"), "# Fireball", "the number shows once")
    BT.db.outFormat = "|cffff0000{name} {damage}"
    assertEq(parts("outFormat", "", "Fireball"), "||cffff0000Fireball #", "a typed | is only a |")
    BT.db.outFormat = "   "
    assertEq(parts("outFormat", I, "Fireball"), "|Tx:0|t Fireball #", "an empty box is the usual order")
    BT.db.outFormat = "{icon} {damage} {name}"
    assertEq(parts("healFormat", I, "Flash Heal"), "|Tx:0|t Flash Heal #", "heals have an order of their own")

    -- On screen: a line you can read, one added up, a miss, a heal
    SetIcons(false)
    local function newestText(area) BT:FlushHits(true) local act = BT.areas[area].active return act[#act].text.__shown end
    BT.db.merge = false
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082, amount = 40 })
    assertEq(newestText("outgoing"), "40 Claw", "the number, then the name")
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082,
        amount = 40, absorbed = 5 })
    assertEq(newestText("outgoing"), "40 Claw |cffb0b0b0(5 absorbed)|r", "notes stay at the end")
    BT.db.merge = true
    clear()
    Advance(5)
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082, amount = 40 })
    BT:ShowCombat({ kind = "damage", fromMe = true, event = "SPELL_DAMAGE", spell = "Claw", spellId = 1082, amount = 30 })
    assertEq(newestText("outgoing"), "70 Claw |cffb0b0b0(x2)|r", "hits added up keep the order")
    BT:ShowCombat({ kind = "miss", fromMe = true, spell = "Claw", spellId = 1082, missType = "DODGE" })
    assertEq(newestText("outgoing"), "Dodge Claw", "a miss too")
    BT.db.healFormat = "{damage} {name}"
    BT:ShowCombat({ kind = "heal", fromMe = true, spell = "Flash Heal", spellId = 2061, amount = 120 })
    assertEq(newestText(BT:HealArea("outgoing")), "+120 Flash Heal", "a heal by its own order")

    -- A hidden number: the game writes it, still between the parts, and a hidden 0 still writes nothing
    STATE.group = false
    STATE.unit.orderMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000LO", target = "me" }
    STATE.who.target = "orderMob"
    freshFight()
    STATE.spellNames[78] = "Heroic Strike"
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-lo1", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(57), 1)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(newestText("outgoing"), "<secret> Heroic Strike", "a hidden number before the name")
    Advance(5)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-lo2", 78)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(0), 1)
    BT:FlushHits(true)
    Advance(0.4)
    assertEq(newestText("outgoing"), "", "a hidden 0 still writes nothing at all")
    BT.db.outFormat, BT.db.healFormat = BT.LINE_FORMAT, BT.LINE_FORMAT
    SetIcons(true)
    clear()
end)()
---------------------------------------------------------------------------
step("an icon of your own for a spell (Spells tab, GitHub #44)")
;(function()
    clear()
    wipe(BT.db.spellRules)
    BT.rulesByName = nil
    STATE.spellIcons[12162], STATE.spellIcons[1822] = 132090, 132122
    STATE.spellNames[12162] = "Deep Wounds"
    -- What can be typed: a spell's ID or name, or an icon's name as Wowhead shows it
    assertEq(BT:IconFrom(" 12162 "), 132090, "by spell ID")
    assertEq(BT:IconFrom("Rake"), nil, "a name the game doesn't place gives nothing")
    STATE.spellIcons.Rake = 132122
    assertEq(BT:IconFrom("Rake"), 132122, "by name, for a spell the game knows")
    assertEq(BT:IconFrom("ability_backstab"), "Interface\\Icons\\ability_backstab", "an icon's file name")
    assertEq(BT:IconFrom("Not A Spell"), nil, "nothing for anything else")
    assertEq(BT:IconFrom("bad|cff_x"), nil, "no | in an icon's name")
    assertEq(BT:IconFrom(""), nil, "nor nothing")
    assertEq(BT.SafeIcon("Interface\\Icons\\x:0|t|cffff0000"), nil, "a path that would break the line isn't used")
    -- On your lines
    local rule = BT:AddSpellRule("Claw")
    local ok, why = BT:SetSpellIcon(rule, "Not A Spell")
    assertEq(ok, nil, "a name with no icon isn't taken")
    assert(why:find("Not A Spell", 1, true), "and chat says which")
    assertEq(BT:SetSpellIcon(rule, "12162"), true, "an ID is")
    assertEq(rule.icon .. " " .. rule.iconFrom, "132090 12162", "kept with what was typed")
    SetNames(true) SetIcons(true)
    Advance(1)
    log(hit("Claw", 16827, 51))
    assertEq(last("outgoing"), "|T132090:0|t Claw 51", "Claw shows with the icon given it")
    BT.db.outFormat = "{damage} {name} {icon}"
    Advance(1)
    log(hit("Claw", 16827, 52))
    assertEq(last("outgoing"), "52 Claw |T132090:0|t", "where Line order puts the icon")
    BT.db.outFormat = BT.LINE_FORMAT
    BT.db.iconZoom = true
    Advance(1)
    log(hit("Claw", 16827, 53))
    assertEq(last("outgoing"), "|T132090:0:0:0:0:64:64:5:59:5:59|t Claw 53", "Icon zoom too")
    BT.db.iconZoom = false
    SetIcons(false)
    Advance(1)
    log(hit("Claw", 16827, 54))
    assertEq(last("outgoing"), "Claw 54", "icons off: none")
    SetIcons(true)
    -- (a spell the game has no icon for still gets one)
    local thrill = BT:AddSpellRule("Fire Spit")
    BT:SetSpellIcon(thrill, "ability_backstab")
    assertEq(BT:SpellParts("in", "", "Fire Spit"), "|TInterface\\Icons\\ability_backstab:0|t ", "a spell without one of its own")
    assertEq(BT:SpellParts("in", "|T1:0|t ", "Fireball"), "|T1:0|t ", "a spell not given one keeps its own")
    -- Masque puts its skinned icon over it, like any other
    local masqueGroup = { AddButton = function() end }
    rawset(_G, "LibStub", function(name) return name == "Masque" and { Group = function() return masqueGroup end } or nil end)
    BT.masque = nil
    Advance(1)
    log(hit("Claw", 16827, 55))
    local line = BT.areas.outgoing.active[#BT.areas.outgoing.active]
    assertEq(line.icons and line.icons[1].Icon.__texture, 132090, "with Masque: the skinned icon is the one given")
    rawset(_G, "LibStub", nil)
    BT.masque = nil
    clear()
    -- Shared with Export and Import, checked on the way in
    local t = assert(BT:ReadSettings(BT:ExportSettings()))
    assertEq(t.spellRules[1].icon .. " " .. t.spellRules[1].iconFrom, "132090 12162", "the icon goes with the settings")
    assertEq(t.spellRules[2].icon, "Interface\\Icons\\ability_backstab", "a named one too")
    t = assert(BT:ReadSettings("BTF1:" .. BT.Serialize({ spellRules = { { name = "Claw", icon = "x:0|t|Hbad", iconFrom = "x" },
        { name = "Rake", icon = -5 } } })))
    assertEq(tostring(t.spellRules[1].icon) .. tostring(t.spellRules[1].iconFrom) .. tostring(t.spellRules[2].icon),
        "nilnilnil", "an icon that would break the line isn't taken")
    -- The Spells tab: click the icon, pick one from the grid (as in Outfitter Forever), Use;
    -- right-click: its own again
    STATE.spellBook = { { name = "Claw", icon = 132140 }, { name = "Rake", icon = 132122 },
        { name = "Shred", icon = 136231 }, { name = "Rip", icon = 132152 } }
    STATE.macroIcons, STATE.macroItemIcons = {}, { 135274, 135275 }
    for i = 1, 100 do STATE.macroIcons[i] = 136000 + i end
    STATE.iconPaths[136007] = "Interface\\Icons\\Ability_Sword_Swing"
    STATE.spellIcons.Claw = 132140   -- (the game knows Claw by name)
    BT:OpenConfig()
    local win = BT.config
    win:ShowTab("spells")
    BT:RefreshConfig()
    local row = win.spellRows[1]
    assertEq(row.icon.tex.__texture, 132090, "the row shows the icon given")
    row.icon.__scripts.OnClick(row.icon, "LeftButton")
    local f = _G.BattleTextForeverIconPicker
    assertEq(f and f:IsShown(), true, "a click opens the icon picker")
    assertEq(f.title:GetText(), "Icon for Claw", "for that spell")
    local function shown()
        local out = {}
        for _, b in ipairs(f.buttons) do if b:IsShown() then out[#out + 1] = b.tex.__texture end end
        return table.concat(out, " ")
    end
    -- (Claw's own icon first, then the rest of your spellbook, each once)
    assertEq(shown(), "132140 132122 136231 132152", "your spells' icons to start with")
    f.setButtons.abilities.__scripts.OnClick(f.setButtons.abilities)
    assertEq(select(2, shown():gsub("%d+", "")), 60, "the game's ability icons: a page of 60")
    assertEq(f.bar:IsShown(), true, "with a scroll bar for the rest")
    f.grid.__scripts.OnMouseWheel(f.grid, -1)
    assertEq(f.buttons[1].tex.__texture, 136011, "the mouse wheel scrolls a row")
    f.bar:SetValue(999)
    f.grid.__scripts.OnMouseWheel(f.grid, -1)
    assertEq(f.buttons[1].tex.__texture, 136041, "no further than the last page")
    f.setButtons.items.__scripts.OnClick(f.setButtons.items)
    assertEq(shown(), "135274 135275", "item icons")
    f.setButtons.all.__scripts.OnClick(f.setButtons.all)
    assertEq(f.buttons[1].tex.__texture, 136001, "all of them")
    f.search:SetText("sword") f.search.__scripts.OnTextChanged(f.search)
    assertEq(shown(), "136007", "the search keeps icons by their file name")
    f.setButtons.spells.__scripts.OnClick(f.setButtons.spells)
    f.search:SetText("ra") f.search.__scripts.OnTextChanged(f.search)
    assertEq(shown(), "132122", "and your spells by name")
    f.search:SetText("12162") f.search.__scripts.OnTextChanged(f.search)
    assertEq(shown(), "132090", "a spell's ID shows its icon")
    f.search:SetText("") f.search.__scripts.OnTextChanged(f.search)
    f.buttons[2].__scripts.OnClick(f.buttons[2])
    assertEq(f.buttons[2].picked:IsShown(), true, "a click picks one")
    assertEq(rule.icon, 132090, "not used yet")
    f.cancel.__scripts.OnClick(f.cancel)
    assertEq(f:IsShown() or rule.icon ~= 132090, false, "Cancel leaves it as it was")
    row.icon.__scripts.OnClick(row.icon, "LeftButton")
    f.buttons[2].__scripts.OnClick(f.buttons[2])
    f.use.__scripts.OnClick(f.use)
    assertEq(tostring(rule.icon) .. " " .. tostring(rule.iconFrom), "132122 Rake", "Use: the picked one, from Rake")
    assertEq(f:IsShown(), false, "the picker closes")
    assertEq(row.icon.tex.__texture, 132122, "and the row shows it")
    row.icon.__scripts.OnClick(row.icon, "LeftButton")
    assertEq(f.buttons[2].picked:IsShown(), true, "opened again: the icon in use is picked")
    f.buttons[3].__scripts.OnDoubleClick(f.buttons[3])
    assertEq(rule.icon .. " " .. tostring(f:IsShown()), "136231 false", "a double-click uses it at once")
    row.icon.__scripts.OnClick(row.icon, "LeftButton")
    f.own.__scripts.OnClick(f.own)
    assertEq(tostring(rule.icon) .. " " .. tostring(f:IsShown()), "nil false", "Its own icon: the usual one again")
    BT:SetSpellIconTo(rule, 136231, "Shred")
    row.icon.__scripts.OnClick(row.icon, "RightButton")
    assertEq(rule.icon, nil, "right-click on the row: its own icon again")
    assertEq(row.icon.tex.__texture, 132140, "the row shows Claw's own")
    assertEq(BT:SetSpellIconTo(rule, "x:0|t"), nil, "an icon that would break the line isn't taken")
    STATE.spellBook, STATE.macroIcons, STATE.macroItemIcons, STATE.iconPaths = {}, {}, {}, {}
    STATE.spellIcons.Rake, STATE.spellIcons.Claw = nil, nil
    wipe(BT.db.spellRules)
    BT.rulesByName = nil
    BT:RefreshConfig()
    win:Hide()
    SetIcons(false)
    clear()
end)()

step("your hits and misses over the enemy's nameplate (Layout tab: Enemy nameplates)")
;(function()
    clear()
    STATE.unit.plateMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000PL", target = "me" }
    STATE.unit.farMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000FA", target = "me" }
    STATE.who.target, STATE.who.nameplate4, STATE.who.nameplate6 = "plateMob", "plateMob", "farMob"
    BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.dots, BT.spellSchool, BT.schoolSeen = nil, nil, nil, nil, nil, nil
    -- The game has a nameplate for plateMob only (farMob's is off screen)
    local plate4 = CreateFrame("Frame", "NamePlate4", UIParent)
    local plates = { nameplate4 = plate4 }
    local hadPlates = C_NamePlate
    C_NamePlate = {
        GetNamePlateForUnit = function(unit)
            for token, p in pairs(plates) do if UnitIsUnit(token, unit) then return p end end
            return nil
        end,
        GetNamePlates = function() return { plate4 } end,
    }
    local onPlates = BT.plateArea.active
    SetIcons(false)
    local function wound(unit, amount) fire("UNIT_COMBAT", unit, "WOUND", "", amount, 1) BT:FlushHits(true) end

    wound("target", 28)
    assertEq(last("outgoing"), "28", "usually your hits show in Outgoing")
    assertEq(#onPlates, 0, "and nothing over nameplates")
    clear()

    BT.db.routeOutDamage, BT.db.plateX, BT.db.plateY = "plates", 20, 40
    assertEq(BT:Area("OutDamage"), "plates", "Your hits can go to Enemy nameplates")
    assertEq(BT:AreaUsed("outgoing"), true, "Outgoing still counts as used (its look, and the fallback)")
    BT.db.routeInDamage = "plates"
    assertEq(BT:Area("InDamage"), "incoming", "damage you take can't: it stays in its usual area")
    BT.db.routeInDamage = "incoming"
    wound("target", 31)
    assertEq(#lines("outgoing"), 0, "with Enemy nameplates, the hit isn't in Outgoing")
    assertEq(#onPlates, 1, "it's over a nameplate")
    local o = onPlates[1]
    assertEq(o.plate, plate4, "the nameplate of the mob it landed on")
    assertEq(o.text:GetText(), "31", "with the hit's text")
    Advance(0.5)
    assertEq(o.__rel, plate4, "anchored to that nameplate")
    assert(o.__pos[1] >= 0 and o.__pos[1] <= 40, "moved right by Left and right (20, give or take its spread): " .. o.__pos[1])
    assert(o.__pos[2] >= 40 and o.__pos[2] <= 70, "and up by Up and down (40, and its drift): " .. o.__pos[2])
    Advance(0.5)
    wound("nameplate4", 33)
    wound("nameplate4", 34)
    assertEq(#onPlates, 3, "more hits on it: more lines")
    assert(onPlates[2].py > onPlates[3].py, "one that comes right after another starts below it and pushes it up, so they don't cover each other")
    assertEq(BT:PlateFor(nil, STATE.unit.plateMob.guid), plate4, "a combat log line's mob (its GUID) finds its nameplate too")
    clear()
    -- A fight's worth of hits, a little apart (the author's screenshot: "Claw 36" under "Dodge 58"):
    -- no two lines over one nameplate ever cover each other, while they're on screen
    local function apart()
        local list = {}
        for _, l in ipairs(onPlates) do
            local t = FAKE_TIME - l.start
            if t >= 0 and t < l.duration then list[#list + 1] = { y = l.py + 30 * t / l.duration, h = l.size } end
        end
        for i = 1, #list do
            for j = i + 1, #list do
                if math.abs(list[i].y - list[j].y) < (list[i].h + list[j].h) / 2 then return false end
            end
        end
        return true
    end
    for i = 1, 12 do
        wound("target", 30 + i)
        assert(apart(), "lines over one nameplate never cover each other (hit " .. i .. ")")
        Advance(i % 3 == 0 and 0.05 or 0.3)
        assert(apart(), "nor as they drift (after hit " .. i .. ")")
    end
    clear()
    for i = 1, 9 do wound("target", 40 + i) end
    Advance(0.05)
    assertEq(#onPlates, 6, "a burst: six lines at most over one nameplate, the oldest go")
    assert(apart(), "and still apart")
    clear()
    assertEq(#onPlates, 0, "they fade like other lines")

    wound("nameplate6", 44)
    assertEq(last("outgoing"), "44", "a mob without a nameplate on screen: Outgoing, as before")
    assertEq(#onPlates, 0, "and not over some other nameplate")
    clear()

    -- The nameplate goes (out of sight, dead): its lines go with it, before the game hands it to another mob
    wound("target", 35)
    assertEq(#onPlates, 1, "a line over it")
    fire("NAME_PLATE_UNIT_REMOVED", "nameplate4")
    Advance(0.05)
    assertEq(#onPlates, 0, "the nameplate's gone: so is its line")
    wound("target", 36)
    plate4:Hide()
    assertEq(BT:PlateFor("target"), nil, "a hidden nameplate isn't used")
    Advance(0.05)
    assertEq(#onPlates, 0, "and a line over one that's hidden goes")
    wound("target", 37)
    assertEq(last("outgoing"), "37", "so a hit then shows in Outgoing")
    plate4:Show()
    clear()

    -- Misses can go there too, by their own choice
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) BT:FlushHits(true)
    assertEq(last("outgoing"), "Dodge", "Your misses stay in Outgoing unless they're moved too")
    clear()
    BT.db.routeOutMisses = "plates"
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1) BT:FlushHits(true)
    assertEq(#onPlates, 1, "moved: over the nameplate")
    assertEq(onPlates[1].text:GetText(), "Dodge", "the miss")
    clear()

    -- Movement over nameplates (GitHub #153: "fountain instead of the straight-up rise")
    BT.db.routeOutMisses, BT.db.plateX, BT.db.plateY = "outgoing", 0, 10
    assertEq(BT:PlateStyle(), "scroll", "Scroll (the column) unless picked")
    BT.db.plateStyle = "zigzag"
    assertEq(BT:PlateStyle(), "scroll", "a style it doesn't know: Scroll")
    assertEq(BT:Choices("plateStyle").fountain, true, "a saved or shared Fountain is kept")
    BT.db.plateStyle = "fountain"
    wound("target", 51)
    wound("target", 52)
    assertEq(#onPlates, 2, "Fountain: each hit its own line over the nameplate")
    local f1, f2 = onPlates[1], onPlates[2]
    assertEq(f1.plate, plate4, "over the mob's nameplate")
    assertEq(f1.side ~= f2.side, true, "one thrown to each side in turn")
    assertEq(f1.py, f2.py, "both from the nameplate itself (no column pushing them up)")
    local spots = {}
    for _, t in ipairs({ 0.05, 0.4, 0.4, 0.5 }) do
        Advance(f1.duration * t)
        spots[#spots + 1] = { f1.__pos[1], f1.__pos[2] }
    end
    assert(spots[2][2] > spots[1][2] + 20, "thrown up: " .. spots[1][2] .. " -> " .. spots[2][2])
    assert(spots[4][2] < spots[2][2] - 20, "then falling: " .. spots[2][2] .. " -> " .. spots[4][2])
    assert(math.abs(spots[4][1]) > math.abs(spots[1][1]) + 30, "and away to its side: " .. spots[1][1] .. " -> " .. spots[4][1])
    assertEq(f1.__rel, plate4, "anchored to the nameplate all the way")
    clear()
    BT.db.plateStyle = "horizontal"
    wound("target", 53)
    local h1 = onPlates[1]
    Advance(0.1)
    local x1 = h1.__pos[1]
    Advance(0.5)
    assert(math.abs(h1.__pos[1]) > math.abs(x1) + 15, "Horizontal: slides sideways from the nameplate")
    clear()
    BT.db.plateStyle = "pop"
    wound("target", 54)
    assertEq(onPlates[1].plateStyle, "pop", "Pop: jumps out over the nameplate")
    clear()
    -- Scroll's column only makes room among its own lines
    BT.db.plateStyle = "fountain"
    wound("target", 55)
    BT.db.plateStyle = "scroll"
    wound("target", 56)
    wound("target", 57)
    assertEq(onPlates[1].py, 0, "a Fountain line isn't pushed up by Scroll's column")
    assert(onPlates[2].py > onPlates[3].py, "the column itself still keeps apart")
    clear()
    BT.db.plateStyle = nil

    -- A game without the nameplate functions: Outgoing, and no error
    C_NamePlate = nil
    wound("target", 38)
    assertEq(last("outgoing"), "38", "no nameplates to ask about: Outgoing")
    clear()
    C_NamePlate = hadPlates

    -- The Layout tab offers it for your hits and misses only, and the offsets wait until it's picked
    BT.db.routeOutDamage, BT.db.routeOutMisses, BT.db.plateX, BT.db.plateY = "outgoing", "outgoing", 0, 10
    assertEq(BT:Choices("routeOutDamage").plates, true, "shared settings can carry it")
    STATE.who.target, STATE.who.nameplate4, STATE.who.nameplate6 = nil, nil, nil
    STATE.unit.plateMob, STATE.unit.farMob = nil, nil
    SetIcons(true)
end)()

step("crit colors for heals and crits on you")
-- "Crit heals" and "Crits on you" (1.52.0): their own crit colors, each with its own switch
;(function()
    STATE.who.target = "friend"
    local castN = 0
    local function healed(...)
        castN = castN + 1
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-hc-" .. castN, 5185)
        fire("UNIT_COMBAT", ...)
    end
    local namesWere, iconsWere = BT.db.healNames, BT.db.healIcons
    BT.db.healNames, BT.db.healIcons = false, false
    local function newestOf(area) BT:FlushHits(true) local a = BT.areas[area].active return a[#a] end
    BT.db.healCritColor = true
    healed("target", "HEAL", "CRITICAL", 121, 2)
    assert(isColor(newestOf(BT:HealArea("outgoing")), C.healCrit), "Crit heals on: a crit heal takes its color")
    healed("target", "HEAL", "", 122, 2)
    assert(isColor(newestOf(BT:HealArea("outgoing")), C.heal), "a plain heal keeps the heal color")
    healed("target", "HEAL", "CRITICAL", Secret(123), 2)
    assert(isColor(newestOf(BT:HealArea("outgoing")), C.healCrit), "a hidden crit heal too")
    BT.db.critColor = true
    healed("target", "HEAL", "CRITICAL", 124, 2)
    assert(isColor(newestOf(BT:HealArea("outgoing")), C.healCrit), "\"Your crits\" leaves heals to their own")
    BT.db.critColor = false
    BT.db.healCritColor = false
    healed("target", "HEAL", "CRITICAL", 125, 2)
    assert(isColor(newestOf(BT:HealArea("outgoing")), C.heal), "off: the heal color")
    -- on you
    local inc = BT:Area("InDamage")
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 58, 1)
    assert(isColor(newestOf(inc), C.inDamage), "a crit on you: the usual color while it's off")
    BT.db.inCritColor = true
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 59, 1)
    assert(isColor(newestOf(inc), C.inCrit), "Crits on you on: its color")
    fire("UNIT_COMBAT", "player", "WOUND", "CRUSHING", 60, 1)
    assert(isColor(newestOf(inc), C.inCrit), "a crushing blow too")
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", Secret(61), 4)
    assert(isColor(newestOf(inc), C.inCrit), "a hidden fire crit, over the school's color")
    fire("UNIT_COMBAT", "player", "WOUND", "", 62, 1)
    assert(isColor(newestOf(inc), C.inDamage), "a plain hit keeps its color")
    BT.db.minCrit = 100
    fire("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 63, 1)
    assert(isColor(newestOf(inc), C.inDamage), "below Smallest crit: usual color")
    BT.db.minCrit = 0
    BT.db.inCritColor = false
    BT.db.healNames, BT.db.healIcons = namesWere, iconsWere
    STATE.who.target = nil
    clear()
end)()

-- "Crits above their area" (1.53.0, GitHub #51): on for a new install, off for a save from before
step("crits above their area")
;(function()
    local old = { font = "Default", areas = { outgoing = { x = 305, y = 20 } }, edgeAlign = true }
    BT:MoveOldSettings(old)
    assertEq(old.critsAbove, false, "a save from before keeps its crits where they were")
    local mine = { critsAbove = true }
    BT:MoveOldSettings(mine)
    assertEq(mine.critsAbove, true, "a save that has it keeps it")
    local fresh = {}
    BT:MoveOldSettings(fresh)
    assertEq(fresh.critsAbove == nil and BT.DEFAULTS.critsAbove, true, "a new install: above (from the defaults)")
    BT.db.critsAbove = true
    local a = BT.areas.outgoing
    clear()
    log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
    log(hit("Claw", 16827, 110, "Physical", "(Critical)"))
    Advance(0.5)
    local c1, c2 = a.active[1], a.active[2]
    assertEq(c1.besideLines, false, "clear of the lines: not flipped beside them")
    assertEq(c1.anchor, BT:AreaJustify(a), "lined up with the lines")
    assertEq(c1.__pos[2], c1.size, "just above the area's top")
    assertEq(c2.__pos[2], c1.size + c1.size + 4, "the next one above it")
    assertEq(c1.__pos[1], BT:AreaEdge(a, BT:AreaJustify(a)), "on the lines' edge")
    -- a crit box that was never moved starts above the area too
    local x, y = BT:CritSpot(a)
    assertEq(x .. "," .. y, "0,30", "crit box: just above the area")
    BT.db.critSpots = { outgoing = { x = 5, y = -40 } }
    x, y = BT:CritSpot(a)
    assertEq(x .. "," .. y, "5,-40", "a moved crit box stays where it was put")
    BT.db.critSpots = {}
    BT.db.critsAbove = false
    clear()
    log(hit("Claw", 16827, 100, "Physical", "(Critical)"))
    Advance(0.5)
    assertEq(a.active[1].__pos[2], -math.floor(BT:AreaHeight(a) / 2), "off: mid-height, as before")
    clear()
end)()

step("the Combat Log on another filter than My actions: a warning and a one-click fix")
;(function()
    local F = Blizzard_CombatLog_Filters
    BT.filterSaid, BT.filterFailSaid, BT.db.filterIgnored = nil, nil, nil
    F.currentFilter = 1
    BT:CheckLogFilter()
    assertEq(BT.filterButton == nil or not BT.filterButton:IsShown(), true, "on My actions: no button")
    -- On "What happened to me?" (the author's characters, 2026-11-30)
    F.currentFilter = 2
    local before = #LOG
    Advance(3.1)   -- (checked every few seconds: you may change it yourself)
    local b = BT.filterButton
    assertEq(b and b:IsShown(), true, "the button shows")
    assertEq(#LOG > before and LOG[#LOG]:find("What happened to me?", 1, true) ~= nil, true, "and chat says why")
    before = #LOG
    BT:CheckLogFilter()
    assertEq(#LOG, before, "said once a session")
    ClickTab(ChatFrame3Tab)   -- you're on your Loot tab
    STATE.filterApplied = false
    ClickButton(b)
    assertEq(F.currentFilter, 1, "the click picked My actions (the game's own quick button)")
    assertEq(STATE.filterApplied, true, "and the game loaded it")
    assertEq(SELECTED_DOCK_FRAME, ChatFrame3, "back on the tab you were on")
    assertEq(STATE.filteredEvents, true, "the lines are back on after the Combat Log closed")
    Advance(0.4)
    assertEq(b:IsShown(), false, "the button goes")
    assertEq(LOG[#LOG]:find("My actions", 1, true) ~= nil, true, "and chat says it's done")
    -- From the Combat Log tab itself: just the quick button
    F.currentFilter = 2
    ClickTab(ChatFrame2Tab)
    BT:CheckLogFilter()
    assertEq(b:IsShown(), true, "shows again on another filter")
    ClickButton(b)
    assertEq(F.currentFilter, 1, "picked from the Combat Log tab")
    assertEq(SELECTED_DOCK_FRAME, ChatFrame2, "and you're still on it")
    ClickTab(ChatFrame1Tab)
    Advance(0.4)
    assertEq(b:IsShown(), false, "gone again")
    -- Not in a fight: a secure button waits for it to end
    F.currentFilter = 2
    COMBAT, BLOCKED = true, {}
    BT:CheckLogFilter()
    assertEq(#BLOCKED, 0, "nothing protected touched in a fight")
    assertEq(b:IsShown(), false, "it waits for the fight to end")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    assertEq(b:IsShown(), true, "and shows after it")
    -- Right-click: stop asking while on this filter
    ClickButton(b, "RightButton")
    assertEq(b:IsShown(), false, "right-click hides it")
    assertEq(BT.db.filterIgnored, "What happened to me?", "for this filter")
    assertEq(F.currentFilter, 2, "and changes nothing")
    BT:CheckLogFilter()
    assertEq(b:IsShown(), false, "it stays hidden")
    F.currentFilter = 1
    BT:CheckLogFilter()
    assertEq(BT.db.filterIgnored, nil, "back on My actions: forgotten")
    -- "My actions" renamed or missing, or the game's Combat Log not loaded: nothing to say
    F.currentFilter = 2
    BT.filterSaid = nil
    F.filters[1].name = "Mine"
    before = #LOG
    BT:CheckLogFilter()
    assertEq(b:IsShown(), false, "no My actions filter found: no button")
    assertEq(#LOG, before, "and no chat line")
    F.filters[1].name = QUICKBUTTON_NAME_MY_ACTIONS
    F.currentFilter = 1
    BT:CheckLogFilter()
    BT.filterSaid = nil
end)()

step("saved settings are checked as they load (1.57.1)")
;(function()
    -- After every step above, the settings the options and fights left must all pass as they are
    local function Deep(t)
        if type(t) ~= "table" then return t end
        local c = {}
        for k, v in pairs(t) do c[Deep(k)] = Deep(v) end
        return c
    end
    local function Same(a, b, path)
        if type(a) ~= type(b) then error("CheckSaved changed " .. path, 2) end
        if type(a) ~= "table" then
            if a ~= b then error("CheckSaved changed " .. path .. ": " .. tostring(a) .. " -> " .. tostring(b), 2) end
            return
        end
        for k, v in pairs(a) do Same(v, b[k], path .. "." .. tostring(k)) end
        for k in pairs(b) do if a[k] == nil then error("CheckSaved added " .. path .. "." .. tostring(k), 2) end end
    end
    local before = Deep(BT.db)
    BT:CheckSaved(BT.db)
    Same(before, BT.db, "db")
    local fresh = Deep(BT.DEFAULTS)
    BT:CheckSaved(fresh)
    Same(Deep(BT.DEFAULTS), fresh, "defaults")
    -- Shared and own fonts and sounds only show up after login: an unknown one isn't dropped at load
    local t = { font = "Some Shared Font", critSound = "SOME_SHARED_SOUND", stealthSpot = { x = 1, y = "2" } }
    BT:CheckSaved(t)
    assertEq(t.font .. t.critSound, "Some Shared FontSOME_SHARED_SOUND", "fonts and sounds left for later")
    assertEq(next(t.stealthSpot), nil, "a broken Stealthed spot: back to the usual one")
end)()


step("line kinds: each combat log line's colour says what it was (1.61.0)")
;(function()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    -- (as the game sends them: 8-bit values)
    assertEq(BT:LineKind(0.851, 0.851, 0.851), "swing", "a white hit's line")
    assertEq(BT:LineKind(0.749, 0.549, 1.000), "tick", "a tick's")
    assertEq(BT:LineKind(1.000, 0.851, 0.251), "direct", "a spell's hit")
    assertEq(BT:LineKind(0.549, 0.851, 0.549), "hot", "a heal over time's tick")
    assertEq(BT:LineKind(0.502, 0.502, 0.502), "other", "an event with no colour of its own (mana gained)")
    coloring.SPELL_ENERGIZE = { r = 0.75, g = 0.55, b = 1 }
    BT:ReadKindPalette()
    assertEq(BT:LineKind(0.749, 0.549, 1.000), "other", "a kind another event shares a colour with can't be told")
    coloring.SPELL_ENERGIZE = nil
    mine.settings.lineColorPriority = 1
    BT:ReadKindPalette()
    assertEq(BT:LineKind(0.702, 0.702, 0.702), nil, "lines coloured by who did it: the colour says nothing")
    mine.settings.lineColorPriority = 3
    BT:ReadKindPalette()
    BT.db.debug, BT.recorded = true, {}
    log("|Ky9|k", nil, 0.851, 0.851, 0.851)
    assert(BT.recorded[#BT.recorded]:find("hidden  |Ky9|k color 0.851 0.851 0.851 (swing)", 1, true),
        "/btf debug writes each line's colour and kind")
    BT.db.debug, BT.recorded = false, nil
    -- Naming by kind (off for now: BT.useKinds). A swing's line and Rake's line in Rake's frame,
    -- with only Rake's hit: Rake's (the author's druid, 2026-12-04: the swing's line took it)
    BT.useKinds = true
    clear()
    BT.hiddenSeen, BT.hiddenAt, BT.credits, BT.swings, BT.dots = true, GetTime(), nil, nil, nil
    STATE.unit.kindMob = { enemy = true, guid = "Creature-0-1-2-3-100-0000K1", target = "me" }
    STATE.who.target = "kindMob"
    Advance(2)
    fire("PLAYER_SWING", 2.6, 0)
    log("|Ky10|k", nil, 0.851, 0.851, 0.851)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-kind", 1822)
    log("|Ky11|k", nil, 1.000, 0.851, 0.251)
    fire("UNIT_COMBAT", "target", "WOUND", "", 82, 1)
    assertEq((last("outgoing"):gsub("^|T.-|t ", "")), "Rake 82", "named by kind: Rake's hit takes Rake's line, not the swing's")
    Advance(0.8)
    fire("UNIT_COMBAT", "target", "WOUND", "", 57, 1)
    assertEq((last("outgoing"):gsub("^|T.-|t ", "")), "57", "and the white hit after it takes the swing's")
    BT.useKinds = false
    STATE.who, STATE.unit.kindMob = {}, nil
    BT.dots = nil
    mine.settings, mine.colors = nil, nil
    BT:ReadKindPalette()
    clear()
end)()

step("the combat log file checker reads the game's lines (tests/tools/check_combatlog.lua)")
;(function()
    local CL = dofile("tests/tools/check_combatlog.lua")
    local e = CL.parseLine('12/3/2026 23:11:48.322-5  SPELL_DAMAGE,Player-1-0000000A,"Someone",0x511,0x80000000,'
        .. 'Creature-0-1-2-3-4-0000000B,"A Mob",0x10a48,0x80000000,6787,"Ravage",0x1,477,-1,1,0,0,0,nil,nil,nil')
    assertEq(e and e.kind, "damage", "a spell's hit")
    assertEq(e.spell .. " " .. e.amount .. " " .. e.srcWho, "Ravage 477 you", "its spell, amount and whose")
    assertEq(math.floor(e.t % 60 * 1000 + 0.5), 48322, "its time")
    local tick = CL.parseLine('12/3/2026 23:11:51.322-5  SPELL_PERIODIC_DAMAGE,Player-1-0000000A,"Someone",0x511,'
        .. '0x80000000,Creature-0-1-2-3-4-0000000B,"A Mob",0x10a48,0x80000000,1822,"Rake",0x1,77,-1,1,0,0,0,nil,nil,nil')
    assertEq(tick.periodic, true, "a tick")
    local offset = CL.offset({ { t = 100.0, spellID = 6787 }, { t = 103.0, spellID = 1822 } },
        { { kind = "cast", srcWho = "you", spellID = 6787, t = 5100.02 }, { kind = "cast", srcWho = "you", spellID = 1822, t = 5103.02 } })
    assertEq(math.floor(offset * 100 + 0.5) / 100, 5000.02, "the two clocks lined up by your casts")
end)()

step("a heal over time on you names one heal per beat (Thrill of Adventure, 2026-12-04)")
;(function()
    -- The author's druid in a group, with the game's combat log file: Regrowth took Thrill of
    -- Adventure's first heal in its tick's frame, so Thrill's next four were left unnamed
    clear()
    BT.selfHots, BT.thrill, BT.fought = nil, nil, nil
    STATE.spellNames[774], STATE.spellIcons[774] = "Rejuvenation", 136081
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[774] = true
    BT.iconCache = nil
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-beat", 774)
    Advance(1)
    BT:NoteFought("Creature-beat", GetTime())   -- (the killing blow)
    Advance(2)   -- (3s after the cast: the tick, and Thrill's first heal in the same frame)
    fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
    fire("UNIT_COMBAT", "player", "HEAL", "", 25, 1)
    Advance(0.3)
    local inc = lines("incoming")
    assertEq(inc[#inc - 1], "+30 |T136081:0|t Rejuvenation", "the tick")
    assert(inc[#inc]:find("+25", 1, true) and inc[#inc]:find("Thrill of Adventure", 1, true),
        "the second heal on that beat isn't Rejuvenation's: Thrill's (got " .. tostring(inc[#inc]) .. ")")
    Advance(1.7)
    fire("UNIT_COMBAT", "player", "HEAL", "", 26, 1)
    Advance(0.3)
    assert(last("incoming"):find("Thrill of Adventure", 1, true), "and Thrill's next heal on its beat")
    BT.selfHots, BT.thrill, BT.fought = nil, nil, nil
    STATE.helpful[774] = nil
    clear()
end)()

step("a damage shield's hit ahead of its blow waits for it (Thorns, 2026-12-04)")
;(function()
    -- The author's druid in a group, with the game's combat log file: Thorns answered a blow at
    -- 605.260 and the next at 605.404, a frame later, and that blow showed on him at 606.004
    clear()
    local wasShields, wasMin = BT.buffShields, BT.db.minDamage
    BT.buffShields = { Thorns = { name = "Thorns", id = 9756, school = 8 } }
    BT.recentBlows, BT.sealWait, BT.hiddenSeen = nil, nil, nil
    BT.db.minDamage = 0
    STATE.unit.thornsMob = { enemy = true, guid = "Creature-0-1-2-3-200-0000T1", target = "me" }
    STATE.who.target = "thornsMob"
    BT.db.debug, BT.recorded = true, {}
    local function blow() fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1) end
    local function thorns() fire("UNIT_COMBAT", "target", "WOUND", "", Secret(15), 8) end
    Advance(3)
    blow()
    thorns()
    Advance(0.15)
    thorns()
    local function named()
        local n = 0
        for _, r in ipairs(BT.recorded) do if r:find("shield of Thorns", 1, true) then n = n + 1 end end
        return n
    end
    assertEq(named(), 1, "the first answers the blow just before")
    Advance(0.6)
    blow()
    assertEq(named(), 2, "the second waited for the blow that showed on you after it")
    -- Two in the same frame as the answer: the other is something else's (Sporid Cape, GitHub #25)
    Advance(3)
    BT.recorded = {}
    blow()
    thorns()
    thorns()
    Advance(1.3)
    assertEq(named(), 1, "one blow, one Thorns")
    BT.db.debug, BT.recorded = false, nil
    BT.buffShields, BT.db.minDamage = wasShields, wasMin
    STATE.who, STATE.unit.thornsMob = {}, nil
    BT.recentBlows, BT.sealWait = nil, nil
    clear()
end)()

step("in a group, a swing of yours with no line vouches only for a miss (1.64.0)")
;(function()
    -- The author's druid in a dungeon group, "My actions" coloured by kind, with the game's combat log
    -- file: every swing of his that landed brought a swing-coloured line in the swing's own frame
    -- (418 of 418) and none that missed did (0 of 77). His dodged swing at 91.573 had no line; the
    -- tank's white hit on his target at 92.245 took it and showed as his, then his own miss at 92.336
    -- was dropped (and Shield Slam at 97.252 over his dodge at 97.683, the same way).
    clear()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local sw = BT.LINE_KIND_COLORS.swing
    local wasGroup, wasMin = STATE.group, BT.db.minDamage
    STATE.group = true
    BT.db.minDamage = 0
    BT.swings, BT.swungAt, BT.swingLineSeen, BT.swingHitLine, BT.credits = nil, nil, nil, nil, nil
    BT.hiddenSeen = true
    STATE.unit.swingMob = { enemy = true, guid = "Creature-0-1-2-3-201-0000S1", target = "party1" }
    STATE.who.target = "swingMob"
    BT.db.debug, BT.recorded = true, {}
    local function verdict(what)
        for i = #BT.recorded, 1, -1 do
            local v = BT.recorded[i]:match("target %(hidden amount%): (.+)$")
            if v and not v:match("^waiting") then return v end
        end
    end
    local function settle() Advance(1.4) end
    -- A swing that lands: its line in its frame, the hit shows a little later
    Advance(3)
    fire("PLAYER_SWING", 1.5, 0)
    log("|Ky501|k", nil, sw[1], sw[2], sw[3])
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(30), 1)
    settle()
    assertEq(verdict(), "shown", "your swing with its line: your hit")
    -- A swing with no line (dodged), then the tank's white hit, then your miss
    Advance(1)
    BT.recorded = {}
    fire("PLAYER_SWING", 1.5, 0)
    Advance(0.67)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(80), 1)
    Advance(0.09)
    fire("UNIT_COMBAT", "target", "MISS", "", Secret(0), 1)
    settle()
    local all = {}
    for _, r in ipairs(BT.recorded) do
        local v = r:match("target %(hidden amount%): (.+)$")
        if v and not v:match("^waiting") then all[#all + 1] = v end
    end
    assertEq(#all, 2, "two verdicts: " .. table.concat(all, " / "))
    assertEq(all[1] ~= "shown", true, "the tank's hit after your swing that had no line: not yours (" .. tostring(all[1]) .. ")")
    assertEq(all[2], "shown", "your own miss, 0.09s after it: yours")
    -- Lines not coloured: as before, the swing vouches for the first hit after it
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    Advance(1)
    BT.recorded = {}
    fire("PLAYER_SWING", 1.5, 0)
    Advance(0.67)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(80), 1)
    settle()
    assertEq(verdict(), "shown", "lines not coloured: the hit after your swing, as before")
    BT.db.debug, BT.recorded = false, nil
    STATE.group, BT.db.minDamage = wasGroup, wasMin
    STATE.who, STATE.unit.swingMob = {}, nil
    BT.swings, BT.swungAt, BT.swingLineSeen, BT.swingHitLine, BT.credits = nil, nil, nil, nil, nil
    clear()
end)()

step("a refused cast's SENT keeps where the cast before it went (1.64.0)")
;(function()
    -- The author's resto druid in a dungeon group, with the game's combat log file: Regrowth sent to
    -- a friend under the mouse (r1 751.6), then Rejuvenation sent 0.5s into its cast and refused
    -- (no CAST). The Regrowth landed on the friend at 753.263, and was dropped as "no heal of yours":
    -- the second SENT had wiped where the first one went.
    clear()
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    STATE.who = { target = "mob", party1 = "friend" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo" },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000130", target = "friend", name = "Boss" } }
    STATE.group = true
    BT.sent, BT.sentBy, BT.dest = nil, nil, nil
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    Advance(1)
    STATE.who.mouseover = "party1"
    sent("Friendo", 9750)
    STATE.who.mouseover = nil
    Advance(0.5)
    sent("Somebody", 8910)   -- (refused: no cast follows)
    Advance(1.1)
    BT:CastTo(9750)
    assertEq(BT:HelpedUnit() ~= "player", true, "the Regrowth went to the friend it was sent to")
    BT:CastTo(8910)
    assertEq(BT:HelpedUnit(), "player", "the refused Rejuvenation kept nowhere (target an enemy: on you)")
    -- A new SENT of the same spell that can't be placed forgets the old one
    Advance(1)
    sent("Somebody", 9750)
    Advance(1)
    BT:CastTo(9750)
    assertEq(BT:HelpedUnit(), "player", "a new SENT of that spell to nobody known: not the old friend")
    BT.sent, BT.sentBy, BT.dest = nil, nil, nil
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    clear()
end)()

step("Regrowth on yourself with a friend targeted and the SENT unmatched (1.64.0)")
;(function()
    -- The author's resto druid, the game's combat log file (822.853 in one solo session, 627.622 in another): a friend
    -- targeted, "SENT 9750 to ? (no name match, mouse not on a friend, target a friend)", then the cast
    -- with a heal on him in its frame and a "heal" line; nothing on the friend. Shown as "no cast of
    -- yours with it": the cast was taken to be on the friend.
    clear()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    local function colour(on)
        if on then
            mine.settings = { lineColoring = true, lineColorPriority = 3 }
            mine.colors = { eventColoring = coloring, highlightedEvents = {} }
        else
            mine.settings, mine.colors = settingsWas, colorsWas
        end
        BT:ReadKindPalette()
    end
    local whoWas, unitWas, groupWas = STATE.who, STATE.unit, STATE.group
    STATE.who = { target = "friend", party1 = "friend" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo" } }
    STATE.group = true
    STATE.spellNames[9750], STATE.spellNames[8910] = "Regrowth", "Rejuvenation"
    STATE.helpful = { [9750] = true, [8910] = true }
    BT:RemakeSpellLists()
    BT.sent, BT.sentBy, BT.dest, BT.healCasts, BT.healKinds, BT.friendHeal = nil, nil, nil, nil, nil, nil
    BT.hiddenSeen = true
    local heal, hot = BT.LINE_KIND_COLORS.heal, BT.LINE_KIND_COLORS.hot
    local function verdict()
        for i = #BT.recorded, 1, -1 do
            local v = BT.recorded[i]:match("player heal: (.+)$")
            if v then return v end
        end
    end
    local function cast(onFriend, line)
        BT.db.debug, BT.recorded = true, {}
        Advance(3)
        fire("UNIT_SPELLCAST_SENT", "player", "Somebody", "Cast-s9750", 9750)
        Advance(1.5)
        fire("UNIT_COMBAT", onFriend and "party1" or "player", "HEAL", "", Secret(500), 1)
        if line then log("|Ky414|k", nil, line[1], line[2], line[3]) end
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rg", 9750)
        if onFriend then fire("UNIT_COMBAT", "player", "HEAL", "", Secret(30), 1) end
        Advance(0.6)
        return verdict()
    end
    colour(true)
    assertEq(cast(false, heal), "named Regrowth", "its heal on you, a heal line with it, nothing on the friend: yours")
    assertEq(cast(true, heal) ~= "named Regrowth", true, "the friend healed in that frame: a heal on you then isn't it")
    assertEq(cast(false, hot) ~= "named Regrowth", true, "only a tick's line with it: not the cast's heal")
    assertEq(cast(false, nil) ~= "named Regrowth", true, "no line of yours with it: not yours")
    colour(false)
    assertEq(cast(false, heal) ~= "named Regrowth", true, "lines not coloured: taken to be on the friend, as before")
    BT.db.debug, BT.recorded = false, nil
    STATE.spellNames[9750], STATE.spellNames[8910], STATE.helpful = nil, nil, nil
    BT:RemakeSpellLists()
    BT.sent, BT.sentBy, BT.dest, BT.healCasts, BT.healKinds, BT.friendHeal = nil, nil, nil, nil, nil, nil
    BT.dots, BT.selfHots = nil, nil
    STATE.who, STATE.unit, STATE.group = whoWas, unitWas, groupWas
    clear()
end)()

step("Thrill of Adventure from the kill's line, and by its line's token (1.64.0)")
;(function()
    -- The author's druid sessions, the game's combat log file: Thrill's first heal 1.94-2.10s after the
    -- kill's own line (coloured by kind), 1.20-2.03s after the kill check; two whole chains were
    -- missed, the last hit of his shown 2.84s and 3.04s before the first heal. Its heals carry the
    -- same token (|Ky13|k four times of five).
    clear()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local kill, hot = BT.LINE_KIND_COLORS.kill, BT.LINE_KIND_COLORS.hot
    local groupWas = STATE.group
    STATE.group = false
    BT.thrill, BT.thrillKills, BT.lineTokens, BT.unnamedHeals, BT.fought, BT.healKinds = nil, nil, nil, nil, nil, nil
    BT.selfHots, BT.healCasts = nil, nil
    BT.hiddenSeen = true
    BT.db.debug, BT.recorded = true, {}
    local function heal(token)
        fire("UNIT_COMBAT", "player", "HEAL", "", Secret(29), 1)
        log(token, nil, hot[1], hot[2], hot[3])
        Advance(0.3)
        for i = #BT.recorded, 1, -1 do
            local v = BT.recorded[i]:match("player heal: (.+)$")
            if v then return v end
        end
    end
    local T = "named Thrill of Adventure"
    -- The kill's line, then Thrill's first heal 2.1s later
    Advance(20)
    log("|Ky492|k", nil, kill[1], kill[2], kill[3])
    Advance(2.1)
    assertEq(heal("|Ky450|k"), T, "2.1s after the kill's line: Thrill's first heal")
    Advance(1.7)
    assertEq(heal("|Ky450|k"), T, "and its next, on the beat")
    -- A heal 1s after the kill's line: too soon for Thrill's
    BT.thrill = nil
    Advance(20)
    log("|Ky492|k", nil, kill[1], kill[2], kill[3])
    Advance(1)
    assertEq(heal("|Ky452|k") ~= T, true, "1s after the kill's line: not Thrill's first")
    -- No kill: a heal on you 2.1s after nothing isn't Thrill
    BT.thrill = nil
    Advance(20)
    assertEq(heal("|Ky451|k") ~= T, true, "no kill, no hit of yours: not Thrill")
    -- The kill check's note, the first heal 3.5s after it (out of reach), then a heal 2s later with
    -- the same token: Thrill's, and the beat goes on
    BT.thrill = nil
    Advance(20)
    BT:NoteThrillKill(GetTime(), false)
    Advance(3.5)
    assertEq(heal("|Ky13|k") ~= T, true, "3.5s after the kill: can't be told yet")
    Advance(1.7)
    assertEq(heal("|Ky13|k"), T, "2s later, the same token: Thrill's")
    Advance(1.7)
    assertEq(heal("|Ky485|k"), T, "its next on the beat, whatever its token")
    -- Two heals 2s apart with different tokens: nothing
    BT.thrill = nil
    Advance(20)
    BT:NoteThrillKill(GetTime(), false)
    Advance(3.5)
    heal("|Ky20|k")
    Advance(1.7)
    assertEq(heal("|Ky21|k") ~= T, true, "2s apart, other tokens: not Thrill")
    -- The same token 2s apart with no fight of yours before: nothing
    BT.thrill, BT.thrillKills = nil, nil
    Advance(20)
    heal("|Ky30|k")
    Advance(1.7)
    assertEq(heal("|Ky30|k") ~= T, true, "no fight of yours before: not Thrill")
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    STATE.group = groupWas
    BT.thrill, BT.thrillKills, BT.lineTokens, BT.unnamedHeals, BT.fought, BT.healKinds = nil, nil, nil, nil, nil, nil
    clear()
end)()

step("Bloom: a heal with your heal over time's last tick (1.61.2)")
;(function()
    -- The author's resto druid in a group, with the game's combat log file: Bloom (1328622) heals in
    -- the frame Rejuvenation (12s) or Regrowth (21s) ticks for the last time
    clear()
    BT.selfHots, BT.thrill, BT.fought = nil, nil, nil
    STATE.spellNames[774], STATE.spellIcons[774] = "Rejuvenation", 136081
    STATE.spellNames[1328622] = "Bloom"
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[774] = true
    BT.iconCache = nil
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-bloom", 774)
    for k = 1, 3 do
        Advance(k == 1 and 3 or 2.7)
        fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
        fire("UNIT_COMBAT", "player", "HEAL", "", 40, 1)   -- (someone else's heal, beside a tick that isn't the last)
        Advance(0.3)
        local inc = lines("incoming")
        assertEq(inc[#inc], "+40", "beside tick " .. k .. ": not Bloom")
    end
    Advance(2.7)   -- (12s: the last tick, and Bloom)
    fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
    fire("UNIT_COMBAT", "player", "HEAL", "", 160, 8)
    Advance(0.3)
    local inc = lines("incoming")
    assertEq(inc[#inc - 1], "+30 |T136081:0|t Rejuvenation", "the last tick")
    assert(inc[#inc]:find("+160", 1, true) and inc[#inc]:find("Bloom", 1, true), "and Bloom (got " .. tostring(inc[#inc]) .. ")")
    BT.selfHots = nil
    STATE.helpful[774] = nil
    clear()
end)()

step("Bloom after 15s: Rejuvenation's higher rank lasts longer (1.65.9)")
;(function()
    -- The author's druid at 54, the game's combat log file (2026-12-17): Rejuvenation 9840 ran 15s
    -- every time (160 of 160) and its Bloom came with the 15s tick; 34 Blooms went unnamed
    clear()
    BT.selfHots, BT.thrill, BT.fought = nil, nil, nil
    STATE.spellNames[9840], STATE.spellIcons[9840] = "Rejuvenation", 136081
    STATE.spellNames[1328622] = "Bloom"
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[9840] = true
    BT.iconCache = nil
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-bloom15", 9840)
    for k = 1, 4 do
        Advance(k == 1 and 3 or 2.7)
        fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
        fire("UNIT_COMBAT", "player", "HEAL", "", 40, 1)   -- (someone else's; at 12s too, as this rank lasts 15s)
        Advance(0.3)
        local inc = lines("incoming")
        assertEq(inc[#inc], "+40", "beside tick " .. k .. ": not Bloom")
    end
    Advance(2.7)   -- (15s: the last tick, and Bloom)
    fire("UNIT_COMBAT", "player", "HEAL", "", 30, 8)
    fire("UNIT_COMBAT", "player", "HEAL", "", 160, 8)
    Advance(0.3)
    local inc = lines("incoming")
    assertEq(inc[#inc - 1], "+30 |T136081:0|t Rejuvenation", "the last tick, 15s after the cast")
    assert(inc[#inc]:find("+160", 1, true) and inc[#inc]:find("Bloom", 1, true), "and Bloom (got " .. tostring(inc[#inc]) .. ")")
    BT.selfHots = nil
    STATE.helpful[9840] = nil
    clear()
end)()

step("A heal sent to a player by first name and surname (Forever surnames, 1.65.9)")
;(function()
    -- The author's resto druid in a dungeon, the game's combat log file (2026-12-17): Rejuvenation on
    -- the party member under the mouse while another was targeted was "SENT to ? (no name match)",
    -- so its ticks were looked for on the target and 88 of them (and their Blooms) were dropped.
    -- Forever names a player "First Surname" (Blizzard's NameUtil.lua; UnitName gives the surname
    -- where the realm was). His own casts on himself didn't match either.
    clear()
    local whoWas, unitWas, groupWas, surnameWas = STATE.who, STATE.unit, STATE.group, STATE.surname
    STATE.who = { target = "tank", party1 = "friend", party2 = "tank" }
    STATE.unit = { friend = { guid = "Player-5555-0FRIEND1", name = "Friendo", surname = "Jones" },
        tank = { guid = "Player-5555-0TANK001", name = "Tanko", surname = "Shield" },
        mob = { enemy = true, guid = "Creature-0-1-2-3-4-000131", name = "Winterfall Pathfinder" },
        mob2 = { enemy = true, guid = "Creature-0-1-2-3-4-000132", name = "Winterfall Totemic" } }
    STATE.group = true
    STATE.surname = "Mooak"
    BT.sent, BT.sentBy, BT.dest = nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    local function sent(name, id) fire("UNIT_SPELLCAST_SENT", "player", name, "Cast-s" .. id, id) end
    local function sentLine()
        for i = #BT.recorded, 1, -1 do
            if BT.recorded[i]:find("SENT", 1, true) then return BT.recorded[i] end
        end
    end
    Advance(1)
    STATE.who.mouseover = "party1"
    sent("Friendo Jones", 9840)
    STATE.who.mouseover = nil
    BT:CastTo(9840)
    assertEq(BT:HelpedUnit(), "party1", "Rejuvenation on the friend under the mouse, not on the tank targeted")
    assert(sentLine():find("[sent a name with a space]", 1, true), "the debug line says how the name looked: " .. sentLine())
    Advance(1)
    sent("Me Mooak", 9840)
    BT:CastTo(9840)
    assertEq(BT:HelpedUnit(), "player", "on yourself by your full name, a friend targeted")
    Advance(1)
    sent("Tanko-Shield", 9857)
    BT:CastTo(9857)
    assertEq(BT:HelpedUnit(), "target", "name-surname with a dash: as before")
    -- First name alone (or UnitName giving both in one): a player's first name
    STATE.unit.friend.name, STATE.unit.friend.surname = "Friendo Jones", nil
    Advance(1)
    sent("Friendo", 9840)
    BT:CastTo(9840)
    assertEq(BT:HelpedUnit(), "party1", "by first name")
    assert(sentLine():find("(by first name)", 1, true), "and the debug line says so: " .. sentLine())
    -- Never a mob by its first word
    STATE.who = { target = "mob", mouseover = "mob2" }
    Advance(1)
    sent("Winterfall Scout", 9840)
    assert(sentLine():find("SENT 9840 to ?", 1, true), "a mob sharing the first word isn't it: " .. sentLine())
    BT.db.debug, BT.recorded = false, nil
    BT.sent, BT.sentBy, BT.dest = nil, nil, nil
    STATE.who, STATE.unit, STATE.group, STATE.surname = whoWas, unitWas, groupWas, surnameWas
    clear()
end)()

step("Auto Shot names only a hit with the shot's line (lines coloured by kind, 2026-12-04)")
;(function()
    -- The author's hunter with his pet, with the game's combat log file: the pet's blow at 808.411
    -- took Auto Shot's name, and the shot with its line landed at 808.488
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    STATE.unit.shotMob = { enemy = true, guid = "shot-mob" }
    BT.flying = { { name = "Auto Shot", id = 75, key = "shot-mob", at = GetTime() - 0.4, school = 1, auto = true } }
    BT.shotLineAt = nil
    local h = { unit = "shotMob", key = "shot-mob", kind = "damage", action = "WOUND", flag = "", school = 1, time = GetTime() }
    assertEq(BT:FlightFor(h), nil, "the pet's blow, no shot's line with it: not the shot's")
    log("|Ky57|k", nil, 0.902, 0.702, 0.451)   -- (the shot's line, as the game sends it)
    local line = BT.shotLineAt
    h.time = line
    assertEq(BT:FlightFor(h) ~= nil, true, "the hit with the shot's line is")
    h.time = line + 0.02
    assertEq(BT:FlightFor(h) ~= nil, true, "its line a frame before: still")
    h.time = line + 0.10
    assertEq(BT:FlightFor(h) ~= nil, true, "0.10s after (the killing shot's): still")
    h.time = line + 0.17
    assertEq(BT:FlightFor(h), nil, "a hit 0.17s after the line isn't")
    h.time = line + 0.02
    BT:Landed(BT.flying[1], 1, h)
    BT.flying = { { name = "Auto Shot", id = 75, key = "shot-mob", at = line - 0.4, school = 1, auto = true } }
    h.time = line + 0.08
    assertEq(BT:FlightFor(h), nil, "its line named that shot: not another hit (a pet's blow 0.095s after)")
    h.time = line + 0.02
    mine.settings, mine.colors = nil, nil
    BT:ReadKindPalette()
    assertEq(BT:FlightFor(h) ~= nil, true, "lines not coloured: as before")
    BT.flying, BT.shotLineAt, STATE.unit.shotMob = nil, nil, nil
    clear()
end)()

step("/btf share: the recorded lines packed into one string for a Share data issue (1.65.0)");
(function()
    local E = C_EncodingUtil
    local function Unpack(share)
        local body = share:match("^!BattleText:1!\n(.-)\n!End:BattleText:1!$")
        assert(body, "header and footer: " .. share:sub(1, 40))
        return E.DecompressString(E.DecodeBase64(body)), body
    end
    local debugWas, recordedWas = BT.db.debug, BT.recorded
    local classWas, levelWas = STATE.class, STATE.level
    STATE.class, STATE.level = "DRUID", 20
    BT.db.debug = true
    -- A short session: everything fits
    BT.recorded = { " 100.000  CAST 5221 Shred", " 100.250  UNIT_COMBAT target WOUND  (hidden amount) school 1",
        "   100.250    target (hidden amount): cast of Shred" }
    local share, kept, total = BT:BuildShare()
    assertEq(kept, 3, "every line kept")
    assertEq(total, 3, "of three")
    local text, body = Unpack(share)
    for row in body:gmatch("[^\n]+") do assert(#row <= BT.SHARE_WIDTH, "rows of at most 80 letters") end
    assert(text:find("^# BattleText share 1\n"), "the text starts with its own header")
    assert(text:find("# DRUID level 20", 1, true), "your class and level")
    assert(text:find("language enUS", 1, true), "the game's language")
    assert(text:find("# Combat Log filter: ", 1, true), "the Combat Log filter")
    assert(text:find("# 3 of 3 lines", 1, true), "how many lines")
    local header = text:match("^(.-)\n%s*%d+%.%d+  ")
    assert(header and not header:find(UnitName("player"), 1, true), "no character name")
    assert(text:find(" 100.000  CAST 5221 Shred\n 100.250  UNIT_COMBAT", 1, true), "then the lines as /btf copy has them")
    assert(text:find("cast of Shred\n$"), "the newest last")
    -- A long session: only the newest lines that fit, from a pause between fights
    local long = {}
    local t = 0
    for i = 1, 4000 do
        t = t + (i == 3500 and 12 or 0.05)   -- (a 12s pause before line 3500)
        long[i] = ("%8.3f  UNIT_COMBAT nameplate%d WOUND  (hidden amount) school 1 line %d"):format(t % 1000, i % 5, i)
    end
    BT.recorded = long
    share, kept, total = BT:BuildShare()
    assertEq(total, 4000, "all 4000 lines looked at")
    assert(#share <= BT.SHARE_MOST, "the string fits a GitHub issue: " .. #share)
    assert(kept < 4000 and kept > 300, "fewer lines kept: " .. tostring(kept))
    text = Unpack(share)
    assert(text:find("line 4000\n$"), "the newest line is in")
    assertEq(kept, 4000 - 3500 + 1, "it starts right after the pause")
    assert(text:find("# DRUID", 1, true) and text:find("\n%s*%d+%.%d+  UNIT_COMBAT nameplate%d WOUND  %(hidden amount%) school 1 line 3500\n"),
        "with the line after the pause first")
    assert(text:find(("# %d of 4000 lines"):format(kept), 1, true), "and the header says how many")
    -- Mutation guard: the size really is checked
    local most = BT.SHARE_MOST
    BT.SHARE_MOST = 5000
    share = BT:BuildShare()
    assert(#share <= 5000, "a smaller limit is kept too: " .. #share)
    BT.SHARE_MOST = most
    -- The decoder tool reads it back (when Python is here)
    local py = io.popen("python3 -c 'import zlib' 2>/dev/null && echo yes")
    local hasPy = py and py:read("*a"):find("yes")
    if py then py:close() end
    if hasPy then
        BT.recorded = { " 200.000  CAST 1079 Rip", " 200.010  hidden  ||Ky7||k" }
        share = BT:BuildShare()
        local path = os.tmpname()
        local f = assert(io.open(path, "w"))
        f:write("### Your data\n\n```text\n" .. share .. "\n```\n\n### Your class\n\nDruid\n")
        f:close()
        local p = io.popen("python3 " .. ADDON_DIR .. "/tests/tools/decode_share.py " .. path)
        local out = p:read("*a")
        p:close()
        os.remove(path)
        assert(out:find("^# BattleText share 1\n"), "decode_share.py unpacks an issue's text: " .. out:sub(1, 60))
        assert(out:find(" 200.000  CAST 1079 Rip\n 200.010  hidden  ||Ky7||k\n", 1, true), "line for line")
    else
        print("(no python3: decode_share.py not checked)")
    end
    -- /btf share opens it to copy, and says where to paste it
    BT.recorded = { " 300.000  CAST 5221 Shred" }
    local said = #LOG
    SlashCmdList.BATTLETEXTFOREVER("share")
    local w = BT.copyWindow
    assertEq(w:IsShown(), true, "/btf share opens the window")
    assertEq(w.edit:GetText(), BT.SHARE_URL, "step 1: the form's address, to copy (chat can't be clicked)")
    assert(w.title:GetText():find("Step 1 of 2", 1, true), "it says step 1")
    assertEq(w.action:IsShown(), true, "with an OK button")
    assertEq(w.action:GetText(), "OK", "named OK")
    assertEq(w.positions:IsShown(), false, "and no Positions too switch")
    assert(LOG[#LOG] and #LOG > said and LOG[#LOG]:find("lines are packed", 1, true), "a line in chat")
    w.action.__scripts.OnClick(w.action)
    assertEq(w:IsShown(), true, "OK: the window stays")
    assert(w.edit:GetText():find("^!BattleText:1!\n"), "step 2: the string in it")
    assert(w.title:GetText():find("Step 2 of 2", 1, true), "it says step 2")
    assertEq(w.action:IsShown(), false, "no button now")
    BT:OpenShareWindow("import")
    assertEq(w.action:GetText(), "Import", "Import settings still has its own button")
    assertEq(w.positions:IsShown(), true, "with Positions too")
    w:Hide()
    -- Nothing recorded, or a game that can't pack: says so, no error
    BT.recorded = {}
    SlashCmdList.BATTLETEXTFOREVER("share")
    assert(BT.copyWindow.edit:GetText():find("Nothing recorded yet", 1, true), "nothing recorded yet")
    BT.db.debug = false
    SlashCmdList.BATTLETEXTFOREVER("share")
    assert(BT.copyWindow.edit:GetText():find("Recording is off", 1, true), "recording turned off")
    BT.copyWindow:Hide()
    BT.db.debug = true
    local compress = E.CompressString
    E.CompressString = nil
    BT.recorded = { " 300.000  CAST 5221 Shred" }
    said = #LOG
    SlashCmdList.BATTLETEXTFOREVER("share")
    assert(#LOG > said and LOG[#LOG]:find("can't pack", 1, true), "a game without C_EncodingUtil: a line in chat")
    E.CompressString = compress

    -- The issue form the link opens
    local form = read_file(ADDON_DIR .. "/.github/ISSUE_TEMPLATE/share_data.yml")
    assert(BT.SHARE_URL:find("template=share_data.yml$"), "the link names the form")
    assert(form:find("name: Share data", 1, true) and form:find("render: text", 1, true), "the form has a box for the data")
    local wrongBox = form:match("id: wrong\n(.-)\n  %- type:")
    assert(wrongBox and wrongBox:find("required: true", 1, true), "the form asks what looked wrong, and it must be filled in")
    assert(form:find("id: combatlog_attached", 1, true) and form:find("`/combatlog`", 1, true),
        "the form asks for the game's combat log file and says how to start it")

    -- Asked for, after a fight: once a week at most, only with enough lines, and the switch turns it off
    local lines = {}
    for i = 1, BT.SHARE_READY do lines[i] = (" %7.3f  SWING 0"):format(i % 1000) end
    BT.recorded = lines
    BT.sharedThisSession = nil
    BattleTextForeverDB.shareAskedAt = nil
    STATE.clock = 1765400000
    local function asked()
        local before = #LOG
        fire("PLAYER_REGEN_ENABLED")
        for i = before + 1, #LOG do
            if LOG[i]:find("combat lines recorded", 1, true) then return true end
        end
        return false
    end
    BT.recorded = { " 1.000  SWING 0" }
    assertEq(asked(), false, "not with only a few lines")
    BT.recorded = lines
    assertEq(asked(), true, "asked after a fight with enough lines")
    assertEq(asked(), false, "not again after the next fight")
    STATE.clock = STATE.clock + 6 * 24 * 3600
    assertEq(asked(), false, "nor six days later")
    STATE.clock = STATE.clock + 24 * 3600
    assertEq(asked(), true, "a week later, again")
    STATE.clock = STATE.clock + 8 * 24 * 3600
    BT.db.shareReminder = false
    assertEq(asked(), false, "never with Ask me to share data off")
    BT.db.shareReminder = true
    BT.sharedThisSession = true
    assertEq(asked(), false, "nor after you shared this session")
    BT.sharedThisSession = nil
    BT.db.debug = false
    assertEq(asked(), false, "nor with recording off")
    BT.db.debug = true
    -- /btf share test: the line now, the week's count untouched
    local askedAt = BattleTextForeverDB.shareAskedAt
    said = #LOG
    SlashCmdList.BATTLETEXTFOREVER("share test")
    assert(#LOG > said and LOG[#LOG]:find("combat lines recorded", 1, true), "/btf share test shows the line")
    assertEq(BattleTextForeverDB.shareAskedAt, askedAt, "and doesn't count as this week's")
    assertEq(BT.copyWindow:IsShown(), false, "(and doesn't open the share window)")
    STATE.clock = nil
    assertEq(BT.db.shareReminder, true, "Ask me to share data is on to start with")
    assertEq(ns.S.DEFAULTS.debug, true, "recording is on to start with")

    -- Recording is on for saves from before 1.65.0 too (once: /btf debug can turn it off)
    local old = { debug = false, fontSize = 20 }
    BT:MoveOldSettings(old)
    assertEq(old.debug, true, "an old save records")
    old.debug = false
    BT:MoveOldSettings(old)
    assertEq(old.debug, false, "and stays off once turned off")
    local fresh = {}
    BT:MoveOldSettings(fresh)
    assertEq(fresh.debug, nil, "a new install gets the default")
    assertEq(fresh.critsAbove, nil, "(still a new install for Crits above their area)")
    BT.db.debug, BT.recorded = debugWas, recordedWas
    STATE.class, STATE.level = classWas, levelWas
    clear()
end)()

step("a cast that never hurts or heals names no hit (GitHub #95, #98, #100, #102, #104, #105, #107: shared data; Frenzied Regeneration)")
-- The frame's one cast named any hit after it. In players' shares: a killing swing's late hit
-- on a dead mob named Prowl (#98), Thorns' Nature hit named Demoralizing Roar (#100), someone's
-- Fire hit named Healing Potion and a party heal named Dire Bear Form (#95), Rend's ticks named
-- Demoralizing Shout (#102, warrior). Replays of all the
-- shares change only those hits. A potion still names its own heal on you.
;(function()
    freshFight()
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    for id, name in pairs({ [5215] = "Prowl", [99] = "Demoralizing Roar", [768] = "Cat Form", [9634] = "Dire Bear Form",
            [4042] = "Healing Potion", [1082] = "Claw", [1160] = "Demoralizing Shout" }) do STATE.spellNames[id] = name end
    BT.castCanDo = nil
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-nohit", id) end
    local function wound(amount, school) fire("UNIT_COMBAT", "target", "WOUND", "", amount, school or 1) end
    for _, c in ipairs({ { 5215, 1, "Prowl" }, { 99, 8, "Demoralizing Roar" }, { 768, 1, "Cat Form" },
            { 9634, 1, "Dire Bear Form" }, { 4042, 4, "Healing Potion" }, { 1160, 1, "Demoralizing Shout" } }) do
        Advance(3)
        cast(c[1])
        wound(31, c[2])
        local shown = table.concat(lines("outgoing"), " / ")
        assert(not shown:find(c[3], 1, true), c[3] .. " names no hit: " .. shown)
    end
    Advance(3)
    cast(1082)
    wound(40)
    assertEq(last("outgoing"), "Claw 40", "a cast that hurts still names its hit")
    clear()

    -- #104 (warrior): a white hit in Taunt's frame named Taunt, and a party member's group heal on
    -- three of the party named Sunder Armor. #105 (priest): a Shadow Word: Pain tick named Greater
    -- Heal. #107 (hunter): a dodge named Hunter's Mark, a pet's hit named Aspect of the Hawk.
    for id, name in pairs({ [355] = "Taunt", [1130] = "Hunter's Mark", [13165] = "Aspect of the Hawk",
            [2060] = "Greater Heal", [7386] = "Sunder Armor", [1322605] = "Shifting Power",
            [988] = "Dispel Magic", [19574] = "Bestial Wrath", [3045] = "Rapid Fire", [19577] = "Intimidation" }) do
        STATE.spellNames[id] = name
    end
    BT.castCanDo = nil
    local function every()
        local all = {}
        for _, area in ipairs({ "outgoing", "heal", "incoming" }) do
            for _, t in ipairs(lines(area)) do all[#all + 1] = t end
        end
        return table.concat(all, " / ")
    end
    for _, c in ipairs({ { 355, "WOUND", "Taunt" }, { 1130, "DODGE", "Hunter's Mark" },
            { 13165, "WOUND", "Aspect of the Hawk" }, { 2060, "WOUND", "Greater Heal", 32 },
            { 1322605, "WOUND", "Shifting Power" }, { 988, "WOUND", "Dispel Magic", 32 },
            { 19574, "WOUND", "Bestial Wrath" }, { 3045, "WOUND", "Rapid Fire" }, { 19577, "DODGE", "Intimidation" } }) do
        Advance(3)
        cast(c[1])
        fire("UNIT_COMBAT", "target", c[2], "", c[2] == "WOUND" and 31 or 0, c[4] or 1)
        local shown = every()
        assert(not shown:find(c[3], 1, true), c[3] .. " names no hit: " .. shown)
    end
    -- (in a group, with the lines coming and food eaten lately, as in the share: a heal of yours can be going)
    Advance(3)
    STATE.group = true
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[435] = true
    hidden(92)
    cast(435)
    Advance(3)
    BT.db.debug, BT.recorded = true, {}
    cast(7386)
    fire("UNIT_COMBAT", "party1", "HEAL", "CRITICAL", Secret(120), 1)
    fire("UNIT_COMBAT", "party2", "HEAL", "", Secret(121), 1)
    BT:FlushHits(true)
    local said = table.concat(BT.recorded, " / ")
    assert(said:find("party1 (hidden amount):", 1, true), "(the heals were worked out: " .. said .. ")")
    assert(not said:find("cast of Sunder Armor", 1, true), "Sunder Armor names no heal: " .. said)
    BT.db.debug, BT.recorded = false, nil
    STATE.group, STATE.helpful[435] = false, nil
    Advance(3)
    cast(7386)
    fire("UNIT_COMBAT", "target", "DODGE", "", 0, 1)
    assert(every():find("Sunder Armor", 1, true), "Sunder Armor still names its own miss: " .. every())
    clear()
    -- Greater Heal still names its heal on a party member
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[2060] = true
    Advance(3)
    hidden(91)
    cast(2060)
    fire("UNIT_COMBAT", "party1", "HEAL", "", 300, 2)
    assert(every():find("Greater Heal", 1, true), "Greater Heal still names its heal: " .. every())
    STATE.helpful[2060] = nil
    clear()
    -- Frenzied Regeneration (the author's bear, 2026-12-12, with the game's combat log file): a heal on
    -- him every second after the cast, nine in all, up to 0.09s off the beat. They showed unnamed.
    STATE.spellNames[22842] = "Frenzied Regeneration"
    BT.selfHots, BT.thrill, BT.fought, BT.healCasts, BT.frenzied = nil, nil, nil, nil, nil
    Advance(3)
    BT.db.debug, BT.recorded = true, {}
    cast(22842)
    local function healOnYou(wait)
        Advance(wait)
        local from = #BT.recorded
        fire("UNIT_COMBAT", "player", "HEAL", "", Secret(40), 1)
        Advance(0.3)
        for i = from + 1, #BT.recorded do
            if BT.recorded[i]:find("player heal: named Frenzied Regeneration", 1, true) then return true end
        end
        return false
    end
    local named, castAt = 0, GetTime()
    for _, at in ipairs({ 1, 2, 3, 4, 4.9, 6, 7.05, 8, 8.95 }) do
        if healOnYou(castAt + at - GetTime()) then named = named + 1 end
    end
    assertEq(named, 9, "Frenzied Regeneration's nine heals are named")
    BT.frenzied = nil
    Advance(1)
    cast(22842)
    castAt = GetTime()
    assertEq(healOnYou(0.5), false, "a heal off its beat isn't Frenzied Regeneration's")
    assertEq(healOnYou(castAt + 2 - GetTime()), true, "the next on its beat is")
    local from = #BT.recorded
    Advance(castAt + 3 - GetTime())
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(40), 1)
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(41), 1)
    Advance(0.3)
    local twice = 0
    for i = from + 1, #BT.recorded do
        if BT.recorded[i]:find("named Frenzied Regeneration", 1, true) then twice = twice + 1 end
    end
    assertEq(twice, 1, "one heal a beat")
    assertEq(healOnYou(castAt + 11 - GetTime()), false, "nor after it ends")
    BT.db.debug, BT.recorded, BT.frenzied = false, nil, nil
    clear()
end)()

step("more casts that never hurt or heal name no hit; Lightning Bolt names no heal (GitHub #128, #130, #132, #133: shared data)")
-- #133 (warrior): Rend ticks named Battle Shout, Berserker Stance, Bloodrage and Disarm, a Holy hit
-- Shield Block. #132 (paladin): party heals named Summon Charger and Cleanse. #130 (mage): a Shadow hit
-- named Presence of Mind, a heal on a mob Food. #128 (shaman): party heals named Lightning Bolt.
;(function()
    freshFight()
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    local list = { { 6673, "Battle Shout", "WOUND", 1 }, { 2458, "Berserker Stance", "WOUND", 1 },
        { 2687, "Bloodrage", "WOUND", 1 }, { 676, "Disarm", "WOUND", 1 }, { 2565, "Shield Block", "WOUND", 2 },
        { 1279399, "Summon Charger", "WOUND", 2 }, { 4987, "Cleanse", "WOUND", 2 },
        { 12043, "Presence of Mind", "WOUND", 32 }, { 433, "Food", "WOUND", 1 } }
    for _, c in ipairs(list) do STATE.spellNames[c[1]] = c[2] end
    STATE.spellNames[403] = "Lightning Bolt"
    BT.castCanDo = nil
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-nohit2", id) end
    local function every()
        local all = {}
        for _, area in ipairs({ "outgoing", "heal", "incoming" }) do
            for _, t in ipairs(lines(area)) do all[#all + 1] = t end
        end
        return table.concat(all, " / ")
    end
    for _, c in ipairs(list) do
        Advance(3)
        cast(c[1])
        fire("UNIT_COMBAT", "target", c[3], "", 31, c[4])
        local shown = every()
        assert(not shown:find(c[2], 1, true), c[2] .. " names no hit: " .. shown)
    end
    clear()
    -- Lightning Bolt: a party heal in its frame isn't its own
    Advance(3)
    STATE.group = true
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[435] = true
    hidden(93)
    cast(435)
    Advance(3)
    BT.db.debug, BT.recorded = true, {}
    cast(403)
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(120), 1)
    BT:FlushHits(true)
    local said = table.concat(BT.recorded, " / ")
    assert(said:find("party1 (hidden amount):", 1, true), "(the heal was worked out: " .. said .. ")")
    assert(not said:find("cast of Lightning Bolt", 1, true), "Lightning Bolt names no heal: " .. said)
    BT.db.debug, BT.recorded = false, nil
    STATE.group, STATE.helpful[435] = false, nil
    clear()
    -- and still names its own Nature hit
    Advance(3)
    hidden(94)
    cast(403)
    fire("UNIT_COMBAT", "target", "WOUND", "", 55, 8)
    assert(every():find("Lightning Bolt", 1, true), "Lightning Bolt still names its hit: " .. every())
    clear()
end)()


step("Vampiric Embrace's heals on the party and on you are named (GitHub #129: shared data)")
-- GitHub #129 (a shadow priest in a group, "My actions" coloured by kind): with Vampiric Embrace on, his
-- Shadow damage healed the party and him, each heal with a heal line of his. About 500 showed unnamed or
-- were dropped as someone else's, and 7 were named Mind Flay (cast in their frame). Replayed, the share
-- names 218 party heals and 105 on him; ~200 other players' hits that took those lines no longer show.
;(function()
    freshFight()
    STATE.class = "PRIEST"
    STATE.group = true
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    STATE.spellNames[15286], STATE.spellNames[15407] = "Vampiric Embrace", "Mind Flay"
    BT:RemakeSpellLists()
    BT.castCanDo, BT.embraceAt = nil, nil
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local heal = BT.LINE_KIND_COLORS.heal
    local n = 400
    local function healLine() n = n + 1 return log("|Ky" .. n .. "|k", nil, heal[1], heal[2], heal[3]) end
    BT.db.debug = true
    local function said(from)
        local t = {}
        for i = from + 1, #BT.recorded do t[#t + 1] = BT.recorded[i] end
        return table.concat(t, " / ")
    end
    BT.recorded = {}
    -- before any Vampiric Embrace: a heal on the party with a line of yours isn't named so
    Advance(3)
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(30), 1)
    healLine()
    Advance(0.5)
    assert(not said(0):find("Vampiric Embrace", 1, true), "no Vampiric Embrace yet: " .. said(0))
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ve", 15286)
    -- on: the party's heals with your lines, and yours, are its
    Advance(3)
    local from = #BT.recorded
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    healLine()
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(10), 1)
    healLine()
    fire("UNIT_COMBAT", "party2", "HEAL", "", Secret(10), 1)
    healLine()
    Advance(0.5)
    local got = said(from)
    assert(got:find("party1 (hidden amount): proc of Vampiric Embrace", 1, true), "party1's heal named: " .. got)
    assert(got:find("party2 (hidden amount): proc of Vampiric Embrace", 1, true), "party2's heal named: " .. got)
    assert(got:find("player heal: named Vampiric Embrace", 1, true), "the heal on you named: " .. got)
    -- in Mind Flay's cast frame, a heal on the party isn't Mind Flay's
    Advance(3)
    from = #BT.recorded
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-mf", 15407)
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(10), 1)
    healLine()
    Advance(0.5)
    got = said(from)
    assert(got:find("party1 (hidden amount):", 1, true), "(worked out: " .. got .. ")")
    assert(not got:find("cast of Mind Flay", 1, true), "Mind Flay names no heal: " .. got)
    -- a heal on the party with no line of yours is someone else's
    Advance(3)
    from = #BT.recorded
    fire("UNIT_COMBAT", "party3", "HEAL", "", Secret(10), 1)
    Advance(0.5)
    assert(not said(from):find("Vampiric Embrace", 1, true), "no line of yours: not yours: " .. said(from))
    -- nor on you with no heal line in its frame
    from = #BT.recorded
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(10), 1)
    Advance(0.5)
    assert(not said(from):find("Vampiric Embrace", 1, true), "on you, no heal line: not its: " .. said(from))
    -- and once it can be over (a minute), it names nothing
    Advance(60)
    from = #BT.recorded
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(10), 1)
    healLine()
    Advance(0.5)
    assert(not said(from):find("Vampiric Embrace", 1, true), "a minute on: over: " .. said(from))
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    STATE.group, BT.embraceAt, BT.castCanDo = false, nil, nil
    STATE.who = {}
    clear()
end)()

step("Siphon Life's heal on you is named (GitHub #190: a warlock's share)")
-- GitHub #190 (a warlock in a group, "My actions" coloured by kind): each Siphon Life tick on the mob
-- heals him too, in the same frame, with a heal line of his. 232 of those heals showed with no name.
;(function()
    freshFight()
    STATE.class = "WARLOCK"
    STATE.group = true
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    STATE.spellNames[18265] = "Siphon Life"
    BT:RemakeSpellLists()
    BT.siphonAt, BT.shadowHits = nil, nil
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local n = 600
    local function line(kind)
        local c = BT.LINE_KIND_COLORS[kind]
        n = n + 1
        return log("|Ky" .. n .. "|k", nil, c[1], c[2], c[3])
    end
    BT.db.debug = true
    local function said(from)
        local t = {}
        for i = from + 1, #BT.recorded do t[#t + 1] = BT.recorded[i] end
        return table.concat(t, " / ")
    end
    BT.recorded = {}
    -- before any Siphon Life: a heal on you with a heal line beside your Shadow hit isn't named so
    Advance(3)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.5)
    assert(not said(0):find("player heal: named Siphon Life", 1, true), "no Siphon Life yet: " .. said(0))
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sl", 18265)
    -- its tick, with the heal on you in the same frame
    Advance(3)
    local from = #BT.recorded
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.5)
    local got = said(from)
    assert(got:find("player heal: named Siphon Life", 1, true), "the heal on you named: " .. got)
    -- another Shadow tick 0.1s after it, before the heal is looked at: still named
    Advance(3)
    from = #BT.recorded
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.1)
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    Advance(0.5)
    got = said(from)
    assert(got:find("player heal: named Siphon Life", 1, true), "a tick right after: still named: " .. got)
    -- a heal on you with no Shadow hit of yours in its frame isn't its
    Advance(1)
    from = #BT.recorded
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.5)
    assert(not said(from):find("named Siphon Life", 1, true), "no Shadow hit: not its: " .. said(from))
    -- nor one with no heal line of yours (a healer's)
    Advance(1)
    from = #BT.recorded
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    Advance(0.5)
    assert(not said(from):find("named Siphon Life", 1, true), "no heal line: not its: " .. said(from))
    -- and once it can be over, it names nothing
    Advance(35)
    from = #BT.recorded
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(40), 32)
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.5)
    assert(not said(from):find("named Siphon Life", 1, true), "over: " .. said(from))
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    STATE.group, BT.siphonAt, BT.shadowHits = false, nil, nil
    STATE.who = {}
    clear()
end)()

step("Dots on a mob with no GUID keep their names after you switch target (GitHub #190)")
-- GitHub #190 (a warlock in Zul'Farrak with the game's combat log file): the game hid every mob's GUID,
-- so a mob was known only as "target". Once he switched target, every tick of his on the old mob (118
-- of them) showed with no name; the file said each was his Bane of Agony, Corruption or Siphon Life.
-- Also there: a Siphon Life heal whose frame had only the tick's line (no hit for the mob), and Death
-- Coil (its hit named a Wrack tick, its heal Siphon Life).
;(function()
    freshFight()
    STATE.class = "WARLOCK"
    STATE.group = true
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, target = "me" }
    STATE.unit.mobB = { enemy = true, target = "me" }
    STATE.spellNames[172], STATE.spellNames[18265], STATE.spellNames[6789] = "Corruption", "Siphon Life", "Death Coil"
    BT:RemakeSpellLists()
    BT.siphonAt, BT.shadowHits, BT.coilHitAt, BT.dots = nil, nil, nil, nil
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    local n = 700
    local function line(kind)
        local c = BT.LINE_KIND_COLORS[kind]
        n = n + 1
        return log("|Ky" .. n .. "|k", nil, c[1], c[2], c[3])
    end
    BT.db.debug = true
    local function said(from)
        local t = {}
        for i = from + 1, #BT.recorded do t[#t + 1] = BT.recorded[i] end
        return table.concat(t, " / ")
    end
    BT.recorded = {}
    Advance(1)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-co", 172)
    Advance(0.5)
    -- you switch to another mob; the first one is now only nameplate1
    STATE.who.target = "mobB"
    fire("PLAYER_TARGET_CHANGED")
    Advance(2.5)
    local from = #BT.recorded
    fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(40), 32)
    line("tick")
    Advance(0.5)
    local got = said(from)
    assert(got:find("nameplate1 (hidden amount): tick of Corruption", 1, true), "its tick is named: " .. got)
    -- nor one 0.12s off its beat (another mob's Shadow hit: a tick keeps to its beat closely)
    Advance(2.62)
    from = #BT.recorded
    fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(40), 32)
    line("tick")
    Advance(0.5)
    assert(not said(from):find("tick of Corruption", 1, true), "0.12s off: not its tick: " .. said(from))
    -- a Shadow hit there off its beat isn't its tick
    Advance(0.8)
    from = #BT.recorded
    fire("UNIT_COMBAT", "nameplate1", "WOUND", "", Secret(40), 32)
    line("tick")
    Advance(0.5)
    assert(not said(from):find("tick of Corruption", 1, true), "off its beat: not its tick: " .. said(from))
    -- Siphon Life's heal with only its tick's line in the frame (no hit for the mob came)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-sl", 18265)
    Advance(3)
    from = #BT.recorded
    line("tick")
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1)
    line("heal")
    Advance(0.5)
    assert(said(from):find("player heal: named Siphon Life", 1, true), "a tick line only: Siphon Life's heal: " .. said(from))
    -- Death Coil: its hit lands a moment after the cast, and its heal on you with it
    Advance(1)
    from = #BT.recorded
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dc", 6789)
    Advance(0.16)
    line("direct")
    fire("UNIT_COMBAT", "target", "WOUND", "", Secret(300), 32)
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(300), 1)
    line("heal")
    Advance(0.5)
    got = said(from)
    assert(got:find("target (hidden amount): cast of Death Coil", 1, true), "Death Coil's hit named: " .. got)
    assert(got:find("player heal: named Death Coil", 1, true), "and its heal: " .. got)
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    STATE.group, BT.siphonAt, BT.shadowHits, BT.coilHitAt, BT.dots = false, nil, nil, nil, nil
    STATE.who = {}
    clear()
end)()

step("Frenzied Regeneration's heals on you (the author's bear, a real fight)")
-- tests/real_fight27.txt (1.65.3, the author's bear alone, /btf debug, "My actions" coloured by kind).
-- The game's own combat log file of that fight: Frenzied Regeneration cast at 745.992, then nine heals
-- on him (SPELL_HEAL) a second apart, each with its "heal" line. In 1.65.5 all nine showed with no name.
;(function()
    freshFight()
    STATE.class = "DRUID"
    local namesBefore = {}
    for id, name in pairs({ [22842] = "Frenzied Regeneration", [1824] = "Rake", [9745] = "Maul", [9754] = "Swipe",
            [9747] = "Demoralizing Roar", [5229] = "Enrage", [9634] = "Dire Bear Form" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT:RemakeSpellLists()
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    BT.selfHots, BT.thrill, BT.fought, BT.healCasts, BT.healKinds, BT.frenzied = nil, nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    replay("real_fight27.txt")
    local named, other = 0, 0
    for _, r in ipairs(BT.recorded) do
        if r:find("player heal: named Frenzied Regeneration", 1, true) then named = named + 1
        elseif r:find("player heal:", 1, true) then other = other + 1 end
    end
    assertEq(named, 9, "Frenzied Regeneration's nine heals named (in 1.65.5: no cast of yours)")
    assertEq(other, 0, "no other heal on you here")
    BT.db.debug, BT.recorded = false, nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT:RemakeSpellLists()
    BT.healCasts, BT.healKinds, BT.frenzied, BT.thrill, BT.tickLines, BT.dots, BT.swings = nil, nil, nil, nil, nil, nil, nil
    BT.swingLineSeen, BT.swingHitLine, BT.rangedSwings = nil, nil, nil
    BT.flushing = nil   -- (the replay ends with a flush still due: its timer never runs here)
    STATE.who = {}
    clear()
end)()

step("a bandage, Cannibalize, and casts that hit nothing (GitHub #173, #175, #177, #178)")
;(function()
    freshFight()
    STATE.class = "WARRIOR"
    local names = { [746] = "First Aid", [3273] = "First Aid", [20577] = "Cannibalize", [6546] = "Rend",
        [11566] = "Heroic Strike", [1161] = "Challenging Shout", [1850] = "Dash", [1309967] = "Stein ins Gesicht",
        [11555] = "Demoralisierungsruf" }
    local namesBefore = {}
    for id, name in pairs(names) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT:RemakeSpellLists()
    BT.castCanDo = nil
    local function reset()
        BT.selfHots, BT.thrill, BT.fought, BT.healCasts, BT.channelHeal, BT.unnamedHeals, BT.thrillKills = nil, nil, nil, nil, nil, nil, nil
        BT.db.debug, BT.recorded = true, {}
    end
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id) end
    local function heal() fire("UNIT_COMBAT", "player", "HEAL", "", Secret(20), 1) end
    local function named()
        BT:FlushHits(true)
        Advance(1)
        local list = {}
        for _, r in ipairs(BT.recorded) do
            local what = r:match("player heal: (.+)$")
            if what then list[#list + 1] = what:gsub("named ", ""):gsub("no cast of yours with it", "-") end
        end
        return table.concat(list, ", ")
    end
    -- #175 at 493.447: Thrill's heals on 0, 2.1, 4.1, the bandage's on 1, 2, 3, 4 (in 1.68.2 Thrill's beat
    -- latched on to the bandage: it named 1 and 3, and Thrill's own went unnamed)
    reset()
    BT.thrill = { ticks = 1, last = GetTime() - 2 }
    cast(746) heal()
    Advance(1.0) heal()
    Advance(0.963) heal()
    Advance(0.143) heal()
    Advance(0.894) heal()
    Advance(0.99) heal()
    Advance(0.108) heal()
    assertEq(named(), "Thrill of Adventure, First Aid, First Aid, Thrill of Adventure, First Aid, First Aid, Thrill of Adventure",
        "a bandage's heals are First Aid, Thrill of Adventure's stay its own")
    -- Cannibalize: every 2s, five heals, and no more
    reset()
    cast(20577)
    for _ = 1, 6 do Advance(2) heal() end
    assertEq(named(), "Cannibalize, Cannibalize, Cannibalize, Cannibalize, Cannibalize, -", "Cannibalize's five heals")
    -- Off the beat, after a beat that brought nothing, after another cast, or after the channel stopped
    reset()
    cast(20577)
    Advance(1) heal()
    assertEq(named(), "-", "a heal between the beats isn't the channel's")
    reset()
    cast(746)
    Advance(3) heal()
    assertEq(named(), "-", "beats missed: the channel was cut short")
    reset()
    cast(746)
    Advance(1) heal()
    cast(6546)
    Advance(1) heal()
    assertEq(named(), "First Aid, -", "another cast ends it")
    reset()
    cast(746)
    Advance(0.5)
    fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "cast", 746)
    Advance(0.5) heal()
    assertEq(named(), "-", "the channel stopped: nothing more is its")
    reset()
    cast(3273)
    Advance(1) heal()
    assertEq(named(), "-", "opening the First Aid window heals nothing")
    -- What casts can do
    for name, can in pairs({ ["Challenging Shout"] = "none", Dash = "none", ["Stein ins Gesicht"] = "none",
            ["Heroic Strike"] = "harm", Whirlwind = "harm", ["Entangling Roots"] = "harm" }) do
        assertEq(BT:CastCanDo(name), can, name)
    end
    local localeWas = STATE.locale
    STATE.locale = "deDE"
    BT.castCanDo = nil
    assertEq(BT:CastCanDo("Demoralisierungsruf"), "none", "Demoralizing Shout by a higher rank's name")
    STATE.locale = localeWas
    -- #177: the proc in the frame of Heroic Strike no longer takes its name away
    reset()
    freshFight()
    BT.db.debug, BT.recorded = true, {}
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    Advance(3)
    cast(11566) cast(1309967)
    fire("UNIT_COMBAT", "target", "WOUND", "", 90, 1)
    Advance(1)   -- (it waits a moment for Heroic Strike's second part)
    assertEq(last("outgoing"), "Heroic Strike 90", "Heroic Strike keeps its name beside the proc")
    reset()
    BT.db.debug, BT.recorded = false, nil
    STATE.who = {}
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.castCanDo = nil
    BT:RemakeSpellLists()
    clear()
end)()

step("Wrath's Immune on a mob immune to Nature (GitHub #159, a druid's /btf debug)")
-- tests/real_fight28.txt (1.67.0, a druid, /btf debug from GitHub #159): Wrath cast at 605.408, its
-- IMMUNE (school 1, no line: "My actions" sends none for a miss) 1.57s later, after Insect Swarm's own
-- IMMUNE in its cast's frame. Insect Swarm's showed; Wrath's was dropped as "no line of yours with it".
;(function()
    -- (the replay's clock isn't the recording's: the verdicts on the mob, in order)
    local function verdictList(recorded)
        local list = {}
        for _, r in ipairs(recorded) do
            local what = r:match("^%s*[%d%.]+%s+nameplate%d %(hidden amount%): (.+)$")
            if what then list[#list + 1] = what end
        end
        return table.concat(list, " / ")
    end
    freshFight()
    STATE.class, STATE.group = "DRUID", false
    local namesBefore = {}
    for id, name in pairs({ [5180] = "Wrath", [24974] = "Insect Swarm", [8928] = "Moonfire" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.dots = nil, nil, nil
    BT.db.debug, BT.recorded = true, {}
    BT.hiddenSeen = true
    local out = replay("real_fight28.txt")
    assertEq(verdictList(BT.recorded), "cast of Insect Swarm / cast of Wrath / cast of Moonfire",
        "Insect Swarm's Immune, then Wrath's (dropped in 1.67.0), then Moonfire's hit")
    local immunes = 0
    for _, text in ipairs(out) do if text:find("Immune", 1, true) then immunes = immunes + 1 end end
    assertEq(immunes, 2, "both Immunes on screen")
    -- In a group a spell's miss on your mob could be anyone's: it stays unshown there
    freshFight()
    STATE.group = true
    BT.flying, BT.swings, BT.dots = nil, nil, nil
    BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, true
    replay("real_fight28.txt")
    assertEq(verdictList(BT.recorded):find("cast of Wrath", 1, true), nil, "in a group, not taken for Wrath's")
    STATE.group = false
    BT.db.debug, BT.recorded = false, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT:RemakeSpellLists()
    BT.flying, BT.dots, BT.swings = nil, nil, nil
    BT.flushing = nil
    STATE.who = {}
    clear()
end)()

step("a wand's shot, Flametongue Weapon and casts that hurt nothing (GitHub #160, #162)")
-- tests/real_fight29.txt (GitHub #160, an arcane mage's share in a dungeon): Arcane Blast's hit at 760.920
-- came in the frame of Head Scratcher area, a hidden dummy aura cast every 3s: two casts, so the
-- blast's hit went unnamed. real_fight30.txt: the wand's shot line at 1295.559, a party member's white hit
-- 9ms later took it (and showed as a melee hit of yours), the wand's Arcane hit at 1295.611 was dropped.
-- real_fight31.txt (GitHub #162, a level 20 shaman's share in a dungeon): Flametongue Weapon's Fire hit
-- 20-100ms after each swing line, on the 3.2s beat of the Searing Totem (rank 1, 30s) cast at 472.340:
-- they were named Searing Totem, also after the totem was gone (519-526).
;(function()
    local function verdicts(recorded, pattern)
        local list = {}
        for _, r in ipairs(recorded) do
            local t, what = r:match("^%s*([%d%.]+)%s+%S+ %(hidden amount%): (.+)$")
            if what and (not pattern or what:find(pattern)) then list[#list + 1] = what end
        end
        return list
    end
    local function count(list, text)
        local n = 0
        for _, v in ipairs(list) do if v == text then n = n + 1 end end
        return n
    end
    local namesBefore = {}
    for id, name in pairs({ [1239700] = "Arcane Blast", [1253106] = "Head Scratcher area", [10212] = "Arcane Missiles",
            [10274] = "Arcane Missiles", [5019] = "Shoot", [3599] = "Searing Totem", [8052] = "Flame Shock",
            [8045] = "Earth Shock", [408341] = "Fire Nova", [8024] = "Flametongue Weapon" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    local function run(file, class)
        freshFight()
        STATE.class, STATE.group = class, true
        BT.flying, BT.swings, BT.dots, BT.areaOn, BT.imbueSwings, BT.imbue = nil, nil, nil, nil, nil, nil
        BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, true
        replay(file)
        local rec = BT.recorded
        BT.db.debug, BT.recorded = false, nil
        return rec
    end
    local rec = run("real_fight29.txt", "MAGE")
    assertEq(count(verdicts(rec), "cast of Arcane Blast"), 3, "Arcane Blast named in all 3 of its frames, Head Scratcher's too")
    assertEq(count(verdicts(rec), "cast of Head Scratcher area"), 0, "Head Scratcher area names nothing")
    rec = run("real_fight30.txt", "MAGE")
    local list = verdicts(rec)
    assertEq(count(list, "cast of Shoot"), 1, "the wand's Arcane hit is the shot's")
    assertEq(list[#list - 2], "no line of yours with it", "the party member's white hit doesn't take the wand's line")
    rec = run("real_fight31.txt", "SHAMAN")
    list = verdicts(rec)
    assertEq(count(list, "tick of Searing Totem") <= 3, true, "Flametongue's hits aren't Searing Totem's: "
        .. count(list, "tick of Searing Totem"))
    assertEq(count(list, "proc of Flametongue Weapon") >= 8, true, "Flametongue Weapon named after 4 of 6 swings: "
        .. count(list, "proc of Flametongue Weapon"))
    -- Searing Totem lasts by its rank (Wowhead Forever): rank 1 30s, rank 6 55s
    BT.areaOn = nil
    BT:StartArea("Searing Totem", 3599)
    local lasts = BT.areaOn["Searing Totem"].ends - BT.areaOn["Searing Totem"].at
    assertEq(lasts > 29 and lasts < 34, true, "rank 1 Searing Totem lasts 30s: " .. lasts)
    BT.areaOn = nil
    BT:StartArea("Searing Totem", 10438)
    lasts = BT.areaOn["Searing Totem"].ends - BT.areaOn["Searing Totem"].at
    assertEq(lasts > 54 and lasts < 59, true, "rank 6 lasts 55s: " .. lasts)
    STATE.group = false
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    BT.flying, BT.dots, BT.swings, BT.areaOn, BT.imbueSwings, BT.imbue = nil, nil, nil, nil, nil, nil
    BT.flushing = nil
    STATE.who = {}
    clear()
end)()

step("Victory Rush's heal on you is named after it (GitHub #119: shared data)")
-- GitHub #119 (a warrior's share): Victory Rush heals you as it hits, its heal on you in the cast's very
-- frame, just before the cast. It had no name, and in the open world Thrill of Adventure took it
-- (a hit of yours on a mob just before)
;(function()
local vrFought = BT.fought
BT.thrill, BT.fought, BT.healCasts = nil, nil, nil
STATE.spellNames[402927] = "Victory Rush"
BT:NoteFought("Creature-thrill", GetTime())
Advance(1.5)
fire("UNIT_COMBAT", "player", "HEAL", "", 300, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-vr", 402927)
Advance(0.3)
assert(last("incoming"):find("Victory Rush", 1, true), "Victory Rush's heal is named after it, not Thrill of Adventure: " .. tostring(last("incoming")))
-- a heal 1s after it is something else's
Advance(0.7)
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
Advance(0.3)
assert(not last("incoming"):find("Victory Rush", 1, true), "only the heal in its frame is Victory Rush's")
BT.thrill, BT.fought, BT.healCasts = nil, vrFought, nil
clear()
end)()

step("Another player's heal just before Victory Rush keeps no name (GitHub #191: shared data)")
-- GitHub #191 (a warrior healed by a resto druid in a dungeon): a druid's heal on him 0.23s before
-- Victory Rush took its name (each heal waits 0.25s for a cast, and the cast was the closest within
-- 0.3s), so Victory Rush's own heal, in the cast's frame, had none
;(function()
local vrFought = BT.fought
BT.thrill, BT.fought, BT.healCasts = nil, nil, nil
STATE.spellNames[402927] = "Victory Rush"
Advance(1.5)
fire("UNIT_COMBAT", "player", "HEAL", "", 41, 1)
Advance(0.133)
fire("UNIT_COMBAT", "player", "HEAL", "", 42, 1)
Advance(0.092)
fire("UNIT_COMBAT", "player", "HEAL", "", 300, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-vr191", 402927)
Advance(0.3)
local shown = table.concat(lines("incoming"), " / ")
assert(shown:find("+300 ", 1, true) and shown:find("Victory Rush", 1, true), "Victory Rush names its own heal: " .. shown)
assert(not shown:find("+41 [^/]*Victory", 1) and not shown:find("+42 [^/]*Victory", 1), "the druid's heals before it keep no name: " .. shown)
BT.thrill, BT.fought, BT.healCasts = nil, vrFought, nil
clear()
end)()


step("Corpse Eater names its own Shadow hit and heal, and leaves Revenge its name (GitHub #124: shared data)")
-- GitHub #124 (a Human warrior's share): Corpse Eater is cast for you as a hit of yours lands: a Shadow
-- hit on the mob and a heal on you in its cast's very frame. Set off by Revenge, it made two casts in
-- one frame, so nothing was named: Revenge's hit showed as a white hit, the Shadow hit with no name, and
-- the heal had no name (or Thrill of Adventure's, out in the world)
;(function()
local ceFought = BT.fought
freshFight()
BT.thrill, BT.fought, BT.healCasts, BT.procSpells, BT.healsYouToo = nil, nil, nil, nil, nil
STATE.who.target, STATE.who.nameplate1 = "mobCE", "mobCE"
STATE.unit.mobCE = { enemy = true, guid = "Creature-0-1-2-3-124-0000CE", target = "me" }
STATE.spellNames[1299869], STATE.spellNames[11600], STATE.spellNames[23923] = "Corpse Eater", "Revenge", "Shield Slam"
BT:NoteFought("Creature-thrill", GetTime())
Advance(1.5)
-- (Revenge, then the proc, its hit, Revenge's hit, the Shadow hit and the heal on you: one frame)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rev", 11600)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ce", 1299869)
fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 90, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
fire("UNIT_COMBAT", "player", "HEAL", "", 25, 1)
Advance(0.3)
local shown = table.concat(lines("outgoing"), " / ")
assert(shown:find("Revenge 90", 1, true), "Revenge keeps its hit: " .. shown)
assert(shown:find("Corpse Eater 25", 1, true), "the Shadow hit is Corpse Eater's: " .. shown)
assert(last("incoming"):find("Corpse Eater", 1, true), "its heal is named after it, not Thrill of Adventure: " .. tostring(last("incoming")))
clear()
-- On its own, with a swing: only the Shadow hit is its, not the white hit
Advance(3)
fire("PLAYER_SWING", 1.5, 0)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ce", 1299869)
fire("UNIT_COMBAT", "target", "WOUND", "", 40, 1)
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
Advance(0.3)
shown = table.concat(lines("outgoing"), " / ")
assert(not shown:find("Corpse Eater 40", 1, true), "the white hit isn't Corpse Eater's: " .. shown)
assert(shown:find("Corpse Eater 25", 1, true), "the Shadow hit is: " .. shown)
clear()
-- A heal on you just ahead of it in its frame (Thrill of Adventure's beat) isn't its: its heal comes after
Advance(3)
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ce", 1299869)
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
Advance(0.3)
assert(not last("incoming"):find("Corpse Eater", 1, true), "a heal before it isn't its: " .. tostring(last("incoming")))
clear()
-- Nor a heal a moment later, out of its frame
Advance(3)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ce", 1299869)
fire("UNIT_COMBAT", "target", "WOUND", "", 25, 32)
Advance(0.1)
fire("UNIT_COMBAT", "player", "HEAL", "", 20, 1)
Advance(0.3)
assert(not last("incoming"):find("Corpse Eater", 1, true), "a heal out of its frame isn't its: " .. tostring(last("incoming")))
BT.thrill, BT.fought, BT.healCasts = nil, ceFought, nil
STATE.who = {}
clear()
end)()

step("Bloodspiller's Rend ticks every second (GitHub #137: shared data)")
-- An item effect (Wowhead Forever 18200: 25 Physical every 1 sec for 10 sec, can crit). It shares a
-- warrior's Rend's name (3-second beat), so only every third tick was named and the rest showed as
-- plain white hits.
;(function()
    freshFight()
    STATE.who.target, STATE.who.nameplate1 = "mobA", "mobA"
    STATE.unit.mobA = { enemy = true, guid = "Creature-0-1-2-3-100-00000A", target = "me" }
    STATE.spellNames[18200] = "Rend"
    local function hid(n) log("|Ky" .. n .. "|k") end
    Advance(3)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-rend", 18200)
    hid(935)
    for k = 1, 10 do
        Advance(1)
        fire("UNIT_COMBAT", "target", "WOUND", k == 4 and "CRITICAL" or "", 25, 1)
        hid(935 + k)
        BT:FlushHits(true)
        assert(tostring(last("outgoing")):find("Rend 25", 1, true), "tick " .. k .. " is Rend's: " .. tostring(last("outgoing")))
    end
    Advance(1)
    fire("UNIT_COMBAT", "target", "WOUND", "", 26, 1)
    hid(946)
    BT:FlushHits(true)
    assert(not tostring(last("outgoing")):find("Rend", 1, true), "it lasts 10 seconds: a hit a second later isn't a tick: " .. tostring(last("outgoing")))
    STATE.spellNames[18200] = nil
    STATE.who = {}
    clear()
end)()


step("Lightning Bolt's line comes ahead of its hit; another player's hit doesn't take it (GitHub #128: shared data)")
-- A Troll shaman in Stratholme (a group): each bolt's line came 0.0-0.3s ahead of its Nature hit. A party
-- member's Shadow, Holy, white hit or IMMUNE landing between took the line and showed as his (or was named
-- Lightning Bolt), and the bolt itself was dropped as "no line of yours with it".
;(function()
    freshFight()
    STATE.class = "SHAMAN"
    STATE.group = true
    STATE.spellNames[403] = "Lightning Bolt"
    local n = 0
    local function hid() n = n + 1 log("|Ky" .. (5100 + n) .. "|k") end
    local function bolt(between, lineAhead)
        clear()
        n = n + 1
        local mob = "bolt" .. n
        STATE.unit[mob] = { enemy = true, guid = "Creature-0-1-2-3-128-0000" .. n, target = "me" }
        STATE.who.target, STATE.who.nameplate1 = mob, mob
        Advance(3)
        BT.db.debug, BT.recorded = true, {}
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-bolt" .. n, 403)
        Advance(0.75)
        hid()
        for _, b in ipairs(between or {}) do
            Advance(0.03)
            fire("UNIT_COMBAT", "target", b[1], "", Secret(40), b[2])
        end
        Advance(lineAhead or 0.19)
        fire("UNIT_COMBAT", "target", "WOUND", "", Secret(300), 8)
        Advance(0.5)
        BT:FlushHits(true)
        local said = table.concat(BT.recorded, " / ")
        BT.db.debug, BT.recorded = false, nil
        local shown = table.concat(lines("outgoing"), " / ")
        return said, shown
    end
    -- its line 0.19s ahead, nothing between: named (it was dropped)
    local said, shown = bolt()
    assert(said:find("cast of Lightning Bolt", 1, true), "a bolt with its line 0.19s ahead is named: " .. said)
    -- a party member's Shadow / Holy / Arcane hit, white hit or IMMUNE between: not his, the bolt is
    for _, b in ipairs({ { "WOUND", 32 }, { "WOUND", 2 }, { "WOUND", 64 }, { "WOUND", 1 }, { "IMMUNE", 1 } }) do
        said, shown = bolt({ b })
        local _, named = said:gsub("cast of Lightning Bolt", "")
        assertEq(named, 1, b[1] .. " school " .. b[2] .. " between: only the bolt is named: " .. said)
        assert(said:find("school 8 /%s+[%d.]+    target %(hidden amount%): cast of Lightning Bolt"),
            b[1] .. " school " .. b[2] .. " between: the name is the bolt's Nature hit's: " .. said)
        local _, dropped = said:gsub("no line of yours with it", "")
        assertEq(dropped, 1, b[1] .. " school " .. b[2] .. " between: the other hit is dropped: " .. said)
    end
    -- two of them between, still one line: only the bolt
    said = bolt({ { "WOUND", 32 }, { "WOUND", 1 } })
    local _, dropped = said:gsub("no line of yours with it", "")
    assertEq(dropped, 2, "two others between: both dropped: " .. said)
    -- a line older than FLIGHT_LINE_EARLY (0.35s) isn't the bolt's
    said = bolt(nil, 0.5)
    assert(said:find("no line of yours with it", 1, true), "a line 0.5s ahead isn't the bolt's: " .. said)
    -- a school a shaman's spells have (Fire: Flame Shock's tick) still takes a line as before
    said = bolt({ { "WOUND", 4 } })
    assert(not said:find("cast of Lightning Bolt", 1, true), "a Fire hit between keeps the line, as before: " .. said)
    -- alone, a Shadow hit between still takes the line, as before (gear of yours: nobody else is on your mob)
    STATE.group = false
    said = bolt({ { "WOUND", 32 } })
    assert(said:find("school 32 /%s+[%d.]+    target %(hidden amount%): shown"), "alone, the Shadow hit is shown as before: " .. said)
    STATE.class, STATE.group = nil, false
    STATE.who = {}
    clear()
end)()

step("other players' white hits don't take your lines when you aren't swinging; Arcane Missiles, First Aid and Immolation Trap (GitHub #139-#142: shared data)")
-- #140 (shadow priest): "random melee damage" in a group. #142 (balance druid, in a raid, never
-- swinging): 24 physical hits on her target took a spare line of hers from 0.15-1.2s before (a
-- Hurricane's, a tick's, Thrill of Adventure's) and showed as her white hits; #129 (shadow priest) 33,
-- #130 (mage, alone, someone else on the mob) 19. Only a swing's line comes that far ahead of its
-- hit, and you swing with PLAYER_SWING: with none lately, only your pet's blow may take it.
;(function()
    freshFight()
    STATE.class, STATE.group = "PRIEST", true
    STATE.who.party1 = "friend"
    STATE.unit.mobP = { enemy = true, guid = "Creature-0-1-2-3-140-00000P", target = "me" }
    STATE.who.target, STATE.who.nameplate1 = "mobP", "mobP"
    BT.credits, BT.swings, BT.swungAt, BT.hiddenSeen = nil, nil, nil, true
    Advance(7)
    hidden(1401)   -- (a line of yours no hit took: a tick's, Thrill's)
    Advance(0.5)
    fire("UNIT_COMBAT", "target", "WOUND", "", 61, 1)
    Advance(0.3)
    fire("UNIT_COMBAT", "target", "PARRY", "", 0, 1)
    assertEq(#lines("outgoing"), 0, "the tank's white hit and parry 0.5s after your spare line aren't yours")
    -- your own swing still is
    fire("PLAYER_SWING", 2.6, 0)
    hidden(1402)
    Advance(0.6)
    fire("UNIT_COMBAT", "target", "WOUND", "", 62, 1)
    assert((last("outgoing") or ""):find("62$"), "a swing of yours vouches for its white hit: " .. tostring(last("outgoing")))
    clear()
    -- and your pet's blow, with its line ahead of it
    BT.credits, BT.swings, BT.swungAt = nil, nil, nil
    Advance(7)
    STATE.pet, STATE.unit.pet = true, { target = "mobP" }
    hidden(1403)
    Advance(0.6)
    fire("UNIT_COMBAT", "target", "WOUND", "", 63, 1)
    assert((last("outgoing") or ""):find("63$"), "your pet on the mob: its white hit may take an earlier line: " .. tostring(last("outgoing")))
    STATE.pet, STATE.unit.pet = false, nil
    clear()
    -- #139 (mage in a raid): a heal on the party in Arcane Missiles' cast frame was named Arcane Missiles
    STATE.spellNames[5143], STATE.spellNames[746], STATE.spellNames[13795] = "Arcane Missiles", "First Aid", "Immolation Trap"
    BT.castCanDo = nil
    STATE.helpful = STATE.helpful or {}
    STATE.helpful[2061] = true
    Advance(3)
    hidden(1404)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-140a", 2061)
    Advance(3)
    BT.db.debug, BT.recorded = true, {}
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-140b", 5143)
    fire("UNIT_COMBAT", "party1", "HEAL", "", Secret(120), 1)
    BT:FlushHits(true)
    local said = table.concat(BT.recorded, " / ")
    assert(said:find("party1 (hidden amount):", 1, true), "(the heal was worked out: " .. said .. ")")
    assert(not said:find("cast of Arcane Missiles", 1, true), "Arcane Missiles names no heal: " .. said)
    STATE.helpful[2061] = nil
    -- #141 (hunter, alone): its pet's white hit in the frame of First Aid and of Immolation Trap took their names
    STATE.group, STATE.who.party1 = false, nil
    for _, id in ipairs({ 746, 13795 }) do
        clear()
        BT.recorded = {}
        Advance(3)
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-141-" .. id, id)
        fire("UNIT_COMBAT", "target", "WOUND", "", 44, 1)
        BT:FlushHits(true)
        said = table.concat(BT.recorded, " / ")
        assert(said:find("target 44:", 1, true) or said:find("target (", 1, true), "(the hit was worked out: " .. said .. ")")
        assert(not said:find("cast of " .. STATE.spellNames[id], 1, true), STATE.spellNames[id] .. " names no white hit: " .. said)
    end
    -- and Arcane Missiles still names its own Arcane hit
    clear()
    BT.recorded = {}
    Advance(3)
    hidden(1405)
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-140c", 5143)
    fire("UNIT_COMBAT", "target", "WOUND", "", 70, 64)
    assert(table.concat(lines("outgoing"), " / "):find("Arcane Missiles", 1, true), "Arcane Missiles still names its hit")
    -- #152 (fire mage, in a group): another player's Frost crit in Arcane Missiles' cast frame was
    -- named Arcane Missiles. A channel's hits are of its own school (Arcane), with a line or without
    for _, withLine in ipairs({ false, true }) do
        clear()
        BT.recorded = {}
        Advance(3)
        if withLine then hidden(1406) end
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-152-" .. tostring(withLine), 5143)
        fire("UNIT_COMBAT", "target", "WOUND", "CRITICAL", 52, 16)
        BT:FlushHits(true)
        said = table.concat(BT.recorded, " / ")
        assert(said:find("target 52:", 1, true), "(the hit was worked out: " .. said .. ")")
        assert(not said:find("cast of Arcane Missiles", 1, true), "Arcane Missiles names no Frost hit: " .. said)
    end
    -- #148 (druid, in a group): Shadow and physical hits named Faerie Fire, a party heal Feral Charge
    -- (Cat), a Shadow hit Stun; #150/#151 (warriors): Rend ticks, with their lines, named Reckless Swings
    STATE.spellNames[770], STATE.spellNames[414924] = "Faerie Fire", "Feral Charge (Cat)"
    STATE.spellNames[23454], STATE.spellNames[1329555] = "Stun", "Reckless Swings"
    for _, id in ipairs({ 770, 414924, 23454, 1329555 }) do
        clear()
        BT.recorded = {}
        Advance(3)
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-148-" .. id, id)
        fire("UNIT_COMBAT", "target", "WOUND", "", 31, 32)
        BT:FlushHits(true)
        said = table.concat(BT.recorded, " / ")
        assert(said:find("target 31:", 1, true) or said:find("target (", 1, true), "(the hit was worked out: " .. said .. ")")
        assert(not said:find("cast of " .. STATE.spellNames[id], 1, true), STATE.spellNames[id] .. " names no hit: " .. said)
    end
    -- in German: the game's name for the listed spell counts too
    STATE.locale, STATE.spellNames[770] = "deDE", "Feenfeuer"
    BT.castCanDo = nil
    assertEq(BT:CastCanDo("Feenfeuer"), "miss", "Faerie Fire by its German name")
    STATE.locale, STATE.spellNames[770] = "enUS", "Faerie Fire"
    BT.castCanDo = nil
    -- #178 (druid): Faerie Fire's own Immune and Miss, right after its cast, were dropped in a group
    local function after(id, ...)
        clear()
        BT.recorded = {}
        Advance(3)
        fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-178", id)
        for _, action in ipairs({ ... }) do fire("UNIT_COMBAT", "target", action, "", action == "WOUND" and 31 or 0, 1) end
        BT:FlushHits(true)
        local _, n = table.concat(BT.recorded, " / "):gsub("cast of Faerie Fire", "")
        return n
    end
    for _, action in ipairs({ "MISS", "IMMUNE", "RESIST", "REFLECT" }) do
        assertEq(after(770, action), 1, "Faerie Fire's own " .. action)
    end
    after(770, "IMMUNE")
    assert((last("outgoing") or ""):find("Immune", 1, true), "and it shows: " .. tostring(last("outgoing")))
    assertEq(after(770, "MISS", "MISS"), 1, "only one miss is its")
    assertEq(after(770, "DODGE"), 0, "a spell isn't dodged")
    assertEq(after(770, "WOUND", "MISS"), 0, "a hit landed in between: the miss is something else's")
    assertEq(after(414924, "MISS"), 0, "a cast that can't miss names none")
    -- #180-#189 (1.69.0 shares): hits and heals in the frames of casts that hurt and heal nobody took
    -- their names (Find Minerals, Power Word: Shield, Life Tap, Shadow Ward, Strength of Earth Totem,
    -- Battle Stance, Slice and Dice, Vanish, Veteran Adventurer's Loyal Companion; Kidney Shot and Charge,
    -- whose own misses still show)
    local none = { [2580] = "Find Minerals", [17] = "Power Word: Shield", [1454] = "Life Tap",
        [6229] = "Shadow Ward", [8075] = "Strength of Earth Totem", [2457] = "Battle Stance",
        [5171] = "Slice and Dice", [1856] = "Vanish", [1309405] = "Veteran Adventurer's Loyal Companion",
        [408] = "Kidney Shot", [100] = "Charge",
        -- (#197, a shaman: a white hit named Windfury Totem, two Fire hits Earthbind Totem)
        [8512] = "Windfury Totem", [2484] = "Earthbind Totem" }
    for id, name in pairs(none) do STATE.spellNames[id] = name end
    BT.castCanDo = nil
    for id, name in pairs(none) do
        for _, hit in ipairs({ { "target", "WOUND", 31, 8 }, { "target", "WOUND", 31, 1 }, { "party1", "HEAL", 40, 1 } }) do
            clear()
            BT.recorded = {}
            Advance(3)
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-180-" .. id, id)
            fire("UNIT_COMBAT", hit[1], hit[2], "", hit[3], hit[4])
            BT:FlushHits(true)
            said = table.concat(BT.recorded, " / ")
            assert(said:find("UNIT_COMBAT " .. hit[1] .. " " .. hit[2], 1, true), "(the hit came: " .. said .. ")")
            assert(not said:find("cast of " .. name, 1, true), name .. " names no " .. hit[2] .. ": " .. said)
        end
    end
    -- #188 (hunter): a heal on the pet in Auto Shot's frame was named Auto Shot
    STATE.spellNames[75] = "Auto Shot"
    assertEq(BT:CastCanDo("Auto Shot"), "harm", "Auto Shot never heals")
    -- Kidney Shot's and Charge's own Dodge, Parry, Miss, Evade or Immune: after the cast, or (Charge in
    -- #151 and #168) just before it in the frame
    for _, id in ipairs({ 408, 100 }) do
        for _, action in ipairs({ "DODGE", "PARRY", "MISS", "EVADE", "IMMUNE" }) do
            local _, n = 0, 0
            clear()
            BT.recorded = {}
            Advance(3)
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ks-" .. id .. action, id)
            fire("UNIT_COMBAT", "target", action, "", 0, 1)
            BT:FlushHits(true)
            _, n = table.concat(BT.recorded, " / "):gsub("cast of " .. none[id], "")
            assertEq(n, 1, none[id] .. "'s own " .. action)
            clear()
            BT.recorded = {}
            Advance(3)
            fire("UNIT_COMBAT", "target", action, "", 0, 1)
            fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ks2-" .. id .. action, id)
            BT:FlushHits(true)
            _, n = table.concat(BT.recorded, " / "):gsub("cast of " .. none[id], "")
            assertEq(n, 1, none[id] .. "'s own " .. action .. ", just before its cast")
        end
    end
    assertEq(after(408, "WOUND", "DODGE"), 0, "a hit landed in between: the dodge is something else's")
    BT.db.debug, BT.recorded = false, nil
    STATE.class, STATE.group = nil, false
    STATE.who = {}
    clear()
end)()

---------------------------------------------------------------------------
step("Rage and energy from your bar: Bloodrage named, other gains only with All rage and energy gains (GitHub #156)")
;(function()
    -- The game sends no power event: the bar is read (UNIT_POWER_UPDATE / UNIT_POWER_FREQUENT "RAGE")
    local function rage(n, freq) STATE.rage = n fire(freq and "UNIT_POWER_FREQUENT" or "UNIT_POWER_UPDATE", "player", "RAGE") end
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-br-" .. id, id) end
    STATE.spellNames[2687], STATE.spellNames[100], STATE.spellNames[78] = "Bloodrage", "Charge", "Heroic Strike"
    local powerWas, allWas = BT.db.inPower, BT.db.inPowerAll
    BT.db.inPower, BT.db.inPowerAll = true, false
    BT.powerSpells = nil
    rage(5)
    clear()
    Advance(1)
    cast(2687)
    rage(15)
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+10 Rage Bloodrage", "Bloodrage's rage, named")
    clear()
    -- the same rise twice (UNIT_POWER_FREQUENT and UNIT_POWER_UPDATE) shows once
    rage(15, true)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "the same bar seen again shows nothing")
    -- the rage can come in just before the cast's event
    Advance(5)
    rage(25)
    cast(2687)
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+10 Rage Bloodrage", "the rise just before the cast")
    clear()
    -- a rise long after it (its rage over time, a hit) is not its, and without the switch shows nothing
    Advance(1.5)
    rage(26)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "a later rise is not Bloodrage's and the switch is off")
    -- a spell that gives no rage names nothing
    Advance(5)
    cast(78)
    rage(30)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "Heroic Strike gives no rage")
    -- rage going down shows nothing
    Advance(5)
    cast(2687)
    rage(20)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "a drop is no gain")
    rage(30)
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+10 Rage Bloodrage", "the first rise after it, even after a drop")
    clear()
    -- All rage and energy gains: every other rise shows, unnamed, once
    BT.db.inPowerAll = true
    Advance(5)
    rage(37)
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+7 Rage", "any rise with the switch on")
    clear()
    -- ...but a rise a cast claims right after shows only named
    Advance(5)
    rage(47)
    cast(2687)
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+10 Rage Bloodrage", "claimed by the cast, not shown twice")
    clear()
    -- energy too (Charge's rage is a rage spell; energy here from the switch)
    STATE.energy = 40
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    Advance(1)
    STATE.energy = 60
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    Advance(0.5)
    assertEq(table.concat(lines("incoming"), " / "), "+20 Energy", "energy with the switch on")
    clear()
    -- Power gains off: nothing at all
    BT.db.inPower = false
    Advance(5)
    cast(2687)
    rage(57)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "Power gains off")
    BT.db.inPower = true
    -- hidden bar: nothing, and no error
    STATE.powerHidden = true
    Advance(5)
    cast(2687)
    rage(67)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "a hidden bar shows nothing")
    STATE.powerHidden = nil
    rage(67)
    -- a spell rule that hides Bloodrage hides its gain
    BT.db.inPowerAll = false
    local rule = { name = "Bloodrage", hide = true }
    table.insert(BT.db.spellRules, rule)
    BT.rulesByName = nil
    Advance(5)
    cast(2687)
    rage(77)
    Advance(0.5)
    assertEq(#lines("incoming"), 0, "hidden on the Spells tab")
    for i, r in ipairs(BT.db.spellRules) do if r == rule then table.remove(BT.db.spellRules, i) break end end
    BT.rulesByName = nil
    -- by the game's own name in another language
    STATE.locale, STATE.spellNames[2687] = "deDE", "Blutrausch"
    BT.powerSpells = nil
    assert(BT:PowerSpell("Blutrausch"), "Bloodrage by its German name")
    STATE.locale, STATE.spellNames[2687] = "enUS", "Bloodrage"
    BT.powerSpells = nil
    BT.db.inPower, BT.db.inPowerAll = powerWas, allWas
    STATE.rage, STATE.energy = nil, nil
    clear()
end)()

step("the game's own text: mana, and buffs in fights (COMBAT_TEXT_UPDATE)")
;(function()
    local GAME = getmetatable(_G).__index
    local info = {}
    local frame = CreateFrame("Frame")
    local unit
    CombatText = frame
    C_CombatText = {
        GetCurrentEventInfo = function() return info[1], info[2], info[3] end,
        GetActiveUnit = function() return unit end,
        SetActiveUnit = function(u) unit = u end,
    }
    local function text(kind, ...) info = { ... } fire("COMBAT_TEXT_UPDATE", kind) info = {} end
    local function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-gt-" .. id, id) end
    local function shown(area)
        local out = {}
        for _, l in ipairs(BT.areas[area].active or {}) do out[#out + 1] = l.text.__shown end
        table.sort(out)
        return table.concat(out, " / ")
    end
    local keep = {}
    for _, k in ipairs({ "inPower", "inPowerAll", "inPowerSpells", "nBuffs", "nBuffsFight", "inHeals",
        "inOtherHeals", "hideBlizzard", "nCombat", "nSummary" }) do keep[k] = BT.db[k] end
    local classWas, typeWas, manaRiseWas = UnitClass, UnitPowerType, BT.manaRise
    local class, power = "DRUID", "ENERGY"
    GAME.UnitClass = function() return class, class end
    GAME.UnitPowerType = function() return 0, power end
    local manaWord = MANA
    GAME.MANA = manaWord or "Mana"
    BT.db.nCombat, BT.db.nSummary, BT.db.hideBlizzard = false, false, false
    BT.db.inPower, BT.db.inPowerAll, BT.db.inHeals, BT.db.inOtherHeals = true, false, true, true
    for _, k in ipairs({ "inPowerSpells", "nBuffsFight" }) do
        assertEq(BT.DEFAULTS[k], false, k .. " starts off")
        BT.db[k] = false
    end
    STATE.cvars.enableFloatingCombatText = "0"
    BT:ApplySettings()
    clear()

    -- The setting and the game's frame
    assertEq(STATE.cvars.enableFloatingCombatText, "0", "nothing on: the game's setting is left alone")
    assertEq(BT.gameTextOn, nil, "and nothing is listened to")
    BT.db.nBuffsFight = true
    BT:ApplySettings()
    assertEq(STATE.cvars.enableFloatingCombatText, "1", "on: the game must send it")
    assertEq(frame:IsShown(), false, "but its text, which you had off, stays out of sight")
    assertEq(unit, "player", "about you")
    frame:Show()
    fire("ADDON_LOADED", "Blizzard_CombatText")
    assertEq(frame:IsShown(), false, "also when the game loads it later")
    BT.db.nBuffsFight = false
    BT:ApplySettings()
    assertEq(STATE.cvars.enableFloatingCombatText, "0", "off: put back")
    assertEq(frame:IsShown(), true, "its frame too")
    STATE.cvars.enableFloatingCombatText = "1"
    BT.db.nBuffsFight = true
    BT:ApplySettings()
    assertEq(frame:IsShown(), true, "a player who has the game's text on keeps it")
    STATE.cvars.enableFloatingCombatText = "0"
    fire("CVAR_UPDATE", "enableFloatingCombatText", "0")
    assertEq(STATE.cvars.enableFloatingCombatText, "1", "turned off by hand: the event stays on")
    assertEq(frame:IsShown(), false, "and the game's text goes")
    BT.db.savedCVars.enableFloatingCombatText = "1"
    BT.db.hideBlizzard = true
    BT:ApplySettings()
    assertEq(STATE.cvars.enableFloatingCombatText, "1", "with Hide the game's own numbers too")
    assertEq(STATE.cvars.floatingCombatTextCombatDamage_v2, "0", "(the rest are off)")
    assertEq(frame:IsShown(), false, "hidden by its frame")
    -- a /reload in a fight: the frame is back, the settings can't be touched yet
    COMBAT = true
    frame:Show()
    BT:ApplyBlizzardText()
    assertEq(frame:IsShown(), false, "hidden at once after a /reload in a fight")
    BT.db.nBuffsFight = false
    BT:ApplyBlizzardText()
    assertEq(frame:IsShown(), false, "switched off in a fight: hidden until it ends")
    COMBAT = false
    fire("PLAYER_REGEN_ENABLED")
    assertEq(STATE.cvars.enableFloatingCombatText, "0", "then the setting goes off")
    assertEq(frame:IsShown(), true, "and the frame is the game's again")
    BT.db.hideBlizzard = false
    BT.db.nBuffsFight, BT.db.inPowerSpells = true, true
    BT:ApplySettings()
    clear()

    -- The author's druid, one fight in cat form (2026-12-26), every value hidden
    local name, cp = Secret("Mark"), Secret("COMBO_POINTS")
    STATE.spellNames[9866], STATE.spellNames[9849], STATE.spellNames[9904] = "Ravage", "Claw", "Rake"
    BT.fightAuras = nil
    text("SPELL_AURA_START", name)
    assertEq(shown("notify"), "", "out of a fight Buffs shows them, not this")
    COMBAT = true
    text("SPELL_AURA_END", name)
    text("ENERGIZE", Secret(1), cp)
    text("SPELL_AURA_START_HARMFUL", Secret("Rend"))
    cast(9866)
    text("ENERGIZE", Secret(1), cp)
    assertEq(shown("notify"), "+Rend / -Mark", "buffs and debuffs as they go on and off")
    Advance(0.5)
    text("ENERGIZE", Secret(1), cp)
    cast(9849)
    STATE.energy = 60
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    BT.manaRise = { at = GetTime(), amount = 9 }   -- (mana ticking back at the same moment)
    Advance(0.5)
    assertEq(shown("incoming"), "", "combo points are no power gain")
    COMBAT = false
    -- (what changed in the fight has been shown: not again as it ends)
    BT.db.nBuffs = true
    BT.buffsSeen = {}
    clear()
    BT:SeenBuffs({ Mark = { name = "Mark", duration = 60 } })
    assertEq(shown("notify"), "", "the fight's buffs aren't shown twice")
    BT:SeenBuffs({ Mark = { name = "Mark", duration = 60 }, Thorns = { name = "Thorns", duration = 60 } })
    assertEq(shown("notify"), "+Thorns", "after it they show as before")
    clear()
    -- mana over time, with a heal: 29 mana and 37 health from the same thing
    Advance(3)
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(37), 1)
    text("PERIODIC_HEAL", Secret("Healer"), Secret(37))
    text("PERIODIC_ENERGIZE", Secret(29), Secret("MANA"))
    BT.manaRise = { at = GetTime(), amount = 29 }
    Advance(0.5)
    assertEq(shown("incoming"), "+<secret> / +<secret> " .. MANA,
        "mana over time, in cat form, and the heal")
    clear()

    -- Thrill of Adventure's mana, in cat form with the mana bar hidden (the author's second fight:
    -- two of them 2.07s apart, each with its heal; both were left out)
    local thrillWas = BT.ThrillFor
    BT.ThrillFor = function() return { id = "Thrill of Adventure", name = "Thrill of Adventure" } end
    BT.manaRise = nil
    Advance(3)
    fire("UNIT_COMBAT", "player", "HEAL", "", Secret(37), 1)
    text("PERIODIC_HEAL", Secret("Me"), Secret(37))
    text("PERIODIC_ENERGIZE", Secret(29), Secret("MANA"))
    Advance(0.5)
    local both = shown("incoming")
    assert(both:find("%+<secret> " .. MANA .. ".-Thrill of Adventure"),
        "its mana, named: " .. both)
    assertEq(#BT.areas.incoming.active, 2, "the heal and the mana")
    assertEq(select(2, both:gsub("Thrill of Adventure", "")), 2, "both named: " .. both)
    BT.ThrillFor = thrillWas
    clear()
    -- the same gain with no such heal: not known, not shown
    text("PERIODIC_ENERGIZE", Secret(29), Secret("MANA"))
    Advance(0.5)
    assertEq(shown("incoming"), "", "no guess without it")

    -- Shifting Power's energy with the bar hidden (the author's third fight: the bar gave nothing,
    -- the game's own text did); read, the bar shows it and this must not
    STATE.spellNames[1322605] = "Shifting Power"
    BT.powerSpells = nil
    STATE.energy, STATE.powerHidden = 40, true
    Advance(3)
    text("ENERGIZE", Secret(20), Secret("ENERGY"))
    cast(1322605)
    Advance(0.5)
    assert(shown("incoming"):find("^%+<secret> Energy.*Shifting Power$"), "its energy: " .. shown("incoming"))
    clear()
    STATE.powerHidden = nil
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    text("ENERGIZE", Secret(20), Secret("ENERGY"))
    cast(1322605)
    STATE.energy = 60
    fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    Advance(0.5)
    assertEq(#BT.areas.incoming.active, 1, "from the bar alone: " .. shown("incoming"))
    clear()

    -- A class with mana: named after the cast in its frame; Life Tap and Bloodrage have their own line
    class, power = "MAGE", "MANA"
    STATE.spellNames[12051] = "Evocation"
    Advance(3)
    text("ENERGIZE", Secret(100), Secret("MANA"))
    cast(12051)
    Advance(0.5)
    assert(shown("incoming"):find("^%+<secret> " .. MANA .. ".*Evocation"), "named: " .. shown("incoming"))
    clear()
    Advance(3)
    text("ENERGIZE", Secret(0), Secret("MANA"))
    Advance(0.5)
    assertEq(shown("incoming"), "", "a gain of nothing is blank")
    clear()
    -- A warrior: a combo point with a white hit's rage is no rage gain; a cast's rage is
    class, power = "WARRIOR", "RAGE"
    STATE.rage = 10
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(3)
    text("ENERGIZE", Secret(1), cp)
    STATE.rage = 15
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(0.5)
    assertEq(shown("incoming"), "", "a warrior's combo point")
    Advance(3)
    BT.db.inPowerAll = true
    STATE.spellNames[23922] = "Shield Slam"
    text("ENERGIZE", Secret(5), Secret("RAGE"))
    cast(23922)
    STATE.rage = 20
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(0.5)
    assert(shown("incoming"):find("^%+<secret> Rage.*Shield Slam$"), "once, named: " .. shown("incoming"))
    clear()

    -- Bloodrage's rage over time (GitHub #196, #156; the share's times, a fight where a block gave
    -- something too). The type is hidden and so is his rage bar: only the cast says what they were.
    STATE.spellNames[2687] = "Bloodrage"
    BT.powerSpells = nil
    STATE.powerHidden, BT.db.inPowerAll, BT.db.merge = true, false, false
    BT.OnPowerBar(BT, "RAGE")
    local function count(what) return select(2, shown("incoming"):gsub(what, "")) end
    Advance(3)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    Advance(0.5)
    assertEq(shown("incoming"), "", "no Bloodrage lately: not known, not shown")
    local base = GetTime()
    text("ENERGIZE", Secret(15), Secret("RAGE"))
    cast(2687)
    text("ENERGIZE", Secret(1), cp)
    Advance(0.3)
    assertEq(count("<secret> Rage.-Bloodrage"), 1, "the cast's own gain once, not the block's: " .. shown("incoming"))
    local gains, emitWas = {}, rawget(BT, "Emit")
    BT.Emit = function(self, area, t, color, opts)
        gains[#gains + 1] = (opts and opts.after or t)
        return emitWas(self, area, t, color, opts)
    end
    for i, after in ipairs({ 0.918, 1.917, 3.233, 4.0, 4.95, 6.0, 7.017, 7.917, 8.95, 9.933 }) do
        Advance(base + after - GetTime())
        text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
        Advance(0.2)
        assertEq(#gains, i, "tick " .. i .. " shows")
        assert(gains[i]:find("^ Rage.*Bloodrage$"), "named: " .. gains[i])
    end
    Advance(0.35)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    Advance(0.5)
    assertEq(#gains, 10, "ten and no more")
    BT.Emit = emitWas
    clear()
    -- two in one moment: only one is Bloodrage's
    Advance(60)
    cast(2687)
    Advance(1)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    text("PERIODIC_ENERGIZE", Secret(1), cp)
    Advance(0.5)
    assertEq(count("Bloodrage"), 1, "two at once: one is something else's")
    clear()
    -- long after it
    Advance(12)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    Advance(0.5)
    assertEq(shown("incoming"), "", "Bloodrage over: not known")
    -- hidden on the Spells tab: its ticks too
    BT.db.spellRules = { { name = "Bloodrage", hide = true } }
    BT.rulesByName = nil
    BT:ApplySettings()
    cast(2687)
    Advance(1)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    Advance(0.5)
    assertEq(shown("incoming"), "", "hidden by its Spells tab rule")
    BT.db.spellRules = {}
    BT:ApplySettings()
    -- the bar readable, with every gain on: one line, named
    STATE.powerHidden, BT.db.inPowerAll = nil, true
    STATE.rage = 20
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(20)
    cast(2687)
    STATE.rage = 35
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(1)
    text("PERIODIC_ENERGIZE", Secret(1), Secret("RAGE"))
    STATE.rage = 36
    fire("UNIT_POWER_UPDATE", "player", "RAGE")
    Advance(0.6)
    assertEq(#BT.areas.incoming.active, 2, "the cast's 15 and one tick: " .. shown("incoming"))
    assertEq(count("Bloodrage"), 2, "both named: " .. shown("incoming"))
    BT.db.inPowerAll, BT.db.merge = false, true
    clear()

    -- All of it off again
    BT.db.inPowerSpells, BT.db.nBuffsFight = false, false
    BT:ApplySettings()
    COMBAT = true
    text("SPELL_AURA_START", name)
    COMBAT = false
    assertEq(shown("notify"), "", "switched off: nothing")
    assertEq(BT.gameTextOn, nil, "not listening")
    for k, v in pairs(keep) do BT.db[k] = v end
    GAME.UnitClass, GAME.UnitPowerType, GAME.MANA = classWas, typeWas, manaWord
    BT.manaRise, BT.fightAuras = manaRiseWas, nil
    STATE.rage, STATE.energy = nil, nil
    STATE.cvars.enableFloatingCombatText = "1"
    BT.db.savedCVars = nil
    BT:ApplySettings()
    CombatText, C_CombatText = nil, nil
    clear()
end)()

step("Shadowguard's answers, and casts that hurt nothing (GitHub #194)")
-- tests/real_fight32.txt (GitHub #194, a Troll shadow priest's share, alone): Shadowguard (19312) hurts
-- whoever hits the priest: a Shadow hit with a spell's line and no cast, just ahead of the blow on him
-- (or just after it), at most 3 between two casts. They showed with no name, or as Mind Flay's tick while
-- it was channeled (75.123, 120.768, 186.239). Shadow Word: Pain ticks with their tick lines were named
-- Hex of Weakness (339.059) and Shadowguard (424.481), casts that hurt nobody.
;(function()
    local names, namesBefore = {}, {}
    for line in read_file(ADDON_DIR .. "/tests/real_fight32.txt"):gmatch("[^\r\n]+") do
        local id, name = line:match("CAST (%d+) (.+)$")
        if id then names[tonumber(id)] = name end
    end
    for id, name in pairs(names) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    freshFight()
    STATE.class, STATE.race, STATE.group = "PRIEST", "Troll", false
    -- ("My actions" coloured by kind, as in the share)
    local mine = Blizzard_CombatLog_Filters.filters[1]
    local settingsWas, colorsWas = mine.settings, mine.colors
    local coloring = {}
    for event, kind in pairs(BT.LINE_KIND_EVENTS) do
        local c = BT.LINE_KIND_COLORS[kind]
        coloring[event] = { r = c[1], g = c[2], b = c[3] }
    end
    mine.settings = { lineColoring = true, lineColorPriority = 3 }
    mine.colors = { eventColoring = coloring, highlightedEvents = {} }
    BT:ReadKindPalette()
    BT.flying, BT.swings, BT.dots, BT.areaOn, BT.buffShields = nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, true
    replay("real_fight32.txt")
    local rec = BT.recorded
    BT.db.debug, BT.recorded = false, nil
    local at, counts, offset, wrap, last = {}, {}, nil, 0, nil
    for _, r in ipairs(rec) do
        local any = tonumber(r:match("^%s*([%d%.]+)%s") or "")
        if any then   -- (debug times wrap at 1000)
            if last and any + 500 < last then wrap = wrap + 1000 end
            last = any
        end
        local c = r:match("^%s*([%d%.]+)%s+CAST 19312")
        if c and not offset then offset = tonumber(c) + wrap - 64.059 end
        local t, what = r:match("^%s*([%d%.]+)%s+nameplate%d+ %(hidden amount%): (.+)$")
        if what and offset then
            t = ("%.3f"):format(tonumber(t) + wrap - offset)
            at[t] = at[t] or {}
            table.insert(at[t], what)
            counts[what] = (counts[what] or 0) + 1
        end
    end
    local function said(t) return table.concat(at[t] or {}, " / ") end
    for _, t in ipairs({ "75.123", "120.768", "186.239" }) do
        assertEq(said(t):find("shield of Shadowguard") ~= nil, true, "Shadowguard's answer at " .. t .. ", not Mind Flay's tick: " .. said(t))
    end
    assertEq(said("339.059"), "cast of Hex of Weakness / tick of Shadow Word: Pain",
        "Hex of Weakness' resist is Hex's, the tick in its frame Shadow Word: Pain's (it keeps its line)")
    assertEq(said("424.481"):find("Shadowguard") == nil, true, "a tick in Shadowguard's cast frame isn't Shadowguard's: " .. said("424.481"))
    assertEq(said("290.921"):find("shield of Shadowguard") ~= nil, true, "a spell-lined hit in Hex's frame, a blow on you just after: Shadowguard's: " .. said("290.921"))
    assertEq(said("421.413"), "cast of Hex of Weakness", "Hex of Weakness' own resist still shows")
    local answers = counts["shield of Shadowguard"] or 0
    assertEq(answers >= 16, true, "Shadowguard named for each spell-lined Shadow hit with no cast (17 in the stretch): " .. answers)
    STATE.race = nil
    mine.settings, mine.colors = settingsWas, colorsWas
    BT:ReadKindPalette()
    BT.spellLineKinds, BT.healKinds = nil, nil
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    BT.flying, BT.dots, BT.swings, BT.areaOn, BT.buffShields, BT.recentBlows, BT.sealWait = nil, nil, nil, nil, nil, nil, nil
    BT.flushing = nil
    STATE.who = {}
    clear()
end)()

step("Blade Flurry's blows on a second mob (GitHub #200)")
-- tests/real_fight33.txt (GitHub #200, a Gnome rogue's share, alone): after Blade Flurry (13877), each
-- swing or Sinister Strike of his on his target also struck the mob beside it, 0.025-0.043s later, in
-- a frame of its own with a spell's line. They were taken as auto attacks: hidden with auto attacks
-- turned off, else plain white hits.
;(function()
    local names, namesBefore = {}, {}
    for line in read_file(ADDON_DIR .. "/tests/real_fight33.txt"):gmatch("[^\r\n]+") do
        local id, name = line:match("CAST (%d+) (.+)$")
        if id then names[tonumber(id)] = name end
    end
    for id, name in pairs(names) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    local function run(file, swings, hideIds)
        freshFight()
        STATE.class, STATE.race, STATE.group = "ROGUE", "Gnome", false
        -- (hideIds: the game hides every mob's ID, as in a dungeon)
        if hideIds then STATE.hiddenGuids = setmetatable({}, { __index = function() return true end }) end
        REPLAY_NO_LABELS = hideIds
        local mine = Blizzard_CombatLog_Filters.filters[1]
        local settingsWas, colorsWas = mine.settings, mine.colors
        local coloring = {}
        for event, kind in pairs(BT.LINE_KIND_EVENTS) do
            local c = BT.LINE_KIND_COLORS[kind]
            coloring[event] = { r = c[1], g = c[2], b = c[3] }
        end
        mine.settings = { lineColoring = true, lineColorPriority = 3 }
        mine.colors = { eventColoring = coloring, highlightedEvents = {} }
        BT:ReadKindPalette()
        BT.flying, BT.swings, BT.dots, BT.areaOn, BT.buffShields, BT.flurryAt, BT.flurryCopy = nil, nil, nil, nil, nil, nil, nil
        local swingsWas = BT.db.outSwings
        BT.db.outSwings = swings
        BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, true
        replay(file)
        local rec = BT.recorded
        BT.db.debug, BT.recorded = false, nil
        BT.db.outSwings = swingsWas
        local at, flurries, onTarget = {}, 0, 0
        -- (the debug times start elsewhere: the first swing is at 3.419 in the file)
        local offset
        for _, r in ipairs(rec) do
            local c = r:match("^%s*([%d%.]+)%s+SWING")
            if c and not offset then offset = tonumber(c) - 3.419 end
            local t, unit, what = r:match("^%s*([%d%.]+)%s+(%S+) %(hidden amount%): (.+)$")
            if what and offset then
                at[("%.3f"):format(tonumber(t) - offset)] = what
                if what == "hit of Blade Flurry" then
                    flurries = flurries + 1
                    if unit == "target" then onTarget = onTarget + 1 end
                end
            end
        end
        mine.settings, mine.colors = settingsWas, colorsWas
        BT:ReadKindPalette()
        BT.spellLineKinds, BT.healKinds, BT.flurryAt, BT.flurryCopy = nil, nil, nil, nil
        BT.flying, BT.dots, BT.swings, BT.areaOn, BT.buffShields, BT.recentBlows, BT.sealWait = nil, nil, nil, nil, nil, nil, nil
        BT.flushing = nil
        STATE.who, STATE.race, STATE.hiddenGuids, REPLAY_NO_LABELS = {}, nil, nil, nil
        clear()
        return at, flurries, onTarget
    end
    local at, flurries, onTarget = run("real_fight33.txt", false)
    for _, t in ipairs({ "5.007", "5.885", "5.896", "6.305", "6.621", "16.442", "16.671", "17.327", "17.671", "18.231" }) do
        assertEq(at[t], "hit of Blade Flurry", "the second mob's hit at " .. t .. " is Blade Flurry's, shown with auto attacks off")
    end
    assertEq(onTarget, 0, "no hit on the target itself is Blade Flurry's")
    assertEq(flurries, 10, "one Blade Flurry hit for each blow that struck a second mob: " .. flurries)
    -- (before the cast, and with none at all, nothing is Blade Flurry's)
    for t, what in pairs(at) do
        if tonumber(t) < 4.852 then assertEq(what ~= "hit of Blade Flurry", true, "no Blade Flurry before its cast: " .. t) end
    end
    -- Where the game hides mob IDs (GitHub #200, the same rogue's 1.73.3 share: every copy there was
    -- shown as an auto attack, as the 1.72.0 rule needed the second mob's ID)
    at, flurries, onTarget = run("real_fight33.txt", false, true)
    for _, t in ipairs({ "5.007", "5.885", "5.896", "6.305", "6.621", "16.442", "16.671", "17.327", "17.671", "18.231" }) do
        assertEq(at[t], "hit of Blade Flurry", "with mob IDs hidden, the second mob's hit at " .. t .. " is Blade Flurry's")
    end
    assertEq(onTarget, 0, "with mob IDs hidden, no hit on the target itself is Blade Flurry's")
    assertEq(flurries, 10, "with mob IDs hidden, one Blade Flurry hit for each copy: " .. flurries)
    BT.flurryAt = nil
    assertEq(BT:FlurryFor({ kind = "damage", school = 1, key = "Creature-x", time = GetTime() }), nil,
        "no Blade Flurry cast, no Blade Flurry hit")
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
end)()


step("a Rake tick between your swing and its white hit doesn't take the swing")
-- tests/real_fight34.txt (1.73.2, a cat druid alone, Combat Log on "My actions", checked against the
-- game's own combat log file of the same fight). Each of three swings was followed by a Rake tick with
-- its own tick line, then the swing's white hit 0.2-0.7s later. The tick took the swing (ClaimSwing ran
-- before its own line was looked at) and the white hit was dropped as "no line of yours with it".
-- The file says all three white hits were the druid's auto attacks, and the ticks his Rake.
;(function()
    local namesBefore = {}
    for id, name in pairs({ [9904] = "Rake", [9849] = "Claw" }) do
        namesBefore[id] = rawget(STATE.spellNames, id) or false
        STATE.spellNames[id] = name
    end
    freshFight()
    STATE.class, STATE.race, STATE.group = "DRUID", "Tauren", false
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.dots, BT.areaOn, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil, nil, nil
    BT.db.debug, BT.recorded, BT.hiddenSeen = true, {}, nil
    replay("real_fight34.txt")
    local rec = BT.recorded
    BT.db.debug, BT.recorded = false, nil
    local at, offset = {}, nil
    for _, r in ipairs(rec) do
        local c = r:match("^%s*([%d%.]+)%s+CAST 9904")
        if c and not offset then offset = tonumber(c) - 949.758 end
        local t, what = r:match("^%s*([%d%.]+)%s+nameplate3 %(hidden amount%): (.+)$")
        if what and offset then at[("%.3f"):format(tonumber(t) - offset)] = what end
    end
    for _, t in ipairs({ "952.714", "955.726", "958.779" }) do
        assertEq(at[t], "tick of Rake", "the hit with a tick's line at " .. t .. " is Rake's tick")
    end
    for _, t in ipairs({ "952.909", "956.351", "959.438" }) do
        assertEq(at[t], "shown", "the white hit after the tick at " .. t .. " is your swing's, shown")
    end
    for id, name in pairs(namesBefore) do STATE.spellNames[id] = name or nil end
    BT.listsMissing, BT.listsRemade, BT.castCanDo = true, nil, nil
    BT:RemakeSpellLists()
    BT.flying, BT.swings, BT.dots, BT.areaOn, BT.swungAt, BT.meleeAt, BT.unnamed, BT.tickLines = nil, nil, nil, nil, nil, nil, nil, nil
    BT.hiddenSeen = true
    STATE.who, STATE.race = {}, nil
    clear()
end)()

step("Window styles: the same window in other colours, every page laid out exactly as in Current")
;(function()
    local T = ns.Theme
    local english = BT.config
    local function inside(f, win)
        while f do if f == win then return true end f = f.__parent end
        return false
    end
    local function frames(win)
        local list = {}
        for _, f in ipairs(ALL_FRAMES) do if inside(f, win) then list[#list + 1] = f end end
        return list
    end
    T.ApplyStyle("current")
    BT.config = nil
    BT:BuildConfig()
    local base = frames(BT.config)
    BT.config:Hide()
    local before = {}
    for k, v in pairs(T.C) do before[k] = { unpack(v) } end
    for _, key in ipairs(T.STYLE_KEYS) do
        assertEq(T.ApplyStyle(key), key, key .. ": the style is known")
        BT.config = nil
        BT:BuildConfig()
        local win = BT.config
        assertEq(win.grownBy, 0, key .. ": every page fits, as in Current")
        local mine = frames(win)
        -- (the Classic frame adds its second border, Smoke glass its glow: one frame more each)
        local extra = (T.STYLES[key].double and 5 or 0) + (T.STYLES[key].glow and 1 or 0)   -- (a border: 4 lines)
        assertEq(#mine, #base + extra, key .. ": the same frames and texts")
        local j = 0
        for i, f in ipairs(mine) do
            if not (win.innerBorder and inside(f, win.innerBorder)) and f ~= win.glow then
                j = j + 1
                local g = base[j]
                if f.__text ~= nil or g.__text ~= nil then assertEq(f.__text, g.__text, key .. ": the same text") end
                if f.__size and g.__size then
                    assertEq(f.__size[1], g.__size[1], key .. ": the same width"); assertEq(f.__size[2], g.__size[2], key .. ": the same height")
                end
                -- every point the same, except the centred title and logo of the Classic frame
                if not (T.STYLES[key].center and (f == win.title or f == win.logo)) and f.GetPoint and g.GetPoint then
                    local a = { f:GetPoint(1) }
                    local b = { g:GetPoint(1) }
                    assertEq(a[4], b[4], key .. ": the same x"); assertEq(a[5], b[5], key .. ": the same y")
                end
            end
        end
        if key ~= "current" then
            -- No text left in the game template's own white/gold: on the Ivory page that would not show
            for _, f in ipairs(mine) do
                if f.__fontTemplate and f.__fontTemplate:find("^GameFont") and f.__text and f.__text ~= "" then
                    assert(f.__color, key .. ": a text has the style's colour: " .. tostring(f.__text))
                end
            end
        end
        -- The page's labels are in the style's text colour (dark on the Ivory page)
        if key == "ivory" then
            local label = win.ownSwitch.label
            assertEq(label.__color[1], T.C.text[1], "ivory: a switch's label is dark")
            assert(T.C.text[1] < 0.3, "(dark ink)")
            assert(win.title.__font[1]:find("Cinzel"), "ivory: the title in the style's font")
        end
        if key == "current" then
            assertEq(win.title.__font[1] == nil or not tostring(win.title.__font[1]):find("Cinzel"), true, "current: the game's font")
        end
        BT.config:Hide()
    end
    -- Russian: the title fonts have no Cyrillic letters, so the game's font stays
    STATE.locale = "ruRU"
    T.ApplyStyle("hairline")
    assertEq(T.titleFont, nil, "ruRU: no title font")
    STATE.locale = nil
    -- Back to Current: every colour exactly as it was
    T.ApplyStyle("current")
    for k, v in pairs(before) do
        for i = 1, 4 do assertEq(T.C[k][i], v[i], "current again: " .. k) end
    end
    assertEq(T.ApplyStyle("nonsense"), "current", "an unknown style is Current")
    -- The saved choice: checked at load, and a wrong one dropped
    local db = { windowLook = "bogus" }
    BT:CheckSaved(db)
    assertEq(db.windowLook, nil, "a style that doesn't exist is dropped")
    db = { windowLook = "slate" }
    BT:CheckSaved(db)
    assertEq(db.windowLook, "slate", "a real one kept")
    assertEq(BT.db.windowLook, "current", "new installs: Current")
    -- The header list: picking a style saves it and offers the reload
    BT.config = english
    english:Show()
    clear()
    english.lookDropdown.Choose("smoke")
    assertEq(BT.db.windowLook, "smoke", "the pick is saved")
    -- ReloadUI is protected on Forever (an addon calling it is blocked): a popup says to type /reload
    local pop = BT.confirmWindow
    assert(pop and pop:IsShown(), "a popup shows")
    assert(pop.text.__text:find("Type /reload", 1, true), "it says to type /reload")
    assertEq(pop.no:IsShown(), false, "with only an OK button")
    pop.yes.__scripts.OnClick(pop.yes)
    assertEq(pop:IsShown(), false, "OK closes it")
    -- and an ask still has both buttons
    BT:ConfirmResetAll()
    assertEq(pop.no:IsShown(), true, "Reset all still has Cancel")
    pop:Hide()
    english.lookDropdown.Choose("current")
    english:Hide()
    clear()
end)()

assertClean("by the end")
print("ALL TESTS PASSED")
