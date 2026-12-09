------------------------------------------------------------
-- test_config_seam.lua - one write path for WildlyDB, the check that watches
-- for the client being fixed, and no notice about the client's build (#68).
--
-- Through build 69977 nothing an addon wrote survived a real restart; 70009
-- fixed it. Every settings change still goes through Wildly_SetConfig, so a
-- migration - or a regression's workaround - lands in one place.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_config_seam.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local _, TC = H.loadAddon()

-- Up to v1.1.2 a development copy announced every new client build. The
-- stub reports a release-shaped version, so the checks that there is no such
-- notice any more run as `dev` too, what Tools/deploy.ps1 writes: a dev copy
-- is where it used to speak.
local releaseMetadata = C_AddOns.GetAddOnMetadata
local function runAsVersion(version)
    C_AddOns.GetAddOnMetadata = function(_, key)
        if key == "Version" then return version end
        return nil
    end
end
runAsVersion("dev")

-- Since LibGroupBuffs r14 the settings check reads the marker's own recorded
-- build rather than a build the host names, so nothing below depends on WHICH
-- build BROKEN is.
local BROKEN = "69977"   -- a test fixture: "a build older than the one running"
local CLIENT = "70338"   -- the client modeled by the pinned r40 shared stub
local FIXED = "70123"    -- any build other than the two above

