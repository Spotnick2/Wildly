------------------------------------------------------------
-- test_low_level.lua - Mark and Thorns on a low-level member, and the right
-- click on a member revived in combat (#118, LibGroupBuffs r54 and r55).
--
-- The rules are the library's and the rank lists the recipe's, tested there.
-- This checks Wildly's half: the lists reach Wildly's own rows, and its events
-- and window carry the rest.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_low_level.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()
local GIFT, MARK, THORNS = "Gift of the Wild", "Mark of the Wild", "Thorns"

local function def(id)
    for _, d in ipairs(T.DEFS) do if d.id == id then return d end end
end
local function row(id)
    for _, r in ipairs(T.rows()) do
        if r._active and r._def and r._def.id == id then return r end
    end
end
local function member(id, unit)
    local r = row(id)
    T.UpdatePopover(r, r._members, r._def)
    for _, pr in ipairs(T.popRows()) do
        if pr._active and pr._unit == unit then return pr end
    end
end
-- What a button would cast, and on whom.
local function aims(r, n, spell, unit, what)
    H.eq(r:GetAttribute("spell" .. n), spell, what .. ": the spell")
    H.eq(r:GetAttribute("unit" .. n), unit, what .. ": the target")
end

local function sten(level)
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR", level = level })
end
-- A druid of 60 with every rank (or only those `knows` accepts), a mage of 60,
-- and Sten at `level`. The other two have both buffs.
local function login(level, knows)
    WoW.reset()
    WildlyDB = nil
    for _, d in ipairs(T.DEFS) do
        for _, form in ipairs({ { d.snglRanks, d.sngl }, { d.grpRanks or {}, d.grp } }) do
            for i, rank in ipairs(form[1]) do
                if not knows or knows(d.id, i, #form[1]) then WoW.Know(rank[1], form[2], "Rank " .. i) end
            end
        end
    end
    WoW.itemCounts[17026] = 5
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "DRUID", level = 60 })
    WoW.SetUnit("party2", { name = "Mirel Dawnsong", guid = "P2", class = "MAGE", level = 60 })
    sten(level)
    WoW.groupMembers = 3
    for _, u in ipairs({ "player", "party1", "party2" }) do WoW.range[u] = true end
    for _, u in ipairs({ "player", "party2" }) do
        WoW.SetAura(u, MARK, 1800, 1500)
        WoW.SetAura(u, THORNS, 600, 500)
    end
    WoW.dispatch("PLAYER_LOGIN")
    WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
    Wildly_SetConfig("thornsMode", "everyone")
    WoW.flushTimers()
    T.UpdateUI()
end

