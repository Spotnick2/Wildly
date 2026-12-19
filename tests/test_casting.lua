------------------------------------------------------------
-- test_casting.lua - what the Mark row's left click may spend (#93): the
-- settings' defaults and repair, and the window following them.
--
-- The rules themselves are LibGroupBuffs' (r44's buffDuration, r45's
-- groupMin) and tested there. This checks Wildly's half: what it saves, what
-- it tells the window, and that a changed setting reaches a click.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_casting.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC = H.loadAddon()
local window = T.ui.host

------------------------------------------------------------
-- Defaults, repair, persistence
------------------------------------------------------------

local reported
local realHook = Wildly_OnConfigChanged
local function login(db)
    WoW.reset()
    WildlyDB, reported = db, {}
    Wildly_OnConfigChanged = function(key) reported[key] = true end
    Wildly_EnsureDefaults()
    Wildly_OnConfigChanged = realHook
    return WildlyDB
end

local db = login(nil)
H.eq(db.buffDuration, false, "first login: recast at will")
H.eq(db.groupMode, "always", "the group buff preferred")
H.eq(db.groupMinCount, 3, "and a minimum of 3 for who turns it on")
H.check(reported.buffDuration and reported.groupMode and reported.groupMinCount, "each reported")

db = login({ buffDuration = true, groupMode = "min", groupMinCount = 40 })
H.eq(db.buffDuration, true, "a saved choice is kept")
H.eq(db.groupMode, "min", "every one")
H.eq(db.groupMinCount, 40, "of them")
H.check(not (reported.buffDuration or reported.groupMode or reported.groupMinCount), "and not reported")
for _, count in ipairs({ 1, 40 }) do
    H.eq(login({ groupMinCount = count }).groupMinCount, count, "a count of " .. count .. " is kept")
end

db = login({ buffDuration = "yes", groupMode = "sometimes", groupMinCount = "5" })
H.eq(db.buffDuration, false, "a value that isn't true or false is repaired to off")
H.eq(db.groupMode, "always", "an unknown mode to the default")
H.eq(db.groupMinCount, 3, "a count that isn't a number to 3")
H.check(reported.buffDuration and reported.groupMode and reported.groupMinCount, "each repair reported")
for _, bad in ipairs({ 0, 41, 2.5, 0 / 0, math.huge, -1 }) do
    H.eq(login({ groupMinCount = bad }).groupMinCount, 3, "so is a count of " .. tostring(bad))
end

------------------------------------------------------------
-- What the window is told, read live
------------------------------------------------------------

WildlyDB = nil
H.eq(window.buffDuration(), false, "no WildlyDB: recast at will")
H.eq(window.groupMin(), nil, "and no minimum")
login(nil)
H.eq(window.groupMin(), nil, "Prefer the group buff: no minimum")
Wildly_SetConfig("groupMode", "min")
H.eq(window.groupMin(), 3, "At a set minimum: the saved count")
Wildly_SetConfig("groupMinCount", 8)
H.eq(window.groupMin(), 8, "as it changes")
Wildly_SetConfig("groupMode", "never")
H.eq(window.groupMin(), 0, "Single buffs only: never")
Wildly_SetConfig("buffDuration", true)
H.eq(window.buffDuration(), true, "and the recast option")
for _, name in ipairs({ "Wildly_BuffDuration", "Wildly_GroupMin" }) do
    local real = rawget(_G, name)
    _G[name] = nil
    H.check(pcall(window.buffDuration) and pcall(window.groupMin), "without " .. name .. ", no error")
    H.eq(window[name == "Wildly_GroupMin" and "groupMin" or "buffDuration"]() or nil, nil,
        "and the library's default")
    _G[name] = real
end

------------------------------------------------------------
-- A change on the options page reaches the click
--
-- A party where everyone has Mark: the group buff is recast at will by
-- default, and each option changes what the Mark row's left click is.
------------------------------------------------------------

