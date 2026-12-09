-- Checks what BattleText took each hit for against the game's own combat log file.
--
-- The game writes every combat event to Logs/WoWCombatLog*.txt while /combatlog is on,
-- with the real source, spell, school and amount of each one. Addons can't read it,
-- but this tool can, after the fight. It lines the file up with a /btf debug
-- recording made at the same time and says, for each hit BattleText saw, whether it
-- named it right.
--
--   lua5.1 tests/tools/check_combatlog.lua <recording.txt> <WoWCombatLog.txt> [labels.txt]
--
-- recording.txt: a /btf copy of a /btf debug session (like tests/real_fight19.txt).
-- labels.txt:    optional; tests/labels/<name>.txt to check what the current code
--                says (the replay's verdicts) instead of what the game version said.
--
-- How it lines them up: each "CAST <id>" in the recording is one of your casts, and
-- the file has the same cast as SPELL_CAST_SUCCESS from you. The time between the two
-- clocks is the middle of those differences. Then each hit (UNIT_COMBAT) is matched to
-- the file's damage, heal or miss event of the same kind, school, crit and amount (when
-- the amount can be read) near its time: a spell's event comes with its hit, a swing's
-- up to 1.6s before it. Each file event is used once. A hit that more than one event
-- of a different source or spell fits is "unsure" and isn't counted either way.
--
-- What it reports, per hit:
--   right        yours, and BattleText showed it with the right name (or as a swing)
--   wrong name   yours, shown with another spell's name
--   no name      yours, a spell's, shown without its name
--   not yours    someone else's hit that BattleText showed as yours
--   missed       yours (or your pet's), but BattleText didn't show it
--   ok dropped   someone else's, and BattleText didn't show it
--   unsure / no event   the file can't tell, or has nothing for it

local USAGE = "usage: lua5.1 tests/tools/check_combatlog.lua <recording.txt> <WoWCombatLog.txt> [labels.txt]"

local M = {}

---------------------------------------------------------------------------
-- The combat log file
---------------------------------------------------------------------------

-- Splits one CSV line; quoted fields keep their commas.
local function splitCSV(s)
    local out, i, n = {}, 1, #s
    while i <= n + 1 do
        if s:sub(i, i) == '"' then
            local j = i + 1
            local buf = {}
            while j <= n do
                local c = s:sub(j, j)
                if c == '"' then
                    if s:sub(j + 1, j + 1) == '"' then buf[#buf + 1] = '"'; j = j + 2
                    else break end
                else buf[#buf + 1] = c; j = j + 1 end
            end
            out[#out + 1] = table.concat(buf)
            i = j + 2   -- past the quote and the comma
        else
            local j = s:find(",", i, true) or (n + 1)
            out[#out + 1] = s:sub(i, j - 1)
            i = j + 1
        end
    end
    return out
end
M.splitCSV = splitCSV

-- "10/20/2026 18:08:49.008-7" -> seconds (a day number * 86400 + time of day), so a
-- session past midnight still counts up. The "-7" (time zone) is ignored.
local function stampSeconds(stamp)
    local mo, d, y, h, mi, s = stamp:match("^(%d+)/(%d+)/(%d+) (%d+):(%d+):([%d%.]+)")
    if not mo then
        mo, d, h, mi, s = stamp:match("^(%d+)/(%d+) (%d+):(%d+):([%d%.]+)")   -- older files: no year
        y = 2000
    end
    if not mo then return nil end
    local day = os.time({ year = tonumber(y), month = tonumber(mo), day = tonumber(d), hour = 12 }) / 86400
    return math.floor(day + 0.5) * 86400 + tonumber(h) * 3600 + tonumber(mi) * 60 + tonumber(s)
end
M.stampSeconds = stampSeconds

local MINE, PLAYER_TYPE, PET_TYPE, GUARDIAN_TYPE = 0x1, 0x400, 0x1000, 0x2000
local function whoIs(flags)
    flags = tonumber(flags or "")
    if not flags then return "other" end
    local function has(bit) return flags % (bit * 2) >= bit end
    if not has(MINE) then return "other" end
    if has(PET_TYPE) then return "pet" end
    if has(GUARDIAN_TYPE) then return "guardian" end
    if has(PLAYER_TYPE) then return "you" end
    return "mine"
end

-- Fields before an event's own ones: the 8 unit fields after the event name. Spell
-- events add 3 (ID, name, school). Advanced logging adds 19 unit fields before an
-- amount (Forever 1.60.1 files; a file can write them while its header says off).
local PREFIXES = { SWING = 0, RANGE = 3, SPELL = 3, SPELL_PERIODIC = 3, SPELL_BUILDING = 3,
    DAMAGE_SHIELD = 3, DAMAGE_SPLIT = 3, ENVIRONMENTAL = 1 }
local ADVANCED_FIELDS = 19

local function splitEvent(name)
    if name == "DAMAGE_SHIELD" or name == "DAMAGE_SPLIT" then return name, "DAMAGE" end
    if name == "DAMAGE_SHIELD_MISSED" then return "DAMAGE_SHIELD", "MISSED" end
    for _, suffix in ipairs({ "DAMAGE", "HEAL", "MISSED" }) do
        local prefix = name:match("^(.-)_" .. suffix .. "$")
        if prefix and PREFIXES[prefix] then return prefix, suffix end
    end
end

local function isGUID(s) return type(s) == "string" and s:find("^%a+%-%d") ~= nil end

-- One event, or nil for a line that isn't a cast, damage, heal or miss.
function M.parseLine(line, advanced)
    local stamp, rest = line:match("^(%S+ %S+)%s%s(.*)$")
    if not stamp then return nil end
    local t = stampSeconds(stamp)
    if not t then return nil end
    local f = splitCSV(rest)
    local name = f[1]
    local ev = { t = t, name = name, src = f[2], srcName = f[3], srcWho = whoIs(f[4]), dst = f[6], dstName = f[7],
        dstWho = whoIs(f[8]) }
    if name == "SPELL_CAST_SUCCESS" then
        ev.kind, ev.spellID, ev.spell = "cast", tonumber(f[10]), f[11]
        return ev
    end
    local prefix, suffix = splitEvent(name)
    if not prefix then return nil end
    local base = 9 + PREFIXES[prefix]   -- the last field before the event's own
    if PREFIXES[prefix] == 3 then
        ev.spellID, ev.spell, ev.school = tonumber(f[10]), f[11], tonumber(f[12])
    elseif prefix == "SWING" then
        ev.spell, ev.school, ev.swing = "Auto Attack", 1, true
    end
    ev.periodic = prefix == "SPELL_PERIODIC"
    ev.shield = prefix == "DAMAGE_SHIELD"
    ev.ranged = prefix == "RANGE"
    if suffix == "MISSED" then
        ev.kind, ev.miss = "miss", f[base + 1]
        return ev
    end
    local at = base + 1
    if advanced or isGUID(f[at]) then at = at + ADVANCED_FIELDS end
    ev.amount = tonumber(f[at])
    if suffix == "DAMAGE" then
        ev.kind = "damage"
        ev.overkill = tonumber(f[at + 2]) or 0
        ev.school = tonumber(f[at + 3]) or ev.school
        ev.crit = f[at + 7] == "1"
        ev.glancing = f[at + 8] == "1"
    else
        ev.kind = "heal"
        ev.overheal = tonumber(f[at + 2]) or 0
        ev.crit = f[at + 4] == "1"
    end
    return ev
end

function M.readFile(path)
    local fh = assert(io.open(path, "rb"), "can't open " .. path)
    local events, advanced = {}, false
    for line in fh:lines() do
        line = line:gsub("\r$", "")
        if line:find("COMBAT_LOG_VERSION", 1, true) then
            advanced = line:find("ADVANCED_LOG_ENABLED,1", 1, true) ~= nil
        else
            local ev = M.parseLine(line, advanced)
            if ev then events[#events + 1] = ev end
        end
    end
    fh:close()
    return events
end

---------------------------------------------------------------------------
-- The /btf debug recording
---------------------------------------------------------------------------

local MISS_ACTIONS = { DODGE = true, PARRY = true, MISS = true, BLOCK = true, RESIST = true, IMMUNE = true,
    EVADE = true, ABSORB = true, DEFLECT = true, REFLECT = true }

-- Reads casts, hits and BattleText's verdict on each hit. labels (optional) replaces
-- the recording's verdicts with the replay's.
function M.readRecording(text, labelsText)
    local casts, hits, verdicts = {}, {}, {}
    local function addVerdict(t, unit, why)
        verdicts[#verdicts + 1] = { t = t, unit = unit, why = why }
    end
    for line in text:gmatch("[^\r\n]+") do
        local time, what = line:match("^%s*([%d%.]+)%s%s(.*)$")
        local t = tonumber(time)
        if t then
            local id, name = what:match("^CAST (%d+) (.*)$")
            if id then
                casts[#casts + 1] = { t = t, spellID = tonumber(id), spell = name }
            elseif what:find("^UNIT_COMBAT ") then
                local unit, action, flag, amount, school, why =
                    what:match("^UNIT_COMBAT (%S+) (%S+) (%S*) (.-) school (%(?%w+%)?)(.*)$")
                if unit then
                    local h = { t = t, unit = unit, action = action, flag = flag, school = tonumber(school),
                        amount = tonumber(amount), secret = amount == "(hidden amount)" }
                    hits[#hits + 1] = h
                    why = why and why:match("^: (.*)$")
                    if why and not labelsText then addVerdict(t, unit, why) end
                end
            elseif not labelsText and what:find("^%s") and not what:find("^%s+DEATH ") then
                local unit, why = what:match("^%s+(%S+) .-: (.*)$")
                if unit then addVerdict(t, unit, why) end
            end
        end
    end
    if labelsText then
        for line in labelsText:gmatch("[^\r\n]+") do
            line = line:gsub("^ok ", "")
            local time, unit, why = line:match("^([%d%.]+) (%S+) .-: (.*)$")
            if time then addVerdict(tonumber(time), unit, why) end
        end
    end
    return casts, hits, verdicts
end

-- Gives each hit its last verdict (a hit can wait, then be decided: the decision is
-- recorded at the hit's own time, under the same unit).
function M.attachVerdicts(hits, verdicts)
    local byKey = {}
    for _, h in ipairs(hits) do
        local key = ("%.3f %s"):format(h.t, h.unit)
        byKey[key] = byKey[key] or {}
        table.insert(byKey[key], h)
    end
    for _, v in ipairs(verdicts) do
        local list = byKey[("%.3f %s"):format(v.t, v.unit)]
        if list then
            -- the first hit of that time and unit with no final verdict yet; "waiting" ones are replaced
            local pick
            for _, h in ipairs(list) do
                if not h.why or h.why:find("^waiting") or h.why:find("unless a hit of yours lands") then pick = h; break end
            end
            pick = pick or list[#list]
            if not (v.why:find("^waiting") and pick.why and not pick.why:find("^waiting")
                and not pick.why:find("unless a hit of yours lands")) then
                pick.why = v.why
            end
        end
    end
end

---------------------------------------------------------------------------
-- Lining up and matching
---------------------------------------------------------------------------

local function median(list)
    if #list == 0 then return nil end
    table.sort(list)
    return list[math.floor((#list + 1) / 2)]
end

-- The file's time minus the recording's, from your casts. Nil if too few match.
function M.offset(casts, events)
    local mine = {}
    for _, e in ipairs(events) do
        if e.kind == "cast" and e.srcWho == "you" then
            mine[e.spellID] = mine[e.spellID] or {}
            table.insert(mine[e.spellID], e.t)
        end
    end
    -- First guess: every pairing of the same spell; the most common difference (to 0.1s) wins.
    local votes, best, bestN = {}, nil, 0
    for _, c in ipairs(casts) do
        for _, ft in ipairs(mine[c.spellID] or {}) do
            local k = math.floor((ft - c.t) * 10 + 0.5)
            votes[k] = (votes[k] or 0) + 1
            if votes[k] > bestN then best, bestN = k, votes[k] end
        end
    end
    if not best then return nil, 0 end
    local guess, diffs = best / 10, {}
    for _, c in ipairs(casts) do
        local near
        for _, ft in ipairs(mine[c.spellID] or {}) do
            local d = ft - c.t - guess
            if math.abs(d) < 0.25 and (not near or math.abs(d) < math.abs(near)) then near = d end
        end
        if near then diffs[#diffs + 1] = guess + near end
    end
    return median(diffs), #diffs
end

local function hitKind(h)
    if h.action == "WOUND" then return "damage" end
    if h.action == "HEAL" then return "heal" end
    if MISS_ACTIONS[h.action] then return "miss" end
end

-- BattleText's verdict, as: "yours" plus the name it gave (or "" for a plain hit), or "dropped".
function M.claim(why)
    if not why then return nil end
    local name = why:match("^cast of (.*)$") or why:match("^tick of (.*)$") or why:match("^shield of (.-)%s*%(with the others%)$")
        or why:match("^shield of (.*)$") or why:match("^proc of (.*)$") or why:match("^named (.*)$")
        or why:match("^seal of (.*)$")
    if name then return "yours", name end
    if why:find("shown$") then return "yours", "" end
    if why:find("^waiting") then return nil end
    return "dropped"
end

-- A spell's event comes with its hit (NameplateSCT Reforged's files: within 0.04s); this
-- leaves room for a frame. A swing's or shot's comes up to 1.6s before its hit (a weapon
-- proc's too, so any event may match late once the hits at their own time have theirs).
local SAME_TIME, LATE = 0.08, 1.6

-- Does file event e fit hit h (on the recording's clock, e.t already shifted)?
local function fits(h, e)
    local kind = hitKind(h)
    if e.kind ~= kind then return false end
    if kind == "miss" then
        if e.miss ~= h.action then return false end
    else
        if kind == "damage" and h.school and e.school and h.school ~= e.school then return false end
        if h.amount and e.amount and h.amount ~= e.amount
            and h.amount ~= e.amount - math.max(e.overkill or 0, 0)
            and h.amount ~= e.amount - math.max(e.overheal or 0, 0) then return false end
        local crit = h.flag == "CRITICAL"
        if kind == "damage" and crit ~= (e.crit and true or false) then return false end
    end
    if h.unit == "player" and e.dstWho ~= "you" then return false end
    if h.unit == "pet" and e.dstWho ~= "pet" then return false end
    if h.unit ~= "player" and e.dstWho == "you" then return false end
    return true
end

-- What a matched event is, for comparing: who did it.
local function sourceOf(e)
    if e.srcWho == "you" then return "you" end
    if e.srcWho == "pet" or e.srcWho == "guardian" then return "pet" end
    return "other"
end

local function judge(r)
    local who, name, e = r.claim, r.named, r.event
    local src = sourceOf(e)
    r.source = src
    if who == nil then return "undecided" end
    if who == "dropped" then return (src == "other") and "ok dropped" or "missed" end
    if src == "other" then return "not yours" end
    if name == "" then
        if e.swing or src == "pet" then return "right" end
        return "no name"
    end
    if name:lower() == (e.spell or ""):lower() or (e.swing and name:lower():find("attack")) then return "right" end
    return "wrong name"
end

function M.check(casts, hits, events)
    local offset, n = M.offset(casts, events)
    if not offset then return nil, "no cast of yours in the recording matches one in the file" end
    local shifted = {}
    for _, e in ipairs(events) do
        if e.kind ~= "cast" then
            local c = {}
            for k, v in pairs(e) do c[k] = v end
            c.t = e.t - offset
            shifted[#shifted + 1] = c
        end
    end
    -- A hit is recorded under each name its unit has (nameplate1 and target): one is enough.
    local seen, results = {}, {}
    for _, h in ipairs(hits) do
        local dupe = false
        if h.unit ~= "player" and h.unit ~= "pet" then
            local key = ("%.3f %s %s %s %s"):format(h.t, h.action, h.flag, tostring(h.amount), tostring(h.school))
            seen[key] = (seen[key] or 0) + 1
            -- (the same hit under target, nameplateN, softenemy...: the copies share the first's slot)
            if h.unit == "target" or h.unit:find("^soft") or h.unit:find("target$") then dupe = true end
        end
        -- (a friend's nameplate copy of a hit on party1: BattleText itself calls it the same hit)
        if h.why == "same hit, under another name" and h.unit:find("^nameplate") then dupe = true end
        if not dupe and hitKind(h) and h.why then
            local who, name = M.claim(h.why)
            results[#results + 1] = { hit = h, offset = offset, claim = who, named = name }
        end
    end
    -- (a hit only under "target" or a soft name, with no nameplate copy: keep it)
    for _, h in ipairs(hits) do
        if h.unit ~= "player" and h.unit ~= "pet" and (h.unit == "target" or h.unit:find("^soft") or h.unit:find("target$"))
            and hitKind(h) and h.why then
            local key = ("%.3f %s %s %s %s"):format(h.t, h.action, h.flag, tostring(h.amount), tostring(h.school))
            local plates = 0
            for _, o in ipairs(hits) do
                if o.unit:find("^nameplate") and ("%.3f %s %s %s %s"):format(o.t, o.action, o.flag, tostring(o.amount),
                    tostring(o.school)) == key then plates = plates + 1 end
            end
            if plates == 0 and h.unit == "target" then
                local who, name = M.claim(h.why)
                results[#results + 1] = { hit = h, offset = offset, claim = who, named = name }
            end
        end
    end
    table.sort(results, function(a, b) return a.hit.t < b.hit.t end)

    -- (events that could each be the hit's: unsure only if they'd give different verdicts)
    local function sameVerdict(r, list)
        local want
        for _, c in ipairs(list) do
            r.event = c
            local v = judge(r)
            if want and v ~= want then r.event = nil return false end
            want = v
        end
        r.event = nil
        return true
    end
    local function decide(r, cands)
        if #cands == 0 then return false end
        local first = cands[1]
        for i = 2, #cands do
            local c = cands[i]
            if (sourceOf(c) ~= sourceOf(first) or c.spell ~= first.spell) and not sameVerdict(r, cands) then
                r.result, r.event = "unsure", first
                return true
            end
        end
        first.used = true
        r.event = first
        r.result = judge(r)
        return true
    end
    -- 1. Hits with an event at their own time (spells, ticks, shields, heals, misses): the
    -- closest pairs first, over all hits, so a hit can't take its neighbour's event
    local pairs_ = {}
    for i, r in ipairs(results) do
        local h = r.hit
        for _, e in ipairs(shifted) do
            if math.abs(e.t - h.t) <= SAME_TIME and not e.swing and not e.ranged and fits(h, e) then
                pairs_[#pairs_ + 1] = { r = r, e = e, d = math.abs(e.t - h.t), i = i }
            end
        end
    end
    table.sort(pairs_, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.i < b.i end)
    for _, p in ipairs(pairs_) do
        local r, e = p.r, p.e
        if not r.result and not e.used then
            -- another unused event as close (within 5ms) of another source or spell: can't tell
            local rival, close = nil, { e }
            for _, q in ipairs(pairs_) do
                if q.r == r and q.e ~= e and not q.e.used and q.d - p.d <= 0.005 then
                    close[#close + 1] = q.e
                    if sourceOf(q.e) ~= sourceOf(e) or q.e.spell ~= e.spell then rival = q.e end
                end
            end
            if rival and sameVerdict(r, close) then rival = nil end
            -- (two of your heals or hits in one frame on one unit, each named: the one of the
            -- name BattleText gave goes to this hit, the other to its neighbour)
            if rival and r.named and r.named ~= "" then
                local named
                for _, c in ipairs(close) do
                    if sourceOf(c) ~= "other" and (c.spell or ""):lower() == r.named:lower() then named = c end
                end
                local mine = true
                for _, c in ipairs(close) do if sourceOf(c) == "other" then mine = false end end
                if named and mine then e, rival = named, nil end
            end
            if rival then
                r.result, r.event = "unsure", e
            else
                e.used, r.event = true, e
                r.result = judge(r)
            end
        end
    end
    -- 2. The rest, from events before them: swings and shots in their order (the oldest
    -- unused first), then anything else that came late
    for _, r in ipairs(results) do
        if not r.result then
            local h, cands = r.hit, {}
            for _, e in ipairs(shifted) do
                if not e.used and e.t <= h.t + SAME_TIME and h.t - e.t <= LATE and fits(h, e) then
                    cands[#cands + 1] = e
                end
            end
            table.sort(cands, function(a, b)
                local aw, bw = (a.swing or a.ranged) and 0 or 1, (b.swing or b.ranged) and 0 or 1
                if aw ~= bw then return aw < bw end
                return a.t < b.t
            end)
            -- swings: only the oldest of each source counts (they land in order)
            if cands[1] and (cands[1].swing or cands[1].ranged) then
                local keep, seenSrc = {}, {}
                for _, c in ipairs(cands) do
                    if (c.swing or c.ranged) and not seenSrc[c.src] then
                        seenSrc[c.src] = true
                        keep[#keep + 1] = c
                    end
                end
                cands = keep
            end
            if not decide(r, cands) then r.result = "no event" end
        end
    end
    return results, offset, n
end

---------------------------------------------------------------------------
-- Report
---------------------------------------------------------------------------

local ORDER = { "right", "wrong name", "no name", "not yours", "missed", "ok dropped", "unsure", "no event", "undecided" }

function M.report(results, offset, n)
    local out, count = {}, {}
    for _, r in ipairs(results) do count[r.result] = (count[r.result] or 0) + 1 end
    out[#out + 1] = ("Clocks lined up on %d casts (file = recording %+.3fs)."):format(n, offset)
    local decided = (count["right"] or 0) + (count["wrong name"] or 0) + (count["no name"] or 0)
        + (count["not yours"] or 0) + (count["missed"] or 0) + (count["ok dropped"] or 0)
    local good = (count["right"] or 0) + (count["ok dropped"] or 0)
    out[#out + 1] = ("%d hits checked, %d the file can tell: %d right (%.0f%%)."):format(#results, decided, good,
        decided > 0 and good * 100 / decided or 0)
    for _, k in ipairs(ORDER) do
        if count[k] then out[#out + 1] = ("  %-11s %d"):format(k, count[k]) end
    end
    out[#out + 1] = ""
    for _, r in ipairs(results) do
        if r.result ~= "right" and r.result ~= "ok dropped" then
            local h, e = r.hit, r.event
            out[#out + 1] = ("%-11s %.3f %s %s %s school %s: \"%s\"%s"):format(r.result, h.t, h.unit, h.action,
                h.secret and "(hidden)" or tostring(h.amount), tostring(h.school), tostring(h.why),
                e and (" | file: %s %s %s by %s (%s)"):format(e.name, tostring(e.spell), tostring(e.amount),
                    tostring(e.srcName), sourceOf(e)) or "")
        end
    end
    return table.concat(out, "\n")
end

local function readAll(path)
    local fh = assert(io.open(path, "rb"), "can't open " .. path)
    local s = fh:read("*a")
    fh:close()
    return s
end

-- Run as a script (not when the tests load it)
if arg and arg[0] and arg[0]:find("check_combatlog%.lua$") and not M.loaded then
    local rec, log, labels = arg[1], arg[2], arg[3]
    if not rec or not log then print(USAGE) os.exit(1) end
    local casts, hits, verdicts = M.readRecording(readAll(rec), labels and readAll(labels))
    M.attachVerdicts(hits, verdicts)
    local results, offset, n = M.check(casts, hits, M.readFile(log))
    if not results then print(offset) os.exit(1) end
    print(M.report(results, offset, n))
end

return M
