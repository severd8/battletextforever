-- BattleText Forever: what the game's own floating combat text is told (COMBAT_TEXT_UPDATE):
-- mana, rage and energy spells give you, and buffs and debuffs during a fight.

local ADDON, ns = ...
local S = ns.S
local BT, IsSecret, Num, Str, SpellAfter = S.BT, S.IsSecret, S.Num, S.Str, S.SpellAfter

-- The game sends COMBAT_TEXT_UPDATE only while its own floating combat text is on
-- (enableFloatingCombatText), so these features keep that setting on (BlizzardHides) and hide the
-- game's text frame instead (HideGameText). Seen in game 2026-12-26 (a druid's fight): the kind is
-- plain text; every value with it (amounts, power type, buff names) is hidden, in and out
-- of a fight: it can be shown, not read.

-- Which of the features are on
function BT:WantsMana() return self.db.inPower and self.db.inPowerSpells and true or false end
function BT:WantsGameText()
    return self.db.enabled and (self:WantsMana() or self.db.nBuffsFight) and true or false
end

-- The game's text frame hidden (it does nothing while it isn't visible: Gethe forever,
-- Blizzard_CombatText OnEvent), or shown again if BattleText hid it. Only Hide and Show: nothing
-- of the game's is changed.
function BT:HideGameText(hide)
    local f = _G.CombatText
    if type(f) ~= "table" or not (f.Hide and f.Show and f.IsShown) then return end
    if hide then
        if f:IsShown() then
            f:Hide()
            self.gameTextHidden = true
        end
    elseif self.gameTextHidden then
        self.gameTextHidden = nil
        f:Show()
    end
end

-- Whether the game's text must stay out of sight while its setting is on for BattleText: the
-- player hides the game's numbers, or had that text off
function BT:GameTextUnwanted()
    if not self:WantsGameText() then return false end
    if self.db.hideBlizzard then return true end
    local was = self.db.savedCVars and self.db.savedCVars.enableFloatingCombatText
    if not was and GetCVar then
        local ok, now = pcall(GetCVar, "enableFloatingCombatText")
        was = ok and Str(now) or nil
    end
    return was == "0"
end

-- Listens only while a feature needs it
function BT:ListenGameText(events, on)
    if on and not self.gameTextOn then
        self.gameTextOn = pcall(events.RegisterEvent, events, "COMBAT_TEXT_UPDATE")
    elseif not on and self.gameTextOn then
        pcall(events.UnregisterEvent, events, "COMBAT_TEXT_UPDATE")
        self.gameTextOn = nil
    end
    -- (the event is about one unit, which the game's frame sets as it loads)
    if on and C_CombatText and C_CombatText.GetActiveUnit and C_CombatText.SetActiveUnit then
        local ok, unit = pcall(C_CombatText.GetActiveUnit)
        if ok and not IsSecret(unit) and unit == nil then pcall(C_CombatText.SetActiveUnit, "player") end
    end
end

local function Shown(v)
    if IsSecret(v) then return "hidden" end
    return tostring(v)
end

function BT:OnGameText(kind)
    kind = Str(kind)
    if not (kind and C_CombatText and C_CombatText.GetCurrentEventInfo) then return end
    local ok, a, b, c = pcall(C_CombatText.GetCurrentEventInfo)
    if not ok then return end
    if self.db.debug then self:Record("TEXT " .. kind .. " " .. Shown(a) .. ", " .. Shown(b) .. ", " .. Shown(c)) end
    if kind == "ENERGIZE" or kind == "PERIODIC_ENERGIZE" then
        if self:WantsMana() then self:GameTextGain(kind, a) end
    elseif kind:find("^SPELL_AURA_") then
        if self.db.nBuffsFight then self:GameTextAura(kind, a) end
    end
end

---------------------------------------------------------------------------
-- Mana and rage from spells
---------------------------------------------------------------------------
-- The type is hidden, and most of a cat druid's gains are combo points (they have their own line),
-- so a gain shows only when something that can be read says what it was:
--   a class with mana and no combo points, or a druid out of any form: mana
--   your rage rose with it, and it came with a cast of yours or over time: rage (a warrior's
--     combo points come with a white hit, whose own rage rises then too)
--   over time, and your mana rose with it: mana
--   a druid's, over time, in the frame of a heal named Thrill of Adventure: mana. (Seen in game: the
--     gain read "29 MANA" in cat form, with its heal; the next two came with a heal too, and the
--     game hid the mana bar, so no rise could be seen.)
-- Anything else isn't shown. Bloodrage and the like (POWER_SPELLS) have lines of their own, from the
-- bar, unless the game hides it; Life Tap always does.
local GAIN_NEAR, GAIN_WAIT = 0.1, 0.15
local HEAL_NAMED = 0.3   -- (a heal on you has its name by then: OnUnitCombat waits 0.25s)
local COMBO_CLASS = { DRUID = true, ROGUE = true, WARRIOR = true }

