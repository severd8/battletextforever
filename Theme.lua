-- The shared look of severd8's WoW: Forever addons: flat dark panels, gold text,
-- red accents, the logo header bar, and the settings window with tabs down the
-- left. This same file ships in TauntMaster Forever, ToppedOff Forever,
-- Outfitter Forever and BattleText Forever. Change it in one, then copy it to
-- the others.

local ADDON, ns = ...
local T = {}
ns.Theme = T

-- What each addon calls itself and where its logo is (inside its own folder)
local BRANDS = {
    TauntMasterForever = { name = "TauntMaster Forever", short = "TauntMaster", logo = "Media\\logo" },
    ToppedOffForever   = { name = "ToppedOff Forever",   short = "ToppedOff",   logo = "Media\\Icon" },
    OutfitterForever   = { name = "Outfitter Forever",   short = "Outfitter",   logo = "Textures\\Logo" },
    BattleTextForever  = { name = "BattleText Forever",  short = "BattleText",  logo = "Media\\Icon", fonts = "Fonts\\" },
}
local brand = BRANDS[ADDON] or { name = tostring(ADDON), short = tostring(ADDON), logo = "" }
T.NAME = brand.name     -- window titles, chat, tooltips
T.SHORT = brand.short   -- the header bar, where room is tight
T.LOGO = "Interface\\AddOns\\" .. tostring(ADDON) .. "\\" .. brand.logo
-- Chat lines start with the logo and the addon's name in orange
T.CHAT_PREFIX = "|T" .. T.LOGO .. ":0|t |cffe8a040" .. T.NAME .. "|r"

local C = {
    win     = { 0.07, 0.063, 0.063, 0.98 },
    side    = { 0.047, 0.04, 0.04, 1 },
    card    = { 0.10, 0.086, 0.078, 1 },
    field   = { 0.055, 0.047, 0.043, 1 },
    line    = { 0.17, 0.14, 0.10, 1 },
    edge    = { 0.35, 0.29, 0.19, 1 },
    fieldEdge = { 0.29, 0.24, 0.16, 1 },
    red     = { 0.48, 0.11, 0.06, 1 },
    redHi   = { 0.62, 0.16, 0.08, 1 },
    btnEdge = { 0.72, 0.53, 0.23, 1 },
    offTrack = { 0.23, 0.20, 0.19, 1 },
    onTrack = { 0.55, 0.14, 0.08, 1 },
    gold    = { 1, 0.82, 0, 1 },
    grey    = { 0.54, 0.50, 0.47, 1 },
    orange  = { 0.91, 0.63, 0.25 },
    muted   = { 0.81, 0.77, 0.68 },
    title   = { 0.95, 0.9, 0.78 },     -- window titles
    version = { 0.85, 0.65, 0.35 },    -- the small version beside them
    tabOn   = { 0.23, 0.06, 0.04, 1 }, -- selected tab
    accent  = { 0.89, 0.23, 0.13, 1 }, -- the bar beside it
    fill    = { 0.72, 0.2, 0.11, 1 },  -- the filled part of a slider
    -- (these four are what the game's font templates and the header already paint, so the
    -- Current look stays as it always was)
    headA   = { 0.35, 0.075, 0.047, 1 }, headB = { 0.11, 0.03, 0.024, 1 },   -- header gradient
    hover   = { 1, 1, 1, 0.08 },       -- under the mouse in lists and tabs
    knobOn  = { 1, 0.82, 0, 1 },       -- a switch's knob when on
    btnText = { 1, 0.82, 0 },          -- text on flat buttons
    closeBg = { 0.16, 0.14, 0.13, 1 }, closeHi = { 0.25, 0.22, 0.20, 1 },   -- the plain Close button
    text    = { 1, 1, 1 },             -- white text (GameFontHighlight)
    normal  = { 1, 0.82, 0 },          -- gold text (GameFontNormal)
    dim     = { 0.5, 0.5, 0.5 },       -- grey text (GameFontDisable)
}

---------------------------------------------------------------------------
-- Window styles: the same window in other colours. A style only changes colours
-- (and, where the addon ships fonts, the titles' font), never sizes or the body
-- text's font, so every page lays out and wraps exactly as in the Current style.
-- T.ApplyStyle(key) must run before any themed frame is made (at ADDON_LOADED,
-- once the saved settings are in): frames take their colours when they're made,
-- so a new style shows after a /reload.
---------------------------------------------------------------------------
local function H(hex, a)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, a or 1 }
end
local DEFAULT = {}
for k, v in pairs(C) do DEFAULT[k] = { unpack(v) } end
T.STYLE_KEYS = { "current", "hairline", "slate", "ivory", "smoke", "pixel", "classic" }
T.STYLE_NAMES = { current = "Current", hairline = "Hairline gold", slate = "Slate", ivory = "Ivory page",
    smoke = "Smoke glass", pixel = "Pixel tight", classic = "Classic frame" }