WoW.reset()
WildlyDB = nil
H.TeachSpells({ "MARK_SINGLE", "MARK_GROUP", "THORNS" })
WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "DRUID" })
WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR" })
WoW.SetUnit("party2", { name = "Mirel Dawnsong", guid = "P2", class = "MAGE" })
WoW.groupMembers = 3
for _, unit in ipairs({ "player", "party1", "party2" }) do
    WoW.SetAura(unit, "Gift of the Wild", 3600, 3000)
    -- As the client answers: a group spell covers the area around the caster,
    -- so asking its range to a member gives nil (measured on Prayer of
    -- Fortitude, 71542, LibGroupBuffs#138). The single form answers.
    WoW.range[unit] = { ["Mark of the Wild"] = true }
end
WoW.dispatch("PLAYER_LOGIN")
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
WoW.flushTimers()
T.UpdateUI()
TC.page():Show()
WoW.flushTimers()

-- The spell the Mark row's left click casts now, and at whom.
local function leftClick()
    for _, row in ipairs(T.rows()) do
        if row._active and row._def and row._def.id == "mark" then
            return T.ui:LeftChoice(row, true)
        end
    end
end
-- The spell wired to the row, which a click in combat casts.
local function wired()
    WoW.flushTimers()
    for _, row in ipairs(T.rows()) do
        if row._active and row._def and row._def.id == "mark" then
            return row:GetAttribute("spell1"), row:GetAttribute("unit1") or row:GetAttribute("unit")
        end
    end
end
local c = TC.options.controls

local spell, unit = leftClick()
H.eq(spell, "Gift of the Wild", "by default, Gift in a group")
H.check(unit ~= nil, "even when everyone has it")

c.buffDuration:SetChecked(true)
c.buffDuration:GetScript("OnClick")(c.buffDuration)
spell, unit = leftClick()
H.eq(spell, "Gift of the Wild", "Skip unnecessary recasts: still Gift")
H.eq(unit, nil, "with nothing to cast while everyone has it")
-- The row only: a click on a member in the popover still casts, and Gift
-- spends a reagent (Codex on #96). The page and the help say so.
for _, row in ipairs(T.rows()) do
    if row._active and row._def and row._def.id == "mark" then row._scripts.OnEnter(row) break end
end
local member = T.popRows()[1]
member._scripts.PreClick(member, "LeftButton")
H.eq(member:GetAttribute("spell1"), "Gift of the Wild", "in the popover, a left click is still Gift")
H.check(member:GetAttribute("unit1") ~= nil, "at that member, though everyone has it")
-- Not a promise to cast, though: nothing is cast at somebody offline.
WoW.units[member._unit].connected = false
member._scripts.PreClick(member, "LeftButton")
H.eq(member:GetAttribute("spell1"), nil, "unless they are offline")
WoW.units[member._unit].connected = true
c.buffDuration:GetScript("OnEnter")(c.buffDuration)
H.check(WoW.tooltipText():find("covers only the row's own left click", 1, true) ~= nil, "which the option's tooltip says")
c.buffDuration:GetScript("OnLeave")(c.buffDuration)
WoW.ClearAuras("party1")
T.UpdateUI()
spell, unit = leftClick()
H.check(spell == "Gift of the Wild" and unit ~= nil, "and Gift again once someone is missing it")

H.check(WoW.pick(c.groupMode, "Single buffs only"), "Single buffs only")
H.eq((leftClick()), "Mark of the Wild", "the left click casts Mark")
H.eq((wired()), "Mark of the Wild", "and the refresh wired it for combat")
H.check(WoW.pick(c.groupMode, "Prefer the group buff"), "back to the group buff")
H.eq((wired()), "Gift of the Wild", "wired again")

H.check(WoW.pick(c.groupMode, "Group buff at a set minimum"), "a set minimum")
c.groupMinCount.Slider:SetValue(2)
H.eq((leftClick()), "Mark of the Wild", "one member needs it, below a minimum of 2: Mark")
c.groupMinCount.Slider:SetValue(1)
-- LibGroupBuffs r47 counted nobody here: it asked for the range to Gift. r48
-- goes by the single form's (LibGroupBuffs#138).
H.eq((leftClick()), "Gift of the Wild", "at a minimum of 1: Gift")

------------------------------------------------------------
-- /wildly help describes the click that is live
------------------------------------------------------------

local function help()
    local from = #WoW.messages
    SlashCmdList["WILDLY"]("help")
    return table.concat(WoW.messages, "\n", from + 1)
end
Wildly_SetConfig("groupMinCount", 4)
H.check(help():find("when 4 or more need it", 1, true) ~= nil, "help names the minimum")
Wildly_SetConfig("groupMode", "always")
local text = help()
H.check(text:find("Gift of the Wild in a group,", 1, true) ~= nil, "and the plain group click")
local ROW_ONLY = "Skip unnecessary group recasts covers only the row"
H.eq(WildlyDB.buffDuration, true, "with the recast option on")
H.check(text:find(ROW_ONLY, 1, true) ~= nil, "help says it leaves the popover's clicks alone")
Wildly_SetConfig("buffDuration", false)
H.eq(help():find(ROW_ONLY, 1, true), nil, "and nothing about it while it's off")
Wildly_SetConfig("buffDuration", true)
Wildly_SetConfig("groupMode", "never")
text = help()
H.check(text:find("Single buffs only is on", 1, true) ~= nil
    and not text:find("Gift of the Wild in a group", 1, true), "and single buffs only")
H.eq(text:find(ROW_ONLY, 1, true), nil, "where no group buff is cast, nor anything to skip")
H.check(text:find("the single buff on that person", 1, true) ~= nil, "and a right click in the popover is the single buff")

------------------------------------------------------------
-- Gift learned without Mark (#99): there is no single form to swap in, so
-- both clicks cast Gift under every choice, and the texts say so.
------------------------------------------------------------

local mark
for _, row in ipairs(T.rows()) do
    if row._active and row._def and row._def.id == "mark" then mark = row._def end
end
-- The text above the choices, as the page shows it when opened.
local function summary()
    TC.page():Hide()
    TC.page():Show()
    WoW.flushTimers()
    local found
    for _, w in pairs(WoW.widgets) do
        local ok, s = pcall(function() return w:GetText() end)
        if ok and type(s) == "string" and s:find("For the Mark of the Wild row.", 1, true) == 1 then
            H.eq(found, nil, "one summary on the page")
            found = s
        end
    end
    return found or ""
end
local function skipShown() return c.buffDuration:GetParent():IsShown() end
H.check(summary():find("The right click is for Mark of the Wild too.", 1, true) ~= nil, "with Mark learned, the summary names it")
H.eq(skipShown(), false, "and single buffs only has no recast box")

WoW.knownSpells[mark.snglID] = nil
WoW.dispatch("SPELLS_CHANGED")
WoW.flushTimers()
T.UpdateUI()
H.check(mark.hasGroup and not mark.hasSingle, "Gift is learned, Mark is not")
local ANY_CLICK = "any click that casts uses Gift of the Wild, for a reagent"
text = summary()
H.check(text:find(ANY_CLICK .. ": left or right, and solo too.", 1, true) ~= nil, "the summary says what casts: " .. text)
H.eq(text:find("casts Mark of the Wild", 1, true), nil, "and promises no Mark")
Wildly_SetConfig("groupMinCount", 40)
for _, mode in ipairs({ "never", "min", "always" }) do
    Wildly_SetConfig("groupMode", mode)
    H.eq((leftClick()), "Gift of the Wild", mode .. ": the left click is Gift without Mark")
    H.eq((wired()), "Gift of the Wild", mode .. ": and so is the wired one")
    for _, row in ipairs(T.rows()) do
        if row._active and row._def == mark then
            H.eq(row:GetAttribute("spell2"), "Gift of the Wild", mode .. ": and the right click")
        end
    end
    text = help()
    H.check(text:find("Gift of the Wild, for a reagent (Mark of the Wild isn't learned)", 1, true) ~= nil,
        mode .. ": help says so")
    H.eq(text:find("Single buffs only is on", 1, true) or text:find("otherwise the single buff", 1, true)
        or text:find("the single buff on that person", 1, true), nil, mode .. ": and promises no single buff")
    H.check(text:find(ROW_ONLY, 1, true) ~= nil, mode .. ": the recast option still applies to Gift")
    -- So its box must be there to turn it off (Codex on #100).
    summary()
    H.eq(skipShown(), true, mode .. ": and its box is on the page")
    for _, unit in ipairs({ "player", "party1", "party2" }) do WoW.SetAura(unit, "Gift of the Wild", 3600, 3000) end
    T.UpdateUI()
    H.eq(select(2, leftClick()), nil, mode .. ": on, nothing to cast while everyone has it")
    c.buffDuration:SetChecked(false)
    c.buffDuration:GetScript("OnClick")(c.buffDuration)
    H.check(select(2, leftClick()) ~= nil, mode .. ": off, it casts at will")
    Wildly_SetConfig("buffDuration", true)
    WoW.ClearAuras("party1") -- somebody to cast on, for the next choice
    T.UpdateUI()
end
c.groupMode:GetScript("OnEnter")(c.groupMode)
H.check(WoW.tooltipText():find("If you haven't learned Mark of the Wild, " .. ANY_CLICK .. ", whatever you choose here.", 1, true) ~= nil,
    "and the options page's tooltip")
c.groupMode:GetScript("OnLeave")(c.groupMode)

H.done("test_casting")