-- No build constant at all (#68): a new build with the same Interface is a
-- diff checked centrally, and no addon announces the build it was checked on.
H.eq(TC.MEASURED_ON_BUILD, nil, "Wildly names no build it was measured on")
H.eq(TC.SV_BROKEN_ON_BUILD, nil,
    "and carries no build constant for the settings check, which r14 decides itself")
-- The stub models the CLIENT, and is shared with the other hosts on the
-- library: CLIENT moves with the pin, never on its own.
WoW.reset()
H.eq(WoW.build, CLIENT, "the stub's default session runs on the CLIENT's build")

------------------------------------------------------------
-- The setters
------------------------------------------------------------

WoW.reset()
WildlyDB = nil
Wildly_EnsureDefaults()

local changed = {}
local realHook = Wildly_OnConfigChanged
Wildly_OnConfigChanged = function(key) changed[#changed + 1] = key end

Wildly_SetConfig("frameAlpha", 0.5)
H.eq(WildlyDB.frameAlpha, 0.5, "SetConfig assigns")
H.eq(changed[#changed], "frameAlpha", "and reports the key")

-- Set first, so clearing it is an actual change the test can see fail.
Wildly_SetConfig("pos", { point = "RIGHT", x = 1, y = 2 })
H.check(WildlyDB.pos ~= nil, "a position is stored")
Wildly_SetConfig("pos", nil)
H.eq(WildlyDB.pos, nil, "SetConfig can clear a key that was set")
H.eq(changed[#changed], "pos", "and reports the clear")

-- An unchanged value is not a change. The window sets `visible` on every
-- refresh; without this the hook runs on the aura hot path.
local count = #changed
Wildly_SetConfig("frameAlpha", 0.5)
H.eq(#changed, count, "setting the same value again does not report")

-- The learned-duration cache, keyed by the client's Interface (#68). Reading
-- never writes - the engine asks on the aura hot path - so a table that isn't
-- this Interface's answers nothing and stays as it is until something is
-- learned. Then it is replaced once, and that one write is reported once.
local INTERFACE = select(4, GetBuildInfo())
H.eq(TC.ClientInterface(), INTERFACE, "the cache is keyed by GetBuildInfo's 4th value, the Interface")

-- A table from v1.1.2 or earlier is keyed by build, with no Interface: it is
-- relearned once, whatever build it names.
local stale = { build = WoW.build, ["Mark of the Wild"] = 1800 }
WildlyDB.learnedDurations = stale
count = #changed
H.eq(Wildly_GetLearnedDuration("Mark of the Wild"), nil,
    "a build-keyed table from before #68 is not used, even for the running build")
H.eq(#changed, count, "and reading it reports nothing")
H.check(WildlyDB.learnedDurations == stale, "and writes nothing")
Wildly_LearnDuration("Mark of the Wild", 1200)
H.check(WildlyDB.learnedDurations ~= stale, "the first learn replaces the table")
H.eq(WildlyDB.learnedDurations.interface, INTERFACE, "with one keyed by the Interface")
H.eq(WildlyDB.learnedDurations.build, nil, "and no build in it")
H.eq(#changed, count + 1, "reported exactly once for the replacement and the value together")
H.eq(changed[#changed], "learnedDurations", "under the table's key")
count = #changed
Wildly_LearnDuration("Mark of the Wild", 1200)
H.eq(#changed, count, "re-learning the same value is not a change")
Wildly_LearnDuration("Mark of the Wild", 900)
H.eq(#changed, count + 1, "a new value is")

-- A new build on the same Interface keeps what was learned: that's the point
-- of #68 (a build ships twice a week). A new Interface discards it.
local learned = WildlyDB.learnedDurations
local realGetBuildInfo = GetBuildInfo
local function runOn(build, interface)
    GetBuildInfo = function() return "1.60.1", build, "Dec  1 2026", interface end
    Wildly_EnsureDefaults()   -- a new session: the Interface is read again
end
runOn("71309", INTERFACE)
H.eq(Wildly_GetLearnedDuration("Mark of the Wild"), 900, "a new build on the same Interface keeps it")
H.check(WildlyDB.learnedDurations == learned, "the same table, untouched")
runOn("71309", INTERFACE + 1)
H.eq(Wildly_GetLearnedDuration("Mark of the Wild"), nil, "a new Interface doesn't use it")
H.check(WildlyDB.learnedDurations == learned, "and reading it still writes nothing")
Wildly_LearnDuration("Thorns", 600)
H.eq(WildlyDB.learnedDurations.interface, INTERFACE + 1, "the first learn there starts the new Interface's table")
H.eq(WildlyDB.learnedDurations["Mark of the Wild"], nil, "without the old Interface's durations")
-- A client that won't say keeps a cache of its own rather than throwing.
GetBuildInfo = function() error("no build info") end
Wildly_EnsureDefaults()
H.eq(TC.ClientInterface(), "?", "an unreadable Interface reads as \"?\"")
H.eq(Wildly_GetLearnedDuration("Thorns"), nil, "and matches no Interface's table")
GetBuildInfo = realGetBuildInfo
Wildly_EnsureDefaults()

-- EnsureDefaults' own writes reach the hook too: it is where the SavedVariables
-- fix or a migration lands, and a value it never heard about would never reach
-- a new store.
WildlyDB = {}
count = #changed
Wildly_EnsureDefaults()
local seeded = {}
for i = count + 1, #changed do seeded[changed[i]] = true end
for key in pairs(TC.DEFAULTS) do
    H.check(seeded[key], "seeding " .. key .. " is reported")
end
count = #changed
Wildly_EnsureDefaults()
H.eq(#changed, count, "a second run seeds nothing and reports nothing")
WildlyDB.thornsMode = "raid leaders"
Wildly_EnsureDefaults()
H.eq(changed[#changed], "thornsMode", "repairing an unknown Thorns mode is reported")
H.eq(#changed, count + 1, "and only that")

WildlyDB = nil
Wildly_SetConfig("lockFrame", true)
H.eq(WildlyDB and WildlyDB.lockFrame, true, "SetConfig survives a missing table")

Wildly_OnConfigChanged = realHook

------------------------------------------------------------
-- The source scan
--
-- A behavioural test cannot catch a new direct write: it works perfectly well.
-- So every file the TOC loads is read, and any assignment into Wildly's
-- saved tables outside a `config-owner` region fails the run.
--
-- The scanner is LibGroupBuffs' tests/config_scan.lua, loaded from the same
-- library checkout the rest of the suite runs against (CI clones the pinned
-- tag). Its own tests cover the shapes it must catch; the cases here only
-- prove it is wired to Wildly's names.
--
-- Files the port has not reached (H.NOT_YET_PORTED) are skipped: the TBC
-- Wildly.lua writes WildlyDB directly throughout, and slice 3 replaces it.
------------------------------------------------------------

local SAVED = { "WildlyDB", "WildlySVCheck" }
local CS = dofile(H.libraryRoot() .. "/tests/config_scan.lua")

H.eq(#CS.Scan("synthetic", "WildlyDB.lockFrame = true", SAVED), 1,
    "the scanner catches a direct WildlyDB write")
H.eq(#CS.Scan("synthetic", "WildlySVCheck.svLoadCheck = {}", SAVED), 1,
    "and a direct WildlySVCheck write")
H.eq(#CS.Scan("synthetic", "local p = WildlyDB.pos", SAVED), 0, "but not a read")

-- Every file the TOC loads, read from the TOC so a new one cannot be missed.
local files = {}
for _, path in ipairs(H.tocFiles()) do
    if not H.NOT_YET_PORTED[path] then files[#files + 1] = path end
end
H.check(#files >= 2, "the ported files are scanned: " .. table.concat(files, ", "))

-- Owner regions must stay few, or the scan stops meaning anything. Each file's
-- count is pinned, so adding one has to be done here on purpose.
local expectedRegions = { ["WildlyConfig.lua"] = 3 }
for _, path in ipairs(files) do
    local src = H.readFile(path)
    H.check(src ~= nil, path .. " is readable")
    local bad, regions = CS.Scan(path, src or "", SAVED)
    H.check(#bad == 0, path .. " writes its saved tables only through the setters: " ..
        table.concat(bad, " | "))
    H.eq(regions, expectedRegions[path] or 0, path .. " has the expected owner regions "
        .. "(WildlyConfig: the saved-table accessors, EnsureDefaults, the duration cache)")
end

------------------------------------------------------------
-- Wildly is class-specific
--
-- On any other class it registers no options page, creates no saved table and
-- says nothing in chat: a settings notice from an addon that does nothing on
-- this character is noise.
------------------------------------------------------------

WoW.reset()
WoW.build = FIXED                   -- a build the stub doesn't model: once, a Druid was warned
WoW.SetUnit("player", { name = "Karuzo Elegia", class = "MAGE" })
WildlyDB, WildlySVCheck = nil, nil
local panelFrame = _G["WildlyOptionsPanel"]
panelFrame._category = nil
WoW.dispatch("PLAYER_LOGIN")
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.eq(#WoW.messages, 0, "a Mage hears nothing from Wildly: " .. table.concat(WoW.messages, " | "))
H.eq(WildlyDB, nil, "gets no saved table")
H.eq(WildlySVCheck, nil, "in either scope")
H.eq(panelFrame._category, nil, "and no options page")
H.eq(Wildly_IsBuffEnabled("mark"), true, "while the accessors still answer without a table")

WoW.SetUnit("player", { name = "Karuzo Elegia", class = "DRUID" })
WoW.dispatch("PLAYER_LOGIN")
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.check(WildlyDB ~= nil, "a Druid gets the saved table")
H.check(panelFrame._category ~= nil, "and the options page")
H.check(not table.concat(WoW.messages, " "):find(FIXED, 1, true),
    "and hears nothing about the build it runs on (#68): " .. table.concat(WoW.messages, " | "))

------------------------------------------------------------
-- svLoadCheck: has Blizzard fixed it?
------------------------------------------------------------

H.eq(TC.DEFAULTS.svLoadCheck, nil,
    "svLoadCheck is NOT in DEFAULTS - if it were, EnsureDefaults would recreate it " ..
    "every session and the check could never tell a real load from a fresh start")

-- Everything said since a point. With no build notice any more (#68), all of
-- it is about settings.
local function said(fromIndex)
    if #WoW.messages <= fromIndex then return "" end
    return table.concat(WoW.messages, " | ", fromIndex + 1, #WoW.messages)
end
local saidSettings = said

local function freshSession(build)
    WoW.reset()
    WoW.build = build
    WildlyDB, WildlySVCheck = nil, nil
    Wildly_EnsureDefaults()
end

-- Today, broken build, nothing loaded: nothing announced, markers written.
freshSession(BROKEN)
local before = #WoW.messages
Wildly_HandleEnteringWorld(true, false)
H.eq(saidSettings(before), "", "no marker at login, nothing announced - today's state")
H.check(type(WildlyDB.svLoadCheck) == "table", "the per-character marker is written")
H.check(type(WildlySVCheck.svLoadCheck) == "table", "and the account-wide one")
H.eq(WildlyDB.svLoadCheck.build, BROKEN, "with the build it was written on")

-- The broken build, marker still in memory: that is a relog or a /reload
-- being served from the client's cache. Neither may announce.
before = #WoW.messages
Wildly_HandleEnteringWorld(true, false)
H.eq(saidSettings(before), "",
    "on the broken build a returning marker is the client's cache, not a fix")
Wildly_HandleEnteringWorld(false, true)
H.eq(saidSettings(before), "", "and a /reload never announces")

-- A zone change is neither, and must not touch the marker.
local marker = WildlyDB.svLoadCheck
Wildly_HandleEnteringWorld(false, false)
H.check(WildlyDB.svLoadCheck == marker, "a zone change leaves the marker alone")

-- The fix, and what proves it: the marker comes back carrying a DIFFERENT
-- build from the one running. Only a patched client can produce that, and
-- patching requires a full exit - so r14 states it instead of hedging.
WoW.build = FIXED
before = #WoW.messages
Wildly_HandleEnteringWorld(true, false)
local msg = saidSettings(before)
H.check(msg:find("came back", 1, true), "a real login on a new build announces it: " .. msg)
H.check(msg:find(BROKEN, 1, true) and msg:find(FIXED, 1, true),
    "naming the build it was saved on and the one it was read on: " .. msg)
H.check(msg:find("fully restarted", 1, true),
    "and why that settles it - the game restarted in between: " .. msg)
H.check(msg:find("is fixed", 1, true), "so it says so plainly: " .. msg)
H.check(msg:find("per-character", 1, true) and msg:find("account-wide", 1, true),
    "naming the scopes that came back: " .. msg)
H.check(not msg:find("proves nothing", 1, true),
    "with the old hedge gone, because a relog cannot produce this: " .. msg)

-- Once: the marker is rewritten with the build running now, so every later
-- login this session reads its own build back and has nothing to report.
before = #WoW.messages
Wildly_HandleEnteringWorld(true, false)
H.check(not saidSettings(before):find("came back", 1, true), "it does not repeat at the next login")

-- Account-wide fixed on its own is worth knowing: it is where settings would
-- move back to.
freshSession(FIXED)
-- An OLDER build in the marker: one stamped with the build already running is
-- what a relog looks like, and r14 says nothing to that, on purpose.
WildlySVCheck = { svLoadCheck = { stamp = "then", build = BROKEN } }
before = #WoW.messages
Wildly_HandleEnteringWorld(true, false)
msg = saidSettings(before)
H.check(msg:find("account-wide", 1, true) and not msg:find("per-character", 1, true),
    "a fix to account-wide storage alone is reported as that: " .. msg)

-- Wired to the real event, not just callable.
freshSession(BROKEN)
WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
H.check(type(WildlyDB.svLoadCheck) == "table", "PLAYER_ENTERING_WORLD drives the check")

------------------------------------------------------------
-- No build notice (#68)
--
-- Blizzard ships a build twice a week or more, all on one Interface. A build
-- with the same Interface is a diff checked centrally, an Interface bump is
-- Wildly's full re-check, and what flags an addon out of date is the TOC's
-- Interface. So nothing is said about the build at any login, in a
-- development copy or a release, and nothing about it is saved.
------------------------------------------------------------

-- A session whose saved tables already exist, as a returning player's do: the
-- marker written on this build, so the settings check has nothing to say
-- either and any line would be about the build.
local function quietSession(build)
    freshSession(build)
    Wildly_HandleEnteringWorld(true, false)
    return #WoW.messages
end

for _, version in ipairs({ "dev", "@project-version@", "release" }) do
    if version == "release" then
        C_AddOns.GetAddOnMetadata = releaseMetadata
        H.check(Wildly.API.AddonVersion("Wildly") ~= "dev", "the stub reports a release version")
    else
        runAsVersion(version)
    end
    for _, build in ipairs({ CLIENT, FIXED, "71309" }) do
        before = quietSession(build)
        WoW.build = "71400"     -- the client patched since: a real login on a new build
        Wildly_HandleEnteringWorld(true, false)
        Wildly_HandleEnteringWorld(false, true)
        WoW.dispatch("PLAYER_LOGIN")
        -- The settings check may say its marker came back from the earlier
        -- build: that line is the load check's, about a restart. Any other
        -- line naming a build would be a build notice.
        local other = {}
        for i = before + 1, #WoW.messages do
            if not WoW.messages[i]:find("came back", 1, true) then other[#other + 1] = WoW.messages[i] end
        end
        local text = table.concat(other, " | ")
        H.check(not text:find("build", 1, true) and not text:find("71400", 1, true),
            version .. " copy, " .. build .. " then 71400: no line about the build: " .. text)
        H.eq(WildlySVCheck.seenBuild, nil, version .. " copy: no build is saved")
    end
end
runAsVersion("dev")

-- The build v1.1.2's development copy remembered (WildlySVCheck.seenBuild) is
-- removed once, at the next login, and the removal goes through the hook like
-- any other write. A table without it is left alone.
freshSession(FIXED)
WildlySVCheck = { seenBuild = "70959", svLoadCheck = { stamp = "then", build = FIXED } }
local removed = {}
Wildly_OnConfigChanged = function(key) removed[#removed + 1] = key end
Wildly_EnsureDefaults()
H.eq(WildlySVCheck.seenBuild, nil, "v1.1.2's seenBuild is removed")
H.check(WildlySVCheck.svLoadCheck ~= nil, "and the load-check marker beside it is kept")
local reported = false
for _, key in ipairs(removed) do if key == "seenBuild" then reported = true end end
H.check(reported, "the removal is reported through the hook")
removed = {}
Wildly_EnsureDefaults()
H.eq(#removed, 0, "and a second run has nothing to remove")
WildlySVCheck = nil
Wildly_EnsureDefaults()
H.eq(WildlySVCheck, nil, "a character with no account table doesn't get one for this")
-- A holder that isn't a table (a corrupt or hand-edited file) is left as it
-- is, and the login goes on: an error here would stop PLAYER_LOGIN before the
-- options panel is registered (Codex on #80).
for _, odd in ipairs({ true, "70959", 7 }) do
    WildlySVCheck = odd
    removed = {}
    local ok, err = pcall(Wildly_EnsureDefaults)
    H.check(ok, "a " .. type(odd) .. " WildlySVCheck doesn't stop EnsureDefaults: " .. tostring(err))
    H.eq(WildlySVCheck, odd, "and it is left as it is (" .. type(odd) .. ")")
    H.eq(#removed, 0, "and nothing is reported (" .. type(odd) .. ")")
end
WildlySVCheck = nil
Wildly_OnConfigChanged = realHook

H.done("test_config_seam")