local STYLES = {
    current = { c = {} },
    hairline = { titleFont = "CinzelDecorative-Bold.ttf", c = {
        win = H("0d0c0b", 0.98), side = H("0d0c0b"), card = H("0d0c0b"), field = H("151310"), line = H("2a241b"),
        edge = H("3a3226"), fieldEdge = H("3a3226"), red = H("1a1612"), redHi = H("2a241b"), btnEdge = H("7a6339"),
        offTrack = H("2e2a25"), onTrack = H("c9a35a"), gold = H("e2c27f"), knobOn = H("0d0c0b"), grey = H("6d665d"),
        orange = H("c9a35a"), muted = H("9d958a"), title = H("efe3c4"), version = H("8f7a52"), tabOn = H("17140f"),
        accent = H("c9a35a"), fill = H("c9a35a"), headA = H("0d0c0b"), headB = H("0d0c0b"), hover = { 1, 1, 1, 0.05 },
        btnText = H("e2c27f"), closeBg = H("0d0c0b"), closeHi = H("1a1612"), text = H("ece6da"), normal = H("e2c27f"),
        dim = H("6d665d") } },
    slate = { c = {
        win = H("17191d", 0.98), side = H("131519"), card = H("1d2025"), field = H("121418"), line = H("2a2e35"),
        edge = H("2b2f36"), fieldEdge = H("363b43"), red = H("c8402a"), redHi = H("e04a32"), btnEdge = H("e04a32"),
        offTrack = H("363b43"), onTrack = H("e04a32"), gold = H("ffffff"), knobOn = H("ffffff"), grey = H("8b929c"),
        orange = H("c4c9d1"), muted = H("9198a3"), title = H("f2f4f6"), version = H("7b828d"), tabOn = H("23272d"),
        accent = H("e04a32"), fill = H("e04a32"), headA = H("17191d"), headB = H("17191d"), hover = { 1, 1, 1, 0.06 },
        btnText = H("ffffff"), closeBg = H("22262c"), closeHi = H("2c3138"), text = H("e8eaed"), normal = H("f2f4f6"),
        dim = H("6b727c") } },
    ivory = { titleFont = "CinzelDecorative-Bold.ttf", c = {
        win = H("ece5d6", 0.99), side = H("e2d9c6"), card = H("f6f1e6"), field = H("fffaf0"), line = H("d3c7b0"),
        edge = H("5a4a32"), fieldEdge = H("b7a98f"), red = H("9e2d1a"), redHi = H("b8391f"), btnEdge = H("7a2416"),
        offTrack = H("cbbfa9"), onTrack = H("9e2d1a"), gold = H("7a2416"), knobOn = H("ffffff"), grey = H("8a7f6e"),
        orange = H("7a2416"), muted = H("5d5244"), title = H("2a231c"), version = H("8a6a3a"), tabOn = H("d6c9ae"),
        accent = H("b3341e"), fill = H("9e2d1a"), headA = H("d9ceb8"), headB = H("ece5d6"), hover = { 0, 0, 0, 0.06 },
        btnText = H("fff6e8"), closeBg = H("d6c9ae"), closeHi = H("cbbb9c"), text = H("2a231c"), normal = H("7a2416"),
        dim = H("6b5f50") } },
    smoke = { glow = true, c = {
        win = { 0.03, 0.027, 0.027, 0.82 }, side = { 0, 0, 0, 0.25 }, card = { 1, 1, 1, 0.035 }, field = { 0, 0, 0, 0.35 },
        line = { 1, 1, 1, 0.08 }, edge = { 1, 0.75, 0.47, 0.25 }, fieldEdge = { 1, 1, 1, 0.14 }, red = H("d9622d", 0.9),
        redHi = H("ff7a3d"), btnEdge = H("ffa06e"), offTrack = { 1, 1, 1, 0.14 }, onTrack = H("ff7a3d"), gold = H("ffb070"),
        knobOn = H("ffffff"), grey = H("cfc8c0"), orange = H("ffb070"), muted = H("b0a89f"), title = H("fbf6ef"),
        version = H("a08870"), tabOn = { 1, 0.54, 0.3, 0.12 }, accent = H("ff8a4c"), fill = H("ff7a3d"),
        headA = { 0, 0, 0, 0.2 }, headB = { 0, 0, 0, 0 }, hover = { 1, 1, 1, 0.06 }, btnText = H("ffffff"),
        closeBg = { 1, 1, 1, 0.05 }, closeHi = { 1, 1, 1, 0.1 }, text = H("f3eee8"), normal = H("ffb070"), dim = H("8a827a") } },
    pixel = { classAccent = true, c = {
        win = H("1a1a1a", 0.98), side = H("141414"), card = H("202020"), field = H("111111"), line = H("000000"),
        edge = H("000000"), fieldEdge = H("000000"), red = H("2a2a2a"), redHi = H("3a3a3a"), btnEdge = H("000000"),
        offTrack = H("3a3a3a"), knobOn = H("1a1a1a"), grey = H("7a7a7a"), muted = H("b0b0b0"), title = H("ffffff"),
        version = H("8a8a8a"), tabOn = H("2a2a2a"), headA = H("141414"), headB = H("141414"), hover = { 1, 1, 1, 0.05 },
        btnText = H("ffffff"), closeBg = H("2a2a2a"), closeHi = H("3a3a3a"), text = H("e6e6e6"), normal = H("ffffff"),
        dim = H("7a7a7a") } },
    classic = { titleFont = "CinzelDecorative-Bold.ttf", double = true, center = true, c = {
        win = H("110e0c", 0.98), side = H("0c0a09"), card = H("16120f"), field = H("0d0b0a"), line = H("2e2418"),
        edge = H("8a6a35"), fieldEdge = H("4a3b26"), red = H("2a1e12"), redHi = H("3a2a18"), btnEdge = H("a8843f"),
        offTrack = H("2f271d"), onTrack = H("e8c272"), gold = H("e8c272"), knobOn = H("110e0c"), grey = H("7d705e"),
        orange = H("e8c272"), muted = H("a89a82"), title = H("f5e7c4"), version = H("a88a56"), tabOn = H("221a10"),
        accent = H("e8c272"), fill = H("e8c272"), headA = H("1a140e"), headB = H("110e0c"), hover = { 1, 1, 1, 0.05 },
        btnText = H("f0d08a"), closeBg = H("16120f"), closeHi = H("221a10"), text = H("efe4cf"), normal = H("f0d08a"),
        dim = H("7d705e") } },
}
T.STYLES = STYLES
T.style = "current"
T.styleOpts = STYLES.current

