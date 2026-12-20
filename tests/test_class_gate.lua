------------------------------------------------------------
-- test_class_gate.lua - on another class, Wildly asks the client for no event
-- but the login (#108).
--
-- Every registered event is a call into Wildly, for each aura, cast and bag
-- change. So the files register PLAYER_LOGIN alone, and a druid's login asks
-- for the rest. One Lua state is one session here, as in the client: the Mage
-- first, then the druid, because a registration outlives WoW.reset.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_class_gate.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")

WildlyDB, WildlySVCheck = nil, nil
local T, TC = H.loadAddon()

-- The events registered on any frame, the refusal frame's included, sorted.
local function Registered()
    local names, list = {}, {}
    for _, set in pairs(WoW.events) do
        for name, on in pairs(set) do if on then names[name] = true end end
    end
    for name in pairs(names) do list[#list + 1] = name end
    table.sort(list)
    return table.concat(list, " ")
end

local function login(class)
    WoW.reset()
    H.TeachSpells({ "MARK_SINGLE", "MARK_GROUP", "THORNS" }, { MARK_GROUP = "Rank 1" })
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = class })
    WoW.dispatch("PLAYER_LOGIN")
    WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
    WoW.flushTimers()
end

H.eq(Registered(), "PLAYER_LOGIN", "loading the files registers the login and nothing else")

login("MAGE")
H.eq(Registered(), "PLAYER_LOGIN", "and a Mage's login registers nothing more")
H.eq(WildlyDB, nil, "with no saved table written")

login("DRUID")
-- Written out, so an event dropped from the list fails here.
local MAIN = {
    "PLAYER_LOGIN", "READY_CHECK", "UNIT_AURA", "UNIT_PET", "RAID_ROSTER_UPDATE", "GROUP_ROSTER_UPDATE",
    "GROUP_JOINED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_REGEN_ENABLED",
    "BAG_UPDATE", "SPELLS_CHANGED", "PLAYER_ROLES_ASSIGNED", "ROLE_CHANGED_INFORM", "MERCHANT_SHOW",
    "BAG_UPDATE_DELAYED",
}
for _, event in ipairs(MAIN) do
    H.check(T.eventFrame():IsEventRegistered(event), "a druid's window gets " .. event)
end
H.check(TC.eventFrame():IsEventRegistered("PLAYER_ENTERING_WORLD"), "its settings get PLAYER_ENTERING_WORLD")
H.check(type(WildlySVCheck) == "table", "which comes after the login, so this session's was handled")

local refusals = T.ui:RefusalEvents()
H.check(#refusals > 0, "the library names its refusal events")
for _, event in ipairs(refusals) do
    H.check(T.refusalFrame():IsEventRegistered(event), "the refusal frame gets " .. event)
end

-- And nothing is registered that this file doesn't name.
local expected = { PLAYER_ENTERING_WORLD = true }
for _, list in ipairs({ MAIN, refusals }) do
    for _, event in ipairs(list) do expected[event] = true end
end
local extra = {}
for event in Registered():gmatch("%S+") do
    if not expected[event] then extra[#extra + 1] = event end
end
H.eq(table.concat(extra, " "), "", "no event is registered beyond these")

H.done("test_class_gate")