function BT:GainType(kind, at, cast)
    local okClass, _, class = pcall(UnitClass, "player")
    class = okClass and Str(class) or nil
    if not class then return nil end
    if not COMBO_CLASS[class] then return "MANA" end
    local okType, _, token = pcall(UnitPowerType, "player")
    token = okType and Str(token) or nil
    if class == "DRUID" and token == "MANA" then return "MANA" end
    local periodic = kind == "PERIODIC_ENERGIZE"
    local rage = self.barRise
    if token == "RAGE" and (cast or periodic) and rage and rage.kind == "RAGE" and math.abs(rage.at - at) <= GAIN_NEAR then
        return "RAGE", rage
    end
    local mana = self.manaRise
    if class == "DRUID" and periodic and self:ThrillGain(at) then return "MANA" end
    if class == "DRUID" and periodic and mana and math.abs(mana.at - at) <= GAIN_NEAR then return "MANA" end
    return nil
end

-- Rage a spell keeps giving after its cast (POWER_SPELLS with `ticks`: Bloodrage, 1 a second for 10s).
-- A gain over time that is one of them: within its time, no more than it gives, and not two at once. The
-- game hides the type and, for some players, the rage bar too, so nothing else can say what it was
-- (GitHub #196, a warrior's share: 5 casts, 10 gains over time after each, 0.78 to 1.32s apart, none
-- at any other time; all 50 were "type unknown, not shown").
local TICK_LATE, TICK_APART = 0.6, 0.5
function BT:NotePowerTicks(id, name)
    local ticks = self:PowerTicks(name)
    if ticks then self.powerTicks = { id = id, name = name, at = GetTime(), left = ticks, most = ticks } end
end

function BT:PowerTickFor(at)
    local from = self.powerTicks
    if not from or from.left <= 0 or at - (from.last or from.at) < TICK_APART
            or at - from.at > from.most + TICK_LATE then return nil end
    from.left, from.last = from.left - 1, at
    return from
end

function BT:ThrillGain(at) return self.thrillHeal ~= nil and self.thrillHeal.at == at end

function BT:GameTextGain(kind, amount)
    local at = GetTime()
    if self:LogCovers("power") then return end
    if self:HasShieldSpec() then self.energizeAt = at end   -- (its block then leaves the line to this one)
    local tickOf = kind == "PERIODIC_ENERGIZE" and self:PowerTickFor(at) or nil
    -- (the cast's own event comes just after the gain's, in the same frame)
    local function show(last)
        if self.combatEnergizeAt == at or not self:WantsMana() then return end   -- (UNIT_COMBAT showed it)
        local cast = kind == "ENERGIZE" and self.lastSpellcast
        cast = cast and cast.at == at and cast or nil
        if cast and self:IsLifeTap(cast.id, cast.name) then return end
        -- (Bloodrage and the like: from the bar when it can be read. The game hides it for some
        -- players, the author's druid's Shifting Power: then this is all there is)
        local own = cast and self:PowerSpell(cast.name)
        -- (one gain a cast: a second in its frame is something else's. GitHub #196: a block's, with
        -- Bloodrage, showed as Bloodrage again)
        if own and cast.gained then cast, own = nil, nil end
        if own then cast.gained = true end
        if own and self:BarRead(own) then return end
        local power, rise
        if own then power = own else power, rise = self:GainType(kind, at, cast) end
        if tickOf then power, cast = self:PowerSpell(tickOf.name), tickOf end
        -- (over time: a heal with it may still get its name)
        if kind == "PERIODIC_ENERGIZE" and not tickOf and not rise and not last then
            C_Timer.After(HEAL_NAMED - GAIN_WAIT, function() show(true) end)
            return
        end
        if kind == "PERIODIC_ENERGIZE" and not tickOf and self:ThrillGain(at) then cast = self.thrillHeal end
        if self.db.debug then self:Record("  gain: " .. (power or "type unknown, not shown") .. " " .. tostring(cast and cast.name), at) end
        if not power then return end
        if rise then
            if rise.taken then return end
            rise.taken = true   -- (not again as one of "All rage and energy gains")
        end
        local after = " " .. (Str(_G[power]) or power)
        if self:ShieldSpecFor(at) then
            local spec = self:ShieldSpecAfter()
            if not spec then return end
            after = after .. spec
        elseif cast and cast.name then
            local rule = self:SpellRule(cast.name)
            if rule and rule.hide then return end
            after = after .. SpellAfter(self:SpellParts("in", self:IconText(cast.id), cast.name))
        end
        local n = Num(amount)
        if IsSecret(amount) then
            self:Emit(self:Area("InPower"), "+", self.TEXT_COLORS.power, { secret = amount, after = after })
        elseif n and n > 0 then
            self:Emit(self:Area("InPower"), "+" .. S.Commas(n) .. after, self.TEXT_COLORS.power)
        end
    end
    if C_Timer and C_Timer.After then C_Timer.After(GAIN_WAIT, function() show() end) end
end

---------------------------------------------------------------------------
-- Buffs and debuffs during a fight
---------------------------------------------------------------------------
-- Out of a fight your buffs can be read, and "Buffs" shows them (SeenBuffs).
function BT:GameTextAura(kind, name)
    if not InCombatLockdown() then return end
    local on = kind:find("^SPELL_AURA_START") and true or false
    if not on and not kind:find("^SPELL_AURA_END") then return end
    self.fightAuras = true   -- (what changed in this fight has been shown: SeenBuffs)
    local color = kind:find("HARMFUL") and self.TEXT_COLORS.inDamage or self.TEXT_COLORS.buff
    if IsSecret(name) then
        self:Notify(on and "+" or "-", color, { secret = name, words = true })
    elseif Str(name) and name ~= "" then
        self:Notify((on and "+" or "-") .. name, color)
    end
end
