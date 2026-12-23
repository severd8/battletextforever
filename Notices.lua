-- BattleText Forever: notifications, experience and loot, the Start button.
-- (Split from Core.lua in 1.33.0. Core.lua's shared locals come through ns.S, below.)

local ADDON, ns = ...
local S = ns.S
local DEFAULTS = S.DEFAULTS
local BT, T, L, Print, IsSecret, Num = S.BT, S.T, S.L, S.Print, S.IsSecret, S.Num
local Str, IsEnglish, Commas, PERIODIC_SPELLS, NEXT_SWING_SPELLS, SHIELD_SPELLS = S.Str, S.IsEnglish, S.Commas, S.PERIODIC_SPELLS, S.NEXT_SWING_SPELLS, S.SHIELD_SPELLS
local SEAL_SPELLS, JUDGEMENT, SELF_BUFFS, FLIGHT_SPELLS, HAWK_SPELL, RANGED_SPELLS = S.SEAL_SPELLS, S.JUDGEMENT, S.SELF_BUFFS, S.FLIGHT_SPELLS, S.HAWK_SPELL, S.RANGED_SPELLS
local ATTACK_SPELL, THROWN_ITEMS, AREA_SPELLS, REACTIVE_SPELLS, DISPEL_SPELLS, HEAL_OR_HARM = S.ATTACK_SPELL, S.THROWN_ITEMS, S.AREA_SPELLS, S.REACTIVE_SPELLS, S.DISPEL_SPELLS, S.HEAL_OR_HARM
local LIGHTS_VIGIL, PRAYER_OF_MENDING, LIFE_TAP, INTERRUPT_SPELLS, POISON_SPELLS, TOUCH_OF_THE_GRAVE = S.LIGHTS_VIGIL, S.PRAYER_OF_MENDING, S.LIFE_TAP, S.INTERRUPT_SPELLS, S.POISON_SPELLS, S.TOUCH_OF_THE_GRAVE

---------------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------------
function BT:Notify(text, color, opts)
    self:Emit(self:Area("Notify"), text, color or self.TEXT_COLORS.notify, opts)
end

-- Stealthed: a steady "Stealthed" while you're in stealth (a rogue's Stealth, a druid's Prowl,
-- Shadowmeld), until you come out (a player's ask, GitHub #51). The game says it with IsStealthed
-- and UPDATE_STEALTH, neither hidden from addons on Forever. Until it's moved it sits just above the
-- notifications (above the "Low mana" sign when that one shows). Since 1.53.0 (GitHub #51 again) it
-- has its own font, size and color (or your class's), and a box of its own to drag anywhere, like
-- over your unit frame: with "Move the text areas" on, the box shows with the sign in it.
function BT:UpdateStealthSign()
    local sign = self.stealthSign
    local area = self.areas and self.areas[self:Area("Notify")]
    local on = false
    if IsStealthed then
        local ok, v = pcall(IsStealthed)
        on = ok and not IsSecret(v) and v == true
    end
    local wanted = area and self.db.nStealth and self.db.enabled and true or false
    local unlocked = wanted and not self.db.locked
    local show = wanted and (on or unlocked)   -- (unlocked: in its box, to place it and see its look)
    if self.db.debug and on ~= self.stealthOn then
        self:Record(("STEALTH %s"):format(on and "on" or "off"))
    end
    self.stealthOn = on
    local holder = (wanted or self.stealthHolder) and self:StealthHolder()
    if holder then
        holder.box:SetShown(unlocked)
        if not unlocked and self.selectedArea == holder.box then self:SelectArea(nil) end
    end
    if not show then
        if sign then sign:Hide() end
        return
    end
    local styled
    sign, styled = self:StyleSign(sign, area, L["Stealthed"], self:StealthColor(), self:StealthLook())
    self.stealthSign = sign
    if not styled then return end
    sign:Show()
    self:PlaceStealthSign()
end

-- The sign's font path, size and outline (Stealthed tab). Its own size since 1.53.0: it took the
-- crit size, so the Crit size slider resized it (GitHub #51).
function BT:StealthLook()
    local db = self.db
    local size = Num(db.stealthSize) or DEFAULTS.stealthSize
    local range = self.RANGES and self.RANGES.stealthSize
    if range then size = math.max(range[1], math.min(range[2], size)) end
    return self:FontPath(true, db.stealthFont), math.floor(size + 0.5), self:OutlineFlags(true)
end

-- Its color: its own, or your class's ("Class color")
function BT:StealthColor()
    if self.db.stealthClassColor and UnitClass then
        local ok, _, class = pcall(UnitClass, "player")
        -- (UnitClass is SecretWhenUnitIdentityRestricted: the class read once is kept)
        if ok and not IsSecret(class) and type(class) == "string" then self.playerClass = class end
        class = self.playerClass
        if class then
            local cc
            if C_ClassColor and C_ClassColor.GetClassColor then
                local okC, c = pcall(C_ClassColor.GetClassColor, class)
                if okC and type(c) == "table" then cc = c end
            end
            cc = cc or (type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class])
            if type(cc) == "table" and Num(cc.r) and Num(cc.g) and Num(cc.b) then return { cc.r, cc.g, cc.b } end
        end
    end
    return self.TEXT_COLORS.stealth
end

-- Where it was put (x, y of its middle from the screen's middle), or nil: the usual spot
function BT:StealthSpot()
    local spot = self.db.stealthSpot
    if type(spot) == "table" and type(spot.x) == "number" and type(spot.y) == "number" then return spot end
end

-- Where its middle is now, from the screen's middle (for the arrow keys)
function BT:StealthSpotXY()
    local spot = self:StealthSpot()
    if spot then return spot.x, spot.y end
    local h = self.stealthHolder
    if not h then return nil end
    local cx, cy = h:GetCenter()
    local ux, uy = UIParent:GetCenter()
    cx, cy, ux, uy = Num(cx), Num(cy), Num(ux), Num(uy)
    if not (cx and cy and ux and uy) then return nil end
    return math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5)
end

-- The frame the sign hangs from, and its box (shown while the areas are unlocked): drag the box,
-- or click it and use the arrow keys (SelectArea, NudgeKey)
function BT:StealthHolder()
    local h = self.stealthHolder
    if h then return h end
    h = CreateFrame("Frame", nil, UIParent)
    h:SetSize(120, 30)
    h:SetMovable(true)
    h:SetClampedToScreen(true)
    local box = CreateFrame("Frame", nil, h)
    box:SetFrameStrata("MEDIUM")   -- (under the sign, which is HIGH)
    box:SetPoint("TOPLEFT", h, "TOPLEFT", -8, 22)
    box:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 8, -4)
    T.Panel(box, 0.6)
    box.header = CreateFrame("Frame", nil, box)
    box.header:SetPoint("TOPLEFT")
    box.header:SetPoint("TOPRIGHT")
    box.header:SetHeight(18)
    T.HeaderStrip(box.header, L["Stealthed"])
    box:EnableMouse(true)
    box:RegisterForDrag("LeftButton")
    box:SetScript("OnDragStart", function() h:StartMoving() end)
    box:SetScript("OnDragStop", function()
        h:StopMovingOrSizing()
        BT:SaveStealthSpot()
    end)
    box.selected = T.Border(box, T.C.gold)
    for _, edge in ipairs(box.selected) do edge:Hide() end
    box:SetScript("OnMouseDown", function() BT:SelectArea(box) end)
    box:Hide()
    box.mover, box.isStealth = box, true   -- (SelectArea shows a picked box's gold edge on its mover)
    h.box = box
    self.stealthHolder = h
    return h
end

function BT:SaveStealthSpot()
    local h = self.stealthHolder
    if not h then return end
    local cx, cy = h:GetCenter()
    local ux, uy = UIParent:GetCenter()
    cx, cy, ux, uy = Num(cx), Num(cy), Num(ux), Num(uy)
    if cx and cy and ux and uy then
        self.db.stealthSpot = { x = math.floor(cx - ux + 0.5), y = math.floor(cy - uy + 0.5) }
    end
    h.placed = nil
    self:PlaceStealthSign()
end

-- Where it was put; else just above the notifications, or above the "Low mana" sign while that
-- one shows. The sign's bottom sits on its holder's bottom.
function BT:PlaceStealthSign()
    local sign, h = self.stealthSign, self.stealthHolder
    if not sign or not sign.area or not h then return end
    local spot = self:StealthSpot()
    local place
    if spot then
        place = spot.x .. "," .. spot.y
    else
        local below = self.manaSign
        local up = 6
        if below and below:IsShown() and below.area == sign.area then up = up + (below.fontSize or 0) + 4 end
        sign.up = up
        place = tostring(sign.area) .. up
    end
    local w = sign.text.GetStringWidth and Num(sign.text:GetStringWidth()) or 0
    h:SetSize(math.max(100, math.ceil(w) + 12), (sign.fontSize or 20) + 4)
    if h.placed ~= place then
        h.placed = place
        h:ClearAllPoints()
        if spot then
            h:SetPoint("CENTER", UIParent, "CENTER", spot.x, spot.y)
        else
            h:SetPoint("BOTTOM", sign.area, "TOP", 0, sign.up)
        end
    end
    if sign.holder ~= h then
        sign.holder = h
        sign:ClearAllPoints()
        sign:SetPoint("BOTTOM", h, "BOTTOM", 0, 0)
    end
end

function BT:OnXP()
    local xp, max = Num(UnitXP("player")), Num(UnitXPMax("player"))
    if not xp or not max then return end
    local last, lastMax = self.lastXP, self.lastXPMax
    self.lastXP, self.lastXPMax = xp, max
    if not last or not self.db.nXP then return end
    local gained = xp - last
    if gained < 0 and lastMax then gained = (lastMax - last) + xp end   -- levelled up
    if gained > 0 then self:Notify(L["+%s XP"]:format(Commas(gained)), self.TEXT_COLORS.xp) end
end

-- A game sentence like "You receive loot: %sx%d." as a pattern that matches it
local function SentencePattern(fmt)
    local p = fmt:gsub("%%%d*%$?s", "\1"):gsub("%%%d*%$?d", "\2")
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("\1", "(.+)"):gsub("\2", "(%%d+)")
    return "^" .. p
end

-- An item link's quality (0 Poor .. 7 Heirloom): the game's newer links say it ("|cnIQ2:"), older
-- ones by their colour; else the item's own, if the game has it. nil when none of those knows.
local QUALITY_BY_COLOR = { ["9d9d9d"] = 0, ffffff = 1, ["1eff00"] = 2, ["0070dd"] = 3, a335ee = 4, ff8000 = 5,
    e6cc80 = 6, ["00ccff"] = 7 }
function BT.LinkQuality(link, id)
    local q = tonumber(link:match("^|cnIQ(%d+):"))
    if q then return q end
    local hex = link:match("^|c%x%x(%x%x%x%x%x%x)")
    q = hex and QUALITY_BY_COLOR[hex:lower()]
    if q then return q end
    if id and C_Item and C_Item.GetItemQualityByID then
        local ok, quality = pcall(C_Item.GetItemQualityByID, id)
        if ok and not IsSecret(quality) and type(quality) == "number" then return quality end
    end
end

-- Loot of at least the "Minimum quality" (Notifications tab) shows. Quest items always do, and
-- an item whose quality can't be told does too (better one line too many than a missed epic).
local QUEST_ITEM_CLASS = 12   -- (Enum.ItemClass.Questitem)
function BT:LootShown(link, id)
    local least = tonumber(self.db.lootQuality) or 0
    if least <= 0 then return true end
    if id and C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
        if ok and not IsSecret(classID) and classID == QUEST_ITEM_CLASS then return true end
    end
    local q = BT.LinkQuality(link, id)
    return q == nil or q >= least
end

-- "You receive loot: [Linen Cloth]x2." -> "+2 [Linen Cloth]"
local LOOT_KEYS = { "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF",
    "LOOT_ITEM_CREATED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF" }
local LOOT_FALLBACK = { LOOT_ITEM_SELF = "You receive loot: %s", LOOT_ITEM_PUSHED_SELF = "You receive item: %s",
    LOOT_ITEM_CREATED_SELF = "You create: %s" }
function BT:OnLoot(message)
    message = Str(message)
    if not message or not self.db.nLoot then return end
    -- Only your own loot: the line is one of the game's sentences for it
    if not self.lootPatterns then
        self.lootPatterns = {}
        for _, key in ipairs(LOOT_KEYS) do
            local fmt = Str(_G[key]) or LOOT_FALLBACK[key]
            if fmt then self.lootPatterns[#self.lootPatterns + 1] = SentencePattern(fmt) end
        end
    end
    local mine = false
    for _, pattern in ipairs(self.lootPatterns) do
        if message:find(pattern) then mine = true break end
    end
    if not mine then return end
    local link = message:match("(|c[^|]*|Hitem:.-|h.-|h|r)") or message:match("(|Hitem:.-|h.-|h)")
    if not link then return end
    local count = tonumber(message:match("|h|r?x(%d+)")) or 1
    local id = tonumber(link:match("|Hitem:(%d+)"))
    if not self:LootShown(link, id) then return end
    local icon = ""
    if id and self.db.nIcons and C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, id)
        if ok and not IsSecret(tex) and tex then icon = self:IconTag(tex) end
    end
    self:Notify(icon .. "+" .. count .. " " .. link, self.TEXT_COLORS.loot)
end

-- Money you loot: "+1g 25s 30c", read with the game's own words for gold, silver
-- and copper (GOLD_AMOUNT etc.), so it works in any language. A line it can't
-- read shows as the game wrote it.
local function MoneyAmountPattern(fmt)
    if not fmt then return nil end

    local p = fmt:gsub("%%d", "\1")
    p = p:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")
    p = p:gsub("\1", "(%%d+)")
    return p
end

function BT:OnMoney(message)
    message = Str(message)
    if not message or not self.db.nMoney then return end

    if not self.moneyPatterns then
        self.moneyPatterns = {
            gold = MoneyAmountPattern(GOLD_AMOUNT),
            silver = MoneyAmountPattern(SILVER_AMOUNT),
            copper = MoneyAmountPattern(COPPER_AMOUNT),
        }
    end

    local function ExtractAmount(pattern)
        if not pattern then return 0 end
        return tonumber(message:match(pattern)) or 0
    end

    local gold = ExtractAmount(self.moneyPatterns.gold)
    local silver = ExtractAmount(self.moneyPatterns.silver)
    local copper = ExtractAmount(self.moneyPatterns.copper)

    if gold == 0 and silver == 0 and copper == 0 then
        return self:OnChatNotice("nMoney", message, self.TEXT_COLORS.notify)
    end

    local parts = {}
    if gold > 0 then parts[#parts + 1] = "|cFFFFD700" .. gold .. L["g"] .. "|r" end
    if silver > 0 then parts[#parts + 1] = "|cFFC0C0C0" .. silver .. L["s"] .. "|r" end
    if copper > 0 then parts[#parts + 1] = "|cFFCD7F32" .. copper .. L["c"] .. "|r" end

    self:Notify(L["+%s %s %s"]:format(parts[1] or "", parts[2] or "", parts[3] or ""):gsub("%s+$", ""), self.TEXT_COLORS.loot)
end

-- Professions whose spell has another name than the skill (the rest are found by name)
local SKILL_SPELLS = { Herbalism = 2366, Mining = 2575, Fishing = 7620 }

-- A skill-up's icon: the skill's spell, when the game has one ("Your skill in Cooking has increased to 5")
function BT:SkillIcon(message)
    if not self.db.nIcons then return "" end
    -- (the game's sentence can number its parts, as German does: "Eure Fertigkeit '%1$s' hat sich
    -- auf %2$d erhöht.", and a language may put the number first)
    if not self.skillPattern then
        self.skillPattern = SentencePattern(Str(SKILL_RANK_UP) or "Your skill in %s has increased to %d.")
    end
    local ok, a, b = pcall(string.match, message, self.skillPattern)
    if not ok or not a then return "" end
    local skill = tonumber(a) and b or a
    if not skill then return "" end
    return self:IconText(SKILL_SPELLS[skill] or skill)
end

-- /btf check: asks the game about every spell, skill, text and icon BattleText
-- relies on, on any character (the game knows every spell, not only your class's).
-- Prints what's missing or named differently, and keeps the report for /btf copy.
function BT:CheckGameData()
    local report, problems = {}, 0
    local function line(ok, text)
        if not ok then problems = problems + 1 end
        report[#report + 1] = (ok and "ok      " or "PROBLEM ") .. text
    end
    local english = GetLocale ~= nil and IsEnglish()
    local function spell(id, expected, what)
        local ok, name = pcall(C_Spell.GetSpellName, id)
        name = ok and Str(name) or nil
        if not name then
            line(false, ("%s %d (%s): not in this game"):format(what, id, expected))
        elseif english and name ~= expected then
            line(false, ("%s %d: the game calls it %s, BattleText expects %s"):format(what, id, name, expected))
        else
            line(true, ("%s %d: %s"):format(what, id, name))
        end
    end
    for _, e in ipairs(PERIODIC_SPELLS) do spell(e[1], e[2], "tick") end
    for _, e in ipairs(SHIELD_SPELLS) do spell(e[1], e[2], "shield") end
    for _, e in ipairs(SEAL_SPELLS) do spell(e[1], e[2], "seal") end
    for _, e in ipairs(SELF_BUFFS) do spell(e[1], e[2], "buff") end
    for _, e in ipairs(NEXT_SWING_SPELLS) do spell(e[1], e[2], "next swing") end
    for _, e in ipairs(FLIGHT_SPELLS) do spell(e[1], e[2], "flies") end
    spell(HAWK_SPELL[1], HAWK_SPELL[2], "hawk")
    for id, e in pairs(RANGED_SPELLS) do spell(id, e[1], "ranged") end
    line(self:IconText(ATTACK_SPELL) ~= "", "swing icon " .. ATTACK_SPELL .. " (no weapon): "
        .. (self:IconText(ATTACK_SPELL) ~= "" and "found" or "missing"))
    for _, e in ipairs(THROWN_ITEMS) do spell(e[1], e[2], "thrown") end
    for _, e in ipairs(AREA_SPELLS) do spell(e[1], e[2], "keeps hitting") end
    for _, e in ipairs(REACTIVE_SPELLS) do spell(e[1], e[2], "alert") end
    for _, e in ipairs(DISPEL_SPELLS) do spell(e[1], e[2], "dispel") end
    for _, e in ipairs(POISON_SPELLS) do spell(e[1], e[2], "poison") end
    for _, e in ipairs(INTERRUPT_SPELLS) do spell(e[1], e[2], "interrupt") end
    spell(JUDGEMENT[1], JUDGEMENT[2], "seal")
    for _, id in ipairs(TOUCH_OF_THE_GRAVE) do spell(id, TOUCH_OF_THE_GRAVE.name, "racial") end
    for _, e in ipairs(HEAL_OR_HARM) do spell(e[1], e[2], "heal or harm") end
    for _, id in ipairs(LIGHTS_VIGIL) do spell(id, LIGHTS_VIGIL.name, "party heal") end
    for _, id in ipairs(PRAYER_OF_MENDING) do spell(id, PRAYER_OF_MENDING.name, "heals as it jumps") end
    for _, id in ipairs(LIFE_TAP) do spell(id, LIFE_TAP.name, "health into mana") end
    local skillNames = { [2366] = "Herbalism", [2575] = "Mining", [7620] = "Fishing" }
    for skill, id in pairs(SKILL_SPELLS) do spell(id, skillNames[id] or skill, "skill " .. skill) end
    line(Str(SKILL_RANK_UP) ~= nil, "text SKILL_RANK_UP: " .. tostring(Str(SKILL_RANK_UP)))
    local getFile = GetFileIDFromPath
    if getFile then
        local icons = { T.LOGO }
        for _, t in ipairs(self.CONFIG_TABS or {}) do icons[#icons + 1] = t.icon end
        for _, path in ipairs(icons) do
            local ok, id = pcall(getFile, path)
            line(ok and Num(id) ~= nil, "icon " .. path)
        end
    end
    self.recorded = {}
    for _, text in ipairs(report) do self:Record(text) end
    if problems == 0 then
        Print(L["all %d checks passed."]:format(#report))
    else
        Print(L["%d of %d checks found a problem:"]:format(problems, #report))
        for _, text in ipairs(report) do
            if text:find("^PROBLEM") then print("  " .. text:gsub("^PROBLEM ", "")) end
        end
        Print(L["type /btf copy to copy the full report."])
    end
    return problems, report
end

-- Chat lines shown as they are, minus the trailing period
function BT:OnChatNotice(setting, message, color)
    message = Str(message)
    if not message or not self.db[setting] then return end
    local icon = setting == "nSkill" and self:SkillIcon(message) or ""
    self:Notify(icon .. (message:gsub("%.%s*$", "")), color)
end

---------------------------------------------------------------------------
-- Getting the combat log lines flowing
--
-- The game's Combat Log code loads its filter when it loads at login, then turns
-- the lines off because its window is hidden (and again whenever it hides).
-- An addon can't load the filter itself, but it can turn the lines back on, so
-- BattleText does that at login and keeps them coming. If a fight ends and no
-- line came, the filter didn't load: the Start button shows, and its click opens
-- and closes the Combat Log tab, which loads it.
---------------------------------------------------------------------------
-- The Combat Log window. COMBATLOG is set by Blizzard's Combat Log code once
-- it has loaded and put its own show/hide handlers on the window.
-- Before that (Blizzard_CombatLog is load-on-demand), the window is ChatFrame2 all the same
-- (FloatingChatFrame's IsCombatLog), so its OnShow is hooked either way.
function BT:CombatLogFrame()
    return _G.COMBATLOG or _G.ChatFrame2
end

function BT:KeepLogFlowing()
    if not self.db.enabled then return end
    if C_CombatLog and C_CombatLog.SetFilteredEventsEnabled then
        pcall(C_CombatLog.SetFilteredEventsEnabled, true)
    end
end

-- Turned off: leave the lines the way the game has them (on only while its
-- Combat Log window is showing)
function BT:StopLogFlowing()
    local log = self:CombatLogFrame()
    if log and log.IsShown and log:IsShown() then return end
    if C_CombatLog and C_CombatLog.SetFilteredEventsEnabled then
        pcall(C_CombatLog.SetFilteredEventsEnabled, false)
    end
end

function BT:BuildStartButton()
    -- A secure button can't be set up in combat (after a /reload mid-fight)
    if self.startButton then return end
    if InCombatLockdown() then
        self.startPending = true
        return
    end
    local b = CreateFrame("Button", "BattleTextForeverStart", UIParent, "SecureActionButtonTemplate")
    b:SetSize(170, 26)
    b:SetPoint("TOP", UIParent, "TOP", 0, -140)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("AnyUp", "AnyDown")
    -- Act on the release, whatever "act on key down" is set to: a /click in a macro
    -- only sends the release, so /click BattleTextForeverStart in your own macro works
    b:SetAttribute("useOnKeyDown", false)
    -- The shared header bar: logo, then the words in gold on red
    T.HeaderStrip(b, L["Start BattleText"])
    b:FitLogo(26)
    b.icon, b.label = b.logo, b.text
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Start BattleText"], T.C.gold[1], T.C.gold[2], T.C.gold[3])
        GameTooltip:AddLine(L["BattleText couldn't turn on the game's combat lines by itself. "
            .. "This click opens the Combat Log tab once and switches back, which starts them."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Playing alone, your hits show without it. In a group, BattleText needs those lines to tell "
            .. "your hits from everyone else's."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Right-click to hide it until you log in again."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Right-click hides it until the next login: a harmless secure action instead of the macro
    b:SetAttribute("type2", "attribute")
    b:SetAttribute("attribute-name", "btf-hidden")
    b:SetAttribute("attribute-value", true)
    -- Go back to whichever chat tab is selected right now
    b:SetScript("PreClick", function() BT:SetStartMacro() end)
    -- The click has opened and closed the tab; the game turned the lines off
    -- again when it closed, so turn them back on
    b:SetScript("PostClick", function(_, button)
        if button == "RightButton" then
            BT.startHidden = true
            BT:UpdateStartButton()
            return
        end
        BT:KeepLogFlowing()
        BT:CheckStarted()
    end)
    b:Hide()
    self.startButton = b
    self:SetStartMacro()
end

-- The chat window that's selected right now, and the name of its tab (to click back to)
function BT:SelectedChatTab()
    local selected
    if FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK then
        local ok, frame = pcall(FCFDock_GetSelectedWindow, GENERAL_CHAT_DOCK)
        if ok then selected = frame end
    end
    selected = selected or _G.SELECTED_DOCK_FRAME
    local back = "ChatFrame1Tab"
    if selected and selected.GetName then
        local name = Str(selected:GetName())
        if name and _G[name .. "Tab"] then back = name .. "Tab" end
    end
    return selected, back
end

-- The click: open the Combat Log tab, then go back to the tab you were on.
-- If you're already on the Combat Log tab, leave it and come back.
-- Once the lines are flowing it does nothing, so a /click BattleTextForeverStart
-- in a macro you press all the time doesn't flick your chat tabs.
function BT:SetStartMacro()
    local b = self.startButton
    if not b or InCombatLockdown() then return end
    if self.started then
        if b.macro ~= false then
            b.macro = false
            b:SetAttribute("type", nil)
            b:SetAttribute("macrotext", nil)
        end
        return
    end
    local selected, back = self:SelectedChatTab()
    local macro
    if selected and selected == _G.ChatFrame2 then
        macro = "/click ChatFrame1Tab\n/click ChatFrame2Tab"
    else
        macro = "/click ChatFrame2Tab\n/click " .. back
    end
    if b.macro == macro then return end
    b.macro = macro
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", macro)
end

-- A click that didn't open the Combat Log: a chat addon (Chattynator and the like)
-- has replaced the game's chat window and keeps its tabs hidden, so the click
-- reaches a tab nobody can see. Say so, once. (Looked at a moment later: the click
-- comes down and up, and only one of them runs the macro.)
function BT:CheckStarted()
    local function check()
        if BT.started or BT.startFailSaid then return end
        -- (the game's Combat Log tab is right there: the click reached it, so a chat addon isn't the
        -- reason; the button stays for another try and nothing is said)
        local tab = _G.ChatFrame2Tab
        if tab and tab.IsVisible and tab:IsVisible() then return end
        BT.startFailSaid = true
        Print(L["the click couldn't open the game's Combat Log tab. A chat addon (like Chattynator) may be "
            .. "hiding it, and there's no real way around that. Alone, your hits still show without it; in a group, "
            .. "other people's hits may show as yours. Right-click the button to hide it."])
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, check) else check() end
end

-- Only needed when BattleText couldn't start the lines itself: shown after a fight
-- that ended with no line (startNeeded), until the Combat Log window has been
-- shown or a line has arrived (or right-clicked away)
function BT:UpdateStartButton()
    if not self.startButton then
        if self.built then self:BuildStartButton() end
        if not self.startButton then return end
    end
    local b = self.startButton
    local show = self.db.enabled and self.startNeeded and not self.started and not self.startHidden
        and not self:NativePowerOwnsFeed() or false
    if show == b.wanted then return end
    if InCombatLockdown() then
        self.startPending = true   -- showing or hiding a secure button waits for combat to end
        return
    end
    b.wanted = show
    b:SetShown(show)
end

-- A fight ended and no line came: BattleText couldn't start by itself, so the Start
-- button shows, and (once a session) a line in chat says so
function BT:CheckAutoStart()
    if self.started or not self.db.enabled or self:NativePowerOwnsFeed() then return end
    -- "My actions" has lines only for what you do: a fight where you only got hit (a mob caught you
    -- and you ran, or it died to someone else) proves nothing (1.24.2: the button and its chat line
    -- came for a player whose lines were fine)
    if not self.actedInFight then return end
    self.startNeeded = true
    self:UpdateStartButton()
    if not self.startReminded then
        self.startReminded = true
        self:RemindStart()
    end
end

function BT:RemindStart()
    if not (self.db.enabled and self.db.startReminder) or self.started or self.startHidden then return end
    local key = GetBindingKey and Str(GetBindingKey("CLICK BattleTextForeverStart:LeftButton"))
    Print((key and L["click %s at the top of your screen (or press %s). It names your bleed ticks and, in a group, "
            .. "leaves other people's hits out."] or L["click %s at the top of your screen. It names your bleed ticks and, "
            .. "in a group, leaves other people's hits out."]):format("|cffffd100" .. L["Start BattleText"] .. "|r", key))
end

-- When the Combat Log window is shown the game loads its filter (so the lines
-- start); when it hides, the game turns them off, and we turn them back on
function BT:HookCombatLog()
    local log = self:CombatLogFrame()
    if not log or self.hooked then return end
    self.hooked = true
    log:HookScript("OnShow", function()
        BT.started = true
        BT:UpdateStartButton()
    end)
    log:HookScript("OnHide", function() BT:KeepLogFlowing() end)
end

---------------------------------------------------------------------------
-- The Combat Log's filter: "My actions"
--
-- BattleText names your hits by the game's own line for each of them, and the
-- lines it gets are the ones the Combat Log tab's filter lets through. On
-- "My actions" every attack of yours brings its line (Claw, Rake and Rip ticks,
-- white hits, "You killed ..."). On another filter, like "What happened to me?",
-- they don't come, and BattleText has to name your hits by timing alone, which
-- is where most wrong names came from (the author's logs, 2026-11-30: on "What happened
-- to me?" no line for any attack of his; on "My actions" all of them).
-- An addon can't change the filter (only the game's own code may load one), but
-- the game's quick button on the Combat Log tab can, and a secure button can click
-- it: open the Combat Log tab, click "My actions", go back to your tab. The game
-- keeps the choice (it's saved), so it's a one-time click.
---------------------------------------------------------------------------
-- The "My actions" filter's place in the game's list, and the one you're on
-- (nil when the game's Combat Log hasn't loaded, or "My actions" was renamed)
function BT:LogFilters()
    local saved = _G.Blizzard_CombatLog_Filters
    local name = Str(_G.QUICKBUTTON_NAME_MY_ACTIONS)
    if type(saved) ~= "table" or type(saved.filters) ~= "table" or not name then return end
    local mine
    for i, filter in ipairs(saved.filters) do
        if type(filter) == "table" and Str(filter.name) == name then mine = i break end
    end
    local current = Num(saved.currentFilter)
    if not mine or not current then return end
    local on = saved.filters[current]
    return mine, current, type(on) == "table" and Str(on.name) or "?"
end

-- The quick button that picks "My actions": the game numbers its quick buttons
-- by the filters that have one showing (alone, in a party or in a raid), in order
-- (Blizzard_CombatLog_Update_QuickButtons)
function BT:MyActionsButton(mine)
    local saved = _G.Blizzard_CombatLog_Filters
    local n = 0
    for i, filter in ipairs(saved.filters) do
        local shown
        if type(_G.ShowQuickButton) == "function" then
            local ok, v = pcall(_G.ShowQuickButton, filter)
            shown = ok and v
        else
            shown = type(filter) == "table" and filter.hasQuickButton
        end
        if shown then n = n + 1 end
        if i == mine then return shown and ("CombatLogQuickButtonFrameButton" .. n) or nil end
    end
end

-- A dedicated native power feed uses Blizzard's one shared Combat Log filter.
-- Its saved preset and selection only change at logout; Blizzard loads them on
-- the next login. No Power gains quick button is added to the Combat Log.
local POWER_FILTER_VERSION = 2
local function IsOwnedPowerFilter(filter)
    return type(filter) == "table" and (filter.btfNativePower == true
        or filter.btfPowerLog == true or filter.btfNativePowerTrial == true)
end

local function IsUserFilter(filter)
    return type(filter) == "table" and not IsOwnedPowerFilter(filter)
end

local function NativePowerFilters()
    local saved = _G.Blizzard_CombatLog_Filters
    if type(saved) ~= "table" or type(saved.filters) ~= "table" then return end
    local current = Num(saved.currentFilter)
    return saved, current and saved.filters[current]
end

local function FilterIndex(saved, filter)
    for i, candidate in ipairs(saved.filters) do
        if candidate == filter then return i end
    end
end

local function HasOwnedPowerFilter(saved)
    for _, filter in ipairs(saved.filters) do
        if IsOwnedPowerFilter(filter) then return true end
    end
    return false
end

-- The processor takes the event list from the first rule for every rule. Even a
-- second seemingly empty rule can broaden the stream. Require the exact layout.
function BT:ValidNativePowerFilter(filter)
    if type(filter) ~= "table" or filter.btfNativePower ~= true or filter.btfNativePowerVersion ~= POWER_FILTER_VERSION
            or filter.btfPowerLog == true or filter.btfNativePowerTrial == true
            or type(filter.filters) ~= "table" or type(filter.settings) ~= "table"
            or filter.settings.showHistory ~= false or filter.hasQuickButton ~= false or filter.onQuickBar ~= false then return false end
    local quick = filter.quickButtonDisplay
    if type(quick) ~= "table" or quick.solo ~= false or quick.party ~= false or quick.raid ~= false then return false end
    local rule = filter.filters[1]
    if type(rule) ~= "table" or next(filter.filters, 1) ~= nil or next(filter.filters) ~= 1 then return false end
    local mine, dest, list = _G.COMBATLOG_FILTER_MINE, rule.destFlags, rule.eventList
    if not mine or rule.sourceFlags ~= nil or type(dest) ~= "table" or dest[mine] ~= true
            or next(dest) ~= mine or next(dest, mine) ~= nil or type(list) ~= "table"
            or list.SPELL_ENERGIZE ~= true or list.SPELL_PERIODIC_ENERGIZE ~= true then return false end
    for key in pairs(rule) do
        if key ~= "destFlags" and key ~= "eventList" then return false end
    end
    for event in pairs(list) do
        if event ~= "SPELL_ENERGIZE" and event ~= "SPELL_PERIODIC_ENERGIZE" then return false end
    end
    return true
end

-- Require the only owned preset to be the one Blizzard actually selected. This
-- also rejects an upgrade or duplicate that has not passed the logout migration.
local function ConfirmedPowerFilter(self, saved, selected)
    if not saved or selected ~= _G.Blizzard_CombatLog_CurrentSettings or not self:ValidNativePowerFilter(selected) then return false end
    local count = 0
    for _, filter in ipairs(saved.filters) do
        if IsOwnedPowerFilter(filter) then count = count + 1 end
    end
    return count == 1
end

function BT:IsPaladin()
    local _, class = UnitClass("player")
    return Str(class) == "PALADIN"
end

function BT:NativePowerWanted()
    return self.db and self.db.enabled and self.db.nativePaladinPower and self:IsPaladin() and true or false
end

function BT:NativePowerOwnsFeed()
    return IsOwnedPowerFilter(_G.Blizzard_CombatLog_CurrentSettings)
end

local function PreviousNativeFilter(self)
    local previous = self.nativePowerPrevious or (BattleTextForeverDB and BattleTextForeverDB.nativePowerPrevious)
    return type(previous) == "table" and previous or nil
end

function BT:NativePowerActive()
    local saved, selected = NativePowerFilters()
    if self.nativePowerConfirmed and (self.nativePowerConfirmed ~= selected or not ConfirmedPowerFilter(self, saved, selected)) then
        self.nativePowerConfirmed = nil
    end
    return self.nativePowerConfirmed ~= nil and PreviousNativeFilter(self) ~= nil and self:NativePowerWanted()
end

local function RememberNativeFilter(self, saved, filter)
    local previous = { index = FilterIndex(saved, filter), name = Str(filter.name), quickName = Str(filter.quickButtonName),
        snapshot = CopyTable and CopyTable(filter) or nil }
    self.nativePowerPrevious, self.nativePowerPreviousRef = previous, filter
    BattleTextForeverDB.nativePowerPrevious = previous
end

local function ForgetNativeFilter(self)
    self.nativePowerPrevious, self.nativePowerPreviousRef = nil, nil
    if BattleTextForeverDB then BattleTextForeverDB.nativePowerPrevious = nil end
end

local function SameFilter(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do if not SameFilter(v, b[k]) then return false end end
    for k in pairs(b) do if a[k] == nil then return false end end
    return true
end

local function FirstUserFilter(saved)
    local first
    for _, filter in ipairs(saved.filters) do
        if IsUserFilter(filter) then
            if filter.name == _G.QUICKBUTTON_NAME_MY_ACTIONS then return filter end
            first = first or filter
        end
    end
    return first
end

-- The reference survives reordering and renaming during this session. Across
-- logins prefer a unique snapshot, then a unique name; never pick an owned entry.
local function PreviousUserFilter(self, saved, selected)
    if IsUserFilter(selected) then return selected end
    local previous = PreviousNativeFilter(self)
    if previous then
        local exact, byName, exactCount, nameCount = nil, nil, 0, 0
        for _, filter in ipairs(saved.filters) do
            if IsUserFilter(filter) then
                if filter == self.nativePowerPreviousRef then return filter end
                if previous.snapshot and SameFilter(filter, previous.snapshot) then
                    exact, exactCount = filter, exactCount + 1
                end
                if previous.name and filter.name == previous.name and filter.quickButtonName == previous.quickName then
                    byName, nameCount = filter, nameCount + 1
                end
            end
        end
        if exactCount == 1 then return exact end
        local indexed = saved.filters[Num(previous.index) or 0]
        if exactCount > 1 and IsUserFilter(indexed) and SameFilter(indexed, previous.snapshot) then return indexed end
        if nameCount == 1 then return byName end
    end
    if type(selected) == "table" and selected.btfNativePowerTrial == true then
        -- A historical trial stored its previous selection on the marked preset.
        local old = saved.filters[Num(selected.previousIndex) or 0]
        local name = Str(selected.previousName)
        if IsUserFilter(old) and name and name == Str(old.name) then return old end
        local match, count = nil, 0
        for _, filter in ipairs(saved.filters) do
            if name and IsUserFilter(filter) and Str(filter.name) == name then match, count = filter, count + 1 end
        end
        if count == 1 then return match end
    end
    return FirstUserFilter(saved)
end

-- Only the initial login can establish coverage. A later manual selection, or
-- an edit to the rules, invalidates the confirmed table until the next login.
function BT:ConfirmNativePowerLogin(final)
    if not self.nativePowerLoginPending then return end
    local saved, selected = NativePowerFilters()
    if PreviousNativeFilter(self) and ConfirmedPowerFilter(self, saved, selected) then
        self.nativePowerConfirmed = selected
        self.nativePowerLoginPending = nil
    elseif final then
        self.nativePowerLoginPending = nil
    end
end

function BT:BeginNativePowerSession()
    self.nativePowerConfirmed, self.nativePowerRequestedRef = nil, nil
    self.nativePowerPrevious, self.nativePowerPreviousRef = nil, nil
    self.nativePowerPrevious = PreviousNativeFilter(self)
    self.nativePowerLoginPending = true
    self:ConfirmNativePowerLogin(false)
end

local function CancelChangedNativeRequest(self, selected)
    if IsUserFilter(selected) and self.nativePowerRequestedRef and self.nativePowerRequestedRef ~= selected
            and self:NativePowerWanted() then
        self.db.nativePaladinPower = false
        self.nativePowerRequestedRef = nil
        return true
    end
end

-- Saved selection changes immediately when the player chooses another filter.
-- A manual ordinary choice wins even if the last poll has not happened yet.
local function RespectNativeSelection(self, selected)
    if IsUserFilter(selected) and PreviousNativeFilter(self) then
        ForgetNativeFilter(self)
        self.nativePowerConfirmed = nil
        if self:IsPaladin() then self.db.nativePaladinPower = false end
    end
    CancelChangedNativeRequest(self, selected)
end

function BT:NativePowerStatus()
    if self:NativePowerActive() then return L["Active: native power gain lines."] end
    if self:NativePowerWanted() then return L["Pending until your next login. Type /reload to start showing power gains now."] end
    local saved, selected = NativePowerFilters()
    if IsOwnedPowerFilter(selected) or self:NativePowerOwnsFeed() then
        return L["Your previous filter returns at your next login. Type /reload to restore it now."]
    end
    if saved and HasOwnedPowerFilter(saved) then
        return L["Old power gain filters will be removed at your next login or /reload."]
    end
    return L["Off"]
end

function BT:CheckNativePower()
    if not self.built then return end
    local owns = self:NativePowerOwnsFeed()
    if owns and not self.nativePowerHadFeed then
        -- Do not keep waiting for the former filter's lines to vouch for new hits.
        self:FlushHits(true)
        self.hiddenSeen, self.hiddenAt, self.credits, self.creditKinds = nil, nil, nil, nil
        self.dryActs, self.dryFrom = 0, nil
    end
    self.nativePowerHadFeed = owns
    local _, selected = NativePowerFilters()
    if self.nativePowerProfile ~= self.db then
        self.nativePowerProfile, self.nativePowerRequestedRef = self.db, nil
    end
    RespectNativeSelection(self, selected)
    if self:NativePowerWanted() and IsUserFilter(selected) then
        self.nativePowerRequestedRef = selected
    else
        self.nativePowerRequestedRef = nil
    end
    local status = self:NativePowerStatus()
    if self.nativePowerStatus ~= status then
        self.nativePowerStatus = status
        if self.config then self:RefreshConfig() end
    end
end

local function HidePowerQuickButton(filter)
    filter.hasQuickButton, filter.onQuickBar = false, false
    filter.quickButtonDisplay = { solo = false, party = false, raid = false }
end

-- Resolve the user selection before removing any indices. Only marked entries
-- belong to us. In particular, an identically named user-created preset is not ours.
function BT:SaveNativePowerFilter()
    local saved, selected = NativePowerFilters()
    if not saved then return end
    RespectNativeSelection(self, selected)
    local wanted = self:NativePowerWanted()
    if not wanted and not HasOwnedPowerFilter(saved) then return end
    local normal = PreviousUserFilter(self, saved, selected)
    if not normal then
        -- If every saved filter was corrupt or owned, preserve a usable game
        -- selection by recovering Blizzard's genuine default when available.
        local defaults = _G.Blizzard_CombatLog_Filter_Defaults
        local default = type(defaults) == "table" and type(defaults.filters) == "table" and defaults.filters[1]
        if IsUserFilter(default) and CopyTable then
            normal = CopyTable(default)
            table.insert(saved.filters, normal)
        else
            for _, filter in ipairs(saved.filters) do
                if IsOwnedPowerFilter(filter) then HidePowerQuickButton(filter) end
            end
            return
        end
    end

    local preset
    if wanted then
        if self:ValidNativePowerFilter(selected) then preset = selected end
        for _, filter in ipairs(saved.filters) do
            if not preset and self:ValidNativePowerFilter(filter) then preset = filter end
        end
        if not preset and _G.COMBATLOG_FILTER_MINE and CopyTable then
            preset = CopyTable(normal)
            preset.name, preset.quickButtonName = L["BTF Power gains"], L["BTF Power gains"]
            preset.tooltip, preset.isTemp = L["Power you receive, as the game's whole sentences."], nil
            preset.btfNativePower, preset.btfNativePowerVersion = true, POWER_FILTER_VERSION
            HidePowerQuickButton(preset)
            preset.settings = preset.settings or {}
            preset.settings.showHistory = false
            preset.filters = {{ destFlags = { [_G.COMBATLOG_FILTER_MINE] = true },
                eventList = { SPELL_ENERGIZE = true, SPELL_PERIODIC_ENERGIZE = true } }}
        end
    end
    for i = #saved.filters, 1, -1 do
        local filter = saved.filters[i]
        if IsOwnedPowerFilter(filter) and filter ~= preset then table.remove(saved.filters, i) end
    end
    if preset then
        if not FilterIndex(saved, preset) then table.insert(saved.filters, preset) end
        RememberNativeFilter(self, saved, normal)
        saved.currentFilter = FilterIndex(saved, preset)
    else
        saved.currentFilter = FilterIndex(saved, normal)
        ForgetNativeFilter(self)
    end
end

function BT:BuildFilterButton()
    if self.filterButton then return end
    if InCombatLockdown() then
        self.filterPending = true
        return
    end
    local b = CreateFrame("Button", "BattleTextForeverMyActions", UIParent, "SecureActionButtonTemplate")
    b:SetSize(210, 26)
    b:SetPoint("TOP", UIParent, "TOP", 0, -172)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("useOnKeyDown", false)   -- (as the Start button: a /click sends only the release)
    T.HeaderStrip(b, L["Set Combat Log to My actions"])
    b:FitLogo(26)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(L["Set Combat Log to My actions"], T.C.gold[1], T.C.gold[2], T.C.gold[3])
        GameTooltip:AddLine(L["Your Combat Log tab isn't on \"My actions\", so the game sends BattleText no line for your "
            .. "attacks and it has to guess which spell hit by timing."], 1, 1, 1, true)
        GameTooltip:AddLine(L["This click opens the Combat Log tab, picks \"My actions\" and switches back. The game "
            .. "remembers it."], 1, 1, 1, true)
        GameTooltip:AddLine(L["Right-click to stop asking while you're on this filter."], 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetAttribute("type2", "attribute")
    b:SetAttribute("attribute-name", "btf-hidden")
    b:SetAttribute("attribute-value", true)
    b:SetScript("PreClick", function() BT:SetFilterMacro() end)
    b:SetScript("PostClick", function(_, button)
        if button == "RightButton" then
            local _, _, name = BT:LogFilters()
            BT.db.filterIgnored = name
            BT:CheckLogFilter()
            return
        end
        BT:KeepLogFlowing()   -- (the Combat Log tab closed again: the game turned the lines off)
        BT:CheckFilterClick()
    end)
    b:Hide()
    self.filterButton = b
    self:SetFilterMacro()
end

-- The click: open the Combat Log tab (that makes the game build its quick buttons),
-- click "My actions" on it, go back to the tab you were on
function BT:SetFilterMacro()
    local b = self.filterButton
    if not b or InCombatLockdown() then return end
    local mine = self:LogFilters()
    local quick = mine and self:MyActionsButton(mine)
    local macro
    if quick then
        local selected, back = self:SelectedChatTab()
        if selected and selected == _G.ChatFrame2 then
            macro = "/click " .. quick
        else
            macro = "/click ChatFrame2Tab\n/click " .. quick .. "\n/click " .. back
        end
    end
    if b.macro == macro then return end
    b.macro = macro
    b:SetAttribute("type", macro and "macro" or nil)
    b:SetAttribute("macrotext", macro)
end

-- After the click: did the filter change? If not, a chat addon may be hiding the game's tab
function BT:CheckFilterClick()
    local function check()
        local mine, current = BT:LogFilters()
        if mine and mine == current then
            Print(L["Combat Log set to \"My actions\". Your attacks bring their own lines now."])
        elseif not BT.filterFailSaid then
            BT.filterFailSaid = true
            Print(L["the click couldn't change the Combat Log. Open the Combat Log tab and click \"My actions\" on it "
                .. "yourself (a chat addon may be hiding the tab)."])
        end
        BT:CheckLogFilter()
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, check) else check() end
end

-- Shows the button (and once a session, a line in chat) while the filter isn't "My actions".
-- Checked at login, after each fight and every few seconds (you may change it yourself).
-- Line kinds (Attribution.lua BT:LineKind): "My actions" is made to colour whole lines by event
-- type, each kind of hit in its own colour, so a hidden line's colour says what it was. Only the
-- game's own code may load a filter, and one an addon changes mid-session can taint the Combat
-- Log, so the colours are written into the game's saved filters (Blizzard_CombatLog_Filters) as you
-- log out or reload, and the game loads them itself the next time (as Zore's Scrolling Battle Text
-- writes its filter). Only the colours change: what the filter sends stays as it is. A filter that
-- already colours by event type in colours that can be told apart (another addon's) is left as it is.
function BT:ColourLinesByKind()
    if not self.db.enabled or self.db.lineKinds == false then return false end
    local saved = _G.Blizzard_CombatLog_Filters
    local mine = self:LogFilters()
    if not mine then return false end
    local filter = saved.filters[mine]
    local palette = self:KindPalette(filter)
    if palette and #palette >= 13 then return false end
    if type(filter.settings) ~= "table" then filter.settings = {} end
    if type(filter.colors) ~= "table" then filter.colors = {} end
    local colors = filter.colors
    if type(colors.eventColoring) ~= "table" then colors.eventColoring = {} end
    if type(colors.highlightedEvents) ~= "table" then colors.highlightedEvents = {} end
    filter.settings.lineColoring = true
    filter.settings.lineColorPriority = 3
    for event, kind in pairs(self.LINE_KIND_EVENTS) do
        local c = self.LINE_KIND_COLORS[kind]
        colors.eventColoring[event] = { r = c[1], g = c[2], b = c[3], a = 1 }
        colors.highlightedEvents[event] = nil
    end
    -- (another event already in a kind's colour would pass for it: back to the game's grey)
    for event, c in pairs(colors.eventColoring) do
        if not self.LINE_KIND_EVENTS[event] and type(c) == "table" then
            for _, k in pairs(self.LINE_KIND_COLORS) do
                if type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number"
                        and math.abs(c.r - k[1]) <= 0.04 and math.abs(c.g - k[2]) <= 0.04 and math.abs(c.b - k[3]) <= 0.04 then
                    colors.eventColoring[event] = nil
                    break
                end
            end
        end
    end
    return true
end

function BT:CheckLogFilter()
    if not self.built then return end
    self:CheckNativePower()
    self:ReadKindPalette()
    local mine, current, name = self:LogFilters()
    local wrong = self.db.enabled and mine and mine ~= current and not self:NativePowerOwnsFeed() or false
    if mine and mine == current then self.db.filterIgnored = nil end
    -- (no quick button for "My actions" to click: only the line in chat)
    local show = wrong and name ~= self.db.filterIgnored and self:MyActionsButton(mine) and true or false
    local say = wrong and name ~= self.db.filterIgnored
    if wrong ~= self.filterWrong and self.db.debug then
        self:Record(("FILTER %s"):format(wrong and ("not My actions: " .. tostring(name)) or "My actions"))
    end
    self.filterWrong = wrong
    if say and not self.filterSaid then
        self.filterSaid = true
        Print(L["your Combat Log tab is on \"%s\", so the game sends no line for your attacks and spells may be named "
            .. "wrong. Click %s at the top of your screen, or pick \"My actions\" on the Combat Log tab."]
            :format(name, "|cffffd100" .. L["Set Combat Log to My actions"] .. "|r"))
    end
    if not self.filterButton then
        if not show then return end
        self:BuildFilterButton()
        if not self.filterButton then return end
    end
    local b = self.filterButton
    if show == b.wanted then
        if show then self:SetFilterMacro() end
        return
    end
    if InCombatLockdown() then
        self.filterPending = true
        return
    end
    b.wanted = show
    if show then self:SetFilterMacro() end
    b:SetShown(show)
end
