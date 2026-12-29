------------------------------------------------------------
-- wow_stubs.lua - Wildly's layer over the SHARED stub.
--
-- The client surface itself lives in LibGroupBuffs (tests/wow_stubs.lua), the
-- same way tests/config_scan.lua does: every absence and refusal measured on
-- this client is measured once, for three addons. Wildly kept its own copy,
-- marking each change "Wildly:" so a library fix could be carried over by
-- hand - until the glass material arrived needing mask, slice and status-bar
-- methods in all three at once, which is the drift that copy was always going
-- to cause (LibGroupBuffs#21).
--
-- What stays here is Wildly's alone: a druid rather than a priest, and the
-- globals this addon owns.
--
-- Since LibGroupBuffs r35 the shared stub runs on WowTestKit: it loads
-- tests/kit.lua relative to the run's folder, so it is THIS repository's
-- tests/kit.pin that picks the kit commit and build. This layer builds no
-- widgets, so it needs no WoW.strictGlobals() of its own at the end.
--
--     dofile("tests/wow_stubs.lua")     -- FIRST, in every test file
--     WoW.reset()
------------------------------------------------------------

-- Same rule as tests/harness.lua, which is not loaded yet when this runs.
local LIBRARY = os.getenv("LIBGROUPBUFFS") or "../LibGroupBuffs"
local shared = LIBRARY .. "/tests/wow_stubs.lua"
local chunk = loadfile(shared)
if not chunk then
    error("Wildly's tests need LibGroupBuffs checked out next to this repository "
        .. "(../LibGroupBuffs) or LIBGROUPBUFFS set to its path: " .. shared .. " not found", 0)
end
chunk()

-- A druid of 60, the level cap. The shared stub defaults to the priest its
-- first consumer needed; a unit no test describes takes this class and level
-- rather than that one's. The level counts since LibGroupBuffs r54: Gift of the
-- Wild doesn't land on a level 20 (#118).
WoW.SetPlayerDefaults({ name = "Wildly Testcase", class = "DRUID", level = 60 })

------------------------------------------------------------
-- Globals that legitimately start out nil
--
-- Reading one is an error unless it is named here: the stub is the list of
-- APIs confirmed to exist on this client, and an unstubbed read is either a
-- typo or an API that quietly went away. These are Wildly's own.
------------------------------------------------------------

-- Recorded as well as allowed, so tests/test_bridge.lua can check this list
-- against the guards in the source. Every `if Wildly_X then` in the addon is
-- there because the config file can fail to load; a name missing from here
-- turns that guard into a stub error, and the branch it guards can never be
-- tested.
WoW.hostGlobals = {}
local sharedAllow = WoW.allowGlobal
function WoW.allowGlobal(...)
    for i = 1, select("#", ...) do WoW.hostGlobals[(select(i, ...))] = true end
    return sharedAllow(...)
end

WoW.allowGlobal(
    -- The addon and its saved tables.
    "Wildly", "WildlyDB", "WildlySVCheck",
    -- The hooks Wildly.lua defines for the config, which the config looks up
    -- guarded (`if Wildly_ForceRebuild then`), so a test that loads the config
    -- on its own must be able to read them as nil.
    "Wildly_ForceRebuild", "Wildly_ApplyAlpha", "Wildly_OnSoloToggle",
    "Wildly_OpenConfig", "Wildly_SetConfig", "Wildly_GetFrameAlpha",
    "Wildly_IsBuffEnabled", "Wildly_FrameLocked", "Wildly_PopoverSide",
    "Wildly_ShowClickHints", "Wildly_ShowSolo",
    "Wildly_ScheduleRefresh", "Wildly_BuffDuration", "Wildly_GroupMin"
)

-- Which other addons are loaded, as C_AddOns.IsAddOnLoaded answers it: loaded or
-- loading, then loaded (forever-api 71542). WoW.loadedAddons[name] = true.
WoW.loadedAddons = {}
table.insert(WoW.onReset, function() WoW.loadedAddons = {} end)
function C_AddOns.IsAddOnLoaded(name)
    local loaded = WoW.loadedAddons[name] == true
    return loaded, loaded
end