------------------------------------------------------------
-- The lists: they start at the ranks Wildly's rows are made from
------------------------------------------------------------
H.eq(#def("mark").snglRanks, 7, "Mark of the Wild: seven ranks")
H.eq(#def("mark").grpRanks, 2, "Gift of the Wild: two")
H.eq(#def("thorns").snglRanks, 6, "Thorns: six")
H.eq(def("mark").snglRanks[1][1], H.SPELL.MARK_SINGLE, "Mark's first rank is the def's spell")
H.eq(def("mark").grpRanks[1][1], H.SPELL.MARK_GROUP, "and so is Gift's")
H.eq(def("thorns").snglRanks[1][1], H.SPELL.THORNS, "and Thorns'")

------------------------------------------------------------
-- A level 21 takes ranks up to level 31
------------------------------------------------------------
login(21)
aims(row("mark"), 2, 5234, "party1", "Mark row, right click: rank 4 (level 30)")
aims(row("mark"), 1, 5234, "party1", "only Sten misses it, too low for Gift: the left click is Mark too")
aims(row("thorns"), 1, 1075, "party1", "Thorns row, left click: rank 3 (level 24)")
aims(row("thorns"), 2, 1075, "party1", "Thorns row, right click")
H.eq(member("mark", "party1"):GetAttribute("spell2"), 5234, "the popover's right click: rank 4 too")
H.eq(member("mark", "party2"):GetAttribute("spell2"), MARK, "and the highest on the mage of 60")

-- Out of Mark's range, Sten doesn't hold Gift off: it spends a reagent, though
-- everybody else has it (Codex on #119: the texts say so).
WoW.range.party1 = false
T.UpdateUI()
H.eq(row("mark"):GetAttribute("spell1"), GIFT, "Sten out of range: Gift")
H.check(row("mark"):GetAttribute("unit1") ~= "party1", "on somebody else")
Wildly_SetConfig("buffDuration", true)
T.UpdateUI()
H.eq(row("mark"):GetAttribute("spell1"), nil, "with Skip on: nothing")
WoW.range.party1 = true
T.UpdateUI()
aims(row("mark"), 1, 5234, "party1", "back in range, Skip on: Mark")
Wildly_SetConfig("buffDuration", false)

-- Somebody Gift can reach misses it as well.
WoW.ClearAuras("party2")
T.UpdateUI()
H.eq(row("mark"):GetAttribute("spell1"), GIFT, "the mage misses it too: Gift")
H.check(row("mark"):GetAttribute("unit1") ~= "party1", "never aimed at Sten")

-- The same player at 60, on the next rebuild.
login(21)
sten(60)
T.UpdateUI()
aims(row("mark"), 2, MARK, "party1", "at 60: the highest rank, by name")
H.eq(row("mark"):GetAttribute("spell1"), GIFT, "and Gift again")
aims(row("thorns"), 2, THORNS, "party1", "at 60, Thorns")

------------------------------------------------------------
-- Too low for everything known: LOW, and nobody's target. Any rank 1 lands on
-- everybody (Thorns' is level 6), so it takes Gift known without Mark.
------------------------------------------------------------
login(21, function(_, _, n) return n == 2 end)
H.check(def("mark").hasGroup and not def("mark").hasSingle, "Gift known, Mark not")
H.eq(row("thorns"), nil, "nor Thorns")
for n = 1, 2 do
    H.check(row("mark"):GetAttribute("unit" .. n) ~= "party1", "click " .. n .. " passes Sten over")
end
H.eq(member("mark", "party1").timeTxt:GetText(), "LOW", "the popover says LOW")
H.eq(member("mark", "party1"):GetAttribute("spell1"), nil, "and a click there casts nothing")
H.eq(member("mark", "party1"):GetAttribute("spell2"), nil, "with either button")


------------------------------------------------------------
-- Dead and revived in combat, through Wildly's window
------------------------------------------------------------
login(21)
WoW.SetAura("party1", MARK, 1800, 1500)
T.UpdateUI()
local r = row("mark")
local before = r:GetAttribute("unit2")
H.check(before ~= nil and before ~= "party1", "before the pull, the right click is on somebody else")
WoW.secret, WoW.auraReadsThrow, WoW.inCombat = true, true, true
WoW.dispatch("PLAYER_REGEN_DISABLED")
-- One poll of the client's state drivers.
WoW.tick(0.25)
WoW.units.party1.dead = true
WoW.tick(0.25)
H.eq(member("mark", "party1").timeTxt:GetText(), "DEAD", "dead in the fight: the popover says DEAD")
WoW.units.party1.dead = false
WoW.tick(0.25)
local function rightClick()
    WoW.secureActions = {}
    WoW.click(r, "RightButton", true)
    WoW.click(r, "RightButton", false)
    local a = WoW.secureActions[1] or {}
    H.eq(#WoW.secureActions, 1, "one cast per click")
    return a.unit, a.spell
end
for i = 1, 2 do
    local unit, spell = rightClick()
    H.eq(unit, "party1", "revived: right click " .. i .. " is on them")
    H.eq(spell, 5234, "at the rank they can take")
end
H.eq((rightClick()), before, "the third goes back to the target from before the fight")
H.eq(#WoW.blocked, 0, "nothing blocked")
H.done("test_low_level")
