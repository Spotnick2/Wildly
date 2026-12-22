------------------------------------------------------------
-- test_reagent_count.lua - with none of the Gift reagent left, the Mark row's
-- left click casts Mark (#116, LibGroupBuffs r52).
--
-- The rules are the library's and the recipe's, tested there. This checks
-- Wildly's half: the count reaches the window, and BAG_UPDATE moves the click
-- in the same event.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_reagent_count.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()
local GIFT, MARK = "Gift of the Wild", "Mark of the Wild"
local BERRIES, THORNROOT = 17021, 17026

local function row()
    for _, r in ipairs(T.rows()) do
        if r._active and r._def and r._def.id == "mark" then return r end
    end
end
local function wired() return row():GetAttribute("spell1") end
-- What a click out of combat casts: PreClick decides again.
local function click()
    local r = row()
    r._scripts.PreClick(r, "LeftButton")
    return r:GetAttribute("spell1")
end
local item
-- No timer is flushed: a pull right after the last one must inherit Mark.
local function bags(n)
    WoW.itemCounts[item] = n
    WoW.dispatch("BAG_UPDATE", 0)
end
local function login(known, rankText, reagent)
    WoW.reset()
    WildlyDB = nil
    item = reagent
    H.TeachSpells(known, { MARK_GROUP = rankText })
    if reagent == THORNROOT then WoW.Know(21850, GIFT, "Rank 2") end
    WoW.itemCounts[item] = 1
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "DRUID" })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR" })
    WoW.groupMembers = 2
    WoW.dispatch("PLAYER_LOGIN")
    WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
    WoW.flushTimers()
    T.UpdateUI()
end

for _, reagent in ipairs({ BERRIES, THORNROOT }) do
    login({ "MARK_SINGLE", "MARK_GROUP" }, "Rank 1", reagent)
    local label = (reagent == BERRIES and "Berries" or "Thornroot") .. ": "
    H.eq(wired(), GIFT, label .. "one left: Gift")
    bags(0)
    H.eq(wired(), MARK, label .. "none left: Mark, in the same event")
    local r = row()
    r._scripts.OnEnter(r)
    H.check(WoW.tooltipText():find("No reagent for " .. GIFT .. " in your bags.", 1, true) ~= nil,
        label .. "and the tooltip says why")
    local member = T.popRows()[1]
    member._scripts.PreClick(member, "LeftButton")
    H.eq(member:GetAttribute("spell1"), MARK, label .. "and the popover's left click is Mark too")
    bags(5)
    H.eq(wired(), GIFT, label .. "bought again: Gift")

    WoW.inCombat = true
    bags(0)
    H.eq(wired(), GIFT, label .. "spent in combat: the button keeps its spell")
    WoW.inCombat = false
    WoW.dispatch("PLAYER_REGEN_ENABLED")
    -- No timer is flushed: a second pull at once keeps what the button holds now.
    H.eq(wired(), MARK, label .. "the fight ends: Mark, in the same event")
    WoW.inCombat = true
    WoW.dispatch("PLAYER_REGEN_DISABLED")
    WoW.flushTimers()
    H.eq(wired(), MARK, label .. "and a pull right after keeps Mark")
    bags(5)
    H.eq(wired(), MARK, label .. "looted in combat: the button keeps its spell")
    WoW.inCombat = false
    WoW.dispatch("PLAYER_REGEN_ENABLED")
    H.eq(wired(), GIFT, label .. "that fight ends: Gift, in the same event")
    bags(0)
    WoW.flushTimers()
    H.eq(wired(), MARK, label .. "after the fight: Mark")

    SlashCmdList.WILDLY("hide")
    bags(5)
    SlashCmdList.WILDLY("show")
    WoW.flushTimers()
    H.eq(wired(), GIFT, label .. "bought while the window is closed: Gift")

    -- Skip on and nobody needing it.
    Wildly_SetConfig("buffDuration", true)
    for _, unit in ipairs({ "player", "party1" }) do WoW.SetAura(unit, GIFT, 3600, 3600) end
    H.eq(click(), nil, label .. "Skip, nobody needs it: nothing to cast")
    bags(0)
    H.eq(click(), MARK, label .. "Skip, nobody needs it, none left: Mark, as the texts say")
    bags(5)
    Wildly_SetConfig("groupMode", "never")
    T.UpdateUI()
    H.eq(wired(), MARK, label .. "single buffs only still wins")
end

-- Unknown changes nothing: Gift stays.
login({ "MARK_SINGLE", "MARK_GROUP" }, "", BERRIES)
bags(0)
H.eq(wired(), GIFT, "a Gift with no rank text: Gift stays")
login({ "MARK_GROUP" }, "Rank 1", BERRIES)
bags(0)
H.eq(wired(), GIFT, "Mark not learned: Gift stays")
login({ "MARK_SINGLE", "MARK_GROUP" }, "Rank 1", BERRIES)
WoW.Know(1225503, "Reagent Economy")
WoW.dispatch("SPELLS_CHANGED")
WoW.flushTimers()
bags(0)
H.eq(wired(), GIFT, "Reagent Economy: Gift stays")

-- The texts.
login({ "MARK_SINGLE", "MARK_GROUP" }, "Rank 1", BERRIES)
local OUT = "Out of its reagent: the single buff"
local function help()
    local from = #WoW.messages
    SlashCmdList.WILDLY("help")
    return table.concat(WoW.messages, "\n", from + 1)
end
H.check(help():find(OUT, 1, true) ~= nil, "help says what the left click does without the reagent")
Wildly_SetConfig("groupMode", "never")
H.eq(help():find(OUT, 1, true), nil, "but not when no left click casts Gift")
H.done("test_reagent_count")