-- The player's class colour (Pixel tight's accent), or orange
local function ClassColor()
    local _, class = UnitClass and UnitClass("player")
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if cc and cc.r then return { cc.r, cc.g, cc.b, 1 } end
    return H("ff7d0a")
end

-- Paints C in place (tables other code keeps hold of change too). Unknown keys: Current.
function T.ApplyStyle(key)
    local style = STYLES[key] or STYLES.current
    key = STYLES[key] and key or "current"
    for k, v in pairs(DEFAULT) do
        local t = C[k]
        for i = 1, 4 do t[i] = nil end
        for i, x in ipairs(style.c[k] or v) do t[i] = x end
    end
    if style.classAccent then
        local cc = ClassColor()
        for _, k in ipairs({ "onTrack", "gold", "orange", "accent", "fill" }) do
            local t = C[k]
            for i = 1, 4 do t[i] = cc[i] end
        end
    end
    T.style, T.styleOpts = key, style
    -- (the title fonts have Latin letters only: Russian, Korean and Chinese keep the game's font)
    local locale = GetLocale and GetLocale() or "enUS"
    local latin = not (locale == "ruRU" or locale == "koKR" or locale == "zhCN" or locale == "zhTW")
    T.titleFont = style.titleFont and brand.fonts and latin
        and ("Interface\\AddOns\\" .. tostring(ADDON) .. "\\" .. brand.fonts .. style.titleFont) or nil
    return key
end

-- A title in the style's title font (when it has one and the addon ships it)
function T.TitleFont(fs, size)
    if not (T.titleFont and fs and fs.GetFont) then return end
    local _, now = fs:GetFont()
    pcall(fs.SetFont, fs, T.titleFont, size or now or 12, "")
end

---------------------------------------------------------------------------
-- Basics
---------------------------------------------------------------------------
local function Fill(frame, color, layer, sub)
    local t = frame:CreateTexture(nil, layer or "BACKGROUND", nil, sub or -8)
    t:SetAllPoints()
    t:SetColorTexture(unpack(color))
    return t
end

local function Border(frame, color)
    local edges = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = frame:CreateTexture(nil, "BORDER")
        t:SetColorTexture(unpack(color))
        if side == "TOP" or side == "BOTTOM" then
            t:SetPoint(side .. "LEFT"); t:SetPoint(side .. "RIGHT"); t:SetHeight(1)
        else
            t:SetPoint("TOP" .. side); t:SetPoint("BOTTOM" .. side); t:SetWidth(1)
        end
        edges[#edges + 1] = t
    end
    return edges
end

local function Text(parent, text, template, color, size)
    local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    if size then
        local font, _, flags = fs:GetFont()
        if font then fs:SetFont(font, size, flags) end
    end
    if color then fs:SetTextColor(color[1], color[2], color[3])
    elseif T.style ~= "current" then
        -- (the game's templates bring their own gold/white/grey: follow the style instead)
        local tpl = template or "GameFontHighlight"
        local c = tpl:find("^GameFontNormal") and C.normal or tpl:find("Disable") and C.dim
            or tpl:find("^GameFontHighlight") and C.text
        if c then fs:SetTextColor(c[1], c[2], c[3]) end
    end
    fs:SetJustifyH("LEFT")
    fs:SetText(text or "")
    return fs
end

-- Flat red button with gold text
local function FlatButton(parent, text, width, height)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 100, height or 22)
    b.bg = Fill(b, C.red)
    Border(b, C.btnEdge)
    local fs = Text(b, "", "GameFontNormal", C.btnText)
    fs:SetPoint("CENTER")
    fs:SetJustifyH("CENTER")
    b:SetFontString(fs)
    b:SetText(text)
    function b:SetHover(on) self.bg:SetColorTexture(unpack(on and C.redHi or C.red)) end
    b:SetScript("OnEnter", function(self) self:SetHover(true) end)
    b:SetScript("OnLeave", function(self) self:SetHover(false) end)
    return b
end

-- Hover tooltip: a title line and/or a wrapped white one. Keeps a button's own
-- hover colour working.
function T.Tooltip(widget, title, body)
    widget:SetScript("OnEnter", function(self)
        if self.SetHover then self:SetHover(true) end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if title then GameTooltip:AddLine(title) end
        if body then GameTooltip:AddLine(body, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function(self)
        if self.SetHover then self:SetHover(false) end
        GameTooltip:Hide()
    end)
end

-- Red gradient used by window headers and banners
function T.HeaderGradient(tex)
    tex:SetColorTexture(1, 1, 1, 1)
    local a, b = C.headA, C.headB
    local ok = CreateColor and pcall(tex.SetGradient, tex, "HORIZONTAL",
        CreateColor(a[1], a[2], a[3], a[4] or 1), CreateColor(b[1], b[2], b[3], b[4] or 1))
    if not ok then tex:SetColorTexture(a[1], a[2], a[3], a[4] or 1) end
end

-- On/off switch widget. b:SetOn(bool) paints it; b:IsOn() reads it.
function T.SwitchWidget(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(30, 16)
    b.isSwitch = true
    local track = b:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    local knob = b:CreateTexture(nil, "ARTWORK")
    knob:SetSize(12, 12)
    function b:SetOn(on)
        self.on = on and true or false
        track:SetColorTexture(unpack(self.on and C.onTrack or C.offTrack))
        knob:SetColorTexture(unpack(self.on and C.knobOn or C.grey))
        knob:ClearAllPoints()
        knob:SetPoint("LEFT", self, "LEFT", self.on and 16 or 2, 0)
    end
    function b:IsOn() return self.on end
    b:SetOn(false)
    return b
end

T.C, T.Fill, T.Border, T.Text, T.FlatButton = C, Fill, Border, Text, FlatButton

---------------------------------------------------------------------------
-- An on-screen panel (behind icons, beside the vendor window): dark, see-through,
-- with the thin edge every window has.
---------------------------------------------------------------------------
function T.Panel(frame, alpha)
    frame.bg = Fill(frame, { C.win[1], C.win[2], C.win[3], alpha or 0.9 })
    Border(frame, C.edge)
    return frame
end

---------------------------------------------------------------------------
-- The header bar above an on-screen frame: logo, then the name in gold on red.
-- Adds .bg, .logo and .text to the frame it's given. The logo is a square as
-- tall as the bar allows, so set the frame's height before or after freely.
---------------------------------------------------------------------------
function T.HeaderStrip(frame, text)
    frame.bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.bg:SetAllPoints()
    frame.bg:SetColorTexture(unpack(C.red))
    Border(frame, C.edge)
    frame.logo = frame:CreateTexture(nil, "ARTWORK")
    frame.logo:SetPoint("TOPLEFT", 3, -2)
    frame.logo:SetPoint("BOTTOMLEFT", 3, 2)
    frame.logo:SetTexture(T.LOGO)
    frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    frame.text:SetPoint("LEFT", frame.logo, "RIGHT", 4, 0)
    frame.text:SetPoint("RIGHT", -4, 0)
    frame.text:SetJustifyH("LEFT")
    frame.text:SetWordWrap(false)
    frame.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
    frame.text:SetText(text or T.SHORT)
    function frame:FitLogo(height)   -- keep the logo square
        self.logo:SetWidth(math.max(1, height - 4))
    end
    frame:FitLogo(frame:GetHeight() or 16)
    return frame
end

---------------------------------------------------------------------------
-- Widgets for a settings page
---------------------------------------------------------------------------
-- The small gold arrow at the right of anything that opens a menu
function T.MenuArrow(button, inset)
    local arrow = button:CreateTexture(nil, "OVERLAY")
    arrow:SetSize(12, 12)
    arrow:SetPoint("RIGHT", -inset, 0)
    arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    arrow:SetVertexColor(C.orange[1], C.orange[2], C.orange[3])
    return arrow
end

-- Upper case for any language: string.upper only changes A-Z, so accented Latin letters
-- (á é ñ ö ...) and Cyrillic ones are changed here too ("Opciones básicas" -> "OPCIONES BÁSICAS").
function T.Upper(s)
    s = s:upper()
    s = s:gsub("\195([\160-\190])", function(c)
        if c ~= "\183" then return "\195" .. string.char(c:byte() - 32) end   -- not the division sign
    end)
    s = s:gsub("\208([\176-\191])", function(c) return "\208" .. string.char(c:byte() - 32) end)   -- а-п
    s = s:gsub("\209([\128-\143])", function(c) return "\208" .. string.char(c:byte() + 32) end)   -- р-я
    s = s:gsub("\209([\144-\159])", function(c) return "\208" .. string.char(c:byte() - 16) end)   -- ё ...
    return s
end

-- Card: a panel with a small orange uppercase title. Content starts at y = -28.
function T.Card(parent, title, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", x, y)
    f:SetSize(w, h)
    Fill(f, C.card)
    Border(f, C.line)
    f.title = Text(f, title and T.Upper(title) or "", "GameFontNormalSmall", C.orange)
    f.title:SetPoint("TOPLEFT", 12, -10)
    T.TitleFont(f.title)
    return f
end

function T.Note(parent, text, x, y, width)
    local n = Text(parent, text, "GameFontDisableSmall")
    n:SetPoint("TOPLEFT", x, y)
    if width then n:SetWidth(width); n:SetWordWrap(true) end
    return n
end

function T.RowLabel(parent, text, x, y)
    local fs = Text(parent, text, "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y - 4)
    return fs
end

-- Greys a control out (and back): b:SetDisabled(true). Widgets that take clicks
-- check b.disabled; the tooltip still shows, to say why.
local DISABLED_ALPHA = 0.4
local function Disabler(widget, parts)
    function widget:SetDisabled(off)
        self.disabled = off and true or false
        local a = self.disabled and DISABLED_ALPHA or 1
        for _, part in ipairs(parts) do part:SetAlpha(a) end
    end
end
T.Disabler = Disabler

-- Makes the text beside a control part of it: hovering or clicking the text
-- is the same as the control (its click area stretches over the text)
function T.ClickableLabel(widget, label, gap)
    local w = label.GetStringWidth and label:GetStringWidth()
    w = type(w) == "number" and w or 0
    widget:SetHitRectInsets(0, -((gap or 8) + math.ceil(w)), -4, -4)
end

-- A switch with its label to the right. Returns the switch and the label.
-- Clicking or hovering the label works like the switch.
function T.LabeledSwitch(parent, text, x, y, labelWidth)
    local b = T.SwitchWidget(parent)
    b:SetPoint("TOPLEFT", x, y)
    local label = Text(parent, text, "GameFontHighlight")
    label:SetPoint("TOPLEFT", b, "TOPRIGHT", 8, 1)
    if labelWidth then label:SetWidth(labelWidth); label:SetWordWrap(true) end
    b.label = label
    T.ClickableLabel(b, label)
    Disabler(b, { b, label })
    return b, label
end

-- The list a dropdown opens: a frame of our own, never the game's menus. The
-- game's menu system is shared with its own menus (the unit menus, where raid
-- markers are set), and a menu opened by an addon can leave it tainted, so the
-- game then blocks the marker picked from its own menu and blames the addon.
-- One list, made on first use. T.List() returns it: .items are the rows shown
-- ({ text, isSelected(), pick() }), .owner the dropdown that opened it.
local LIST_ROW = 20
local list
function T.List()
    if list then return list end
    -- A click anywhere else closes it
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:RegisterForClicks("AnyUp")
    catcher:Hide()

    local name = tostring(ADDON) .. "DropdownList"
    list = CreateFrame("Frame", name, UIParent)
    list:SetFrameStrata("FULLSCREEN_DIALOG")
    list:SetFrameLevel(catcher:GetFrameLevel() + 10)
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    list:Hide()
    table.insert(UISpecialFrames, name)   -- Escape closes it
    Fill(list, C.field)
    Border(list, C.fieldEdge)
    catcher:SetScript("OnClick", function() list:Hide() end)
    list.catcher, list.rows, list.items, list.offset = catcher, {}, {}, 0

    list.title = Text(list, "", "GameFontNormalSmall", C.gold)
    list.title:SetPoint("TOPLEFT", 8, -5)
    -- Where a long list is scrolled to
    list.thumb = list:CreateTexture(nil, "ARTWORK")
    list.thumb:SetWidth(3)
    list.thumb:SetColorTexture(unpack(C.btnEdge))

    function list:Paint()
        local top = self.title:IsShown() and LIST_ROW or 0
        for i, row in ipairs(self.rows) do
            local item = self.items[i + self.offset]
            row.item = item
            row:SetShown(item ~= nil and i <= self.visible)
            if item then
                row.label:SetText(item.text)
                local on = item.isSelected()
                row.dot:SetShown(on)
                local c = on and C.gold or C.title
                row.label:SetTextColor(c[1], c[2], c[3])
            end
            row:SetPoint("TOPLEFT", 1, -(top + 4 + (i - 1) * LIST_ROW))
        end
        local n = #self.items
        self.thumb:SetShown(n > self.visible)
        if n > self.visible then
            local trackH = self.visible * LIST_ROW
            local h = math.max(12, trackH * self.visible / n)
            self.thumb:SetHeight(h)
            self.thumb:SetPoint("TOPRIGHT", -3, -(top + 4 + (trackH - h) * self.offset / (n - self.visible)))
        end
    end
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(self, delta)
        local most = math.max(0, #self.items - self.visible)
        self.offset = math.max(0, math.min(most, self.offset - delta * 3))
        self:Paint()
    end)
    -- Closes with the window the dropdown is in
    list:SetScript("OnUpdate", function(self)
        if not (self.owner and self.owner:IsVisible()) then self:Hide() end
    end)
    list:SetScript("OnShow", function(self) self.catcher:Show() end)
    list:SetScript("OnHide", function(self) self.catcher:Hide() end)
    return list
end

-- Opens the list under owner. items: { { text =, isSelected = fn, pick = fn }, ... }
-- scroll: the most height its rows take (a longer list scrolls); title: optional.
function T.OpenList(owner, items, scroll, title)
    local l = T.List()
    l.owner, l.items, l.offset = owner, items, 0
    l.visible = scroll and math.max(1, math.floor(scroll / LIST_ROW)) or #items
    local width = math.max(owner:GetWidth() or 0, 120)
    while #l.rows < math.min(#items, l.visible) do
        local row = CreateFrame("Button", nil, l)
        row:SetSize(width - 2, LIST_ROW)
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(unpack(C.hover))
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetSize(6, 6)
        row.dot:SetPoint("LEFT", 8, 0)
        row.dot:SetColorTexture(unpack(C.gold))
        row.label = Text(row, "", "GameFontHighlightSmall")
        row.label:SetPoint("LEFT", 20, 0)
        row.label:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnClick", function(self)
            local item = self.item
            l:Hide()
            if item then item.pick() end
        end)
        l.rows[#l.rows + 1] = row
    end
    for _, row in ipairs(l.rows) do row:SetWidth(width - 2) end
    l.title:SetText(title or "")
    l.title:SetShown(title ~= nil)
    local shown = math.min(#items, l.visible)
    l:SetSize(width, shown * LIST_ROW + 8 + (title and LIST_ROW or 0))
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    l:Paint()
    l:Show()
    return l
end

-- Dropdown: shows the current choice; click for a list of the choices.
-- labels[key] is the text shown. Set b.menuScroll to a height to make a long
-- list scroll, b.menuTitle for a title, b.menuLabels for other text in the list.
function T.Dropdown(parent, width, keys, labels, getter, setter)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 22)
    Fill(b, C.field)
    Border(b, C.fieldEdge)
    local fs = Text(b, "", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", 8, 0)
    fs:SetPoint("RIGHT", -20, 0)
    fs:SetWordWrap(false)   -- (a name too long for the box ends in "...", on one line)
    b:SetFontString(fs)
    T.MenuArrow(b, 6)
    b.keys, b.labels, b.getter, b.setter = keys, labels, getter, setter

    local function label(k)
        if type(b.labels) == "function" then return b.labels(k) end
        return b.labels[k] or tostring(k)
    end
    local function refresh() b:SetText(label(b.getter())) end
    local function choose(k) b.setter(k); refresh() end
    Disabler(b, { b })
    b:SetScript("OnClick", function(self)
        if self.disabled then return end
        local open = T.List()
        if open:IsShown() and open.owner == self then open:Hide() return end
        local items = {}
        for _, k in ipairs(self.keys) do
            items[#items + 1] = { text = self.menuLabels and self.menuLabels[k] or label(k),
                isSelected = function() return self.getter() == k end, pick = function() choose(k) end }
        end
        T.OpenList(self, items, self.menuScroll, self.menuTitle)
    end)
    b.Refresh = refresh
    b.Choose = choose
    return b
end

-- Flat slider: label on the left, value on the right, thin track with a gold
-- knob. get() reads the setting, set(v) saves it; s.Refresh() repaints it.
-- zeroText: what the value reads at 0 ("Off"), when 0 means the setting does nothing.
function T.Slider(parent, text, x, y, width, get, set, min, max, suffix, step, fmt, zeroText)
    suffix, step, fmt = suffix or "", step or 1, fmt or "%d"
    local function show(v)
        if zeroText and v == 0 then return zeroText end
        return fmt:format(v) .. suffix
    end
    local title = Text(parent, text, "GameFontHighlight")
    title:SetPoint("TOPLEFT", x, y)
    local value = Text(parent, "", "GameFontNormal")
    value:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + width, y)
    value:SetJustifyH("RIGHT")

    local s = CreateFrame("Slider", nil, parent)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(width, 14)
    s:SetPoint("TOPLEFT", x, y - 18)
    s:SetHitRectInsets(0, 0, -6, -6)
    local track = s:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(4)
    track:SetPoint("LEFT"); track:SetPoint("RIGHT")
    track:SetColorTexture(unpack(C.offTrack))
    local thumb = s:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(10, 14)
    thumb:SetColorTexture(unpack(C.gold))
    s:SetThumbTexture(thumb)
    local fill = s:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(4)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetPoint("RIGHT", thumb, "CENTER")
    fill:SetColorTexture(unpack(C.fill))
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step)
    if s.SetObeyStepsOnDrag then s:SetObeyStepsOnDrag(true) end   -- missing on Forever

    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        if step >= 1 then v = math.floor(v + 0.5) end
        value:SetText(show(v))
        if get() ~= v then set(v) end
    end)
    function s.Refresh()
        s:SetValue(get())
        value:SetText(show(get()))
    end
    s.title, s.valueText = title, value
    Disabler(s, { s, title, value })
    local setDisabled = s.SetDisabled
    function s:SetDisabled(off)
        setDisabled(self, off)
        self:EnableMouse(not off)
    end
    return s
end

-- Flat text box
function T.EditBox(parent, width)
    local eb = CreateFrame("EditBox", nil, parent)
    eb:SetSize(width, 22)
    eb:SetAutoFocus(false)
    eb:SetFontObject(GameFontHighlightSmall)
    eb:SetTextInsets(6, 6, 0, 0)
    if T.style ~= "current" then eb:SetTextColor(C.text[1], C.text[2], C.text[3]) end
    Fill(eb, C.field)
    Border(eb, C.fieldEdge)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return eb
end

-- A page that can outgrow the window: scrolls with the mouse wheel or the thin
-- bar at its right. Put the content in scroll.child, then call
-- scroll:SetContent(width, height) whenever it changes.
function T.ScrollArea(parent, viewHeight)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    scroll:SetPoint("TOPLEFT")
    scroll:SetPoint("BOTTOMRIGHT", -12, 0)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(10, 10)
    scroll:SetScrollChild(child)
    scroll.child = child

    local bar = CreateFrame("Slider", nil, parent)
    bar:SetOrientation("VERTICAL")
    bar:SetWidth(6)
    bar:SetPoint("TOPRIGHT")
    bar:SetPoint("BOTTOMRIGHT")
    Fill(bar, C.offTrack)
    local thumb = bar:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(6, 40)
    thumb:SetColorTexture(unpack(C.btnEdge))
    bar:SetThumbTexture(thumb)
    bar:SetMinMaxValues(0, 0)
    bar:SetValue(0)
    bar:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
    scroll.bar = bar

    local range = 0
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        bar:SetValue(math.max(0, math.min(range, (bar:GetValue() or 0) - delta * 40)))
    end)
    -- keepPlace: stay where the reader was (when the same content is drawn again)
    function scroll:SetContent(width, height, keepPlace)
        child:SetSize(width, height)
        range = math.max(0, height - viewHeight)
        local at = keepPlace and math.min(bar:GetValue() or 0, range) or 0
        bar:SetMinMaxValues(0, range)
        bar:SetShown(range > 0)
        bar:SetValue(at)
        self:SetVerticalScroll(at)
    end
    return scroll
end

---------------------------------------------------------------------------
-- The settings window: a red header (logo, name, version, X) you drag it by,
-- tabs down the left, one page per tab, and a footer with a hint and Close.
--   opts.name     global frame name (Escape closes it)
--   opts.tabs     { { key =, label =, icon =, build = function(body, page) }, ... }
--   opts.hint     footer text
--   opts.version  function returning the version shown beside the name
--   opts.onShow / onHide / onTab(key)   optional
-- Returns the window, with .pages[key], .tabButtons[key], :ShowTab(key) and .currentTab
---------------------------------------------------------------------------
T.WINDOW = { W = 740, H = 556, HEADER = 52, FOOTER = 40, SIDE = 170, PAGE_W = 540 }
T.WINDOW.BODY_H = T.WINDOW.H - T.WINDOW.HEADER - T.WINDOW.FOOTER - 54   -- what's left for a page's content

function T.Window(opts)
    local W, H, HEADER, FOOTER, SIDE = T.WINDOW.W, T.WINDOW.H, T.WINDOW.HEADER, T.WINDOW.FOOTER, T.WINDOW.SIDE
    local win = CreateFrame("Frame", opts.name, UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:Hide()
    table.insert(UISpecialFrames, opts.name)
    Fill(win, C.win)
    Border(win, C.edge)
    win.pages, win.tabButtons = {}, {}

    -- Header: drag to move
    local header = CreateFrame("Frame", nil, win)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() win:StartMoving() end)
    header:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    local hbg = header:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    T.HeaderGradient(hbg)
    local hline = header:CreateTexture(nil, "BORDER")
    hline:SetPoint("BOTTOMLEFT"); hline:SetPoint("BOTTOMRIGHT"); hline:SetHeight(1)
    hline:SetColorTexture(unpack(C.edge))
    local logo = header:CreateTexture(nil, "ARTWORK")
    logo:SetSize(36, 36)
    logo:SetPoint("LEFT", 14, 0)
    logo:SetTexture(T.LOGO)
    local title = Text(header, T.NAME, "GameFontNormalLarge", C.title, 18)
    title:SetPoint("LEFT", logo, "RIGHT", 10, 0)
    local ver = Text(header, "", "GameFontNormalSmall", C.version)
    ver:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    local x = FlatButton(header, "X", 24, 24)
    x:SetPoint("RIGHT", -12, 0)
    x:SetScript("OnClick", function() win:Hide() end)
    win.header, win.logo, win.title, win.version = header, logo, title, ver
    -- What the window style adds: title font, a centred title, a glow on top, a second gold border
    local so = T.styleOpts or {}
    T.TitleFont(title, 18)
    if so.center then
        title:ClearAllPoints()
        title:SetPoint("CENTER", header, "CENTER", 23, 0)
        logo:ClearAllPoints()
        logo:SetPoint("RIGHT", title, "LEFT", -10, 0)
    end
    if so.glow then
        local glow = header:CreateTexture(nil, "ARTWORK")
        glow:SetPoint("TOPLEFT"); glow:SetPoint("TOPRIGHT"); glow:SetHeight(2)
        glow:SetColorTexture(1, 1, 1, 1)
        local g = C.accent
        local ok = CreateColor and pcall(glow.SetGradient, glow, "HORIZONTAL",
            CreateColor(g[1], g[2], g[3], 0.15), CreateColor(g[1], g[2], g[3], 0.9))
        if not ok then glow:SetColorTexture(g[1], g[2], g[3], 0.6) end
        win.glow = glow
    end
    if so.double then
        local inner = CreateFrame("Frame", nil, win)
        inner:SetPoint("TOPLEFT", 3, -3)
        inner:SetPoint("BOTTOMRIGHT", -3, 3)
        inner:SetFrameLevel(win:GetFrameLevel() + 20)
        Border(inner, C.fieldEdge)
        win.innerBorder = inner
    end

    win:SetScript("OnShow", function()
        local v = opts.version and opts.version()
        ver:SetText(v and ("v" .. v) or "")
        if opts.onShow then opts.onShow() end
    end)
    win:SetScript("OnHide", function() if opts.onHide then opts.onHide() end end)

    function win:ShowTab(key)
        self.currentTab = key
        for k, page in pairs(self.pages) do page:SetShown(k == key) end
        for k, b in pairs(self.tabButtons) do
            local sel = (k == key)
            b.selBg:SetShown(sel)
            b.accent:SetShown(sel)
            b.icon:SetDesaturated(not sel)
            b.icon:SetAlpha(sel and 1 or 0.7)
            local c = sel and C.gold or C.muted
            b.label:SetTextColor(c[1], c[2], c[3])
        end
        if opts.onTab then opts.onTab(key) end
    end

    -- Sidebar tabs
    local side = CreateFrame("Frame", nil, win)
    side:SetPoint("TOPLEFT", 1, -(HEADER + 1))
    side:SetPoint("BOTTOMLEFT", 1, FOOTER + 1)
    side:SetWidth(SIDE)
    Fill(side, C.side)
    local sline = side:CreateTexture(nil, "BORDER")
    sline:SetPoint("TOPRIGHT"); sline:SetPoint("BOTTOMRIGHT"); sline:SetWidth(1)
    sline:SetColorTexture(unpack(C.line))
    for i, t in ipairs(opts.tabs) do
        local b = CreateFrame("Button", nil, side)
        b:SetSize(SIDE - 1, 36)
        b:SetPoint("TOPLEFT", 0, -8 - (i - 1) * 36)
        b.selBg = b:CreateTexture(nil, "BACKGROUND")
        b.selBg:SetAllPoints()
        b.selBg:SetColorTexture(unpack(C.tabOn))
        b.accent = b:CreateTexture(nil, "ARTWORK")
        b.accent:SetPoint("TOPLEFT"); b.accent:SetPoint("BOTTOMLEFT"); b.accent:SetWidth(3)
        b.accent:SetColorTexture(unpack(C.accent))
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(C.hover[1], C.hover[2], C.hover[3], C.hover[4] * 0.625)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(18, 18)
        b.icon:SetPoint("LEFT", 16, 0)
        b.icon:SetTexture(t.icon)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local fs = Text(b, "", "GameFontHighlight")
        fs:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
        b:SetFontString(fs)
        b.label = fs
        b:SetText(t.label)
        b:SetScript("OnClick", function() win:ShowTab(t.key) end)
        win.tabButtons[t.key] = b
    end

    -- Pages
    for _, t in ipairs(opts.tabs) do
        local page = CreateFrame("Frame", nil, win)
        page:SetPoint("TOPLEFT", SIDE + 16, -(HEADER + 14))
        page:SetPoint("BOTTOMRIGHT", -16, FOOTER + 10)
        page.title = Text(page, t.label, "GameFontNormalLarge", C.gold, 17)
        page.title:SetPoint("TOPLEFT", 0, 0)
        T.TitleFont(page.title, 17)
        local body = CreateFrame("Frame", nil, page)
        body:SetPoint("TOPLEFT", 0, -30)
        body:SetPoint("BOTTOMRIGHT")
        page.body = body
        win.pages[t.key] = page
        t.build(body, page)
    end

    -- Footer
    local foot = CreateFrame("Frame", nil, win)
    foot:SetPoint("BOTTOMLEFT", 1, 1)
    foot:SetPoint("BOTTOMRIGHT", -1, 1)
    foot:SetHeight(FOOTER)
    Fill(foot, C.side)
    local fline = foot:CreateTexture(nil, "BORDER")
    fline:SetPoint("TOPLEFT"); fline:SetPoint("TOPRIGHT"); fline:SetHeight(1)
    fline:SetColorTexture(unpack(C.line))
    local hint = Text(foot, opts.hint or "", "GameFontDisableSmall")
    hint:SetPoint("LEFT", 14, 0)
    local close = FlatButton(foot, type(CLOSE) == "string" and CLOSE or "Close", 90)   -- (the game's word, in its language)
    close:SetPoint("RIGHT", -14, 0)
    close:SetScript("OnClick", function() win:Hide() end)
    win.footer, win.footerHint, win.closeButton = foot, hint, close

    win:ShowTab(opts.tabs[1].key)
    return win
end
