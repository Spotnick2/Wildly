------------------------------------------------------------
-- test_family.lua - Buffy's Druid recipe in Wildly (#75, Buffy docs/FAMILY.md):
-- how it is wired, what stays Wildly's, and parity with the code before it.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_family.lua
--
-- That Family/ is exactly Buffy's at family.pin is tests/verify_family.sh's
-- job (CI runs it; it fetches Buffy). This file checks the adapter.
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC = H.loadAddon()

local DRUID = T.druid

------------------------------------------------------------
-- The recipe is built once, for Wildly, from its private table
------------------------------------------------------------

H.check(type(DRUID) == "table", "WildlyFamily.lua built the Druid recipe")
H.check(T.DEFS == DRUID.defs, "Wildly's engine runs the recipe's definitions, not a copy")
H.eq(T.DEFS[1].id, "mark", "Mark of the Wild first")
H.eq(T.DEFS[2].id, "thorns", "then Thorns")
H.eq(#T.DEFS, 2, "and nothing else")
-- The recipe registers in the private table the client hands Wildly's files,
-- never in a global: Buffy's copy and this one must not meet.
for _, name in ipairs({ "family", "recipes", "DRUID", "F" }) do
    H.eq(rawget(_G, name), nil, "no global '" .. name .. "' from Family/")
end

-- The recipe reads WildlyDB through the host, live: a setting changed through
-- Wildly's one write path is what the recipe sees next.
WoW.reset()
WildlyDB = nil
Wildly_EnsureDefaults()
H.TeachSpells({ "MARK_SINGLE", "THORNS" })
T.RefreshSpellData()
Wildly_SetConfig("thornsMode", "disabled")
H.eq(Wildly_IsBuffEnabled("thorns"), false, "Thorns off through Wildly's write path: the recipe sees it")
Wildly_SetConfig("thornsMode", "self")
H.eq(Wildly_IsBuffEnabled("thorns"), true, "and back on")
H.eq(T.EffectiveMode(), "self", "the recipe's mode is the saved one")

-- Before WildlyDB exists (another class, or before PLAYER_LOGIN), the host
-- answers nil and the recipe its own fallbacks; nothing errors.
WildlyDB = nil
H.eq(Wildly_GetThornsMode(), "default", "no WildlyDB: the default Thorns mode")
H.eq(Wildly_IsBuffEnabled("mark"), true, "and every buff on")
H.eq(Wildly_IsBuffEnabled("thorns"), true, "Thorns included")
WildlyDB = "corrupt"
local ok, err = pcall(T.EffectiveMode)
H.check(ok, "a WildlyDB that isn't a table reads as nothing, not an error: " .. tostring(err))

------------------------------------------------------------
-- What stays Wildly's: its defaults, and only the keys it stores
--
-- The recipe carries Buffy's Druid defaults, some for features Wildly
-- doesn't have. WildlyDB gets none of those, and the values the two share
-- are equal: a re-export that changes one fails here, so changing a Wildly
-- default is a decision, not a side effect.
------------------------------------------------------------

local shared = 0
for key, value in pairs(TC.DEFAULTS) do
    H.check(DRUID.defaults[key] ~= nil, "the recipe has Wildly's default " .. key)
    H.eq(value, DRUID.defaults[key], "and the same value for " .. key)
    shared = shared + 1
end
H.eq(shared, 8, "Wildly's eight settings")
WoW.reset()
WildlyDB = nil
Wildly_EnsureDefaults()
for _, key in ipairs({ "growDirection", "showReagents", "frameScale" }) do
    H.check(DRUID.defaults[key] ~= nil, "the recipe has Buffy's " .. key)
    H.eq(WildlyDB[key], nil, "which Wildly does not seed: " .. key)
end
-- The modes the options panel offers are the recipe's.
local modes = {}
for _, mode in ipairs(DRUID.thornsModes) do modes[#modes + 1] = mode end
H.eq(table.concat(modes, ","), "default,tanks,self,everyone,disabled", "the recipe's five Thorns modes")
for mode in pairs(TC.THORNS_MODES) do
    H.check(DRUID.normalize.thornsMode(mode) == mode, "Wildly's mode " .. mode .. " is one the recipe keeps")
end

------------------------------------------------------------
-- Parity with the code before #75, from existing WildlyDB fixtures
--
-- tests/family_parity.lua runs one session over five saved files (a v1.1.2
-- character, every setting changed, an unknown Thorns mode, Thorns off, a
-- first login): the login repair and what it reports, every read the window
-- makes, a few writes, a duration learned, and the WildlyDB left behind.
-- tests/family_parity_5ab01d3.txt is what that session gave on 5ab01d3,
-- Wildly before #75. The same text now means:
--   * an existing WildlyDB reads exactly as it did, and
--   * the code writes back exactly what the old code wrote, so reverting #75
--     (the rollback) reads the same data it would have written itself.
-- The settings #93 and #50 added are left out of the text (family_parity.lua,
-- ADDED): 5ab01d3 had none of them, and test_casting.lua and test_restock.lua
-- check them.
-- A re-export that changes what a Wildly player sees fails here. Check the
-- difference, and only then record the new text, saying why in the PR.
------------------------------------------------------------

local function lines(text) return ((text or ""):gsub("\r", "")) end
local expected = lines(H.readFile("tests/family_parity_5ab01d3.txt"))
H.check(#expected > 0, "the record from 5ab01d3 is there")
local actual = dofile("tests/family_parity.lua")(T, H)
if actual == expected then
    H.check(true, "the session gives exactly what it gave before #75")
else
    -- Name the first line that differs, so a failure says where.
    local a, e, n = {}, {}, 0
    for l in actual:gmatch("([^\n]*)\n") do a[#a + 1] = l end
    for l in expected:gmatch("([^\n]*)\n") do e[#e + 1] = l end
    for i = 1, math.max(#a, #e) do
        if a[i] ~= e[i] then n = i break end
    end
    H.check(false, "the session differs from 5ab01d3's at line " .. n .. ": got "
        .. tostring(a[n]) .. ", expected " .. tostring(e[n]))
end
for _, name in ipairs({ "v1.1.2 character", "changed settings", "unknown Thorns mode",
    "Thorns disabled", "first login" })
do
    H.check(expected:find("== " .. name .. "\n", 1, true) ~= nil, "the record covers: " .. name)
end
-- What a v1.1.2 player keeps: their settings untouched, nothing reported at
-- login, and the build-stamped durations relearned once (#68, before this).
H.check(expected:find('== v1.1.2 character\n{', 1, true) ~= nil
    and expected:match("== v1%.1%.2 character.-reported = \"\"") ~= nil,
    "a v1.1.2 character's login writes nothing")

------------------------------------------------------------
-- Without its recipe Wildly does not start, and says so once
--
-- Only a broken package gets here (a Family/ file missing, or from another
-- revision). One line in chat, then the config and the addon stop at their
-- first line, as they do for a missing library: no frames, no half an addon.
------------------------------------------------------------

local function loadWith(ns, file) return pcall(function() assert(loadfile(file))("Wildly", ns) end) end
local cases = {
    { name = "no Family/ files", ns = {} },
    { name = "another recipe interface", ns = { family = { API = 2, recipes = { DRUID = function() return {} end } } } },
    { name = "Family.lua without Druid.lua", ns = { family = { API = 1, recipes = {} } } },
    { name = "no Settings.lua", ns = { family = { API = 1, recipes = { DRUID = function() return {} end },
        ClassSheet = function() end, PlanRestock = function() end, AuraAction = function() end, ReagentFree = function() end } } },
    { name = "no ClassSheet.lua", ns = { family = { API = 1, recipes = { DRUID = function() return {} end },
        Settings = function() return {} end, PlanRestock = function() end, AuraAction = function() end, ReagentFree = function() end } } },
    { name = "Family.lua without the restock planner", ns = { family = { API = 1,
        recipes = { DRUID = function() return {} end }, Settings = function() return {} end,
        ClassSheet = function() end, AuraAction = function() end, ReagentFree = function() end } } },
    { name = "Family.lua without the aura rule", ns = { family = { API = 1,
        recipes = { DRUID = function() return {} end }, Settings = function() return {} end,
        ClassSheet = function() end, PlanRestock = function() end, ReagentFree = function() end } } },
    { name = "Family.lua without the reagent perk's check", ns = { family = { API = 1,
        recipes = { DRUID = function() return {} end }, Settings = function() return {} end,
        ClassSheet = function() end, PlanRestock = function() end, AuraAction = function() end } } },
}
local realCreateFrame = CreateFrame
for _, case in ipairs(cases) do
    local before = #WoW.messages
    local frames = 0
    CreateFrame = function(...) frames = frames + 1 return realCreateFrame(...) end
    local ok1, why1 = loadWith(case.ns, "WildlyFamily.lua")
    local ok2, why2 = loadWith(case.ns, "WildlyConfig.lua")
    local ok3, why3 = loadWith(case.ns, "Wildly.lua")
    CreateFrame = realCreateFrame
    H.check(ok1 and ok2 and ok3, case.name .. ": every file returns quietly: "
        .. tostring(why1 or why2 or why3))
    H.eq(case.ns.druid, nil, case.name .. ": no recipe built")
    H.eq(frames, 0, case.name .. ": no frames")
    H.eq(#WoW.messages, before + 1, case.name .. ": one line in chat")
    local said = WoW.messages[#WoW.messages] or ""
    H.check(tostring(said):find("cannot start", 1, true) ~= nil, case.name .. ": saying Wildly cannot start")
end

-- The same partial install as the client loads it: every file the TOC lists
-- after the bridge, in its order, but Family/Family.lua missing. Buffy's
-- Druid.lua then finds no registry and registers nothing, without a Lua error
-- of its own (Buffy#101, Codex on #81), and the adapter says it once.
do
    local ns, before, frames, errors = {}, #WoW.messages, 0, {}
    CreateFrame = function(...) frames = frames + 1 return realCreateFrame(...) end
    local loaded = 0
    for _, file in ipairs(H.tocFiles()) do
        if file ~= "WildlyCompat.lua" and file ~= "Family/Family.lua" then
            local ok, why = loadWith(ns, file)
            if not ok then errors[#errors + 1] = file .. ": " .. tostring(why) end
            loaded = loaded + 1
        end
    end
    CreateFrame = realCreateFrame
    H.eq(loaded, 6, "Druid.lua, the two settings files, the adapter, the config and the addon load, "
        .. "in the TOC's order")
    H.eq(#errors, 0, "Family.lua missing: no Lua error from any file: " .. table.concat(errors, "; "))
    H.eq(ns.family, nil, "Druid.lua registered nothing")
    H.eq(ns.druid, nil, "and no recipe was built")
    H.eq(frames, 0, "no frames")
    H.eq(#WoW.messages, before + 1, "one line in chat")
    H.check(tostring(WoW.messages[#WoW.messages]):find("cannot start", 1, true) ~= nil,
        "saying Wildly cannot start")
end

H.done("test_family")
