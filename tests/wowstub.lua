-- Minimal WoW API stub for exercising BattleText Forever outside the game.
-- Methods (CamelCase keys) default to no-ops; lowercase fields read as nil like real frames.
--
-- Where it matters, the stub behaves like the game instead of just accepting calls:
--   * the Combat Log window loads its filter when it's shown, which only works
--     from the game's own code (a hardware click), never from addon code
--   * combat log lines only arrive once that has happened and the lines are on
--   * a secure button's macro runs on mouse down or up (a game setting decides)
--   * anything an addon must never do is recorded in VIOLATIONS: replacing one of
--     the game's globals or a script on one of its frames, asking for the combat
--     log events, calling a Blizzard-only function, opening one of the game's menus

local STANDARD = {}   -- what Lua itself provides (everything else below is "the game")
for k in pairs(_G) do STANDARD[k] = true end

LOG = {}
GetBindingKey = function(command) return STATE.bindingKeys and STATE.bindingKeys[command] end
local function log(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end LOG[#LOG + 1] = table.concat(t, " ") end
print = function(...) log(...) end

ALL_FRAMES = {}
BLOCKED = {}          -- protected actions attempted in combat
VIOLATIONS = {}       -- things an addon must never do
COMBAT = false
SECRET_MODE = false
SECURE = false        -- true while the game's own code runs from a hardware click
local LOADED = false  -- the stub has finished loading: from here on, callers are the addon or the tests
local function violation(what) VIOLATIONS[#VIOLATIONS + 1] = what end

-- Secret values: a marker table that errors on arithmetic, ordering, concatenation
local SecretMT = {}
local function boom() error("attempted to use a secret value", 2) end
SecretMT.__add, SecretMT.__sub, SecretMT.__mul, SecretMT.__div = boom, boom, boom, boom
SecretMT.__lt, SecretMT.__le, SecretMT.__concat, SecretMT.__unm = boom, boom, boom, boom
local function secret(v) return setmetatable({ v = v }, SecretMT) end
-- As in the game, tostring of a secret is a secret string: it can't be joined, formatted or
-- stored in text an addon reads back (table.concat refuses it)
SecretMT.__tostring = function(t) return secret("<secret>") end
local rawtype = type
function issecretvalue(v) return rawtype(v) == "table" and getmetatable(v) == SecretMT end
-- As in the game, type() of a secret is the type of what it hides ("number", "string"...): Blizzard's
-- own Dump.lua asks type() first and issecretvalue() after. So a type(x) == "number" check does not
-- keep a hidden number out (1.57.1)
function type(v)
    if rawtype(v) == "table" and getmetatable(v) == SecretMT then return rawtype(v.v) end
    return rawtype(v)
end
local function maybeSecret(v) if SECRET_MODE then return secret(v) end return v end

local PROTECTED_WHEN_COMBAT = { SetPoint = true, ClearAllPoints = true, SetSize = true, SetWidth = true,
    SetHeight = true, SetAttribute = true, Show = true, Hide = true, SetShown = true, SetScale = true,
    StartMoving = true, StopMovingOrSizing = true }

local ObjMT = {}
local Methods = {}
STUB_METHODS = Methods   -- tests/render.lua adds layout tracking
ObjMT.__index = function(t, k)
    if Methods[k] then return Methods[k] end
    if type(k) == "string" and k:match("^%u") then
        return function(self, ...)
            for i = 1, select("#", ...) do
                local a = select(i, ...)
                if issecretvalue(a) and not ({ SetText = 1, SetFormattedText = 1, SetValue = 1, SetMinMaxValues = 1,
                        SetAlpha = 1, SetCooldown = 1 })[k] then
                    error("secret passed to " .. k)
                end
            end
            if COMBAT and self.__protected and PROTECTED_WHEN_COMBAT[k] then
                BLOCKED[#BLOCKED + 1] = (self.__name or self.__kind) .. ":" .. k
            end
            return nil
        end
    end
    return nil
end

function newObj(kind, name, parent, template)
    local o = setmetatable({ __kind = kind, __name = name, __parent = parent, __template = template,
        __scripts = {}, __shown = true, __attrs = {}, __children = {} }, ObjMT)
    if template and (template:find("Secure") or template:find("SecureUnitButton")) then o.__protected = true end
    if parent and parent.__children then table.insert(parent.__children, o) end
    ALL_FRAMES[#ALL_FRAMES + 1] = o
    if name then _G[name] = o end
    return o
end

local function protectedCheck(self, what)
    if COMBAT and self.__protected then BLOCKED[#BLOCKED + 1] = (self.__name or self.__kind) .. ":" .. what end
end

function Methods:CreateTexture() return newObj("Texture", nil, self) end
-- Like the game: a font string made without a template has no font, and SetText on it errors
-- ("FontString:SetText(): Font not set") until SetFont or SetFontObject gives it one.
function Methods:CreateFontString(_, _, template)
    local f = newObj("FontString", nil, self); f.__text = ""
    f.__noFont = not template
    f.__fontTemplate = template
    return f
end
function Methods:CreateAnimationGroup() local g = newObj("AnimationGroup", nil, self); g.__playing = false return g end
function Methods:CreateAnimation() return newObj("Animation", nil, self) end
function Methods:Play() self.__playing = true end
function Methods:Stop() self.__playing = false end
function Methods:IsPlaying() return self.__playing end
function Methods:Show()
    protectedCheck(self, "Show")
    local was = self.__shown
    self.__shown = true
    if not was and self.__scripts.OnShow then self.__scripts.OnShow(self) end
end
function Methods:Hide()
    protectedCheck(self, "Hide")
    local was = self.__shown
    self.__shown = false
    if was and self.__scripts.OnHide then self.__scripts.OnHide(self) end
end
function Methods:SetShown(v) if v then self:Show() else self:Hide() end end
function Methods:IsShown() return self.__shown end
function Methods:IsVisible()
    local f = self
    while f do if f.__shown == false then return false end f = f.__parent end
    return true
end
function Methods:SetScript(k, fn)
    if LOADED and self.__blizzard then violation("SetScript(" .. k .. ") on the game's " .. tostring(self.__name)) end
    self.__scripts[k] = fn
end
function Methods:GetScript(k) return self.__scripts[k] end
-- The hook runs after the original, as addon code (never as the game's own)
function Methods:HookScript(k, fn)
    local old = self.__scripts[k]
    self.__scripts[k] = function(...)
        if old then old(...) end
        local was = SECURE
        SECURE = false
        fn(...)
        SECURE = was
    end
end
function Methods:RegisterForClicks(...) self.__clicks = { ... } end
function Methods:SetAttribute(k, v) protectedCheck(self, "SetAttribute") self.__attrs[k] = v end
function Methods:GetAttribute(k) return self.__attrs[k] end
function Methods:SetText(t)
    if self.__noFont and not self.__font and t ~= nil and t ~= "" then error("FontString:SetText(): Font not set", 2) end
    if issecretvalue(t) then self.__text = "<secret>" return end
    self.__text, self.__shown = t, t
end
function Methods:SetFormattedText(fmt, ...)
    local shown, hidden = {}, false
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        -- (a hidden string the game's C_StringUtil built shows as what it would write)
        if issecretvalue(v) then hidden, shown[i] = true, type(v.v) == "string" and v.v or "<secret>" else shown[i] = v end
    end
    -- (__shown: the text with each hidden value as <secret>, for tests that look closer)
    self.__shown = fmt:format(unpack(shown, 1, select("#", ...)))
    if hidden then self.__text = "<secret fmt>" return end
    self.__text = fmt:format(...)
end
function Methods:GetText() return self.__text end
function Methods:SetChecked(v) self.__checked = v and true or false end
function Methods:GetChecked() return self.__checked end
function Methods:GetFont() return "Fonts\\FRIZQT__.TTF", 10, "" end
function Methods:GetRegions() local r = {} for _, c in ipairs(self.__children) do if c.__kind == "Texture" or c.__kind == "FontString" then r[#r + 1] = c end end return unpack(r) end
function Methods:GetObjectType() return self.__kind end
function Methods:GetHighlightTexture() return nil end
-- Anchors, like the game: GetNumPoints, GetPoint(i) as they were set (one per point name)
local function Anchors(self) self.__anchors = self.__anchors or {} return self.__anchors end
function Methods:GetNumPoints() return #Anchors(self) end
function Methods:GetPoint(i)
    local a = Anchors(self)[i or 1]
    if not a then return end
    return a[1], a[2], a[3], a[4], a[5]
end
function Methods:ClearAllPoints() self.__anchors = {} end
function Methods:SetAllPoints(rel)
    rel = type(rel) == "table" and rel or self.__parent
    self.__anchors = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } }
end
function Methods:GetParent() return self.__parent end
function Methods:GetChildren()
    local r = {}
    for _, c in ipairs(self.__children) do
        if c.__kind ~= "Texture" and c.__kind ~= "FontString" and not c.__kind:find("^Animation") then r[#r + 1] = c end
    end
    return unpack(r)
end
-- How tall a text is: 14 a line (12 letters and 2 between; small fonts 12, with narrower letters),
-- more when it wraps at its width
function Methods:GetStringHeight()
    local small = tostring(self.__fontTemplate or ""):find("Small")
    local lineH, letterW = small and 12 or 14, small and 5.6 or 7
    local text = tostring(self.__text or "")
    local lines = 1 + select(2, text:gsub("\n", ""))
    local w = self.__size and self.__size[1]
    if self.__wrap and w and w > 0 then
        lines = 0
        for part in (text .. "\n"):gmatch("(.-)\n") do lines = lines + math.max(1, math.ceil(STUB_LETTERS(part) * letterW / w)) end
    end
    return lines * lineH
end
function Methods:GetLeft() return self.__left end
function Methods:GetTop() return self.__top end
local oldSetPoint
function Methods:SetPoint(p, rel, rp, x, y)
    if COMBAT and self.__protected then BLOCKED[#BLOCKED + 1] = (self.__name or self.__kind) .. ":SetPoint" end
    self.__point = p
    if type(rel) == "table" then self.__pos = { x or 0, y or 0 } else self.__pos = { rel or 0, rp or 0 } end
    self.__rel = type(rel) == "table" and rel or nil
    local a
    if type(rel) == "table" then a = { p, rel, rp or p, x or 0, y or 0 }
    elseif type(rel) == "string" then a = { p, self.__parent, rel, rp or 0, x or 0 }
    else a = { p, self.__parent, p, rel or 0, rp or 0 } end
    local list = Anchors(self)
    for i, old in ipairs(list) do if old[1] == p then table.remove(list, i) break end end
    list[#list + 1] = a
end
-- Keyboard: EnableKeyboard is protected and SetPropagateKeyboardInput restricted in a fight
function Methods:EnableKeyboard(on)
    if COMBAT then BLOCKED[#BLOCKED + 1] = (self.__name or self.__kind) .. ":EnableKeyboard" end
    self.__keyboard = on and true or false
end
function Methods:SetPropagateKeyboardInput(on)
    if COMBAT then BLOCKED[#BLOCKED + 1] = (self.__name or self.__kind) .. ":SetPropagateKeyboardInput" end
    self.__propagate = on and true or false
end
function IsShiftKeyDown() return STATE.shift == true end
function Methods:GetWidth() return self.__size and self.__size[1] or 140 end
function Methods:GetHeight() return self.__size and self.__size[2] or 140 end
function Methods:SetColorTexture(r, g, b, a) self.__color = { r, g, b, a or 1 } end
function Methods:GetCenter() return 0, 0 end
function Methods:GetEffectiveScale() return 1 end
function Methods:GetName() return self.__name end
function Methods:GetFrameLevel() return 1 end
function Methods:SetFrameLevel(l) self.__frameLevel = l end
function Methods:SetSize(w, h) protectedCheck(self, "SetSize") self.__size = { w, h } end
function Methods:SetWidth(w) protectedCheck(self, "SetWidth") self.__size = { w, self.__size and self.__size[2] or 0 } end
function Methods:SetHeight(h) protectedCheck(self, "SetHeight") self.__size = { self.__size and self.__size[1] or 0, h } end
function Methods:SetValue(v) self.__value = v if self.__scripts.OnValueChanged then self.__scripts.OnValueChanged(self, issecretvalue(v) and 0 or v) end end
function Methods:SetMinMaxValues(a, b) self.__min, self.__max = a, b end
function Methods:GetMinMaxValues() return self.__min, self.__max end
function Methods:GetValue() return self.__value end
function Methods:RegisterEvent(e)
    -- WoW: Forever refuses these to addons
    if e == "COMBAT_LOG_EVENT" or e == "COMBAT_LOG_EVENT_UNFILTERED" then
        violation("RegisterEvent(" .. e .. ")")
        error("Attempt to register for a restricted event: " .. e)
    end
    self.__events = self.__events or {}
    self.__events[e] = true
end
function Methods:RegisterUnitEvent(e) self.__events = self.__events or {} self.__events[e] = true end
function Methods:SetAlpha(a) self.__alpha = a end
function Methods:GetFontString() return self.__fontString end
function Methods:SetEnabled(v) self.__enabled = v end
function Methods:SetDesaturated(v) self.__desat = v end
function Methods:SetTexture(t) self.__texture = t end
-- (a texture given a file ID tells its path: STATE.iconPaths[id])
function Methods:GetTexture()
    local t = self.__texture
    return type(t) == "number" and STATE.iconPaths[t] or t
end
function Methods:StartMoving() protectedCheck(self, "StartMoving") self.__moving = true end
function Methods:StopMovingOrSizing() protectedCheck(self, "StopMovingOrSizing") self.__moving = false end

function CreateFrame(kind, name, parent, template)
    return newObj(kind, name, parent, template)
end

-- The game's menus are shared with its own unit menus (raid markers...): a
-- menu an addon opens can taint them, so the game blocks the marker (issue #9)
MenuUtil = {
    CreateContextMenu = function() violation("opened one of the game's menus (MenuUtil.CreateContextMenu)") end,
}
UIParent = newObj("Frame", "UIParent")
-- The game's red screen edges at low health. The tests show and hide it as the game would.
LowHealthFrame = newObj("Frame", "LowHealthFrame", UIParent)
LowHealthFrame.__shown = false
Minimap = newObj("Frame", "Minimap")
GameTooltip = newObj("GameTooltip", "GameTooltip")
UISpecialFrames, SlashCmdList = {}, {}
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

-- Game state the tests set up
STATE = {
    xp = 100, xpMax = 1000,
    pet = false,                  -- you have a pet out
    filterApplied = false,        -- the Combat Log window has loaded its filter (lines can flow)
    logBroken = false,            -- an addon tried to load the filter: the game's combat log is broken until /reload
    useKeyDown = false,           -- the "act on key down" game setting
    -- Forever's: the numbers over the mobs you hit are the "_v2" ones
    cvars = { WorldTextScale_v2 = "1", enableFloatingCombatText = "1", floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextCombatHealing_v2 = "1",
        floatingCombatTextPetMeleeDamage_v2 = "1", floatingCombatTextPetSpellDamage_v2 = "1",
        floatingCombatTextCombatDamage = "1", floatingCombatTextCombatHealing = "1",
        floatingCombatTextEnergyGains_v2 = "1", floatingCombatTextPeriodicEnergyGains_v2 = "1" },
    filteredEvents = false,       -- C_CombatLog.SetFilteredEventsEnabled
    spellIcons = { [16827] = 132140, [8921] = 136096 },   -- by spell ID
    iconPaths = {},               -- an icon's file ID: its path (a texture's GetTexture)
    macroIcons = {}, macroItemIcons = {},   -- GetMacroIcons / GetMacroItemIcons
    spellBook = {},               -- your spellbook: { { name =, icon = }, ... } in one skill line
    spellNames = { [2643] = "Multi-Shot", [19434] = "Aimed Shot", [16827] = "Claw", [8921] = "Moonfire", [1082] = "Claw", [1822] = "Rake", [1079] = "Rip", [5221] = "Shred", [6785] = "Ravage",
        [467] = "Thorns", [782] = "Thorns", [1075] = "Thorns", [324] = "Lightning Shield", [5570] = "Insect Swarm",
        [768] = "Cat Form", [6807] = "Maul", [5185] = "Healing Touch", [774] = "Rejuvenation",
        [1237313] = "Frostfire Bolt", [1240044] = "Ice Lance", [133] = "Fireball", [11366] = "Pyroblast", [116] = "Frostbolt", [2136] = "Fire Blast", [5176] = "Wrath",
        [7384] = "Overpower", [6572] = "Revenge", [14251] = "Riposte", [19306] = "Counterattack",
        [5308] = "Execute", [24275] = "Hammer of Wrath", [16870] = "Clearcasting" },
    usable = {},                  -- what C_Spell.IsSpellUsable says, by spell name: { usable, notEnoughPower }
    combo = 0,                    -- your combo points
    class = "DRUID", level = 20,  -- yours: the game's class word (UnitClass's second answer) and level
    knownSpells = {},             -- talents you have, by spell ID (IsPlayerSpell)
    buffs = {},                   -- your buffs: { name = "Thorns", spellId = 782 }
    equipped = {},                -- your gear by slot: { name = "Sporid Cape", icon = 133762, lines = { "Equip: ..." } }
    spellDescriptions = {},       -- by spell ID
    buffsHidden = false,          -- the game won't show buffs right now (asking throws an error)
    -- Other units. who: the names a unit goes by ("target", "nameplate1"...) -> the unit.
    -- unit: what's known about each (enemy, guid, target = the unit it's targeting; "me" and "pet" are yours).
    who = {}, unit = {},
    group = false,                -- you're in a party
    health = 1000, healthMax = 1000,   -- yours (hidden from addons unless healthReadable)
    mana = 1000, manaMax = 1000,
}

FAKE_TIME = 1000
function GetTime() return FAKE_TIME end
function InCombatLockdown() return COMBAT end
function UnitXP() return STATE.xp end
function UnitClass(unit)
    if unit ~= "player" then return nil end
    local name = STATE.class:sub(1, 1) .. STATE.class:sub(2):lower()
    return name, STATE.class, 1
end
function UnitLevel(unit) return unit == "player" and STATE.level or 1 end
-- (STATE.race: the race file name, "Scourge" for Undead; unset: Human)
function UnitRace(unit)
    if unit ~= "player" then return nil end
    return "Human", STATE.race or "Human", 1
end
function IsPlayerSpell(id) return STATE.knownSpells[id] == true end
function UnitXPMax() return STATE.xpMax end
-- Which unit a name like "target", "nameplate2" or "targettarget" stands for
local function who(token)
    if token == "player" then return "me" end
    if token == "pet" then return STATE.pet and "pet" or nil end
    if STATE.who[token] then return STATE.who[token] end
    local base = token:match("^(.+)target$")
    local id = base and who(base)
    return id and STATE.unit[id] and STATE.unit[id].target or nil
end
function UnitExists(unit) return who(unit) ~= nil end
-- (STATE.unit[id].creature: "Murloc", "Beast"...; STATE.creatureHidden: the game hides it)
function UnitCreatureType(unit)
    local id = who(unit)
    local u = id and STATE.unit[id]
    if STATE.creatureHidden then return Secret(u and u.creature or "Beast") end
    return u and u.creature or nil
end
function UnitTokenFromGUID(guid)
    for _, token in ipairs({ "player", "pet", "target", "focus", "party1", "party2", "party3", "party4" }) do
        if UnitGUID(token) == guid then return token end
    end
    return nil
end
function UnitGUID(unit)
    if unit == "player" then return "Player-5555-0ABCDEF1" end
    if unit == "pet" and STATE.pet then return "Pet-0-1-2-3-4-000002" end
    -- (STATE.hiddenGuids: tokens whose GUID the game hides, a unit's target in a dungeon)
    if STATE.hiddenGuids and STATE.hiddenGuids[unit] then return nil end
    local id = who(unit)
    return id and STATE.unit[id] and STATE.unit[id].guid or nil
end
-- STATE.restrictedMap: an addon-restricted map (dungeons, raids), where the game hides every
-- comparison of a compound token ("nameplate3target", "pettarget")
local function compound(token) return token ~= "target" and token:find(".target$") ~= nil end
function UnitIsUnit(a, b)
    local x, y = who(a), who(b)
    if STATE.restrictedMap and (compound(a) or compound(b)) then return Secret(x ~= nil and x == y) end
    return x ~= nil and x == y
end
-- The threat table: 3 (tanking) when the mob's target is `unit` ("player" or "pet"), 0 when it's
-- fighting you some other way (STATE.unit[id].threat), else nil
function UnitThreatSituation(unit, mob)
    local id = who(mob)
    local u = id and STATE.unit[id]
    if not u then return nil end
    local mine = (unit == "player" and "me") or (unit == "pet" and "pet") or nil
    if mine and u.target == mine then return 3 end
    if u.threat and u.threat[unit] then return 0 end
    return nil
end
function UnitCanAttack(a, b)
    local id = who(b)
    return a == "player" and id ~= nil and STATE.unit[id] ~= nil and STATE.unit[id].enemy == true
end
-- A friend you can heal; not an enemy, and not an NPC you can't help (STATE.unit[id].npc: a vendor)
function UnitCanAssist(a, b)
    local id = who(b)
    local u = id and STATE.unit[id]
    if id == "me" or id == "pet" then return true end
    return a == "player" and u ~= nil and not u.enemy and not u.npc
end
-- A mob someone outside your group tagged first (STATE.unit[id].tapDenied)
function UnitIsTapDenied(unit)
    local id = who(unit)
    return id ~= nil and STATE.unit[id] ~= nil and STATE.unit[id].tapDenied == true
end
-- A unit's name: STATE.unit[id].name, or hidden when .secretName is set
-- On Forever the second return is a player's surname (STATE.surname for you, .surname for others)
function UnitName(unit)
    if unit == "player" then return "Me", STATE.surname end
    local id = who(unit)
    local u = id and STATE.unit[id]
    if not u then return nil end
    if u.secretName then return Secret(u.name or "Hidden") end
    return u.name, u.surname
end
-- A player, not a mob: you, or a unit whose GUID is a player's
function UnitIsPlayer(unit)
    if unit == "player" then return true end
    local id = who(unit)
    local u = id and STATE.unit[id]
    return u ~= nil and type(u.guid) == "string" and u.guid:find("^Player%-") ~= nil
end
function IsInGroup() return STATE.group end
-- A mob that died (STATE.unit[id].dead)
function UnitIsDead(unit)
    if unit == "player" then return STATE.dead == true end
    local id = who(unit)
    return id ~= nil and STATE.unit[id] ~= nil and STATE.unit[id].dead == true
end
function UnitIsDeadOrGhost(unit) return UnitIsDead(unit) end
function IsInRaid() return false end
function UnitPowerType() return 1, "RAGE" end
-- Combo points (power type 4) are STATE.combo, out of 5; STATE.comboHidden hides them
-- Mana (power type 0) is STATE.mana out of STATE.manaMax (0: you have none); STATE.manaHidden hides it
-- (STATE.manaMaxHidden hides the most too)
function UnitPower(unit, kind)
    if unit ~= "player" then return 0 end
    if kind == 4 then return STATE.comboHidden and Secret(STATE.combo) or STATE.combo end
    if kind == 0 then return STATE.manaHidden and Secret(STATE.mana) or STATE.mana end
    -- Rage (1) is STATE.rage, energy (3) STATE.energy (50 if unset); STATE.powerHidden hides both
    if kind == 1 or kind == 3 then
        local n = (kind == 1 and STATE.rage or STATE.energy) or 50
        return STATE.powerHidden and Secret(n) or n
    end
    return 50
end
function UnitPowerMax(unit, kind)
    if kind == 0 then return STATE.manaMaxHidden and Secret(STATE.manaMax) or STATE.manaMax end
    return kind == 4 and 5 or 100
end
-- Your health, out of STATE.healthMax. Forever always hides it from addons (SecretReturns),
-- unless STATE.healthReadable.
function UnitHealth(unit)
    if unit ~= "player" then return Secret(100) end
    return STATE.healthReadable and STATE.health or Secret(STATE.health)
end
function UnitHealthMax(unit) return unit == "player" and STATE.healthMax or Secret(100) end
-- A full screen window (the world map) that's open: STATE.fullscreenPanel
function GetUIPanel(key) return key == "fullscreen" and STATE.fullscreenPanel or nil end
function GetCVar(name) return STATE.cvars[name] end
function SetCVar(name, value) STATE.cvars[name] = tostring(value) end
function GetCursorPosition() return 10, 10 end
function BreakUpLargeNumbers(n)
    local s = tostring(n)
    local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (out:gsub("^,", ""))
end

-- Timers: run them with RunTimers(seconds)
TIMERS, TICKERS = {}, {}
C_Timer = {
    After = function(delay, fn) TIMERS[#TIMERS + 1] = { at = FAKE_TIME + delay, fn = fn } end,
    NewTicker = function(every, fn) TICKERS[#TICKERS + 1] = { every = every, at = FAKE_TIME + every, fn = fn } end,
}
-- Moves time forward in small steps, firing timers and every frame's OnUpdate
function Advance(seconds)
    local step = 0.05
    local finish = FAKE_TIME + seconds
    while FAKE_TIME < finish - 1e-9 do
        FAKE_TIME = FAKE_TIME + step
        local due = {}
        for i = #TIMERS, 1, -1 do
            if TIMERS[i].at <= FAKE_TIME + 1e-9 then table.insert(due, 1, table.remove(TIMERS, i)) end
        end
        for _, t in ipairs(due) do t.fn() end
        for _, t in ipairs(TICKERS) do
            if t.at <= FAKE_TIME + 1e-9 then
                t.at = t.at + t.every
                t.fn()
            end
        end
        for _, f in ipairs(ALL_FRAMES) do
            -- (as in the game, only a frame that's showing gets OnUpdate)
            if f.__scripts and f.__scripts.OnUpdate and f:IsVisible() then f.__scripts.OnUpdate(f, step) end
        end
    end
end

-- Loading the Combat Log's filter. Only the game's own code may: from addon
-- code the call is blocked, and the game's combat log errors until /reload.
local function ApplyFilterSettings()
    if SECURE then
        STATE.filterApplied = true
    else
        violation("C_CombatLog.ApplyFilterSettings from addon code")
        STATE.logBroken = true
    end
end
C_CombatLog = {
    SetFilteredEventsEnabled = function(on) STATE.filteredEvents = on end,
    AreFilteredEventsEnabled = function() return STATE.filteredEvents end,
    ApplyFilterSettings = ApplyFilterSettings,
}
Enum = { CombatLogMessageOrder = { Newest = 0, Oldest = 1 }, PowerType = { Mana = 0, ComboPoints = 4 },
    LuaCurveType = { Linear = 0, Step = 1 } }
-- The game's curves (C_CurveUtil): only the step kind, as BattleText uses. A point's value holds from
-- that point up to the next one.
C_CurveUtil = {
    CreateCurve = function()
        local c = { points = {} }
        function c:SetType(t) self.type = t end
        function c:AddPoint(x, y)
            self.points[#self.points + 1] = { x, y }
            table.sort(self.points, function(p, q) return p[1] < q[1] end)
        end
        function c:Evaluate(x)
            assert(self.type == Enum.LuaCurveType.Step, "only step curves in the tests")
            local y = 0
            for _, p in ipairs(self.points) do if x >= p[1] then y = p[2] end end
            return y
        end
        return c
    end,
}
-- Your power as a fraction (0 to 1), or a curve's answer for it. Hidden like UnitPower
-- (SecretWhenUnitPowerRestricted).
function UnitPowerPercent(unit, kind, unmodified, curve)
    local n, most = UnitPower(unit, kind), UnitPowerMax(unit, kind)
    local hidden = issecretvalue(n)
    if hidden then n = n.v end
    local v = (most or 0) > 0 and n / most or 0
    if curve then v = curve:Evaluate(v) end
    return hidden and Secret(v) or v
end
function GetMacroIcons(t) for _, v in ipairs(STATE.macroIcons) do t[#t + 1] = v end end
function GetMacroItemIcons(t) for _, v in ipairs(STATE.macroItemIcons) do t[#t + 1] = v end end
C_SpellBook = {
    GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function(i)
        return i == 1 and { itemIndexOffset = 0, numSpellBookItems = #STATE.spellBook, name = "General" } or nil
    end,
    GetSpellBookItemTexture = function(i) return STATE.spellBook[i] and STATE.spellBook[i].icon end,
    GetSpellBookItemName = function(i) return STATE.spellBook[i] and STATE.spellBook[i].name end,
}
C_Spell = {
    GetSpellTexture = function(spell) return STATE.spellIcons[spell] end,
    GetSpellName = function(id) return STATE.spellNames[id] end,
    GetSpellDescription = function(id) return STATE.spellDescriptions[id] end,
    IsSelfBuff = function(id) return (STATE.selfBuffs or {})[id] == true end,
    IsSpellHelpful = function(id) return (STATE.helpful or {})[id] == true end,
    IsAutoRepeatSpell = function(id) return (STATE.autoRepeat or {})[id] == true end,
    -- STATE.cooldowns[id]: a running cooldown, as the game describes it (no entry: none)
    GetSpellCooldown = function(id)
        local c = STATE.cooldowns and STATE.cooldowns[id]
        if c then return c end
        return { startTime = 0, duration = 0, isEnabled = true, isActive = false, modRate = 1 }
    end,
    IsSpellUsable = function(spell)
        local u = STATE.usable[spell]
        if not u then return false, false end
        return u[1], u[2]
    end,
}
C_UnitAuras = {
    GetAuraDataByIndex = function(unit, i, filter)
        assert(unit == "player" and filter == "HELPFUL", "only your own buffs are read")
        if STATE.buffsHidden then error("auras are hidden right now") end
        return STATE.buffs[i]
    end,
    -- Answers only for a buff the game doesn't hide: in a fight (buffsHidden) just the ones in
    -- STATE.openBuffs; a hidden one comes back as nothing
    GetAuraDataBySpellName = function(unit, name, filter)
        assert(unit == "player" and filter == "HELPFUL", "only your own buffs are read")
        if STATE.buffsHidden and not (STATE.openBuffs and STATE.openBuffs[name]) then return nil end
        for _, b in ipairs(STATE.buffs) do
            if b.name == name then return b end
        end
        return nil
    end,
}
function GetLocale() return STATE.locale or "enUS" end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
-- The game's files: every path is there unless STATE.missingFiles names it
function GetFileIDFromPath(path)
    if STATE.missingFiles and STATE.missingFiles[path] then return nil end
    return 12345
end
-- The game's colour picker: remembers what it was opened with; a test "picks" by
-- setting STATE.picked and calling swatchFunc, or cancels with cancelFunc
ColorPickerFrame = {
    SetupColorPickerAndShow = function(self, info) self.info = info self.shown = true end,
    GetColorRGB = function() return STATE.picked[1], STATE.picked[2], STATE.picked[3] end,
}
-- An equipped item's tooltip: its name, then its lines
C_TooltipInfo = {
    GetInventoryItem = function(unit, slot)
        assert(unit == "player", "only your own gear is read")
        local item = STATE.equipped[slot]
        if not item then return nil end
        if item.hidden then return Secret({}) end
        local lines = { { leftText = item.name } }
        for _, text in ipairs(item.lines or {}) do
            -- (a line can be { text = , type = }: the game's line type, Enum.TooltipDataLineType)
            if type(text) == "table" then lines[#lines + 1] = { leftText = text.text, type = text.type }
            else lines[#lines + 1] = { leftText = text } end
        end
        if item.oldShape then   -- the text kept in each line's "args" instead
            for i, line in ipairs(lines) do
                lines[i] = { args = { { field = "leftColor" }, { field = "leftText", stringVal = line.leftText } } }
            end
        end
        return { lines = lines }
    end,
}
-- Your weapons' speeds: main hand, and off hand only while it holds a weapon (STATE.offSpeed)
function UnitAttackSpeed(unit) return 2.0, STATE.offSpeed end
function GetInventoryItemTexture(unit, slot) return STATE.equipped[slot] and STATE.equipped[slot].icon end
-- (STATE.equipped[slot].id: the item's ID)
function GetInventoryItemID(unit, slot) return STATE.equipped[slot] and STATE.equipped[slot].id end
function GetInventoryItemLink(unit, slot)
    local e = STATE.equipped[slot]
    if not e then return nil end
    -- (STATE.equipped[slot].enchant: its permanent enchant's ID, the link's second field)
    return ("|cffffffff|Hitem:%s:%s:::::::|h[%s]|h|r"):format(tostring(e.id or 0), tostring(e.enchant or ""), tostring(e.name))
end
-- Your shapeshift form: STATE.form = { icon =, spellId = } (none: no form)
function GetShapeshiftForm() return STATE.form and 1 or 0 end
function GetShapeshiftFormInfo(i)
    if i ~= 1 or not STATE.form then return nil end
    return STATE.form.icon, true, true, STATE.form.spellId
end
C_Item = { GetItemIconByID = function(id) return 134000 + id end,
    -- STATE.itemQuality[id], STATE.itemClass[id]: what the game knows of an item (nil: not loaded yet)
    GetItemQualityByID = function(id) return (STATE.itemQuality or {})[id] end,
    -- STATE.itemSpells[id]: the spell an item casts when it goes off
    GetFirstTriggeredSpellForItem = function(id, quality) return (STATE.itemSpells or {})[id] end,
    GetItemInfoInstant = function(id)
        return id, "Type", "SubType", "", 134000 + id, (STATE.itemClass or {})[id] or 0, 0
    end,
    -- STATE.weaponEnchants[slot]: a weapon's temporary enchants (0 main hand, 1 off hand), as the game lists them
    GetWeaponEnchantInfo = function(slot) return (STATE.weaponEnchants or {})[slot] or {} end }

-- The chat tabs (General, Combat Log, Loot), and the Combat Log window behind the second one
ChatFrame1 = newObj("ScrollingMessageFrame", "ChatFrame1")
ChatFrame2 = newObj("ScrollingMessageFrame", "ChatFrame2")
ChatFrame3 = newObj("ScrollingMessageFrame", "ChatFrame3")
ChatFrame2.__shown, ChatFrame3.__shown = false, false
COMBATLOG = ChatFrame2
ChatFrame1Tab = newObj("Button", "ChatFrame1Tab")
ChatFrame2Tab = newObj("Button", "ChatFrame2Tab")
ChatFrame3Tab = newObj("Button", "ChatFrame3Tab")
SELECTED_DOCK_FRAME = ChatFrame1
GENERAL_CHAT_DOCK = {}
-- What Blizzard's Combat Log does when its window shows and hides
-- The Combat Log's filters (Blizzard_CombatLog.lua, saved by the game): "My actions" first,
-- "What happened to me?" second. Tests pick one with Blizzard_CombatLog_Filters.currentFilter
-- (default 1, as on a new character).
QUICKBUTTON_NAME_MY_ACTIONS = "My actions"
QUICKBUTTON_NAME_ME = "What happened to me?"
local everywhere = { solo = true, party = true, raid = true }
Blizzard_CombatLog_Filters = { currentFilter = 1, filters = {
    { name = QUICKBUTTON_NAME_MY_ACTIONS, hasQuickButton = true, quickButtonDisplay = everywhere },
    { name = QUICKBUTTON_NAME_ME, hasQuickButton = true, quickButtonDisplay = everywhere },
} }
function ShowQuickButton(filter) return filter.hasQuickButton and filter.quickButtonDisplay.solo or false end
-- A quick button's click: only the game's own code may load a filter
function Blizzard_CombatLog_QuickButton_OnClick(id)
    if not SECURE then
        violation("Blizzard_CombatLog_QuickButton_OnClick from addon code")
        return
    end
    Blizzard_CombatLog_Filters.currentFilter = id
    ApplyFilterSettings()
end
-- The quick buttons are made when the Combat Log window shows (CombatLogQuickButtonFrameButton1, 2, ...)
local function UpdateQuickButtons()
    local n = 0
    for index, filter in ipairs(Blizzard_CombatLog_Filters.filters) do
        if ShowQuickButton(filter) then
            n = n + 1
            local name = "CombatLogQuickButtonFrameButton" .. n
            local button = rawget(_G, name) or (GAME and GAME[name])
            if not button then
                button = newObj("Button", name)
                button.__blizzard = true
                if GAME then GAME[name] = button else _G[name] = button end
            end
            button.__id = index
            button.__scripts.OnClick = function(self) Blizzard_CombatLog_QuickButton_OnClick(self.__id) end
        end
    end
end
ChatFrame2.__scripts.OnShow = function()
    C_CombatLog.SetFilteredEventsEnabled(true)
    ApplyFilterSettings()
    UpdateQuickButtons()
end
ChatFrame2.__scripts.OnHide = function() C_CombatLog.SetFilteredEventsEnabled(false) end
-- Clicking a tab shows its window and hides the others
local GAME   -- the game's globals (filled in at the end of this file)
-- Tests change one of the game's texts (another language's) with SetGameText(key, text)
function SetGameText(key, text) GAME[key] = text end
function FCFDock_GetSelectedWindow() return GAME.SELECTED_DOCK_FRAME end
local function TabClick(tab, button)
    if button ~= "LeftButton" then return end
    local windows = { [ChatFrame1Tab] = ChatFrame1, [ChatFrame2Tab] = ChatFrame2, [ChatFrame3Tab] = ChatFrame3 }
    local show = windows[tab]
    if show == GAME.SELECTED_DOCK_FRAME then return end
    GAME.SELECTED_DOCK_FRAME = show
    for _, window in pairs(windows) do
        if window ~= show then window:Hide() end
    end
    show:Show()
end
ChatFrame1Tab.__scripts.OnClick = TabClick
ChatFrame2Tab.__scripts.OnClick = TabClick
ChatFrame3Tab.__scripts.OnClick = TabClick
-- Your own click on a chat tab
function ClickTab(tab)
    SECURE = true
    tab.__scripts.OnClick(tab, "LeftButton", false)
    SECURE = false
end

-- A real click on a button: mouse down, then up. A secure button's macro runs
-- on one of the two (the "act on key down" setting decides which), as the
-- game's own code, and only if the button is listening for that half of the click.
-- (A /click line in a macro sends only the release: ClickButton(b, "LeftButton", true).)
-- The button's "useOnKeyDown" attribute, when set, overrides the game setting.
function ClickButton(b, which, releaseOnly)
    which = which or "LeftButton"
    local onDown = b.__attrs.useOnKeyDown
    if onDown == nil then onDown = STATE.useKeyDown end
    for _, down in ipairs(releaseOnly and { false } or { true, false }) do
        local wanted = down and "AnyDown" or "AnyUp"
        local listening = false
        for _, c in ipairs(b.__clicks or { "LeftButtonUp" }) do
            if c == wanted or c == (down and "LeftButtonDown" or "LeftButtonUp") then listening = true end
        end
        if listening then
            if b.__scripts.PreClick then b.__scripts.PreClick(b, which, down) end
            local kind = which == "RightButton" and b.__attrs.type2 or b.__attrs.type
            if b.__protected and down == onDown and kind == "macro" then
                SECURE = true
                for name in (b.__attrs.macrotext or ""):gmatch("/click ([^\n]+)") do
                    local target = _G[name]
                    if target and target.__scripts.OnClick then target.__scripts.OnClick(target, "LeftButton", false) end
                end
                SECURE = false
            end
            if b.__protected and down == onDown and kind == "attribute" and b.__attrs["attribute-name"] then
                b.__attrs[b.__attrs["attribute-name"]] = b.__attrs["attribute-value"]
            end
            if b.__scripts.OnClick then b.__scripts.OnClick(b, which, down) end
            if b.__scripts.PostClick then b.__scripts.PostClick(b, which, down) end
        end
    end
end

Secret = secret   -- tests make hidden values with Secret(123)
-- Forever's C_StringUtil (StringUtilDocumentation): takes hidden values, returns hidden strings.
-- The stub's hidden string holds the text the game would write ("<secret>" for the number).
C_StringUtil = {
    TruncateWhenZero = function(n)
        local hidden = issecretvalue(n)
        local v = hidden and n.v or n
        local text = math.floor(v) == 0 and "" or (hidden and "<secret>" or tostring(math.floor(v)))
        return hidden and secret(text) or text
    end,
    WrapString = function(infix, prefix, suffix)
        local hidden = issecretvalue(infix)
        local v = hidden and infix.v or infix
        local text = v == "" and "" or ((prefix or "") .. v .. (suffix or ""))
        return hidden and secret(text) or text
    end,
}
-- The game's clock in seconds (STATE.clock moves it)
function time() return STATE.clock or 1765400000 end
-- Forever's C_EncodingUtil (EncodingUtilDocumentation). The stub really compresses nothing: its
-- zlib stream holds the text in "stored" deflate blocks, which any zlib reads, so
-- tests/tools/decode_share.py can unpack what the tests pack. Base64 is the standard alphabet.
Enum = Enum or {}
Enum.CompressionMethod = { Deflate = 0, Zlib = 1, Gzip = 2 }
Enum.CompressionLevel = { Default = 0, OptimizeForSpeed = 1, OptimizeForSize = 2 }
do
    local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local function Adler(s)
        local a, b = 1, 0
        for i = 1, #s do
            a = (a + s:byte(i)) % 65521
            b = (b + a) % 65521
        end
        return b * 65536 + a
    end
    local function BE32(n)
        return string.char(math.floor(n / 16777216) % 256, math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
    end
    C_EncodingUtil = {
        calls = 0,
        CompressString = function(s, method)
            assert(type(s) == "string" and not issecretvalue(s), "CompressString takes a plain string")
            assert(method == Enum.CompressionMethod.Zlib, "the stub only does zlib")
            C_EncodingUtil.calls = C_EncodingUtil.calls + 1
            local out = { "\120\1" }
            local i = 1
            repeat
                local part = s:sub(i, i + 65534)
                i = i + #part
                local final = i > #s and 1 or 0
                local n = #part
                out[#out + 1] = string.char(final, n % 256, math.floor(n / 256), (65535 - n) % 256, math.floor((65535 - n) / 256))
                out[#out + 1] = part
            until i > #s
            out[#out + 1] = BE32(Adler(s))
            return table.concat(out)
        end,
        DecompressString = function(z)
            local out, i = {}, 3
            while true do
                local final, lo, hi = z:byte(i), z:byte(i + 1), z:byte(i + 2)
                local n = lo + hi * 256
                out[#out + 1] = z:sub(i + 5, i + 4 + n)
                i = i + 5 + n
                if final == 1 then break end
            end
            return table.concat(out)
        end,
        EncodeBase64 = function(s)
            local out = {}
            for i = 1, #s, 3 do
                local a, b, c = s:byte(i, i + 2)
                local n = a * 65536 + (b or 0) * 256 + (c or 0)
                local q = { math.floor(n / 262144) % 64, math.floor(n / 4096) % 64, math.floor(n / 64) % 64, n % 64 }
                out[#out + 1] = B64:sub(q[1] + 1, q[1] + 1) .. B64:sub(q[2] + 1, q[2] + 1)
                    .. (b and B64:sub(q[3] + 1, q[3] + 1) or "=") .. (c and B64:sub(q[4] + 1, q[4] + 1) or "=")
            end
            return table.concat(out)
        end,
        DecodeBase64 = function(s)
            s = s:gsub("[^%w%+/]", "")
            local out = {}
            for i = 1, #s, 4 do
                local n, k = 0, 0
                for j = i, i + 3 do
                    local ch = s:sub(j, j)
                    n = n * 64 + (ch ~= "" and (B64:find(ch, 1, true) - 1) or 0)
                    if ch ~= "" then k = k + 1 end
                end
                local bytes = string.char(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
                out[#out + 1] = bytes:sub(1, k - 1)
            end
            return table.concat(out)
        end,
    }
end
function Methods:SetFontObject(f) self.__font = f or self.__font end
function Methods:SetFont(path, size, flags) self.__font = { path, size, flags } return true end
function Methods:SetTextColor(r, g, b) self.__color = { r, g, b } end
function Methods:SetScale(s) self.__scale = s end
function Methods:SetJustifyH(j) self.__justify = j end
function Methods:SetShadowOffset(x, y) self.__shadow = { x, y } end
function Methods:SetHitRectInsets(l, r, t, b) self.__hitRect = { l, r, t, b } end
function Methods:SetWordWrap(on) self.__wrap = on end
-- (about 7 pixels a letter: close enough to place things by)
-- (letters, not bytes: a Cyrillic or accented letter is one letter wide)
local function Letters(t) return select(2, tostring(t or ""):gsub("[^\128-\191]", "")) end
STUB_LETTERS = Letters
function Methods:GetStringWidth() return Letters(self.__text) * 7 end
function Methods:GetTextWidth() return Letters(self.__text) * 7 end

-- Sounds the addon played, by sound kit number
-- (STATE.missingSounds[kit]: a sound this client doesn't have, which doesn't play)
SOUNDKIT = { MAP_PING = 3175, IG_QUEST_LIST_COMPLETE = 878, RAID_WARNING = 8959, READY_CHECK = 8960,
    UI_PROFESSION_CRAFTING_RESULT_CRIT = 208810, UI_RAID_BOSS_DEFEATED = 50111, UI_EPICLOOT_TOAST = 31578,
    UI_LOSS_OF_CONTROL_START = 34468 }
-- Sound files played (another addon's, shared through LibSharedMedia)
function PlaySoundFile(file, channel)
    STATE.soundFiles = STATE.soundFiles or {}
    STATE.soundFiles[#STATE.soundFiles + 1] = file
    return true
end
-- (STATE.soundVolumes: the volumeOverride each one was played with, nil when none)
function PlaySound(kit, channel, forceNoDuplicates, runFinishCallback, overridePriority, volumeOverride)
    if STATE.missingSounds and STATE.missingSounds[kit] then return false end
    STATE.sounds = STATE.sounds or {}
    STATE.sounds[#STATE.sounds + 1] = kit
    STATE.soundVolumes = STATE.soundVolumes or {}
    STATE.soundVolumes[#STATE.sounds] = volumeOverride
    return true, 1000 + #STATE.sounds
end
C_Sound = { GetSoundScaledVolume = function(handle) return 0.5 end }
-- In stealth (Stealth, Prowl, Shadowmeld): STATE.stealthed
function IsStealthed() return STATE.stealthed == true end

-- The game's English text (the same words the real client uses)
dofile((ADDON_DIR or ".") .. "/tests/strings_enus.lua")

DAMAGE_TEXT_FONT = "Fonts\\FRIZQT__.TTF"   -- the font of the game's own numbers in the world

-- Everything defined above that isn't a test control is the game's. An addon
-- may read it and add to its tables, but never replace it.
local TEST = { LOG = 1, ALL_FRAMES = 1, BLOCKED = 1, VIOLATIONS = 1, COMBAT = 1, SECRET_MODE = 1, SECURE = 1,
    STUB_METHODS = 1, STATE = 1, FAKE_TIME = 1, TIMERS = 1, TICKERS = 1, Advance = 1, Secret = 1, newObj = 1,
    ClickButton = 1, ClickTab = 1, WithoutGameText = 1, SetGameText = 1 }
GAME = {}
for k, v in pairs(_G) do
    if not STANDARD[k] and not TEST[k] then GAME[k] = v end
end
for k in pairs(GAME) do rawset(_G, k, nil) end
setmetatable(_G, {
    __index = GAME,
    __newindex = function(t, k, v)
        if GAME[k] ~= nil then
            violation("assigned the game's global " .. tostring(k))
            GAME[k] = v
        else
            rawset(t, k, v)
        end
    end,
})
for _, f in ipairs(ALL_FRAMES) do f.__blizzard = true end

-- Runs fn with none of the game's text available (a missing or odd-language client)
function WithoutGameText(fn)
    local hidden = {}
    for k, v in pairs(GAME) do
        if type(v) == "string" and k ~= "STANDARD_TEXT_FONT" then hidden[k] = v; GAME[k] = nil end
    end
    local ok, err = pcall(fn)
    for k, v in pairs(hidden) do GAME[k] = v end
    if not ok then error(err, 0) end
end
-- Runs fn on a client that has no timers
function WithoutTimers(fn)
    local timers = GAME.C_Timer
    GAME.C_Timer = nil
    local ok, err = pcall(fn)
    GAME.C_Timer = timers
    if not ok then error(err, 0) end
end
LOADED = true

-- (STATE.instance: "party", "raid", "pvp" or "arena" inside one; nil in the open world)
function IsInInstance() if STATE.instance then return true, STATE.instance end return false, "none" end
