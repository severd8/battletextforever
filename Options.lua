-- BattleText Forever: options window (/btf), in the shared look (Theme.lua).
-- Tabs down the left: General, then how the text looks (Text, Motion), then
-- one tab per text area (Outgoing, Incoming, Healing, Notifications), then Spells and Colors.
--
-- Layout rules: two columns (12 and COL2); rows 26 apart; a dropdown after a
-- row label starts at DROP_X; a note explaining a card is its last line, full
-- width. A control that does nothing with the other settings as they are is
-- greyed out (enabledIf), and its tooltip still shows.

local ADDON, ns = ...
local BT = ns.BT
local T = ns.Theme
local L = ns.L
local C, Text = T.C, T.Text

-- A card on an options page (Reflow makes it taller when a long label wraps)
local function Card(...)
    local f = T.Card(...)
    f.reflow = true
    return f
end
-- The label before a list or a box on its row (it wraps too when it's long)
local function RowLabel(...)
    local fs = T.RowLabel(...)
    fs.flows = true
    return fs
end

-- A button grows to fit its text (other languages' words are often longer than the
-- English), never shrinks below the width it was given
local function FitButton(b, width)
    local w = b.GetTextWidth and b:GetTextWidth()
    w = type(w) == "number" and math.ceil(w) + 16 or 0
    b:SetWidth(math.max(width, w))
end
local function FlatButton(parent, text, width, height)
    local b = T.FlatButton(parent, text, width, height)
    FitButton(b, width or 100)
    return b
end

-- Where the control after the label of a switch at swX goes: at x (its usual place),
-- or later when the label is longer, keeping the same right edge (right). The label
-- is cut short only if the control would get narrower than least.
local function AfterLabel(sw, swX, x, right, least)
    local w = sw.label.GetStringWidth and sw.label:GetStringWidth()
    local labelLeft = swX + 38   -- (the switch is 30 wide, its label 8 after it)
    local at = math.max(x, labelLeft + math.ceil(type(w) == "number" and w or 0) + 8)
    if right - at < least then
        at = right - least
        sw.label:SetWidth(at - 8 - labelLeft)   -- a long label goes on two lines (Spanish "Sonido de golpe de gracia")
        sw.label:SetWordWrap(true)
    end
    return at, right - at
end

local PAGE_W = T.WINDOW.PAGE_W
local COL2 = 270     -- the second column of a card
local DROP_X = 110   -- where a dropdown starts, after its row label

local refreshers = {}
local function AddRefresher(fn) table.insert(refreshers, fn) end

local function Print(msg) BT.Print(msg) end

-- Greys a control out while enabledIf() says it does nothing
local function DependsOn(widget, enabledIf)
    if enabledIf then AddRefresher(function() widget:SetDisabled(not enabledIf()) end) end
end

-- A note at the bottom of a card, full width
-- How tall a wrapped text is (0 when the game can't say yet)
local function TextHeight(fs)
    local h = fs.GetStringHeight and fs:GetStringHeight()
    return type(h) == "number" and math.ceil(h) or 0
end

-- How wide a line of text is (0 when the game can't say yet)
local function TextWidth(fs)
    local w = fs.GetStringWidth and fs:GetStringWidth()
    return type(w) == "number" and math.ceil(w) or 0
end

local function CardNote(card, text, y)
    return T.Note(card, text, 12, y, PAGE_W - 24)
end

-- Long labels wrap on their own (GitHub #203, Russian). A label that would run into the
-- next thing on its row (the second column, a list, a slider's number) or past its card
-- wraps there instead, and whatever is below it moves down to make room: under it in
-- its own column (a slider's bar), and every later row. The card grows by as much, and
-- the cards under it move down. In English nothing wraps and nothing moves. Translators
-- never type line breaks into labels (a test refuses them).
local SAME_ROW = 8    -- two things this close in height are on one row
local ROW_BAND = 22   -- and this far below a row's top, still part of it (a slider's bar)
local SLIDER_NUMBER = 64   -- what a slider's label leaves free for its number, when it can't say

-- Where o sits on parent, when it hangs from the top by one point (nil for anything
-- else: fills and borders, things placed beside another, things in other frames)
local function TopPlace(o, parent)
    if not (o.GetNumPoints and o:GetNumPoints() == 1) then return end
    local p, rel, rp, x, y = o:GetPoint(1)
    if rel ~= parent or type(p) ~= "string" or type(rp) ~= "string" or not p:find("^TOP") or not rp:find("^TOP") then return end
    x, y = x or 0, y or 0
    local left = x
    if p == "TOPRIGHT" then
        local w = o.GetObjectType and o:GetObjectType() == "FontString" and TextWidth(o) or (o.GetWidth and o:GetWidth()) or 0
        left = x - (type(w) == "number" and w or 0)
    end
    return { o = o, p = p, rp = rp, x = x, y = y, left = left }
end

local function Placed(frame)
    local list = {}
    for _, group in ipairs({ { frame:GetChildren() }, { frame:GetRegions() } }) do
        for _, o in ipairs(group) do list[#list + 1] = TopPlace(o, frame) end
    end
    return list
end

local function MoveDown(it, parent, dy)
    it.o:ClearAllPoints()
    it.o:SetPoint(it.p, parent, it.rp, it.x, it.y - dy)
end

-- The labels on a card that can wrap: { fs, row (the item its row is read from), left, right }
local function FlowLabels(card, placed)
    local byObject = {}
    for _, it in ipairs(placed) do byObject[it.o] = it end
    local labels = {}
    for _, it in ipairs(placed) do
        local o = it.o
        if o.label and o.label.GetStringWidth and not byObject[o.label] then
            labels[#labels + 1] = { fs = o.label, row = it, left = it.x + 38 }      -- a switch (30 wide, label 8 after)
        elseif o.title and o.valueText and byObject[o.title] then
            local w = o.GetWidth and o:GetWidth() or 0                              -- a slider: up to its number
            local t = byObject[o.title]
            -- (room for its number at its longest, "500 px" or "Off", or whatever it shows now)
            local number = math.max(o.numberRoom or SLIDER_NUMBER, TextWidth(o.valueText))
            labels[#labels + 1] = { fs = o.title, row = t, left = t.x, right = t.x + w - number - 8,
                skip = { [o.valueText] = true, [o] = true } }
        elseif o.flows then
            labels[#labels + 1] = { fs = o, row = it, left = it.x }
        end
    end
    local cardRight = (card.GetWidth and card:GetWidth() or PAGE_W) - 12
    for _, lab in ipairs(labels) do
        local right = cardRight
        for _, it in ipairs(placed) do
            if it.o ~= lab.row.o and it.o ~= lab.fs and not (lab.skip and lab.skip[it.o])
                    and math.abs(it.y - lab.row.y) <= SAME_ROW and it.left > lab.row.x + 1 then
                right = math.min(right, it.left - 8)
            end
        end
        lab.right = math.min(lab.right or right, right)
    end
    return labels
end

local lineProbe
local function OneLine(parent)
    if not lineProbe then
        lineProbe = Text(parent, "A", "GameFontHighlight")
        lineProbe:Hide()
    end
    return TextHeight(lineProbe)
end

-- Wraps a card's long labels; returns how much taller the card got
local function ReflowCard(card)
    local placed = Placed(card)
    local line = OneLine(card)
    if line <= 0 then return 0 end   -- (the game can't say how tall text is yet: leave it as it is)
    local grown = {}
    for _, lab in ipairs(FlowLabels(card, placed)) do
        local room = lab.right - lab.left
        if room > 40 and TextWidth(lab.fs) > room then
            lab.fs:SetWidth(room)
            lab.fs:SetWordWrap(true)
        end
        local extra = TextHeight(lab.fs) - line
        if extra > line / 2 then
            lab.extra = extra
            grown[#grown + 1] = lab
        end
    end
    if #grown == 0 then return 0 end
    -- Rows: the labels that start at the same height; a row grows by its tallest
    local rows = {}
    for _, lab in ipairs(grown) do
        local row
        for _, r in ipairs(rows) do if math.abs(r.y - lab.row.y) <= SAME_ROW then row = r break end end
        if not row then row = { y = lab.row.y, extra = 0, labels = {} } rows[#rows + 1] = row end
        row.extra = math.max(row.extra, lab.extra)
        row.labels[#row.labels + 1] = lab
    end
    local total = 0
    for _, r in ipairs(rows) do total = total + r.extra end
    for _, it in ipairs(placed) do
        local dy = 0
        for _, r in ipairs(rows) do
            if it.y <= r.y - ROW_BAND then
                dy = dy + r.extra                              -- a later row
            elseif it.y < r.y - 0.5 then
                for _, lab in ipairs(r.labels) do              -- under the label, in its own column
                    if it.left >= lab.row.x - 1 and it.left < lab.right + 8 then dy = dy + lab.extra break end
                end
            end
        end
        if dy > 0 then MoveDown(it, card, dy) end
    end
    card:SetHeight(card:GetHeight() + total)
    return total
end

-- Every card on a page, top to bottom; a card that grew moves the ones under it down
local function Reflow(page)
    local placed = Placed(page)
    table.sort(placed, function(a, b) return a.y > b.y end)
    local moved = {}
    for _, it in ipairs(placed) do
        if it.o.reflow then
            local h = it.o:GetHeight()
            local more = ReflowCard(it.o)
            if more > 0 then
                local bottom = it.y - h
                for _, other in ipairs(placed) do
                    if other.y <= bottom + 1 then moved[other] = (moved[other] or 0) + more end
                end
            end
        end
    end
    for it, dy in pairs(moved) do MoveDown(it, page, dy) end
end
BT.ReflowPage = Reflow   -- (for the tests)

-- A switch bound to a setting. "locked" reads as "Move the text areas", so it's turned round.
local function Setting(parent, text, x, y, key, tip, enabledIf)
    local sw = T.LabeledSwitch(parent, text, x, y)
    sw.key = key
    sw:SetScript("OnClick", function(self)
        if self.disabled then return end
        self:SetOn(not self:IsOn())
        if key == "locked" then
            BT:SetLocked(not self:IsOn())
        elseif key == "friendPlates" then
            BT:SetFriendPlates(self:IsOn())   -- (turning it on offers the nameplates again)
        else
            BT.db[key] = self:IsOn()
            BT:ApplySettings()
            if key == "hideBlizzard" and InCombatLockdown() then
                Print(L["the game's own numbers change when this fight ends."])
            elseif key == "hideXP" and BT.db.hideXP ~= (BT.gameFontBlank or false) then
                Print(L["close the game and start it again for this to change."])
            end
        end
        BT:RefreshConfig()   -- (other controls may depend on it)
    end)
    if tip then T.Tooltip(sw, text, tip) end
    AddRefresher(function()
        local v = BT.db[key]
        if key == "locked" then v = not v end
        sw:SetOn(v and true or false)
    end)
    DependsOn(sw, enabledIf)
    return sw
end

-- A slider bound to a number setting, over its range in BT.RANGES.
--   o.suffix, o.step, o.fmt  how the value reads   o.zero  what 0 reads as ("Off")
--   o.tip  tooltip   o.enabledIf  greyed out unless it says yes
local function Slider(parent, text, x, y, key, o)
    o = o or {}
    local range = BT.RANGES[key]
    local s = T.Slider(parent, text, x, y, 244,
        function() return BT.db[key] end,
        function(v) BT.db[key] = v BT:ApplyAreas() end,   -- (the areas' sizes; the rest is read as lines come)
        range[1], range[2], o.suffix, o.step, o.fmt, o.zero)
    s.label, s.key = text, key
    -- How wide its number gets at its longest (its label wraps before that)
    local widest = 0
    for _, v in ipairs({ range[1], range[2] }) do
        s.valueText:SetText((o.zero and v == 0) and o.zero or ((o.fmt or "%d"):format(v) .. (o.suffix or "")))
        widest = math.max(widest, TextWidth(s.valueText))
    end
    s.valueText:SetText("")
    s.numberRoom = widest
    if o.tip then T.Tooltip(s, text, o.tip) end
    AddRefresher(s.Refresh)
    DependsOn(s, o.enabledIf)
    return s
end

local function Dropdown(parent, x, y, width, keys, labels, key, choose, tip, enabledIf)
    local d = T.Dropdown(parent, width, keys, labels, function() return BT.db[key] end, function(k)
        choose(k)
        BT:RefreshConfig()
    end)
    d:SetPoint("TOPLEFT", x, y)
    d.key = key
    if tip then T.Tooltip(d, nil, tip) end
    AddRefresher(d.Refresh)
    DependsOn(d, enabledIf)
    return d
end

local function Either(...)
    local keys = { ... }
    return function()
        for _, k in ipairs(keys) do if BT.db[k] then return true end end
        return false
    end
end

-- The two switches the combat tabs share
local function IconsAndNames(card, y, section, what, enabledIf)
    Setting(card, L["Icons"], 12, y, section .. "Icons", L["Shows the spell's icon beside %s."]:format(what), enabledIf)
    Setting(card, L["Names"], COL2, y, section .. "Names", L["Shows the spell's name beside %s."]:format(what), enabledIf)
end

-- A box for the order of a line of yours (key: "outFormat" or "healFormat"), with Reset beside it
local function LineOrder(card, y, key, what, enabledIf)
    -- (a long label moves the box along, which gets narrower: German, Russian)
    local label = RowLabel(card, L["Line order"], 12, y - 2)
    local x = math.max(DROP_X, 12 + TextWidth(label) + 12)
    local box = T.EditBox(card, math.max(150, 250 - (x - DROP_X)))
    box:SetPoint("TOPLEFT", x, y)
    box:SetMaxLetters(60)
    box:SetScript("OnTextChanged", function(self, typed)
        if typed then BT.db[key] = self:GetText() end
    end)
    box:SetScript("OnEditFocusLost", function(self)
        if not BT.db[key]:find("%S") then BT.db[key] = BT.LINE_FORMAT end
        self:SetText(BT.db[key])
    end)
    T.Tooltip(box, L["Line order"], L["How %s are written: move the parts around, or take one out. {icon} is the "
        .. "spell's icon, {name} its name, {damage} the number. Example: {icon} {damage} {name}. The Icons and "
        .. "Names switches still hide theirs."]:format(what))
    local reset = FlatButton(card, L["Reset"], 70)
    reset:SetPoint("LEFT", box, "RIGHT", 8, 0)
    T.Tooltip(reset, nil, L["Back to {icon} {name} {damage}."])
    reset:SetScript("OnClick", function()
        if reset.disabled then return end
        BT.db[key] = BT.LINE_FORMAT
        box:ClearFocus()
        BT:RefreshConfig()
    end)
    T.Disabler(box, { box })
    T.Disabler(reset, { reset })
    AddRefresher(function()
        if not box:HasFocus() then box:SetText(BT.db[key] or BT.LINE_FORMAT) end
        local off = enabledIf and not enabledIf() or false
        box:SetDisabled(off)
        box:EnableKeyboard(not off)   -- (greyed out: can't be typed in)
        if off then box:ClearFocus() end
        reset:SetDisabled(off)
    end)
    return box, reset
end

-- Each area's own text size, opacity and movement. curved: the side areas, whose
-- lines can bow outward. enabledIf/offNote: when the area isn't in use, and why.
local function AreaLook(p, y, prefix, curved, enabledIf, offNote)
    local card = Card(p, L["Appearance"], 0, y, PAGE_W, curved and 142 or 116)
    Slider(card, L["Size"], 12, -30, prefix .. "Size", { suffix = "%", step = 5, enabledIf = enabledIf,
        tip = L["This area's text, as a percent of the text size on the Text tab."] })
    Slider(card, L["Opacity"], COL2, -30, prefix .. "Alpha", { suffix = "%", step = 5, enabledIf = enabledIf,
        tip = L["How see-through this area's text is. 100% is solid."] })
    local keys = {}
    for _, st in ipairs(BT.STYLES) do keys[#keys + 1] = st.key end
    RowLabel(card, L["Movement"], 12, -82)
    local style = prefix .. "Style"
    local d = Dropdown(card, DROP_X, -82, 150, keys, function(k) return BT:StyleName(k) end, style,
        function(k) BT.db[style] = k end,
        L["Scroll: lines move up or down the area, one after another. Pop: each one jumps out somewhere in the area "
        .. "and fades. Fountain: thrown up and falling to the side. Horizontal: they slide sideways, away from the "
        .. "middle. Crits that stay in place (Crits tab) stay put whatever this is."], enabledIf)
    local function scrolling()
        return (not enabledIf or enabledIf()) and BT:AreaStyle({ def = { prefix = prefix } }) == "scroll"
    end
    Setting(card, L["Scroll upward"], COL2, -84, prefix .. "ScrollUp",
        L["Lines start at the bottom and move up. Off: they scroll down. Only with Scroll movement."], scrolling)
    if curved then
        Setting(card, L["Curved scrolling"], COL2, -110, prefix .. "Curved",
            L["Lines bow outward as they scroll. Off: straight lines. Only with Scroll movement."], scrolling)
        -- (the side areas: their lines can line up left, centered or right)
        local aligns = {}
        for _, al in ipairs(BT.ALIGNS) do aligns[#aligns + 1] = al.key end
        RowLabel(card, L["Alignment"], 12, -110)
        Dropdown(card, DROP_X, -110, 150, aligns, function(k) return BT:AlignName(k) end, prefix .. "Align",
            function(k) BT.db[prefix .. "Align"] = k end,
            L["Which side this area's lines line up on. Crits that stay in place line up on the other side, "
            .. "so they don't sit on top of the rest."], enabledIf)
    end
    if offNote then
        local note = T.Note(card, offNote, 0, 0)
        note:ClearAllPoints()
        note:SetPoint("TOPRIGHT", -12, -10)
        AddRefresher(function() note:SetShown(not enabledIf()) end)
    end
    return d
end

-- Opens the game's color picker on color c ({ r, g, b }): pick(r, g, b) as it changes,
-- cancel() if the player cancels
local function PickColor(c, pick, cancel)
    local picker = ColorPickerFrame
    if not (picker and picker.SetupColorPickerAndShow) then return end
    picker:SetupColorPickerAndShow({
        r = c[1], g = c[2], b = c[3], hasOpacity = false,
        swatchFunc = function() pick(picker:GetColorRGB()) end,
        cancelFunc = cancel,
    })
end

-- A color square that opens the game's color picker (its label works the same)
local function Swatch(parent, text, x, y, key)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(30, 16)
    b:SetPoint("TOPLEFT", x, y)
    b.fill = T.Fill(b, { 1, 1, 1, 1 }, "ARTWORK")
    T.Border(b, C.edge)
    b.label = Text(parent, text, "GameFontHighlight")
    b.label:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, 1)
    T.ClickableLabel(b, b.label)
    b.key = key
    local function paint()
        local c = BT.TEXT_COLORS[key]
        b.fill:SetColorTexture(c[1], c[2], c[3], 1)
    end
    b:SetScript("OnClick", function()
        local before = BT.db.colors[key]
        PickColor(BT.TEXT_COLORS[key], function(r, g, bl)
            BT:SetColor(key, r, g, bl)
            paint()
        end, function()
            if before then BT:SetColor(key, before[1], before[2], before[3]) else BT:SetColor(key) end
            paint()
        end)
    end)
    T.Tooltip(b, text, L["Click to pick a color."])
    AddRefresher(paint)
    return b
end

function BT:RefreshConfig()
    if not self.config then return end
    for _, fn in ipairs(refreshers) do fn() end
end

---------------------------------------------------------------------------
-- "Are you sure?": a small window in the same look, over the options
---------------------------------------------------------------------------
function BT:Confirm(text, yesLabel, onYes)
    local f = self.confirmWindow
    if not f then
        f = CreateFrame("Frame", "BattleTextForeverConfirm", UIParent)
        f:SetSize(380, 130)
        f:SetPoint("CENTER", 0, 80)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:Hide()
        table.insert(UISpecialFrames, "BattleTextForeverConfirm")   -- Escape is Cancel
        T.Fill(f, C.win)
        T.Border(f, C.edge)
        f.text = Text(f, "", "GameFontHighlight")
        f.text:SetPoint("TOPLEFT", 16, -16)
        f.text:SetWidth(348)
        f.text:SetWordWrap(true)
        f.text:SetJustifyH("LEFT")
        f.no = FlatButton(f, L["Cancel"], 100)
        f.no:SetPoint("BOTTOMRIGHT", -16, 14)
        f.no:SetScript("OnClick", function() f:Hide() end)
        f.yes = FlatButton(f, "", 120)
        f.yes:SetPoint("RIGHT", f.no, "LEFT", -8, 0)
        self.confirmWindow = f
    end
    f.text:SetText(text)
    f.yes:SetText(yesLabel)
    FitButton(f.yes, 120)
    -- (no onYes: a notice, with only its OK button where Cancel is)
    f.no:SetShown(onYes ~= nil)
    f.yes:ClearAllPoints()
    if onYes then f.yes:SetPoint("RIGHT", f.no, "LEFT", -8, 0) else f.yes:SetPoint("BOTTOMRIGHT", -16, 14) end
    f.yes:SetScript("OnClick", function()
        f:Hide()
        if onYes then onYes() end
    end)
    f:Show()
    return f
end

-- "Reset all" (the button and /btf resetall) asks first
function BT:ConfirmResetAll()
    local what = self:OwnSettings() and L["this character's settings back to how they started"]
        or L["every setting back to how it started"]
    self:Confirm((L["Put %s? Colors, places and your Spells list too."]):format(what),
        L["Reset all"], function()
            if BT:ResetAll() then Print(L["every setting is back to how it started."]) end
        end)
end

---------------------------------------------------------------------------
-- The pages. refs collects the widgets the window keeps a name for.
---------------------------------------------------------------------------
local function BuildGeneral(p, refs)
    local card = Card(p, L["Basics"], 0, 0, PAGE_W, 176)
    Setting(card, L["Show BattleText"], 12, -30, "enabled",
        L["Turns all of BattleText's text on or off (also /btf on and /btf off)."])
    Setting(card, L["Move the text areas"], COL2, -30, "locked",
        L["Shows a box for each text area. Drag the boxes where you want them, then turn this off. "
        .. "Closing the options locks them again."] .. " "
        .. L["Click a box to pick it: the arrow keys then move it one pixel at a time (Shift: 10). Click it again to let go."])
    Setting(card, L["Hide the game's own numbers"], 12, -56, "hideBlizzard",
        L["Turns off the game's floating combat text so numbers aren't shown twice. Its \"XP\" stays: "
        .. "that has a switch of its own. Turn it off to bring them back. "
        .. "During a fight, the change waits until the fight ends."])
    Setting(card, L["Minimap button"], COL2, -56, "minimap",
        L["The BattleText button on the minimap: left-click opens the options, right-click shows sample text."])
    Setting(card, L["Hide the game's XP text"], 12, -82, "hideXP",
        L["Hides the purple \"XP\" the game shows over a mob you kill. The game can't hide that alone, so all of its own "
        .. "pop-up numbers in the world go with it (BattleText's text stays). Turning it on or off needs the game "
        .. "closed and started again, not just a /reload."])
    Setting(card, L["Remind me to click Start"], 12, -108, "startReminder",
        L["If BattleText couldn't start by itself, a line in chat after your first fight says to click Start BattleText."])
    Setting(card, L["Login message"], 12, -134, "loginMessage",
        L["\"BattleText Forever loaded. Type /btf for options.\" in chat when you log in or /reload."])
    Setting(card, L["Grid while moving"], COL2, -134, "layoutGrid",
        L["While the text areas are unlocked, a faint grid covers the screen to line the boxes up, with the screen's "
        .. "middle in gold. A picked box also shows its X and Y under it: type a number and press Enter."] .. " "
        .. L["Hold Shift as you drop a box to snap it to the grid."])
    Setting(card, L["Ask me to share data"], COL2, -108, "shareReminder",
        L["At most once a week, after a fight, a line in chat asks you to send your recorded combat lines "
        .. "with /btf share. They help name spells right for your class."])
    local own = T.LabeledSwitch(card, L["Settings for this character only"], COL2, -82)
    own:SetScript("OnClick", function(self)
        BT:SetOwnSettings(not self:IsOn())
        self:SetOn(BT:OwnSettings())   -- (unchanged when a fight held it back)
    end)
    T.Tooltip(own, L["Settings for this character only"],
        L["On: this character has its own settings. The first time, they start as a copy of the shared ones. "
        .. "Off: it uses the settings every character shares, and keeps its own for when you turn this back on."])
    AddRefresher(function() own:SetOn(BT:OwnSettings()) end)
    refs.ownSwitch = own

    local know = Card(p, L["Good to know"], 0, -186, PAGE_W, 124)
    local text = Text(know, L["Your hits are read from the unit you hit: your target, and the mobs attacking you or your "
        .. "pet. Turn on enemy nameplates for the ones you aren't targeting.\n\n"
        .. "The game doesn't say whose hit it was: alone, your pet's hits show as yours.\n\n"
        .. "BattleText turns on the game's combat lines when you log in. They name the ticks of your bleeds and "
        .. "leave other people's hits out. If a Start BattleText button shows, click it once."], "GameFontHighlightSmall", C.muted)
    text:SetPoint("TOPLEFT", 12, -34)
    text:SetWidth(PAGE_W - 24)
    text:SetWordWrap(true)
    text:SetJustifyH("LEFT")

    -- Longer text (other languages) makes the card taller, and the next one moves down
    local knowH = math.max(124, 34 + TextHeight(text) + 10)
    know:SetHeight(knowH)
    local share = Card(p, L["Share settings"], 0, -(196 + knowH), PAGE_W, 90)
    local export = FlatButton(share, L["Export"], 90)
    export:SetPoint("TOPLEFT", 12, -28)
    export:SetScript("OnClick", function() BT:OpenShareWindow("export") end)
    local import = FlatButton(share, L["Import"], 90)
    import:SetPoint("LEFT", export, "RIGHT", 8, 0)
    import:SetScript("OnClick", function() BT:OpenShareWindow("import") end)
    local shareText = L["Export: your settings as a line of text to copy. Import: paste someone else's to use them "
        .. "(your text areas stay where they are unless you choose)."]
    local note = CardNote(share, shareText, -58)
    local shareH = math.max(90, 58 + TextHeight(note) + 8)
    if 196 + knowH + shareH > T.WINDOW.BODY_H then
        -- No room left on the page: the note goes on the buttons' tooltips instead
        note:Hide()
        shareH = 64
        T.Tooltip(export, nil, shareText)
        T.Tooltip(import, nil, shareText)
    end
    share:SetHeight(shareH)
    refs.shareCard, refs.shareNote, refs.knowCard = share, note, know
    refs.exportButton, refs.importButton = export, import
end

-- Outlines by name, for the Text and Crits tabs' lists
local function OutlineName(flags)
    for _, o in ipairs(BT.OUTLINES) do if o.flags == flags then return o.name end end
    for _, o in ipairs(BT.OUTLINES) do if o.flags == "OUTLINE" then return o.name end end
end
local OUTLINE_TIP = L["None, a thin or thick dark edge round the letters, or a drop shadow instead. "
    .. "Picking one shows a sample line."]
-- Where a card's lists start: after the longest of their labels (Spanish "Contorno de críticos")
local function ListX(labels)
    local dropX = DROP_X
    for _, fs in ipairs(labels) do
        local w = fs.GetStringWidth and fs:GetStringWidth()
        if type(w) == "number" then dropX = math.max(dropX, 12 + math.ceil(w) + 12) end
    end
    return dropX
end

local function BuildText(p, refs)
    local card = Card(p, L["Font and outline"], 0, 0, PAGE_W, 94)
    local fontKeys, outlineKeys = {}, {}
    for _, name in ipairs(BT:FontNames()) do fontKeys[#fontKeys + 1] = name end
    for _, o in ipairs(BT.OUTLINES) do outlineKeys[#outlineKeys + 1] = o.flags end

    -- The lists start after the longest of their labels
    local dropX = ListX({ RowLabel(card, L["Font"], 12, -30), RowLabel(card, L["Outline"], 12, -60) })
    refs.fontDropdown = Dropdown(card, dropX, -30, 220, fontKeys, function(k) k = BT:FontShown(k) return k == "Default" and L["Default"] or k end, "font",
        function(name) BT:SetFont(name) end, L["The letters of every line. Picking one shows a sample line in it. "
        .. "Fonts your other addons share (through LibSharedMedia, like many UI packs) are at the end of the list. "
        .. "On a Russian, Korean or Chinese game, only the fonts that have its letters are listed."])
    refs.fontDropdown.menuScroll = 20 * 12   -- twelve rows, then it scrolls
    refs.outlineDropdown = Dropdown(card, dropX, -60, 220, outlineKeys, OutlineName, "outline",
        function(flags) BT:SetOutline("outline", flags) end, L["Normal lines: %s"]:format(OUTLINE_TIP))

    local size = Card(p, L["Size"], 0, -104, PAGE_W, 164)
    Slider(size, L["Text size"], 12, -30, "fontSize",
        { tip = L["The size of normal lines. Each area can make its own bigger or smaller (Appearance, on its tab)."] })
    Setting(size, L["Short numbers"], 12, -82, "shortNumbers",
        L["Big numbers in short: 12,345 shows as 12.3k, 1,234,567 as 1.2m. Below 10,000 they stay as they are."])
    Setting(size, L["Size by hit"], COL2, -82, "sizeByHit",
        L["Each area compares a number with its recent ones: a bigger hit or heal shows bigger (up to 1.5 times), "
        .. "a smaller one smaller (down to three quarters). A number the game hides keeps the usual size."])
    Setting(size, L["Icon zoom"], 12, -108, "iconZoom",
        L["Crops the thin border round spell and item icons, so the picture fills its square and looks bigger."])
    CardNote(size, L["Everything about crits (font, size, where they show, colors) is on the Crits tab."], -136)
end

local function BuildMotion(p)
    local card = Card(p, L["Motion"], 0, 0, PAGE_W, 196)
    Setting(card, L["Add up rapid hits"], 12, -30, "merge",
        L["Hits from the same spell that land together are shown as one line, like \"Swipe 150 (x3)\". When the game "
            .. "hides the amounts, the line shows the latest hit and how many landed, like \"Swipe 50 (3 hits)\"."])
    Setting(card, L["Keep Pop numbers apart"], COL2, -30, "popApart",
        L["With Pop movement, a number that would land on top of one still showing moves to the nearest "
        .. "free spot instead, so every number stays readable."])
    Slider(card, L["Time on screen"], 12, -64, "scrollTime", { suffix = L[" sec"], step = 0.5, fmt = "%.1f",
        tip = L["How long a line takes to cross its area. Notifications move a little faster, and Pop lines "
            .. "stay a little over half as long."] })
    Slider(card, L["Area height"], COL2, -64, "height", { suffix = L[" px"], step = 10,
        tip = L["How tall the Outgoing and Incoming areas are: how far their lines travel. The Healing area is "
            .. "60% of it and Notifications 45%."] })
    Slider(card, L["Ticks and area hits add up for"], 12, -116, "tickMerge", { suffix = L[" sec"], step = 0.5,
        fmt = "%.1f", zero = L["Off"], enabledIf = function() return BT.db.merge end,
        tip = L["Ticks of your bleeds and DoTs, and the hits of an area spell, keep adding up on one line for this "
            .. "long. Off: as quickly as other hits. Needs Add up rapid hits."] })
    Setting(card, L["Show Windfury hits separately"], COL2, -116, "splitExtra",
        L["Off: Windfury and other extra attacks add up with the white hit or strike that gave them, like "
        .. "\"123 (x3)\". On: each extra hit shows as a line of its own, with its own number. Needs Add up rapid hits."],
        function() return BT.db.merge end)
    CardNote(card, L["How each area's lines move (Scroll, Pop, Fountain or Horizontal), which way, and whether they "
        .. "curve, is under Appearance on that area's own tab."], -156)

end

-- Everything about crits on one tab (1.58.0): their look, where they show and their colors
local function BuildCrits(p, refs)
    local look = Card(p, L["Crit look"], 0, 0, PAGE_W, 140)
    local fontKeys, outlineKeys = { "" }, {}
    for _, name in ipairs(BT:FontNames()) do fontKeys[#fontKeys + 1] = name end
    for _, o in ipairs(BT.OUTLINES) do outlineKeys[#outlineKeys + 1] = o.flags end
    local dropX = ListX({ RowLabel(look, L["Crit font"], 12, -30), RowLabel(look, L["Crit outline"], 12, -60) })
    refs.critFontDropdown = Dropdown(look, dropX, -30, 220, fontKeys, function(k)
            if k == "" then return L["Same as other lines"] end
            k = BT:FontShown(k)
            return k == "Default" and L["Default"] or k
        end, "critFont", function(name) BT:SetCritFont(name) end,
        L["A font of their own for crits, so they stand out from the rest. Picking one shows a crit in it."])
    refs.critFontDropdown.menuScroll = 20 * 12
    refs.critOutlineDropdown = Dropdown(look, dropX, -60, 220, outlineKeys, OutlineName, "critOutline",
        function(flags) BT:SetOutline("critOutline", flags) end, L["Crits: %s"]:format(OUTLINE_TIP))
    Slider(look, L["Crit size"], 12, -94, "critScale", { suffix = "%", step = 10,
        tip = L["Crits, as a percent of the text size."] })
    Slider(look, L["Smallest crit"], COL2, -94, "minCrit", { step = 10, zero = L["Off"],
        tip = L["A crit for less than this shows as a normal line: normal size, no crit outline, it doesn't hold "
            .. "in place and it plays no crit sound, so only the big ones stand out. A number the game hides "
            .. "still shows as a crit. Off: every crit stands out."] })

    local crits = Card(p, L["Where crits show"], 0, -150, PAGE_W, 124)
    Setting(crits, L["Crits stay in place"], 12, -30, "sticky",
        L["Critical hits jump out and stay in place for a moment instead of moving with the rest, "
        .. "whatever the area's movement."])
    Setting(crits, L["Crits in their own box"], COL2, -30, "critBox",
        L["Each area's crits hold in a box of their own that you can put anywhere. Turn on \"Move the text areas\" "
        .. "(General) and drag that area's crit box, or click it and use the arrow keys. Moving an area takes "
        .. "its crit box along. Needs Crits stay in place."], function() return BT.db.sticky end)
    Setting(crits, L["Crits above their area"], 12, -56, "critsAbove",
        L["Crits that stay in place hold just above their area, clear of the lines scrolling through it. "
        .. "Off: halfway down a side area, beside its lines. A crit box you've moved stays where you put it. "
        .. "Needs Crits stay in place."], function() return BT.db.sticky end)
    CardNote(crits, L["With \"Move the text areas\" on, each area's crit box shows where its crits hold: drag it "
        .. "anywhere. Reset positions puts them back."], -84)

    -- Crits in colors of their own (GitHub #56; heals and crits on you since 1.52.0): a switch,
    -- its name and right after it the color it turns on, so the two read as one
    local colors = Card(p, L["Crit colors"], 0, -284, PAGE_W, 92)
    local list = {
        { "critColor", "crit", L["Your crits"], L["Your crits (melee, abilities and spells) show in this color, "
            .. "over their school's color and the Spells tab's. Your pet's crits keep theirs."] },
        { "healCritColor", "healCrit", L["Crit heals"], L["Crit heals, yours and the ones you get, show in this color."] },
        { "inCritColor", "inCrit", L["Crits on you"], L["Crits and crushing blows on you show in this color, over their "
            .. "school's color."] },
    }
    for i, c in ipairs(list) do
        local x, y = (i % 2 == 1) and 12 or COL2, -30 - math.floor((i - 1) / 2) * 26
        local tip = c[4] .. " " .. L["Off: their usual color. Crits below \"Smallest crit\" (above) always keep it."]
        local sw = Setting(colors, c[3], x, y + 2, c[1], tip)
        local at = AfterLabel(sw, x, 0, x + 240, 0)
        local b = Swatch(colors, "", at, y, c[2])
        T.Tooltip(b, c[3], L["Click to pick a color. It shows while the switch beside it is on."])
    end
end

local function BuildOutgoing(p)
    local card = Card(p, L["What you do"], 0, 0, PAGE_W, 254)
    local damage = function() return BT.db.outDamage end
    Setting(card, L["Damage"], 12, -30, "outDamage", L["Your hits on mobs: spells, abilities and swings."])
    Setting(card, L["Misses"], COL2, -30, "outMisses",
        L["Your attacks that miss, or are dodged, parried, fully blocked or resisted."])
    Setting(card, L["Auto attacks"], 12, -56, "outSwings",
        L["Your white swings, your ranged attacks (Auto Shot, Shoot, Throw) and their misses. Off: only your "
        .. "spells and abilities. Without the game's combat "
        .. "lines, a physical hit BattleText can't name counts as a swing."], Either("outDamage", "outMisses"))
    Setting(card, L["Pet"], COL2, -56, "outPet",
        L["Your pet's hits and heals, marked with its name, and a hunter's hawks (Summon Hawk), marked (Hawk). This only works when the game lets BattleText read its combat "
        .. "lines; when it doesn't, your pet's hits can't be told from yours and show with them."]
        .. " " .. L["To hide the name or give your pet's hits a color of their own: Colors tab."])
    Setting(card, L["Damage shields"], 12, -82, "outShields",
        L["What your damage shields do to whoever hits you: buffs like Thorns, Lightning Shield and Retribution Aura "
        .. "(named as soon as they hit), and gear that stings back. Off: hidden."], damage)
    Setting(card, L["Name seal hits"], COL2, -82, "outSeals",
        L["Paladins: the Holy hit of Seal of Righteousness, Seal of Command or Seal of Fury that lands with your swing shows the "
        .. "seal's name and icon. Off: it shows as a plain number."], damage)
    IconsAndNames(card, -108, "out", L["your hits and misses"], Either("outDamage", "outMisses"))
    Setting(card, L["Show hit notes"], 12, -134, "outNotes",
        L["A grey note after your hits that glanced or were partly blocked, absorbed or resisted (\"(glancing)\", "
        .. "\"(blocked)\"). Off: just the number. Hits on you keep theirs (Incoming tab)."], damage)
    Setting(card, L["Auto attack icons"], COL2, -134, "outSwingIcons",
        L["Your weapon's icon beside your white swings and their misses. Off: they show with no icon, and your "
        .. "spells and abilities keep theirs."], function() return BT.db.outIcons and BT.db.outSwings
            and (BT.db.outDamage or BT.db.outMisses) end)
    Slider(card, L["Hide hits below"], 12, -168, "minDamage", { step = 5, zero = L["Off"], enabledIf = damage,
        tip = L["Your hits (and your pet's) for less than this aren't shown. A hit whose number the game hides "
            .. "always shows, unless it's gear that always does the same (Cursed Murloc Eye's 2 Shadow)."] })
    Setting(card, L["DoTs and area spells"], COL2, -168, "outTicks",
        L["The ticks of your damage-over-time spells (Corruption, Rend, Moonfire...) and of spells that keep hitting "
        .. "everything in an area (Consecration, Blizzard, Rain of Fire, totems...). Off: hidden. A spell's own "
        .. "first hit still shows. To hide one spell only, use the Spells tab."], damage)
    LineOrder(card, -218, "outFormat", L["your hits and misses"], Either("outDamage", "outMisses"))
    AreaLook(p, -264, "out", true, function() return BT:AreaUsed("outgoing") end, L["Nothing shows here (Layout tab)"])
end

-- Every sound list shares one list of keys (sounds other addons share are added to it later)
local soundKeys
local function SoundKeys()
    if not soundKeys then
        soundKeys = {}
        for _, s in ipairs(BT.SOUNDS) do soundKeys[#soundKeys + 1] = s.key end
    end
    return soundKeys
end
local function SoundName(k) return BT:SoundName(k) end
local PICK_TIP = L["Picking a sound plays it. If this game doesn't have it, chat says so. Sounds your other addons share "
    .. "(through LibSharedMedia) are at the end of the list."]

-- Every sound and how loud they play, on one tab (1.58.0). The low health and low mana switches are
-- the same settings as on the Incoming tab (the warning's text goes with them).
local LOW_HEALTH_TIP = L["\"Low health!\" and a sound when your health drops to 35%. It warns again once you've healed "
    .. "back up. The game hides your health from addons, so this goes by its own warning, the red screen edges: it "
    .. "can't warn if you've turned those off in the game's options, or while the map is open in a fight."]
local LOW_MANA_TIP = L["\"Low mana!\" and a sound when your mana drops to the line set on the Incoming tab. It warns "
    .. "again once your mana is 10% above it. If the game hides your mana from addons (it does for some players), "
    .. "BattleText can't tell when it drops, so instead a steady \"Low mana\" shows above the notifications while "
    .. "you're under the line, with no sound."]
local function BuildIncoming(p, refs)
    local card = Card(p, L["What happens to you"], 0, 0, PAGE_W, 168)
    Setting(card, L["Damage"], 12, -30, "inDamage", L["The damage you take."])
    Setting(card, L["Avoids"], COL2, -30, "inMisses", L["Attacks you dodge, parry, block or resist, and ones that miss you."])
    Setting(card, L["Power gains"], 12, -56, "inPower", L["Mana, rage and energy you gain."])
    Setting(card, L["Show blocked"], COL2, -56, "inBlocked",
        L["A grey \"(blocked)\" after a hit you partly blocked with your shield. The game doesn't say how much "
        .. "was blocked, so only when it lets BattleText read its combat lines does the amount show "
        .. "(\"(150 blocked)\")."], function() return BT.db.inDamage end)
    IconsAndNames(card, -82, "in", L["what hits you or what you avoid (only when the game says which spell)"],
        Either("inDamage", "inMisses"))
    Setting(card, L["Damage schools"], 12, -108, "inSchools",
        L["A magic hit on you in its school's color, with the school's name after the number (\"-120 Shadow\" in "
        .. "purple), so you know when to use a Shadow Ward or a resistance potion. Physical hits stay in the "
        .. "damage color."], function() return BT.db.inDamage end)
    Setting(card, L["All rage and energy gains"], COL2, -108, "inPowerAll",
        L["Every rise of your rage and energy, also from hits and energy ticking back. Without this, only the rage "
        .. "or energy a spell gives you shows, with its name (\"+10 Rage Bloodrage\")."],
        function() return BT.db.inPower end)
    Setting(card, L["Mana and rage from spells"], 12, -134, "inPowerSpells",
        L["Mana and rage a spell gives you, with the spell you cast just then, and the energy from Shifting Power and "
        .. "Thistle Tea. BattleText gets it from the game's own "
        .. "floating combat text, so that is turned on in the background; if you had it off, it stays out of sight. "
        .. "Combo points aren't shown here."], function() return BT.db.inPower end)
    local warn = Card(p, L["Warnings"], 0, -178, PAGE_W, 80)
    Setting(warn, L["Low health"], 12, -32, "warnHealth", LOW_HEALTH_TIP .. " " .. L["Pick its sound on the Sounds tab."])
    Setting(warn, L["Low mana"], 12, -56, "warnMana", LOW_MANA_TIP .. " " .. L["Pick its sound on the Sounds tab."])
    Slider(warn, L["Low mana at"], COL2, -32, "lowManaAt", { suffix = "%", step = 5,
        enabledIf = function() return BT.db.warnMana end,
        tip = L["How low your mana goes before \"Low mana!\"."] })
    AreaLook(p, -268, "in", true, function() return BT:AreaUsed("incoming") end, L["Nothing shows here (Layout tab)"])
end

local function BuildHealing(p)
    local card = Card(p, L["Heals"], 0, 0, PAGE_W, 228)
    local anyHeals = Either("inHeals", "outHeals")
    Setting(card, L["Heals you get"], 12, -30, "inHeals", L["Heals on you, yours and other people's."])
    Setting(card, L["Heals you do"], COL2, -30, "outHeals", L["Your heals on others (and your pet's)."])
    Setting(card, L["Show overhealing"], 12, -56, "healOver",
        L["The grey \"(40 over)\" after a heal. Only when the game lets BattleText read its combat lines."], anyHeals)
    T.Note(card, L["Which area heals show in: Layout tab."], COL2, -58, PAGE_W - COL2 - 12)
    IconsAndNames(card, -82, "heal", "heals", anyHeals)
    Setting(card, L["Show who you healed"], 12, -108, "healWho",
        L["The name of the player you healed, after the number. Only when the game lets BattleText read it."],
        function() return BT.db.outHeals end)
    Setting(card, L["Unnamed heals on you"], COL2, -108, "inOtherHeals",
        L["Heals on you the game doesn't name: other players' heals, food, and small passive heals like Thrill of "
        .. "Adventure. The game often hides their number, so \"Hide heals below\" can't catch them: turn this off "
        .. "to hide them. Your own heals keep their name and still show."],
        function() return BT.db.inHeals end)
    Slider(card, L["Hide heals below"], 12, -142, "minHeal", { step = 5, zero = L["Off"], enabledIf = anyHeals,
        tip = L["Heals for less than this aren't shown. A heal whose number the game hides always shows "
            .. "(turn off \"Unnamed heals on you\" for other people's)."] })
    Setting(card, L["Names over friendly players"], COL2, -142, "friendPlates",
        L["Healers: the game only tells addons about your heal on a player outside your group while that player "
        .. "has a nameplate. With this on, BattleText turns on the game's friendly player nameplates once, showing "
        .. "only their names (no health bars), so those heals show as numbers. Without a nameplate, the game's own "
        .. "combat log line for the heal shows instead. Turning this off puts your nameplate settings back."],
        function() return BT.db.outHeals end)
    LineOrder(card, -192, "healFormat", L["your heals"], function() return BT.db.outHeals end)
    AreaLook(p, -238, "heal", false, function() return BT:AreaUsed("heal") end, L["Nothing shows here (Layout tab)"])
end

-- The loot quality list: "All items", then each quality in its own colour, in the game's word for
-- it, and "+" for "and better" ("Uncommon+" in green)
local QUALITY_WORDS = { L["Common"], L["Uncommon"], L["Rare"], L["Epic"] }
local QUALITY_HEX = { "ffffff", "1eff00", "0070dd", "a335ee" }
local function QualityName(k)
    if k == 0 then return L["All items"] end
    local word = _G["ITEM_QUALITY" .. k .. "_DESC"]
    if type(word) ~= "string" or word == "" then word = QUALITY_WORDS[k] or tostring(k) end
    return "|cff" .. (QUALITY_HEX[k] or "ffffff") .. word .. "+|r"
end

local STEALTH_TIP = L["A steady \"Stealthed\" while you're in stealth or prowling (Stealth, Prowl, Shadowmeld), "
    .. "so you always know. It goes as you come out. Style beside it: its font, size and color. To put it "
    .. "anywhere, turn on \"Move the text areas\" (General) and drag its box."]

local function BuildNotifications(p, refs)
    local card = Card(p, L["Show"], 0, 0, PAGE_W, 284)
    Setting(card, L["Combat"], 12, -30, "nCombat", L["+Combat and -Combat as you enter and leave a fight."])
    Setting(card, L["Killing blows"], COL2, -30, "nKill",
        L["\"Killing blow!\" when your hit kills. Alone: a mob you've been hitting that dies right after a hit "
        .. "(enemy nameplates on, or it's your target). In a group the game doesn't say whose hit killed it, so only "
        .. "when it lets BattleText read its combat lines (it usually hides them)."])
    Setting(card, L["Experience"], 12, -56, "nXP", L["The experience you gain, like \"+103 XP\"."])
    Setting(card, L["Reputation"], COL2, -56, "nRep", L["Reputation you gain or lose with a faction."])
    Setting(card, L["Honor"], 12, -82, "nHonor", L["Honor you gain."])
    local loot = Setting(card, L["Loot"], COL2, -82, "nLoot", L["Items you loot, with how many."])
    local lx, lw = AfterLabel(loot, COL2, COL2 + 118, COL2 + 244, 80)
    refs.lootQualityDropdown = Dropdown(card, lx, -80, lw, { 0, 1, 2, 3, 4 }, QualityName, "lootQuality",
        function(k) BT.db.lootQuality = k end,
        L["Minimum quality: only loot of this quality or better shows. Uncommon+ shows green, blue and purple "
        .. "items. Quest items always show."],
        function() return BT.db.nLoot end)
    Setting(card, L["Money"], 12, -108, "nMoney", L["Money you loot or get."])
    Setting(card, L["Skill ups"], COL2, -108, "nSkill", L["A skill going up, like First Aid or a weapon skill."])
    Setting(card, L["Seals"], 12, -134, "nSeals",
        L["Paladins: a line when a seal goes on or comes off. In a fight the game hides your buffs, so a seal "
        .. "coming off is worked out: a new seal replaces it, or its 30 seconds run out. Judgement leaves it on."])
    Setting(card, L["Buffs"], COL2, -134, "nBuffs",
        L["A line when a buff goes on or comes off. The game hides your buffs during a fight: there, a buff you put on "
        .. "yourself (Slice and Dice, Evasion...) shows as you cast it, and the rest of what changed shows when the fight "
        .. "ends. Not shown: food and drink, and buffs with no time limit (mounts, auras, stances)."])
    Setting(card, L["Ability alerts"], 12, -160, "nAlerts",
        L["A line when an ability you can use only just then opens up: \"Overpower!\" when your target dodges you, "
        .. "\"Revenge!\" when you dodge, parry or block (warriors), \"Riposte!\" or \"Counterattack!\" when you "
        .. "parry (rogues and hunters with the talent), \"Execute!\" and \"Hammer of Wrath!\" when your target is "
        .. "low enough, and procs and spells the game lights up on your action bars (like Clearcasting). "
        .. "Revenge only in Defensive Stance, and none while the ability is on cooldown. To turn one off, "
        .. "add it on the Spells tab and hide it."])
    Setting(card, L["Combo points"], COL2, -160, "nCombo",
        L["Rogues and cat druids: \"2 CP\" as your combo points go up, and \"5 CP: Finish it!\" when you have "
        .. "them all."])
    Setting(card, L["Dispels"], 12, -186, "nDispels",
        L["Shows the spell when you cast a cure or dispel, like \"Cure Poison\" or \"Cleanse\". The game hides "
        .. "from addons what it took off, so BattleText can't say \"Dispelled Deadly Poison\"."])

    -- (the extras share the card, so the page still fits with Dispels)
    local extras = card
    Setting(extras, L["Fight summary"], COL2, -186, "nSummary",
        L["When a fight ends: your damage, damage per second and healing, like \"4,820 damage (127 DPS) in 38s\". "
        .. "Only counts numbers the game lets BattleText read. Type /btf last for that fight spell by spell."])
    Setting(extras, L["Cooldowns ready"], 12, -212, "nCooldowns",
        L["A line when a spell of yours comes off its cooldown, like \"Kick ready\". Only cooldowns of 8 seconds "
        .. "or more, up to 10 minutes. Hide one you don't want on the Spells tab."])
    Setting(extras, L["Interrupts"], COL2, -212, "nInterrupts",
        L["\"Interrupted Frostbolt\" when you or your pet stop an enemy's cast. If the game hides who stopped it, "
        .. "BattleText goes by your interrupt (Kick, Pummel, Counterspell...) landing just as your target's cast stopped."])
    local stealth = Setting(extras, L["Stealthed"], COL2, -238, "nStealth", STEALTH_TIP)
    -- (its look, in a small window of its own: the page has no room for it, 1.53.0)
    local sx = AfterLabel(stealth, COL2, COL2 + 118, COL2 + 244, 80)
    local style = FlatButton(extras, L["Style"], 80, 18)
    style:SetPoint("TOPLEFT", sx, -236)
    style:SetScript("OnClick", function() BT:OpenStealthStyle() end)
    T.Tooltip(style, L["Stealthed"], L["The sign's font, size and color, and how to put it anywhere."])
    refs.stealthStyleButton = style
    Setting(extras, L["Quest objectives"], 12, -238, "nQuests",
        L["A line as a quest objective moves on, like \"Boar slain: 3/8\". The game's own yellow text at the top of "
        .. "the screen stays as it is."])
    Setting(extras, L["Icons"], 12, -264, "nIcons",
        L["Shows the icon beside loot, skill ups, seals, buffs, ability alerts, cooldowns, interrupts and dispels."],
        Either("nLoot", "nSkill", "nSeals", "nBuffs", "nAlerts", "nDispels", "nCooldowns", "nInterrupts"))
    Setting(extras, L["Buffs during fights"], COL2, -264, "nBuffsFight",
        L["A line when any buff or debuff goes on you or comes off during a fight (debuffs in red). The game doesn't let "
        .. "BattleText read which ones they are, so single ones can't be left out. It comes from the game's own "
        .. "floating combat text, so that is turned on in the background; if you had it off, it stays out of sight."])
    AreaLook(p, -294, "n", false, function() return BT:AreaUsed("notify") end, L["Nothing shows here (Layout tab)"])
end

local function BuildSounds(p, refs)
    local card = Card(p, L["Sounds"], 0, 0, PAGE_W, 176)
    Slider(card, L["Sound volume"], 12, -30, "soundVolume", { suffix = "%", step = 5,
        tip = L["How loud every BattleText sound plays (crit, kill, low health, low mana), with your game's Master "
            .. "volume on top. The game plays some of its sounds very quietly (Whoosh is nearly silent): here they all "
            .. "play at the same volume."] })
    local soundKeys, soundName, pickTip = SoundKeys(), SoundName, PICK_TIP
    local critSound = Setting(card, L["Crit sound"], 12, -84, "soundCrit", L["A sound when you crit. Pick it in the list beside it."])
    local dx, dw = AfterLabel(critSound, 12, 130, 256, 80)
    refs.critSoundDropdown = Dropdown(card, dx, -82, dw, soundKeys, soundName, "critSound",
        function(k) BT:SetAlertSound("crit", k) end, pickTip)
    local killSound = Setting(card, L["Kill sound"], COL2, -84, "soundKill",
        L["A sound on your killing blows (alone; in a group only when the game lets BattleText read its combat "
        .. "lines). Pick it in the list beside it."])
    dx, dw = AfterLabel(killSound, COL2, COL2 + 118, COL2 + 244, 80)
    refs.killSoundDropdown = Dropdown(card, dx, -82, dw, soundKeys, soundName, "killSound",
        function(k) BT:SetAlertSound("kill", k) end, pickTip)
    local lowHealth = Setting(card, L["Low health"], 12, -112, "warnHealth",
        LOW_HEALTH_TIP .. " " .. L["Pick the sound in the list beside it."])
    dx, dw = AfterLabel(lowHealth, 12, 130, 256, 80)
    refs.lowHealthDropdown = Dropdown(card, dx, -110, dw, soundKeys, soundName, "lowHealthSound",
        function(k) BT:SetAlertSound("lowHealth", k) end, pickTip, function() return BT.db.warnHealth end)
    local lowMana = Setting(card, L["Low mana"], COL2, -112, "warnMana",
        LOW_MANA_TIP .. " " .. L["Pick the sound in the list beside it."])
    dx, dw = AfterLabel(lowMana, COL2, COL2 + 118, COL2 + 244, 80)
    refs.lowManaDropdown = Dropdown(card, dx, -110, dw, soundKeys, soundName, "lowManaSound",
        function(k) BT:SetAlertSound("lowMana", k) end, pickTip, function() return BT.db.warnMana end)
    for _, d in ipairs({ refs.critSoundDropdown, refs.killSoundDropdown, refs.lowHealthDropdown, refs.lowManaDropdown }) do
        d.menuScroll = 20 * 12
    end
    CardNote(card, L["Each switch turns its sound on. Low health and Low mana also show their warning; the low mana "
        .. "line is on the Incoming tab."], -142)
end

-- Which area each kind of text shows in. Areas are named for where they start on screen.
local function BuildLayout(p, refs)
    local ROW = 25
    local card = Card(p, L["Where each kind of text shows"], 0, 0, PAGE_W, 40 + #BT.ROUTES * ROW + 52)
    local areaKeys = { "outgoing", "incoming", "heal", "notify" }
    local plateKeys = { "outgoing", "incoming", "heal", "notify", "plates" }
    local areaNames = { outgoing = L["Outgoing (right)"], incoming = L["Incoming (left)"], heal = L["Healing (bottom)"],
        notify = L["Notifications (top)"], plates = L["Enemy nameplates"] }
    refs.routeDropdowns = {}
    -- (the lists start after the longest name: Russian "Атаки, от которых вы уклоняетесь")
    local labels = {}
    for i, r in ipairs(BT.ROUTES) do labels[i] = RowLabel(card, r.name, 12, -30 - (i - 1) * ROW) end
    local listX = math.max(200, ListX(labels))
    local listW = math.min(220, PAGE_W - 12 - listX)
    for i, r in ipairs(BT.ROUTES) do
        local y = -30 - (i - 1) * ROW
        local key = "route" .. r.key
        local tip = L["%s: the text area it shows in. Each area keeps its own look (Appearance, on its tab)."]:format(r.name)
        if r.plates then
            tip = tip .. " " .. L["Enemy nameplates: over the nameplate of the mob it landed on, or in Outgoing when "
                .. "that mob has none on screen. They take Outgoing's size and opacity."]
        end
        refs.routeDropdowns[r.key] = Dropdown(card, listX, y, listW, r.plates and plateKeys or areaKeys,
            function(k) return areaNames[k] or k end, key, function(k) BT.db[key] = k BT:ApplyAreas() end, tip)
    end
    CardNote(card, L["Areas are named for where they start; move them anywhere with \"Move the text areas\" "
        .. "(General tab). Each area keeps its own size, opacity, movement and alignment."], -40 - #BT.ROUTES * ROW)

    -- Where lines over nameplates start, for nameplates of other addons that sit higher or wider
    local onPlates = function() return BT:Area("OutDamage") == "plates" or BT:Area("OutMisses") == "plates" end
    local plates = Card(p, L["Enemy nameplates"], 0, -(50 + #BT.ROUTES * ROW + 52), PAGE_W, 108)
    Slider(plates, L["Left and right"], 12, -30, "plateX", { suffix = L[" px"], enabledIf = onPlates,
        tip = L["Moves the lines over nameplates sideways. Less than 0: to the left."] })
    Slider(plates, L["Up and down"], COL2, -30, "plateY", { suffix = L[" px"], enabledIf = onPlates,
        tip = L["How far above the top of the nameplate the lines start. Raise it if your nameplates "
            .. "(from another addon) show more above the bar."] })
    local styles = {}
    for _, st in ipairs(BT.STYLES) do styles[#styles + 1] = st.key end
    RowLabel(plates, L["Movement"], 12, -78)
    refs.plateStyle = Dropdown(plates, DROP_X, -78, 150, styles, function(k) return BT:StyleName(k) end, "plateStyle",
        function(k) BT.db.plateStyle = k end,
        L["How lines over nameplates move. Scroll: they rise in a column above the nameplate. Pop: each one jumps "
        .. "out just above it and fades. Fountain: thrown up and falling to the side. Horizontal: they slide "
        .. "sideways from its middle."], onPlates)
end

local function BuildColors(p)
    local rows = math.ceil(#BT.COLOR_CHOICES / 2)
    local colorsH = 40 + rows * 26 + 26 + 30
    local card = Card(p, L["Colors"], 0, 0, PAGE_W, colorsH)
    for i, choice in ipairs(BT.COLOR_CHOICES) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        Swatch(card, choice[2], col == 0 and 12 or COL2, -30 - row * 26, choice[1])
    end
    CardNote(card, L["Spells that do Holy, Fire, Nature, Frost, Shadow or Arcane damage keep their school's color."],
        -34 - rows * 26)

    local reset = FlatButton(card, L["Reset colors"], 120)
    reset:SetPoint("TOPLEFT", 12, -34 - rows * 26 - 28)
    reset:SetScript("OnClick", function()
        BT:Confirm(L["Put every text color back to how it started?"], L["Reset colors"], function()
            wipe(BT.db.colors)
            BT:ApplyColors()
            BT:RefreshConfig()
        end)
    end)
    T.Tooltip(reset, nil, L["Every text color back to how it started, the crit colors on the Crits tab too."])

    -- Your pet's hits (GitHub #76): without its name in front, and/or in a color of their own, so the
    -- color can tell them apart instead of the name. The switch, its name and right after it the color
    -- it turns on, as on the Crits tab's Crit colors card.
    local pet = Card(p, L["Your pet"], 0, -colorsH - 10, PAGE_W, 66)
    Setting(pet, L["Show pet name"], 12, -28, "petTag",
        L["Your pet's hits and misses show its name, \"(Fluffy)\", and a hunter's hawks' show \"(Hawk)\". Off: "
        .. "just the hit, like yours. Turn on Pet in its own color to still tell them apart."],
        function() return BT.db.outPet end)
    local sw = Setting(pet, L["Pet in its own color"], COL2, -28, "petColor",
        L["Your pet's and hawks' hits and misses show in this color, over their school's color. A color the "
        .. "Spells tab gives a spell still wins. Off: their usual color."], function() return BT.db.outPet end)
    local at = AfterLabel(sw, COL2, 0, COL2 + 240, 0)
    local b = Swatch(pet, "", at, -30, "pet")
    T.Tooltip(b, L["Pet in its own color"], L["Click to pick a color. It shows while the switch beside it is on."])
end

-- Spells you hide, recolor or give an icon: type a name and Add; each one on the list has its icon
-- (click: type a spell for its icon; right-click: its own again), Hide, a color square
-- (right-click: its usual color again) and Remove
local RULE_ROW = 28
local function BuildSpells(p, refs)
    local card = Card(p, L["Add a spell"], 0, 0, PAGE_W, 92)
    RowLabel(card, L["Spell"], 12, -32)
    local box = T.EditBox(card, 220)
    box:SetPoint("TOPLEFT", DROP_X, -30)
    box:SetMaxLetters(60)
    local add = FlatButton(card, L["Add"], 80)
    add:SetPoint("LEFT", box, "RIGHT", 8, 0)
    T.Tooltip(add, nil, L["Puts the spell on the list below. Then hide it, or give it a color of its own."])
    CardNote(card, L["Type the name as it shows on your hits and heals, like Ferocious Bite. It works on what you do, "
        .. "and your pet."], -62)
    refs.spellBox, refs.spellAdd = box, add

    local listH = T.WINDOW.BODY_H - 102
    local list = Card(p, L["Your spells"], 0, -102, PAGE_W, listH)
    local holder = CreateFrame("Frame", nil, list)
    holder:SetPoint("TOPLEFT", 12, -30)
    holder:SetPoint("BOTTOMRIGHT", -6, 10)
    local viewH = listH - 40
    local scroll = T.ScrollArea(holder, viewH)
    local empty = Text(list, L["Nothing on the list yet."], "GameFontHighlightSmall", C.muted)
    empty:SetPoint("TOPLEFT", 12, -34)
    local rows = {}
    refs.spellRows = rows

    local render
    local function Row(i)
        local row = CreateFrame("Frame", nil, scroll.child)
        row:SetSize(PAGE_W - 40, RULE_ROW)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * RULE_ROW)
        -- Its icon, at the start of the row (GitHub #44): click to pick another from the icon picker;
        -- right-click: its own icon again
        local ic = CreateFrame("Button", nil, row)
        ic:SetSize(20, 20)
        ic:SetPoint("LEFT", 2, 0)
        ic.tex = ic:CreateTexture(nil, "ARTWORK")
        ic.tex:SetAllPoints()
        T.Border(ic, C.edge)
        ic:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        T.Tooltip(ic, L["Icon"], L["Click to pick the icon this spell shows with. Right-click: its own icon again."])
        ic:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                BT:SetSpellIcon(row.rule, "")
                render()
                return
            end
            BT:OpenIconPicker(row.rule, function() render() end)
        end)
        row.icon = ic
        row.name = Text(row, "", "GameFontHighlight")
        row.name:SetPoint("LEFT", ic, "RIGHT", 8, 0)
        row.name:SetWidth(142)
        row.name:SetJustifyH("LEFT")
        row.hide = T.LabeledSwitch(row, L["Hide"], 180, -4)
        row.hide:SetScript("OnClick", function(self)
            BT:SetSpellRule(row.rule, "hide", not self:IsOn())
            self:SetOn(row.rule.hide)
            row.swatch:SetAlpha(row.rule.hide and 0.4 or 1)
        end)
        T.Tooltip(row.hide, L["Hide"], L["Its hits, heals and misses aren't shown. They still count in the fight summary."])
        local sw = CreateFrame("Button", nil, row)
        sw:SetSize(30, 16)
        sw:SetPoint("LEFT", (AfterLabel(row.hide, 180, 270, 330, 0)), 0)
        sw.fill = T.Fill(sw, { 1, 1, 1, 1 }, "ARTWORK")
        T.Border(sw, C.edge)
        sw.label = Text(row, L["Color"], "GameFontHighlight")
        sw.label:SetPoint("LEFT", sw, "RIGHT", 8, 0)
        T.ClickableLabel(sw, sw.label)
        sw:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        sw:SetScript("OnClick", function(_, button)
            local rule = row.rule
            if button == "RightButton" then
                BT:SetSpellRule(rule, "color", nil)
                render()
                return
            end
            local before = rule.color
            PickColor(rule.color or BT.TEXT_COLORS.spell, function(r, g, bl)
                BT:SetSpellRule(rule, "color", { r, g, bl })
                render()
            end, function()
                BT:SetSpellRule(rule, "color", before)
                render()
            end)
        end)
        T.Tooltip(sw, L["Color"], L["Click to pick this spell's own color. Right-click: its usual color again."])
        row.swatch = sw
        row.remove = FlatButton(row, L["Remove"], 70)
        row.remove:SetPoint("RIGHT", -4, 0)
        -- (the label stops short of Remove: "Usual color" ran under it, more so in other languages)
        sw.label:SetPoint("RIGHT", row.remove, "LEFT", -8, 0)
        sw.label:SetJustifyH("LEFT")
        sw.label:SetWordWrap(false)
        row.remove:SetScript("OnClick", function()
            for j, r in ipairs(BT.db.spellRules) do
                if r == row.rule then BT:RemoveSpellRule(j) break end
            end
            render()
        end)
        rows[i] = row
        return row
    end

    function render()
        local rules = BT.db.spellRules
        for i, rule in ipairs(rules) do
            local row = rows[i] or Row(i)
            row.rule = rule
            row.name:SetText(rule.name)
            -- (the one you gave it; else its own, when the game knows the name; else a question mark)
            local own = BT.SafeIcon(rule.icon)
            row.icon.tex:SetTexture(own or BT:IconFrom(rule.name) or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon.tex:SetAlpha(own and 1 or 0.5)
            row.hide:SetOn(rule.hide == true)
            local c = rule.color or BT.TEXT_COLORS.spell
            row.swatch.fill:SetColorTexture(c[1], c[2], c[3], 1)
            row.swatch:SetAlpha(rule.hide and 0.4 or 1)
            row.swatch.label:SetText(rule.color and L["Color"] or L["Usual color"])
            row:Show()
        end
        for i = #rules + 1, #rows do rows[i]:Hide() end
        empty:SetShown(#rules == 0)
        scroll:SetContent(PAGE_W - 40, math.max(1, #rules) * RULE_ROW, true)
    end
    local function addIt()
        local rule, why = BT:AddSpellRule(box:GetText())
        if not rule then
            Print(why .. ".")
            return
        end
        box:SetText("")
        box:ClearFocus()
        render()
    end
    add:SetScript("OnClick", addIt)
    box:SetScript("OnEnterPressed", addIt)
    AddRefresher(render)
end

-- Tab icons are the game's own icon files
local TABS = {
    { key = "general",  label = L["General"],       icon = "Interface\\Icons\\INV_Misc_Gear_01",                build = BuildGeneral },
    { key = "text",     label = L["Text"],          icon = "Interface\\Icons\\INV_Misc_Note_01",                build = BuildText },
    { key = "scroll",   label = L["Motion"],        icon = "Interface\\Icons\\INV_Misc_Spyglass_03",            build = BuildMotion },
    { key = "crits",    label = L["Crits"],         icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",        build = BuildCrits },
    { key = "outgoing", label = L["Outgoing"],      icon = "Interface\\Icons\\INV_Sword_04",                    build = BuildOutgoing },
    { key = "incoming", label = L["Incoming"],      icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance", build = BuildIncoming },
    { key = "healing",  label = L["Healing"],       icon = "Interface\\Icons\\Spell_Holy_Heal",                 build = BuildHealing },
    { key = "notify",   label = L["Notifications"], icon = "Interface\\Icons\\INV_Misc_Bag_08",                 build = BuildNotifications },
    { key = "sounds",   label = L["Sounds"],        icon = "Interface\\Icons\\Ability_Warrior_BattleShout",     build = BuildSounds },
    { key = "layout",   label = L["Layout"],        icon = "Interface\\Icons\\INV_Misc_Map_01",                 build = BuildLayout },
    { key = "spells",   label = L["Spells"],        icon = "Interface\\Icons\\INV_Misc_Book_09",                build = BuildSpells },
    { key = "colors",   label = L["Colors"],        icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01",         build = BuildColors },
}
BT.CONFIG_TABS = TABS

function BT:BuildConfig()
    local refs = {}
    local tabs = {}
    for _, t in ipairs(TABS) do
        tabs[#tabs + 1] = { key = t.key, label = t.label, icon = t.icon, build = function(body) t.build(body, refs) Reflow(body) end }
    end
    local win = T.Window({
        name = "BattleTextForeverOptions",
        tabs = tabs,
        hint = L["/btf to open  -  /btf test for sample text"],
        version = function()
            local get = C_AddOns and C_AddOns.GetAddOnMetadata
            local v = get and get(ADDON, "Version")
            if type(v) == "string" and not v:find("@", 1, true) then return (v:gsub("^v", "")) end
        end,
        -- Closing the window is the end of moving things about: the text areas lock
        -- again (and "Move the text areas" is off the next time it opens)
        onHide = function()
            if not BT.db.locked then BT:SetLocked(true) end
        end,
    })
    -- A page whose labels wrapped can come out taller than the window: then the window
    -- grows (only ever in some languages; in English every page fits)
    local over = 0
    for _, page in pairs(win.pages or {}) do
        for _, it in ipairs(Placed(page.body)) do
            if it.o.reflow then over = math.max(over, -it.y + it.o:GetHeight() - T.WINDOW.BODY_H) end
        end
    end
    if over > 0 then win:SetHeight(win:GetHeight() + math.ceil(over)) end
    win.grownBy = over > 0 and math.ceil(over) or 0
    self:FooterButtons(win, refs)
    refs.lookDropdown = self:LookDropdown(win)
    for k, v in pairs(refs) do win[k] = v end
    self.config = win
end

-- The window style (Theme.lua's T.STYLE_KEYS), in the header beside X. A style only changes
-- colours and title fonts, never sizes, so every page wraps and fits as before. Windows take
-- their colours when they're made, so a new style shows after the player types /reload.
-- (looked up when the window is made, not at load)
local function LookName(k)
    local names = { current = L["Current"], hairline = L["Hairline gold"], slate = L["Slate"], ivory = L["Ivory page"],
        smoke = L["Smoke glass"], pixel = L["Pixel tight"], classic = L["Classic frame"] }
    return names[k] or tostring(k)
end
function BT:LookDropdown(win)
    local header = win.header
    if not header then return end
    local d = T.Dropdown(header, 130, T.STYLE_KEYS, LookName,
        function() return BT.db.windowLook end, function(k)
            BT.db.windowLook = k
            -- (ReloadUI is protected on Forever: an addon's click can't call it, so the player types /reload)
            if k ~= T.style then
                BT:Confirm(L["Window style saved. Type /reload to show it."], type(OKAY) == "string" and OKAY or "OK")
            end
        end)
    -- (wide enough for the longest name in the player's language: the Russian ones are longer)
    local probe = d:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    probe:Hide()
    local widest = 0
    for _, k in ipairs(T.STYLE_KEYS) do
        probe:SetText(LookName(k))
        local w = probe:GetStringWidth()
        if type(w) == "number" and w > widest then widest = w end
    end
    probe:SetText("")
    d:SetWidth(math.min(200, math.max(130, math.ceil(widest) + 28)))
    d:SetPoint("RIGHT", header, "RIGHT", -44, 0)
    d.menuTitle = L["Window style"]
    T.Tooltip(d, L["Window style"], L["The colors of BattleText's windows. Only the colors change: every setting stays "
        .. "where it is. The new style shows after a /reload."])
    AddRefresher(d.Refresh)
    d.Refresh()
    return d
end

-- Close looks unlike the buttons beside it: it only shuts the window
local CLOSE_LOOK = { bg = C.closeBg, hi = C.closeHi, edge = C.edge, text = C.muted }
local function CloseLook(b)
    b.look = "close"
    b.bg:SetColorTexture(unpack(CLOSE_LOOK.bg))
    T.Border(b, CLOSE_LOOK.edge)
    local fs = b:GetFontString()
    if fs then fs:SetTextColor(CLOSE_LOOK.text[1], CLOSE_LOOK.text[2], CLOSE_LOOK.text[3]) end
    function b:SetHover(on) self.bg:SetColorTexture(unpack(on and CLOSE_LOOK.hi or CLOSE_LOOK.bg)) end
end

-- Show sample text, Reset positions and Reset all, in the footer beside Close so they work from
-- any tab (a player's ask, 1.43.0: test the look while going through the other tabs). They were
-- on the General tab. The footer's hint makes way for them when there's no room for it (it goes
-- on the sample button's tooltip then).
function BT:FooterButtons(win, refs)
    local foot, close, hint = win.footer, win.closeButton, win.footerHint
    if not (foot and close) then return end
    CloseLook(close)
    local resetAll = FlatButton(foot, L["Reset all"], 90)
    resetAll:SetPoint("RIGHT", close, "LEFT", -16, 0)
    resetAll:SetScript("OnClick", function() BT:ConfirmResetAll() end)
    T.Tooltip(resetAll, nil, L["Every setting back to how it started: options, colors, places and the Spells list "
        .. "(also /btf resetall). With \"Settings for this character only\" on, just this character's."])
    local reset = FlatButton(foot, L["Reset positions"], 120)
    reset:SetPoint("RIGHT", resetAll, "LEFT", -8, 0)
    reset:SetScript("OnClick", function()
        BT:Confirm(L["Move all four text areas back to where they started?"], L["Reset positions"],
            function() BT:ResetPositions() end)
    end)
    local sample = FlatButton(foot, L["Show sample text"], 140)
    sample:SetPoint("RIGHT", reset, "LEFT", -8, 0)
    sample:SetScript("OnClick", function() BT:Test() end)
    local sampleTip = L["A few sample lines in every area, to see the look and where the areas are."]
    -- (where the sample button starts, from the footer's left edge)
    local function width(b) local w = b.GetWidth and b:GetWidth() return type(w) == "number" and w or 0 end
    local left = (T.WINDOW.W - 2) - 14 - width(close) - 16 - width(resetAll) - 8 - width(reset) - 8 - width(sample)
    local hintW = hint and TextWidth(hint) or 0
    if hint and 14 + hintW + 12 > left then
        hint:Hide()
        sampleTip = sampleTip .. "\n\n" .. (hint:GetText() or "")
    end
    T.Tooltip(sample, nil, sampleTip)
    refs.sampleButton, refs.resetButton, refs.resetAllButton = sample, reset, resetAll
end

function BT:OpenConfig()
    if not self.config then self:BuildConfig() end
    if self.config:IsShown() then
        self.config:Hide()
    else
        self:RefreshConfig()
        self.config:Show()
    end
end

---------------------------------------------------------------------------
-- A window with a box of text: /btf copy (the lines recorded by /btf debug,
-- since chat can't be copied) and Share settings
---------------------------------------------------------------------------
local COPY_W, COPY_H, COPY_HEADER = 640, 380, 40

-- A window in the shared look with a header bar (logo, f.title, X); Escape closes it
local function Popup(name, w, h)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:Hide()
    table.insert(UISpecialFrames, name)
    T.Fill(f, C.win)
    T.Border(f, C.edge)

    local header = CreateFrame("Frame", nil, f)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(COPY_HEADER)
    local hbg = header:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    T.HeaderGradient(hbg)
    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(26, 26)
    logo:SetPoint("LEFT", 10, 0)
    logo:SetTexture(T.LOGO)
    f.title = Text(header, "", "GameFontNormal", C.title)
    f.title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    local close = FlatButton(header, "X", 24, 24)
    close:SetPoint("RIGHT", -8, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    f.header, f.close = header, close
    return f
end

-- The "Stealthed" sign's look (Notifications -> Style; GitHub #51: "smaller, in Avant Garde,
-- colored for my druid, right over my unit frame"). Its place is its box, with the text areas.
local STYLE_CARD_H = 170
function BT:OpenStealthStyle()
    local f = self.stealthStyle
    if not f then
        f = Popup("BattleTextForeverStealthStyle", PAGE_W + 24, COPY_HEADER + 12 + STYLE_CARD_H + 12)
        f.title:SetText(L["Stealthed sign"])
        local card = Card(f, L["Style"], 12, -(COPY_HEADER + 12), PAGE_W, STYLE_CARD_H)
        local on = function() return BT.db.nStealth end
        local fontLabel = RowLabel(card, L["Font"], 12, -30)
        local dropX = math.max(DROP_X, 12 + TextWidth(fontLabel) + 12)
        local fontKeys = { "" }
        for _, name in ipairs(BT:FontNames()) do fontKeys[#fontKeys + 1] = name end
        f.fontDropdown = Dropdown(card, dropX, -30, 220, fontKeys, function(k)
                if k == "" then return L["Same as crits"] end
                k = BT:FontShown(k)
                return k == "Default" and L["Default"] or k
            end, "stealthFont", function(name)
                BT.db.stealthFont = name
                BT:UpdateStealthSign()
            end, L["The sign's letters. Same as crits: the crit font on the Crits tab."], on)
        f.fontDropdown.menuScroll = 20 * 12
        Slider(card, L["Size"], 12, -64, "stealthSize", { suffix = L[" px"], enabledIf = on,
            tip = L["How big the sign is. It doesn't change with the text or crit size."] })
        local color = Swatch(card, L["Color"], COL2, -68, "stealth")
        T.Tooltip(color, L["Color"], L["Click to pick a color. Not used while Class color is on."])
        Setting(card, L["Class color"], COL2, -94, "stealthClassColor",
            L["The sign in your class's color (a druid's orange, a rogue's yellow) instead of the color beside it."], on)
        CardNote(card, L["To put it anywhere, like over your unit frame: turn on \"Move the text areas\" (General) "
            .. "and drag the Stealthed box, or click it and use the arrow keys. Until it's moved, it sits just above "
            .. "the notifications. Reset positions puts it back there."], -124)
        self.stealthStyle = f
    end
    self:RefreshConfig()
    f:Show()
    return f
end

---------------------------------------------------------------------------
-- The icon picker (Spells tab, GitHub #44; laid out like Outfitter Forever's): click a spell's
-- icon on the list and pick one from a grid. Sets: your spellbook's icons (with the spell's own
-- first), the game's ability icons and item icons (GetMacroIcons / GetMacroItemIcons, the macro
-- window's lists), or all of them. The search box keeps the icons whose spell or file name has
-- what's typed in it; a spell's name or ID the game knows puts that spell's icon first.
-- Only one grid of buttons is made: scrolling shows other icons on the same buttons.
---------------------------------------------------------------------------
local PICK_COLS, PICK_ROWS, PICK_SIZE, PICK_GAP = 10, 6, 36, 6
local PICK_SETS = { "spells", "abilities", "items", "all" }
local PICK_LABELS = { spells = L["Your spells"], abilities = L["Abilities"], items = L["Items"], all = L["All icons"] }

-- An icon's file name (ability_backstab), for its tooltip and the search: a texture given a file
-- ID tells its path (the trick Outfitter uses); nil when the game won't say
local namer
local function IconFileName(tex)
    if type(tex) == "string" then return (tex:match("([^\\/]+)$") or tex):lower() end
    if not namer then namer = UIParent:CreateTexture(nil, "BACKGROUND") end
    namer:SetTexture(tex)
    local ok, path = pcall(namer.GetTexture, namer)
    if ok and type(path) == "string" and not BT.IsSecret(path) then return (path:match("([^\\/]+)$") or path):lower() end
    return nil
end

-- The icons of a set, each once: { { tex =, name = (a spell's name, if it's one) }, ... }
local pickCache = {}
local function SpellbookIcons()
    local out, seen = {}, {}
    local book = C_SpellBook
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local okN, lines = pcall(book and book.GetNumSpellBookSkillLines or error)
    for li = 1, (okN and type(lines) == "number") and lines or 0 do
        local okL, info = pcall(book.GetSpellBookSkillLineInfo, li)
        if okL and type(info) == "table" and type(info.itemIndexOffset) == "number" then
            for i = info.itemIndexOffset + 1, info.itemIndexOffset + (info.numSpellBookItems or 0) do
                local okT, tex = pcall(book.GetSpellBookItemTexture, i, bank)
                local okName, name = pcall(book.GetSpellBookItemName, i, bank)
                tex = okT and not BT.IsSecret(tex) and tex or nil
                if tex and not seen[tex] then
                    seen[tex] = true
                    out[#out + 1] = { tex = tex, name = okName and type(name) == "string" and name or nil }
                end
            end
        end
    end
    return out
end
local function MacroIcons(which)
    if pickCache[which] then return pickCache[which] end
    local list = {}
    local okA = which ~= "items" and GetMacroIcons and pcall(GetMacroIcons, list)
    local okI = which ~= "abilities" and GetMacroItemIcons and pcall(GetMacroItemIcons, list)
    local out, seen = {}, {}
    for _, tex in ipairs(list) do
        if (type(tex) == "number" or type(tex) == "string") and not seen[tex] then
            seen[tex] = true
            out[#out + 1] = { tex = tex }
        end
    end
    if okA or okI then pickCache[which] = out end
    return out
end

-- A spell's name from what was typed (its ID, or the name itself)
local function SpellNameOf(text)
    local id = tonumber(text)
    if not id then return text end
    local ok, name = pcall(C_Spell and C_Spell.GetSpellName or error, id)
    return ok and type(name) == "string" and not BT.IsSecret(name) and name or nil
end

local picker
local function IconPicker()
    if picker then return picker end
    local W = 24 + PICK_COLS * (PICK_SIZE + PICK_GAP) - PICK_GAP + 14
    local gridH = PICK_ROWS * (PICK_SIZE + PICK_GAP) - PICK_GAP
    local f = Popup("BattleTextForeverIconPicker", W, COPY_HEADER + 12 + 26 + 10 + 22 + 12 + gridH + 12 + 44)
    picker = f
    local y = -(COPY_HEADER + 12)
    -- The sets, as tabs in a row
    f.setButtons = {}
    local x = 12
    for _, key in ipairs(PICK_SETS) do
        local b = FlatButton(f, PICK_LABELS[key], 90, 24)
        b:SetPoint("TOPLEFT", x, y)
        x = x + (b:GetWidth() or 90) + 6
        b:SetScript("OnClick", function() f:ShowSet(key) end)
        b:SetScript("OnLeave", function(self) self:SetHover(self.isOn == true) end)
        f.setButtons[key] = b
    end
    y = y - 36
    local searchLabel = Text(f, L["Search"], "GameFontHighlight")
    searchLabel:SetPoint("TOPLEFT", 12, y - 4)
    local search = T.EditBox(f, 220)
    search:SetPoint("TOPLEFT", 12 + TextWidth(searchLabel) + 10, y)
    search:SetMaxLetters(60)
    T.Tooltip(search, L["Search"], L["A spell's name, or part of an icon's name (like sword). A spell's name or ID the game knows shows its icon first."])
    f.search = search
    f.selectedText = Text(f, "", "GameFontHighlightSmall", C.muted)
    f.selectedText:SetPoint("LEFT", search, "RIGHT", 10, 0)
    f.selectedText:SetPoint("RIGHT", f, "RIGHT", -14, 0)
    f.selectedText:SetJustifyH("LEFT")
    f.selectedText:SetWordWrap(false)
    y = y - 34

    -- The grid, and its scroll bar
    local grid = CreateFrame("Frame", nil, f)
    grid:SetPoint("TOPLEFT", 12, y)
    grid:SetSize(PICK_COLS * (PICK_SIZE + PICK_GAP) - PICK_GAP, gridH)
    f.grid = grid
    local bar = CreateFrame("Slider", nil, f)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(6)
    bar:SetPoint("TOPLEFT", grid, "TOPRIGHT", 8, 0)
    bar:SetPoint("BOTTOMLEFT", grid, "BOTTOMRIGHT", 8, 0)
    T.Fill(bar, C.offTrack)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(6, 40)
    thumb:SetColorTexture(unpack(C.btnEdge))
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0)
    bar:SetValueStep(1)
    f.bar = bar
    f.buttons = {}
    for i = 1, PICK_COLS * PICK_ROWS do
        local b = CreateFrame("Button", nil, grid)
        b:SetSize(PICK_SIZE, PICK_SIZE)
        local col, row = (i - 1) % PICK_COLS, math.floor((i - 1) / PICK_COLS)
        b:SetPoint("TOPLEFT", col * (PICK_SIZE + PICK_GAP), -row * (PICK_SIZE + PICK_GAP))
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetPoint("TOPLEFT", 2, -2)
        b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.edge = T.Border(b, C.edge)
        b.picked = CreateFrame("Frame", nil, b)
        b.picked:SetAllPoints()
        T.Border(b.picked, C.gold)
        b.picked:Hide()
        b:SetScript("OnClick", function(self) f:Pick(self.entry) end)
        b:SetScript("OnDoubleClick", function(self) f:Pick(self.entry) f:Use() end)
        b:SetScript("OnEnter", function(self)
            if not self.entry then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.entry.name or IconFileName(self.entry.tex) or tostring(self.entry.tex), 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.buttons[i] = b
    end
    local function scrollBy(delta)
        local lo, hi = bar:GetMinMaxValues()
        bar:SetValue(math.max(lo or 0, math.min(hi or 0, (bar:GetValue() or 0) - delta)))
    end
    grid:EnableMouseWheel(true)
    grid:SetScript("OnMouseWheel", function(_, delta) scrollBy(delta) end)
    bar:SetScript("OnValueChanged", function(_, v) f:Draw(math.floor((v or 0) + 0.5)) end)

    -- Footer: what it's for, its own icon back, Cancel, Use
    local use = FlatButton(f, L["Use"], 90, 24)
    use:SetPoint("BOTTOMRIGHT", -14, 12)
    use:SetScript("OnClick", function() f:Use() end)
    local cancel = FlatButton(f, L["Cancel"], 90, 24)
    cancel:SetPoint("RIGHT", use, "LEFT", -8, 0)
    cancel:SetScript("OnClick", function() f:Hide() end)
    local own = FlatButton(f, L["Its own icon"], 110, 24)
    own:SetPoint("BOTTOMLEFT", 12, 12)
    own:SetScript("OnClick", function()
        BT:SetSpellIcon(f.rule, "")
        f:Hide()
        if f.done then f.done() end
    end)
    T.Tooltip(own, L["Its own icon"], L["Takes off the icon you picked: the spell shows with its usual icon again."])
    f.use, f.cancel, f.own = use, cancel, own

    function f:ShowSet(key)
        self.set = key
        for k, b in pairs(self.setButtons) do
            b.isOn = k == key
            b:SetHover(b.isOn)
            local fs = b:GetFontString()
            if fs then fs:SetTextColor(unpack(b.isOn and C.gold or C.muted)) end
        end
        self:Filter()
    end
    -- What's shown: the set, kept to the search, a spell found by what's typed first
    function f:Filter()
        local base
        if self.set == "spells" then
            base = {}
            local mine = BT:IconFrom(self.rule.name)
            if mine then base[1] = { tex = mine, name = self.rule.name } end
            for _, e in ipairs(SpellbookIcons()) do
                if e.tex ~= mine then base[#base + 1] = e end
            end
        else
            base = MacroIcons(self.set)
        end
        local text = (self.search:GetText() or ""):match("^%s*(.-)%s*$"):lower()
        local list = base
        if text ~= "" then
            list = {}
            local found = BT:IconFrom(text)
            if found then list[1] = { tex = found, name = SpellNameOf(text) } end
            for _, e in ipairs(base) do
                if e.tex ~= found and ((e.name and e.name:lower():find(text, 1, true))
                        or (IconFileName(e.tex) or ""):find(text, 1, true)) then
                    list[#list + 1] = e
                end
            end
        end
        self.list = list
        local rows = math.ceil(#list / PICK_COLS)
        self.bar:SetMinMaxValues(0, math.max(0, rows - PICK_ROWS))
        self.bar:SetShown(rows > PICK_ROWS)
        self.bar:SetValue(0)
        self:Draw(0)
    end
    function f:Draw(top)
        self.top = top or self.top or 0
        for i, b in ipairs(self.buttons) do
            local e = self.list and self.list[self.top * PICK_COLS + i]
            b.entry = e
            if e then
                b.tex:SetTexture(e.tex)
                b.picked:SetShown(self.chosen ~= nil and e.tex == self.chosen.tex)
                b:Show()
            else
                b:Hide()
            end
        end
    end
    function f:Pick(e)
        if not e then return end
        self.chosen = e
        self.selectedText:SetText(e.name or IconFileName(e.tex) or "")
        self.use:SetEnabled(true)
        self:Draw()
    end
    function f:Use()
        local e = self.chosen
        if not e then return end
        BT:SetSpellIconTo(self.rule, e.tex, e.name)
        self:Hide()
        if self.done then self.done() end
    end
    search:SetScript("OnTextChanged", function() f:Filter() end)
    search:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if f.list and f.list[1] then f:Pick(f.list[1]) end
    end)
    return f
end

-- Opens the picker for a spell on the Spells tab; done() runs once its icon changed
function BT:OpenIconPicker(rule, done)
    local f = IconPicker()
    f.rule, f.done = rule, done
    f.title:SetText(L["Icon for %s"]:format(rule.name))
    f.chosen = nil
    local own = BT.SafeIcon(rule.icon)
    if own then f.chosen = { tex = own, name = rule.iconFrom } end
    f.selectedText:SetText(f.chosen and (f.chosen.name or IconFileName(own) or "") or "")
    f.search:SetText("")
    f:ShowSet("spells")
    f:Show()
    return f
end

local function TextWindow()
    local f = Popup("BattleTextForeverCopy", COPY_W, COPY_H)
    local header, close = f.header, f.close
    -- Share settings' Import: takes what's in the box, and whether to take their area positions too
    f.action = FlatButton(header, L["Import"], 80, 24)
    f.action:SetPoint("RIGHT", close, "LEFT", -8, 0)
    f.action:Hide()
    f.positions = T.LabeledSwitch(header, L["Positions too"], 0, 0)
    f.positions:ClearAllPoints()
    f.positions:SetPoint("RIGHT", f.action, "LEFT", -112, 0)
    f.positions:SetScript("OnClick", function(self) self:SetOn(not self:IsOn()) end)
    T.Tooltip(f.positions, L["Positions too"],
        L["Also move your text areas to where they were on their screen. Off: yours stay where they are."])
    f.positions:Hide()
    f.positions.label:Hide()

    local box = CreateFrame("Frame", nil, f)
    box:SetPoint("TOPLEFT", 12, -(COPY_HEADER + 10))
    box:SetPoint("BOTTOMRIGHT", -12, 12)
    T.Fill(box, C.field)
    T.Border(box, C.fieldEdge)
    local scroll = T.ScrollArea(box, COPY_H - COPY_HEADER - 22)
    local edit = CreateFrame("EditBox", nil, scroll.child)
    edit:SetPoint("TOPLEFT", 6, -6)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject("ChatFontNormal")
    if T.style ~= "current" then edit:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    edit:SetMaxLetters(0)   -- (no limit: a pasted settings line is a few thousand letters)
    edit:SetWidth(COPY_W - 60)
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.edit, f.scroll = edit, scroll
    return f
end

-- Shows the window with this title and text (rows: about how many lines it takes)
-- action: a button in the header (Import, unless actionLabel names it: then without Positions too)
function BT:ShowTextWindow(title, text, rows, action, actionLabel)
    local f = self.copyWindow or TextWindow()
    self.copyWindow = f
    f.title:SetText(title)
    f.edit:SetText(text)
    local height = math.max(rows, 4) * 28 + 12
    f.edit:SetHeight(height)
    f.scroll:SetContent(COPY_W - 48, height)
    f.action:SetText(actionLabel or L["Import"])
    FitButton(f.action, 80)
    f.action:SetShown(action ~= nil)
    f.action:SetScript("OnClick", action)
    local positions = action ~= nil and not actionLabel
    f.positions:SetShown(positions)
    f.positions.label:SetShown(positions)
    f.positions:SetOn(false)
    f:Show()
    f.edit:SetFocus()
    f.edit:HighlightText()
    return f
end

function BT:OpenCopyWindow()
    local text = L["Nothing recorded yet. Type /btf debug, fight for a moment, then /btf copy."]
    local count = 1
    if self.recorded and #self.recorded > 0 then
        -- A hidden value can't be joined into the text (issue #23): it's left as a note
        local lines = {}
        for i, line in ipairs(self.recorded) do
            lines[i] = self.Str(line) or L["(a line with a hidden value)"]
        end
        -- "|" doubled, so the links show as text instead of turning into links
        text = (table.concat(lines, "\n"):gsub("|", "||"))
        count = #self.recorded
    end
    -- Long lines wrap, so leave room for about two rows each
    self:ShowTextWindow(L["Combat lines: press Ctrl+C to copy, then paste into your report"], text, count)
end

-- /btf report: from what /btf debug recorded, only the lines that look wrong, each kind with how
-- many times it happened and one example (the lines around it). One report covers a whole play
-- session, so many problems can be fixed in one go instead of one log each. In English, like
-- the rest of the debug output.
local REPORT_AROUND = 1.5   -- seconds of lines kept around an example
local REPORT_KINDS = {
    { key = "castPlain", title = "Casts of yours whose hit was shown with no name" },
    { key = "noSource", title = "Heals on you with no source" },
    { key = "waited", title = "Hits that waited for a seal, shield or gear, and nothing came" },
    { key = "noLine", title = "Hits turned away for want of a line of yours" },
    { key = "interrupted", title = "Enemy casts stopped near you (by who, as the game says)" },
}
-- A recorded line is "%8.3f  text" (two decimals before 1.47.2): its time, and the text after
-- the two spaces (a line's own indent stays on the text)
local function ReportLine(line)
    local t, text = line:match("^%s*(%d+%.%d+)  (.*)$")
    return tonumber(t), text
end
-- Lines from i outwards, while within REPORT_AROUND of line i's time (times wrap at 1000)
local function Around(list, i)
    local t0 = ReportLine(list[i]) or 0
    local function near(j)
        local t = ReportLine(list[j])
        if not t then return false end
        local d = math.abs(t - t0)
        return math.min(d, 1000 - d) <= REPORT_AROUND
    end
    local a, b = i, i
    while a > 1 and near(a - 1) and i - a < 20 do a = a - 1 end
    while b < #list and near(b + 1) and b - i < 20 do b = b + 1 end
    local out = {}
    for j = a, b do out[#out + 1] = list[j] end
    return out
end
-- A mark's lines: those up to MARK_BEFORE seconds ahead of it (the player marks after seeing
-- something wrong), the mark, and the lines just after, at most MARK_LINES before it
local MARK_BEFORE, MARK_LINES, MARKS_SHOWN = 6, 40, 10
local function BeforeMark(list, i)
    local t0 = ReportLine(list[i]) or 0
    local function ago(j)
        local t = ReportLine(list[j])
        if not t then return nil end
        local d = t0 - t
        if d < -500 then d = d + 1000 elseif d > 500 then d = d - 1000 end
        return d
    end
    local a, b = i, i
    while a > 1 and i - a < MARK_LINES do
        local d = ago(a - 1)
        if not d or d > MARK_BEFORE or d < 0 then break end
        a = a - 1
    end
    while b < #list and b - i < 5 do
        local d = ago(b + 1)
        if not d or d < -1 or d > 0 then break end
        b = b + 1
    end
    local out = {}
    for j = a, b do out[#out + 1] = list[j] end
    return out
end

-- /btf mark <note>: a line in what debug records, where something looked wrong
function BT:Mark(note)
    if not self.db.debug then
        Print(L["turn on /btf debug first, then /btf mark when something looks wrong."])
        return
    end
    note = self.Str(note)
    if not note or note == "" then note = "(no note)" end
    self:Record("MARK " .. note)
    Print(L["marked: %s"]:format(note))
end

function BT:BuildReport(list)
    list = list or self.recorded or {}
    local found = {}
    local marks = {}
    local function add(key, i, what)
        local f = found[key]
        if not f then
            f = { count = 0, what = {}, order = {} }
            found[key] = f
        end
        f.count = f.count + 1
        if not f.example then f.example = i end
        if what then
            if not f.what[what] then f.what[what] = 0 f.order[#f.order + 1] = what end
            f.what[what] = f.what[what] + 1
        end
    end
    for i, line in ipairs(list) do
        local t, text = ReportLine(line)
        if t and text then
            if text:find("^MARK ") then
                marks[#marks + 1] = i
            elseif text:find("player heal: no cast of yours with it", 1, true) then
                add("noSource", i)
            elseif text:find(": nothing came for it: shown$") then
                add("waited", i)
            elseif text:find(": no line of yours with it$") or text:find(": no heal of yours with it$") then
                add("noLine", i)
            elseif text:find("^INTERRUPTED ") and not text:find(" by someone else ", 1, true) then
                add("interrupted", i, text:match(" by (.-) %[") or "?")
            else
                local name = text:match("^CAST %d+ (.+)$")
                if name then
                    -- A hit at the same moment shown plain, and nothing named after the cast nearby
                    local plain, named = false, false
                    for _, other in ipairs(Around(list, i)) do
                        local ot, otext = ReportLine(other)
                        if ot and otext:find("^  %S+ .-: cast of " .. name:gsub("%p", "%%%0") .. "$") then named = true end
                        if ot and math.abs(ot - t) < 0.02 and otext:find("^  %S+ .-: shown$") then plain = true end
                    end
                    if plain and not named then add("castPlain", i, name) end
                end
            end
        end
    end
    local first, lastT = list[1] and ReportLine(list[1]), list[#list] and ReportLine(list[#list])
    local out = {}
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    local okV, v = pcall(function() return get and get(ADDON, "Version") end)
    out[#out + 1] = ("BattleText report%s: %d lines recorded"):format(
        (okV and type(v) == "string" and not v:find("@", 1, true)) and (" " .. v) or "", #list)
    if first and lastT then
        local span = lastT - first
        if span < 0 then span = span + 1000 end
        out[#out + 1] = ("(over %d seconds or more)"):format(math.floor(span + 0.5))
    end
    local any = false
    if #marks > 0 then
        any = true
        out[#out + 1] = ""
        out[#out + 1] = ("== Your marks: %d =="):format(#marks)
        for n, i in ipairs(marks) do
            if n > MARKS_SHOWN then
                out[#out + 1] = ("(and %d more)"):format(#marks - MARKS_SHOWN)
                break
            end
            out[#out + 1] = ("Mark %d: %s"):format(n, select(2, ReportLine(list[i])):sub(6))
            for _, line in ipairs(BeforeMark(list, i)) do out[#out + 1] = line end
        end
    end
    for _, kind in ipairs(REPORT_KINDS) do
        local f = found[kind.key]
        if f then
            any = true
            out[#out + 1] = ""
            out[#out + 1] = ("== %s: %d =="):format(kind.title, f.count)
            if #f.order > 0 then
                local names = {}
                for _, what in ipairs(f.order) do names[#names + 1] = ("%s x%d"):format(what, f.what[what]) end
                out[#out + 1] = table.concat(names, ", ")
            end
            out[#out + 1] = "Example:"
            for _, line in ipairs(Around(list, f.example)) do out[#out + 1] = line end
        end
    end
    if not any then
        out[#out + 1] = ""
        out[#out + 1] = "Nothing that looks wrong."
    end
    return out
end

function BT:OpenReport()
    if not (self.recorded and #self.recorded > 0) then
        self:OpenCopyWindow()   -- (says how to record first)
        return
    end
    local lines = self:BuildReport()
    for i, line in ipairs(lines) do lines[i] = self.Str(line) or "(a line with a hidden value)" end
    self:ShowTextWindow(L["Report: press Ctrl+C to copy, then paste into your report"],
        (table.concat(lines, "\n"):gsub("|", "||")), #lines)
end

-- /btf share: the lines /btf debug recorded, packed into one string to paste into a "Share data"
-- issue on GitHub (like Questie's trace export). The text (a few header lines about the game and
-- the character, then the recorded lines as /btf copy has them) is compressed and encoded by the
-- game (C_EncodingUtil, Gethe forever EncodingUtilDocumentation) and wrapped in a versioned
-- header and footer: "!BattleText:1!" ... "!End:BattleText:1!". A GitHub issue's text can't pass
-- 65,536 letters, so only the newest lines that fit in BT.SHARE_MOST are kept, starting at a
-- pause between fights when there is one. tests/tools/decode_share.py unpacks it.
BT.SHARE_VERSION = 1
BT.SHARE_MOST = 60000     -- letters in the whole string (room left for the issue form's own text)
BT.SHARE_WIDTH = 80       -- letters a row (the encoded text is split into rows, so the box can wrap it)
BT.SHARE_PAUSE = 8        -- seconds without a line: a pause between fights, where the kept lines may start
BT.SHARE_URL = "https://github.com/severd8/battletextforever/issues/new?template=share_data.yml"

-- The header: what the lines can't tell (the version, the game's language, your class and level).
-- No character or realm name.
function BT:ShareHeader(total, kept)
    -- (a hidden or missing answer is left out)
    local function plain(v)
        return self.Str(v) or (self.Num(v) and tostring(self.Num(v))) or nil
    end
    local function ask(f, ...)
        local ok, a, b = pcall(f, ...)
        if not ok then return nil end
        return plain(a), plain(b)
    end
    local get = C_AddOns and C_AddOns.GetAddOnMetadata
    local version = get and ask(get, ADDON, "Version")
    if not version or version:find("@", 1, true) then version = "dev" end
    local build = GetBuildInfo and select(2, ask(GetBuildInfo)) or "?"
    local _, class = ask(UnitClass, "player")
    local _, race = ask(UnitRace, "player")
    local level = UnitLevel and ask(UnitLevel, "player")
    local filter = "?"
    if self.LogFilters then
        local ok, mine, current, name = pcall(self.LogFilters, self)
        if ok and mine then filter = mine == current and "My actions" or tostring(self.Str(name) or "?") end
    end
    return {
        "# BattleText share " .. self.SHARE_VERSION,
        "# version " .. tostring(version) .. ", build " .. tostring(build or "?") .. ", language "
            .. tostring(GetLocale and GetLocale() or "?"),
        "# " .. tostring(class or "?") .. " level " .. tostring(level or "?") .. " " .. tostring(race or "?")
            .. (IsInGroup and IsInGroup() and ", in a group" or ""),
        "# Combat Log filter: " .. filter,
        ("# %d of %d lines%s"):format(kept, total, date and (", " .. date("%Y-%m-%d %H:%M")) or ""),
    }
end

-- Compressed (zlib: its checksum finds a paste that was cut short) and in base64; nil if this
-- game can't
local function Pack(text)
    local E = C_EncodingUtil
    if not (E and E.CompressString and E.EncodeBase64) then return nil end
    local method = Enum and Enum.CompressionMethod and Enum.CompressionMethod.Zlib or 1
    local level = Enum and Enum.CompressionLevel and Enum.CompressionLevel.OptimizeForSize or 2
    local ok, packed = pcall(E.CompressString, text, method, level)
    if not ok or type(packed) ~= "string" then return nil end
    local ok2, encoded = pcall(E.EncodeBase64, packed)
    if not ok2 or type(encoded) ~= "string" then return nil end
    return encoded
end

-- The share string for the recorded lines (newest first to keep), and how many lines are in it.
-- nil, reason when there's nothing to pack or this game can't.
function BT:BuildShare(list)
    list = list or self.recorded or {}
    local lines = {}
    for _, line in ipairs(list) do
        local s = self.Str(line)
        if s then lines[#lines + 1] = s end
    end
    if #lines == 0 then return nil, "empty" end
    local head, tail = ("!BattleText:%d!"):format(self.SHARE_VERSION), ("!End:BattleText:%d!"):format(self.SHARE_VERSION)
    local width = self.SHARE_WIDTH
    -- The full string's length for an encoded text: header, rows with their line breaks, footer
    local function Size(encoded)
        return #head + #tail + #encoded + 2 * math.ceil(#encoded / width)
    end
    local function Encode(first)
        local text = table.concat(self:ShareHeader(#lines, #lines - first + 1), "\n") .. "\n"
            .. table.concat(lines, "\n", first) .. "\n"
        return Pack(text)
    end
    local first = 1
    local encoded = Encode(first)
    if not encoded then return nil, "unsupported" end
    -- Too long: keep fewer of the oldest lines, by how much too long it was, until it fits
    for _ = 1, 12 do
        local size = Size(encoded)
        if size <= self.SHARE_MOST then break end
        local count = #lines - first + 1
        local keep = math.floor(count * (self.SHARE_MOST / size) * 0.97)
        if keep >= count then keep = count - 1 end
        if keep < 1 then return nil, "too long" end
        first = #lines - keep + 1
        encoded = Encode(first)
    end
    if Size(encoded) > self.SHARE_MOST then return nil, "too long" end
    -- Cut: start at the first pause between fights in the first third of what's kept (cutting
    -- there only makes it shorter), so the first fight isn't missing its start
    if first > 1 then
        local function TimeOf(s) return tonumber(s:match("^%s*(%d+%.%d+)  ")) end
        local stop = first + math.floor((#lines - first) / 3)
        local prev = TimeOf(lines[first])
        for i = first + 1, stop do
            local t = TimeOf(lines[i])
            if t and prev then
                local gap = t - prev
                if gap < 0 then gap = gap + 1000 end   -- (the times wrap at 1000)
                if gap >= self.SHARE_PAUSE then
                    first = i
                    encoded = Encode(first)
                    break
                end
            end
            prev = t or prev
        end
    end
    local out = { head }
    for i = 1, #encoded, width do out[#out + 1] = encoded:sub(i, i + width - 1) end
    out[#out + 1] = tail
    return table.concat(out, "\n"), #lines - first + 1, #lines
end

function BT:OpenShareData()
    if not (self.recorded and #self.recorded > 0) then
        self:ShowTextWindow(L["Share data"], self.db.debug
            and L["Nothing recorded yet. Play as usual for a while (with your Combat Log tab on \"My actions\"), then /btf share."]
            or L["Recording is off. Type /btf debug to turn it on, play as usual for a while, then /btf share."], 2)
        return
    end
    local text, kept, total = self:BuildShare()
    if not text then
        Print(kept == "unsupported" and L["this game can't pack the lines. Use /btf copy instead."]
            or L["couldn't pack the lines. Use /btf copy instead."])
        return
    end
    self.sharedThisSession = true
    local rows = 1
    for _ in text:gmatch("\n") do rows = rows + 1 end
    -- Two steps in the one window (chat can't be clicked or copied from): the form's address to
    -- copy into your browser, then OK, and the packed lines to paste into the form
    self:ShowTextWindow(L["Step 1 of 2: Ctrl+C to copy the address, open it in your browser"], self.SHARE_URL, 2,
        function()
            BT:ShowTextWindow(L["Step 2 of 2: Ctrl+C to copy your data, paste it in the form"], text, rows)
        end, L["OK"])
    Print((L["%d of your %d recorded lines are packed."]):format(kept, total))
end

-- mode: "export" (your settings, to copy) or "import" (paste, then click Import)
function BT:OpenShareWindow(mode)
    if mode == "export" then
        self:ShowTextWindow(L["Your settings: press Ctrl+C to copy, then share them"], self:ExportSettings(), 8)
        return
    end
    local f
    f = self:ShowTextWindow(L["Paste settings with Ctrl+V, then click Import"], "", 8, function()
        local t, count = BT:ReadSettings(f.edit:GetText())
        if not t then
            BT.Print(L["couldn't import: %s."]:format(count))
            return
        end
        local whose = BT:OwnSettings() and L["this character's own settings"] or L["the settings every character shares"]
        local positions = f.positions:IsOn()
        BT:Confirm((L["Replace %s with these (%d settings)?%s"]):format(whose, count,
            positions and L[" Your text areas move to their places too."] or ""), L["Import"], function()
            BT:TakeSettings(t, positions)
            BT.Print(L["settings imported."])
            f:Hide()
        end)
    end)
end

---------------------------------------------------------------------------
-- /btf last: the last fight, spell by spell
---------------------------------------------------------------------------
local LAST_W, LAST_H, LAST_ROW = 620, 420, 20
-- The columns after the spell's name: heading, the row's field, where its right edge is
local LAST_COLUMNS = {
    { L["Hits"], "hits", 340 }, { L["Crits"], "crits", 395 }, { L["Total"], "total", 470 },
    { L["Share"], "share", 520 }, { L["Biggest"], "biggest", 578 },
}

function BT:OpenLastFight()
    local f = self.lastWindow
    if not f then
        f = Popup("BattleTextForeverLast", LAST_W, LAST_H)
        local box = CreateFrame("Frame", nil, f)
        box:SetPoint("TOPLEFT", 12, -(COPY_HEADER + 10))
        box:SetPoint("BOTTOMRIGHT", -12, 12)
        T.Fill(box, C.field)
        T.Border(box, C.fieldEdge)
        f.scroll = T.ScrollArea(box, LAST_H - COPY_HEADER - 22)
        f.rows = {}
        self.lastWindow = f
    end
    local child = f.scroll.child
    local function cell(row, i, justify)
        row.cells[i] = row.cells[i] or Text(child, "", "GameFontHighlightSmall")
        local fs = row.cells[i]
        fs:SetJustifyH(justify)
        return fs
    end
    local list = {}
    local rows, fight = self:FightBreakdown()
    if fight then
        f.title:SetText(L["Last fight: %s"]:format(self:FightLine(fight)))
        local kind
        for _, s in ipairs(rows) do
            if s.heal ~= kind then
                kind = s.heal
                list[#list + 1] = { heading = kind and L["Healing"] or L["Damage"] }
            end
            list[#list + 1] = s
        end
        if #rows == 0 then list[1] = { note = L["No numbers the game let BattleText read."] } end
    else
        f.title:SetText(L["Last fight"])
        list[1] = { note = L["No fight yet. Fight something, then type /btf last again."] }
    end
    for i, item in ipairs(list) do
        local row = f.rows[i] or { cells = {} }
        f.rows[i] = row
        local y = -6 - (i - 1) * LAST_ROW
        local first = cell(row, 1, "LEFT")
        first:ClearAllPoints()
        first:SetPoint("TOPLEFT", 6, y)
        first:SetWidth(260)
        first:Show()
        if item.heading then
            first:SetText(item.heading)
            first:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
        else
            first:SetText(item.note or (item.icon .. item.name))
            local c = item.note and C.muted or C.text
            first:SetTextColor(c[1], c[2], c[3])
        end
        for j, col in ipairs(LAST_COLUMNS) do
            local fs = cell(row, j + 1, "RIGHT")
            fs:ClearAllPoints()
            fs:SetPoint("TOPRIGHT", child, "TOPLEFT", col[3], y)
            if item.heading then
                fs:SetText(col[1])
                fs:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
            elseif item.note then
                fs:SetText("")
            else
                local v = item[col[2]]
                fs:SetText(col[2] == "share" and (v .. "%") or BT.Commas(v))
                fs:SetTextColor(C.text[1], C.text[2], C.text[3])
            end
            fs:Show()
        end
        row.item = item
    end
    for i = #list + 1, #f.rows do
        for _, fs in pairs(f.rows[i].cells) do fs:Hide() end
        f.rows[i].item = nil
    end
    f.scroll:SetContent(LAST_W - 48, #list * LAST_ROW + 12)
    f.shown = list
    f:Show()
    return f
end

---------------------------------------------------------------------------
-- /btf verify: each combat log line the game hides, drawn by the game itself (so it reads
-- with the real spell's name), with its number and how often that number came, next to
-- what BattleText named in the same moment. For checking BattleText's picks in game:
-- a screenshot of it says which hit was which. Debug is on while it is (the picks are
-- debug lines); turning it off puts debug back as it was.
---------------------------------------------------------------------------
local VERIFY_W, VERIFY_H, VERIFY_ROW, VERIFY_KEEP = 720, 420, 16, 150
local VERIFY_REDRAW = 0.25   -- seconds between redraws while lines come in

-- The number in a hidden line (|Ky2894|k -> 2894), nil when it can't be read
local function TokenOf(message)
    if BT.IsSecret(message) or type(message) ~= "string" then return nil end
    return message:match("|K%a?(%d+)|k")
end
BT.TokenOf = TokenOf

function BT:VerifyAdd(entry)
    local list = self.verifyList
    if not list then return end
    list[#list + 1] = entry
    if #list > VERIFY_KEEP + 50 then
        local kept = {}
        for i = #list - VERIFY_KEEP + 1, #list do kept[#kept + 1] = list[i] end
        self.verifyList = kept
    end
    local f = self.verifyWindow
    if f and f:IsShown() and not f.paused and not f.redrawSoon then
        f.redrawSoon = true
        local function redraw() f.redrawSoon = nil if f:IsShown() and not f.paused then BT:DrawVerify() end end
        if C_Timer and C_Timer.After then C_Timer.After(VERIFY_REDRAW, redraw) else redraw() end
    end
end

-- A hidden line, as it came (OnCombatLogMessage)
function BT:VerifyLine(message, now)
    local token = TokenOf(message)
    local seen
    if token then
        self.verifyTokens = self.verifyTokens or {}
        seen = self.verifyTokens[token] or { n = 0 }
        self.verifyTokens[token] = seen
        seen.n, seen.before, seen.last = seen.n + 1, seen.last, now
    end
    local meta = token and ("#" .. token) or "#?"
    if seen and seen.n > 1 then meta = meta .. (" x%d +%.2fs"):format(seen.n, now - seen.before) end
    self:VerifyAdd({ time = now, meta = meta, line = message })
end

-- A debug line (Record): your casts and what each hit was taken for
function BT:VerifyRecord(text, time)
    if type(text) ~= "string" then return end
    if text:find("^CAST ") then
        self:VerifyAdd({ time = time, meta = "", text = "|cffffd100" .. text .. "|r" })
    elseif text:find("^  %S") and not text:find("^  DEATH ") then
        self:VerifyAdd({ time = time, meta = "", text = "    " .. text:sub(3) })
    end
end

function BT:SetVerify(on)
    if on == (self.verifyOn == true) then return end
    self.verifyOn = on or nil
    if on then
        self.verifyDebugWas = self.db.debug
        if not self.db.debug then
            self.db.debug = true
            self.recorded = {}
        end
        self.verifyList, self.verifyTokens = {}, {}
        Print(L["verify on: the game's own lines beside what BattleText named. Type /btf verify again to stop."])
        self:OpenVerify()
    else
        if self.verifyDebugWas == false or self.verifyDebugWas == nil then self.db.debug = false end
        self.verifyDebugWas = nil
        self.verifyList, self.verifyTokens = nil, nil
        if self.verifyWindow and self.verifyWindow:IsShown() then self.verifyWindow:Hide() end
        Print(L["verify off."])
    end
end

function BT:OpenVerify()
    local f = self.verifyWindow
    if not f then
        f = Popup("BattleTextForeverVerify", VERIFY_W, VERIFY_H)
        f:SetFrameStrata("HIGH")
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f.header:EnableMouse(true)
        f.header:RegisterForDrag("LeftButton")
        f.header:SetScript("OnDragStart", function() f:StartMoving() end)
        f.header:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
        f.title:SetText(L["Verify: the game's lines and BattleText's picks"])
        local clear = FlatButton(f.header, L["Clear"], 70, 24)
        clear:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
        clear:SetScript("OnClick", function()
            BT.verifyList, BT.verifyTokens = {}, {}
            BT:DrawVerify()
        end)
        local pause = FlatButton(f.header, L["Pause"], 70, 24)
        pause:SetPoint("RIGHT", clear, "LEFT", -6, 0)
        pause:SetScript("OnClick", function()
            f.paused = not f.paused
            pause:SetText(f.paused and L["Go on"] or L["Pause"])
            FitButton(pause, 70)
            if not f.paused then BT:DrawVerify() end
        end)
        f.pause, f.clear = pause, clear
        local box = CreateFrame("Frame", nil, f)
        box:SetPoint("TOPLEFT", 12, -(COPY_HEADER + 10))
        box:SetPoint("BOTTOMRIGHT", -12, 12)
        T.Fill(box, C.field)
        T.Border(box, C.fieldEdge)
        f.viewH = VERIFY_H - COPY_HEADER - 22
        f.scroll = T.ScrollArea(box, f.viewH)
        f.rows = {}
        f:SetScript("OnHide", function() if BT.verifyOn then BT:SetVerify(false) end end)
        self.verifyWindow = f
    end
    f:Show()
    self:DrawVerify()
    return f
end

-- Newest at the bottom, scrolled to it
function BT:DrawVerify()
    local f = self.verifyWindow
    if not f then return end
    local child, list = f.scroll.child, self.verifyList or {}
    for i, e in ipairs(list) do
        local row = f.rows[i]
        if not row then
            row = { time = Text(child, "", "GameFontHighlightSmall", C.muted),
                meta = Text(child, "", "GameFontHighlightSmall", C.gold),
                text = Text(child, "", "GameFontHighlightSmall") }
            row.time:SetJustifyH("LEFT")
            row.meta:SetJustifyH("LEFT")
            row.text:SetJustifyH("LEFT")
            row.text:SetWidth(VERIFY_W - 48 - 190)
            row.text:SetWordWrap(false)
            f.rows[i] = row
        end
        local y = -4 - (i - 1) * VERIFY_ROW
        row.time:ClearAllPoints()
        row.time:SetPoint("TOPLEFT", 6, y)
        row.meta:ClearAllPoints()
        row.meta:SetPoint("TOPLEFT", 66, y)
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", 190, y)
        row.time:SetText(("%.3f"):format((self.Num(e.time) or 0) % 1000))
        row.meta:SetText(e.meta or "")
        -- (a hidden line goes to the font string just as it came: the game draws it)
        row.text:SetText(e.line or e.text or "")
        row.time:Show() row.meta:Show() row.text:Show()
        row.entry = e
    end
    for i = #list + 1, #f.rows do
        local row = f.rows[i]
        row.time:Hide() row.meta:Hide() row.text:Hide()
        row.entry = nil
    end
    local height = #list * VERIFY_ROW + 8
    f.scroll:SetContent(VERIFY_W - 48, height)
    local bottom = math.max(0, height - f.viewH)
    if bottom > 0 then f.scroll.bar:SetValue(bottom) end
end
