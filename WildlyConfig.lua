-- ============================================================================
-- WildlyConfig.lua  –  Options page and settings for Wildly Forever
-- Registers through Retail's Settings framework (WoW: Forever 1.60.1)
-- ============================================================================

local ADDON_NAME = "Wildly"
local _, ns = ...
local API = Wildly.API

-- WildlyCompat.lua has already said in chat why Wildly cannot start if the
-- shared library is missing, and WildlyFamily.lua if its Druid rules are.
-- Stop here rather than building half an addon and failing further down, far
-- from the cause.
if not API or not ns.druid then return end

-- Buffy's Druid recipe (Family/Druid.lua, through WildlyFamily.lua): what a
-- valid Thorns mode is, and when a buff's row is on. The saved values, their
-- defaults and every write stay here.
local DRUID = ns.druid
local NormalizeThorns = DRUID.normalize.thornsMode

-- ─── Default configuration ──────────────────────────────────────────────────

-- The recipe's modes, as a set. The options panel words its own five radios;
-- tests/test_options.lua checks they are these.
local THORNS_MODES = {}
for _, mode in ipairs(DRUID.thornsModes) do THORNS_MODES[mode] = true end

-- Wildly's own, and only the keys WildlyDB already stores: Buffy's recipe has
-- more defaults (growDirection, frameScale, ...), which never reach WildlyDB.
-- The values the two share are checked equal in tests/test_family.lua, so a
-- re-export that changes one is a decision, not a drift.
local DEFAULTS = {
    trackMark       = true,
    thornsMode      = "default",  -- "default" | "tanks" | "self" | "everyone" | "disabled"
    showSolo        = false,
    trackPets       = true,
    frameAlpha      = 0.96,
    popoverSide     = "auto",     -- "auto" | "left" | "right"
    lockFrame       = false,
    showClickHints  = true,
}

-- What the Mark row's left click spends, as Buffy stores it (#93): settings of
-- the library's window (LibGroupBuffs r44 and r45), not of the Druid recipe, so
-- they are apart from DEFAULTS, which tests/test_family.lua holds to the
-- recipe's. `valid` decides the repair at login; a missing value isn't valid.
--   buffDuration   true = recast the group buff only when somebody needs it
--   groupMode      when a left click may use the group buff at all
--   groupMinCount  with "min": how many members must need it
local CASTING = {
    buffDuration  = { default = false, valid = function(v) return type(v) == "boolean" end },
    groupMode     = { default = "always", valid = function(v)
        return v == "always" or v == "min" or v == "never"
    end },
    groupMinCount = { default = 3, valid = function(v)
        return type(v) == "number" and v >= 1 and v <= 40 and v == math.floor(v)
    end },
}

-- Buying the Gift reagent at a vendor (#50). The keys, like the reagent itself,
-- are the recipe's (DRUID.restock); tests/test_restock.lua checks they and the
-- defaults match. Off unless the player asks: it spends gold.
--   autoBuyGift  buy when a vendor opens
--   giftTarget   how many to have in the bags
local RESTOCK = {
    autoBuyGift = { default = false, valid = function(v) return type(v) == "boolean" end },
    giftTarget  = { default = 80, valid = function(v)
        return type(v) == "number" and v >= 1 and v <= 200 and v == math.floor(v)
    end },
}

-- Deliberately NOT in DEFAULTS:
--   learnedDurations  -- [spellName] = seconds, scoped to the client's Interface
--   visible, pos      -- the window's own state, written by Wildly.lua
--
-- And one that must NEVER be in DEFAULTS, or it stops working:
--   svLoadCheck       -- proof the client read the file; see the load check

-- ─── One write path for WildlyDB ─────────────────────────────────────────────
--
-- Through build 69977 nothing an addon wrote survived a real client restart -
-- account-wide and per-character SavedVariables, and CVars too (Priestly's
-- docs/FOREVER-PROBE.md section 11). 70009 fixed SavedVariables, measured by
-- two addons across a full exit (PORTING-TBC-TO-FOREVER.md section 0); CVars
-- are not re-measured. Every settings change still goes through one setter,
-- so a migration, a validation pass or a regression's workaround lands in one
-- place instead of in each handler.
--
-- The setter and the check that notices the fix are shared by every addon on
-- LibGroupBuffs-1.0 (its Settings). Wildly supplies what is its own: the saved
-- tables and how it speaks in chat.
--
-- The contract, enforced by a source scan in tests/test_config_seam.lua: no
-- file writes WildlyDB or WildlySVCheck directly except inside a
-- `config-owner` region - the code that creates the tables, seeds defaults
-- and keeps the learned-duration cache. Everything else calls the setter.

-- No build constant, and no notice about the build (#68). Blizzard ships a
-- build twice a week or more, all on Interface 16001: a build with the same
-- Interface is dumped and diffed centrally, and only an Interface bump is
-- Wildly's full re-check (AGENTS.md, "At an Interface bump"). What flags an
-- addon out of date is the TOC's Interface, which the client checks itself.
-- Up to v1.1.2 a development copy announced each new build against
-- MEASURED_ON_BUILD and remembered it as WildlySVCheck.seenBuild, which
-- EnsureDefaults now removes; LibGroupBuffs r40 retired the library's half.
--
-- There is no constant for the settings check either. As of LibGroupBuffs
-- r14 the library reads the load-check marker's OWN recorded build: a build
-- changes only when the client is patched, a patch requires a full exit, so a
-- marker returning under a different build cannot be the in-process cache a
-- relog hands back. 70009 fixed loading for real, and that reads it correctly
-- with nothing here to keep current.

-- config-owner: begin
-- The two saved tables, created on first use. WildlyDB holds the settings
-- (per character); WildlySVCheck is a small account-wide table declared only
-- so the load check can watch that scope too.
local function CharacterStore()
    if not WildlyDB then WildlyDB = {} end
    return WildlyDB
end

local function AccountCheckStore()
    if not WildlySVCheck then WildlySVCheck = {} end
    return WildlySVCheck
end
-- config-owner: end

-- Empty on purpose: the one place the SavedVariables fix, or a migration, will
-- land. The library looks it up at call time, so replacing it works.
function Wildly_OnConfigChanged(key)
end

-- What the settings check says goes through Wildly's one reporter
-- (WildlyCompat.lua); the kind this file owns is reworded here. Read by the
-- reporter when a message arrives.
Wildly.reportFilters.settingsLoaded = function(text)
    return "|cff55ff55" .. text .. "|r"
end

-- owner and report are the instance's: GB.Settings fills them in.
local settings = Wildly.GB.Settings({
    scopes = {
        { label = "per-character", get = CharacterStore },
        { label = "account-wide",  get = AccountCheckStore },
    },
    -- Looked up at call time, not captured: the hook is Wildly's extension
    -- point, and whatever replaces it later (or a test) must be the one called.
    onChanged = function(key) Wildly_OnConfigChanged(key) end,
})

-- An unchanged value is not a change: the window sets `visible` on every
-- refresh, which would otherwise run the hook on the aura hot path. Tables
-- are always reported.
function Wildly_SetConfig(key, value)
    settings:Set(key, value)
end

-- ─── Ensure defaults ────────────────────────────────────────────────────────

-- The client's Interface, GetBuildInfo()'s 4th value (16001 on 1.60.1), or
-- "?" when the client won't say. Resolved once per session (see
-- Wildly_EnsureDefaults) so that learning a duration does not call
-- GetBuildInfo for every member of every group.
local g_Interface

local function ClientInterface()
    local ok, _, _, _, interface = pcall(GetBuildInfo)
    return ok and tonumber(interface) or "?"
end

-- Every key seeded or repaired here is reported through settings:Changed, the
-- same as a setter's write: Wildly_OnConfigChanged is where the SavedVariables
-- fix or a migration lands, and a value it never heard about would never reach
-- a new store. Cheap, because the hook is.
-- config-owner: begin
function Wildly_EnsureDefaults()
    local db = CharacterStore()
    -- The Interface can only change across a restart, which means a fresh
    -- login, which means this runs again. Re-resolving here is what keeps the
    -- cached value honest while keeping GetBuildInfo off the aura hot path.
    g_Interface = nil
    for k, v in pairs(DEFAULTS) do
        if db[k] == nil then
            db[k] = v
            settings:Changed(k)
        end
    end
    -- A mode this build does not know (a typo, or a later build's) would
    -- otherwise be read as "default" by the getter but shown as nothing in
    -- the panel, where no radio would be checked.
    local thorns = NormalizeThorns(db.thornsMode)
    if thorns ~= db.thornsMode then
        db.thornsMode = thorns
        settings:Changed("thornsMode")
    end
    for _, rules in ipairs({ CASTING, RESTOCK }) do
        for k, rule in pairs(rules) do
            if not rule.valid(db[k]) then
                db[k] = rule.default
                settings:Changed(k)
            end
        end
    end
    -- The build a development copy last announced, up to v1.1.2 (#68).
    -- Nothing reads it now, and no addon keeps the build it ran on. Only an
    -- existing table is touched: a character that never had one gets none,
    -- and a holder that isn't a table (the library's load check skips those
    -- too) is left alone rather than indexed (Codex on #80).
    if type(WildlySVCheck) == "table" and WildlySVCheck.seenBuild ~= nil then
        WildlySVCheck.seenBuild = nil
        settings:Changed("seenBuild")
    end
end
-- config-owner: end

-- ─── Learned buff durations ─────────────────────────────────────────────────
--
-- Forever's durations match neither TBC nor Vanilla, so the values in DEFS are
-- only seeds: whatever a live aura reports wins. Replacement goes in BOTH
-- directions - pinning "the longest we ever saw" would survive a duration nerf
-- and quietly mis-colour every bar. Keyed by spell name: Mark of the Wild and
-- Gift of the Wild share a row and need not share a duration.
--
-- The whole table is discarded when the client's Interface changes, not its
-- build (#68, owner 2026-11-27): durations don't change from build to build,
-- a build ships twice a week, and a duration that did change is relearned from
-- the next live aura anyway. Buffy keys its cache the same way (Buffy#72). A
-- table from v1.1.2 or earlier carries `build` and no `interface`, so it
-- answers nothing and is replaced by the first learn, once.

-- The store for THIS Interface, or nil. Reading never writes: the engine asks
-- on the aura hot path, and a stale table simply answers nothing until
-- something is learned.
local function DurationStore()
    if not WildlyDB then return nil end
    if not g_Interface then g_Interface = ClientInterface() end
    local store = WildlyDB.learnedDurations
    if type(store) == "table" and store.interface == g_Interface then return store end
    return nil
end

-- config-owner: begin
function Wildly_LearnDuration(spellName, seconds)
    if not spellName or not seconds or seconds <= 0 then return end
    local db = CharacterStore()
    local store = DurationStore()
    -- Almost every call re-learns the value we already have; only write when it
    -- actually changed.
    if store and store[spellName] == seconds then return end
    if not store then
        -- First learn on this Interface: the only place the table is replaced.
        store = { interface = g_Interface }
        db.learnedDurations = store
    end
    store[spellName] = seconds
    -- One write, one report. It went through a local alias, which the source
    -- scan cannot see, so it reports by hand.
    settings:Changed("learnedDurations")
end
-- config-owner: end

function Wildly_GetLearnedDuration(spellName)
    if not spellName then return nil end
    local store = DurationStore()
    return store and store[spellName] or nil
end

-- ─── Accessors ──────────────────────────────────────────────────────────────

function Wildly_TrackPets()
    return WildlyDB and WildlyDB.trackPets ~= false
end

-- The recipe's rule: Thorns is on unless its mode is "disabled" (the
-- library's way of dropping a row entirely, before any member filter runs),
-- and Mark follows its on/off key, trackMark. Before WildlyDB exists every
-- buff reads as on.
function Wildly_IsBuffEnabled(defId)
    if not WildlyDB then return true end
    local rule = DRUID.buffEnabled(defId)
    if rule ~= nil then return rule end
    local key = DRUID.enabledKeys[defId]
    if key then return WildlyDB[key] ~= false end
    return true
end

-- The saved mode, read through the recipe: an unknown one reads as
-- "default" until EnsureDefaults repairs it.
function Wildly_GetThornsMode()
    return NormalizeThorns(WildlyDB and WildlyDB.thornsMode)
end

function Wildly_GetFrameAlpha()
    return WildlyDB and WildlyDB.frameAlpha or 0.96
end

-- True when the window must not be dragged. Checked in the drag handler
-- rather than by unregistering the drag, which keeps this clear of the secure
-- frame rules and safe to toggle in combat.
function Wildly_FrameLocked()
    return WildlyDB and WildlyDB.lockFrame == true
end

-- Whether a row explains what its clicks will cast, on hover. Only an
-- explicit false turns them off.
function Wildly_ShowClickHints()
    return not (WildlyDB and WildlyDB.showClickHints == false)
end

-- "auto" | "left" | "right". Auto means "wherever there is room", decided
-- fresh each time the popover opens.
function Wildly_PopoverSide()
    return (WildlyDB and WildlyDB.popoverSide) or "auto"
end

function Wildly_ShowSolo()
    return WildlyDB and WildlyDB.showSolo == true
end

-- PallyPower's "Buff Duration" (LibGroupBuffs r44): true = a left click that
-- would cast the group buff does so only when somebody needs it.
function Wildly_BuffDuration()
    return WildlyDB and WildlyDB.buffDuration == true or false
end

-- When a left click may cast the group buff, as LibGroupBuffs r45 reads it:
-- nil = whenever it would, 0 = never, N = only when at least N members need it.
function Wildly_GroupMin()
    local mode = WildlyDB and WildlyDB.groupMode
    if mode == "never" then return 0 end
    if mode == "min" then return WildlyDB.groupMinCount end
    return nil
end

-- ─── Has Blizzard fixed it? ─────────────────────────────────────────────────
--
-- The check lives in LibGroupBuffs-1.0's Settings. It keeps a `svLoadCheck`
-- marker in each scope - written every session, never in DEFAULTS - and says
-- so once when one comes back carrying a build OTHER than the one running,
-- which only a patched client can produce.

-- PLAYER_LOGIN fires on /reload too and cannot tell the two apart.
-- PLAYER_ENTERING_WORLD can: it carries (isInitialLogin, isReloadingUi). It
-- also fires on every zone change with both false, which the library ignores.
function Wildly_HandleEnteringWorld(isInitialLogin, isReloadingUi)
    settings:HandleEnteringWorld(isInitialLogin, isReloadingUi)
end

-- ═════════════════════════════════════════════════════════════════════════════
-- OPTIONS PAGE
-- ═════════════════════════════════════════════════════════════════════════════
--
-- Built with the widgets Buffy and the standalones share (Family/Settings.lua)
-- and the Druid sheet built from the recipe (Family/ClassSheet.lua): what is
-- tracked, who Thorns covers, pets. Wildly adds its own rows under the sheet
-- (the left click, the window), its words, and what a change does. The host
-- both read and write through is WildlyFamily.lua's.

local host = ns.familyHost
local O = ns.family.Settings(host)

-- The settings Wildly saves, as the answer to the sheet's "does this addon
-- save that key?" (host.Stores). Written out, not read from WildlyDB or
-- DEFAULTS: a key left in an old saved file must not bring back a control, and
-- the recipe knows settings Wildly doesn't have (the window's scale, say).
local STORED = {
    trackMark = true, thornsMode = true, trackPets = true,
    showSolo = true, lockFrame = true, showClickHints = true,
    frameAlpha = true, popoverSide = true,
    buffDuration = true, groupMode = true, groupMinCount = true,
    autoBuyGift = true, giftTarget = true,
}
function ns.StoresSetting(key) return STORED[key] == true end

-- One rebuild per change, which re-reads every setting. Out of combat it
-- redraws the window now. In combat nothing about the rows can change - they
-- are secure buttons - so a change made mid-fight takes effect when the
-- library rebuilds the visible window at combat end (ui:OnCombatEnd, which
-- Wildly.lua calls on PLAYER_REGEN_ENABLED).
local function Rebuild()
    if Wildly_ForceRebuild then Wildly_ForceRebuild() end
end

-- A change made on the options page: the write, then what the window needs for
-- it. Every control comes through here (host.SetConfig), so none carries its
-- own effect. The hooks are Wildly.lua's, guarded: the page works without it.
function ns.ApplySetting(key, value)
    Wildly_SetConfig(key, value)
    if key == "frameAlpha" then
        if Wildly_ApplyAlpha then Wildly_ApplyAlpha() end
    elseif CASTING[key] then
        -- The library reads these at every click; the aim already wired to the
        -- rows, which a click in combat uses, needs a refresh.
        if Wildly_ScheduleRefresh then Wildly_ScheduleRefresh() end
    elseif RESTOCK[key] then
        -- Read when a vendor opens: nothing in the window shows it.
        return
    else
        -- Show or hide the window first, then draw it.
        if key == "showSolo" and Wildly_OnSoloToggle then Wildly_OnSoloToggle(value) end
        Rebuild()
    end
end

-- ─── Wildly's own rows ──────────────────────────────────────────────────────

-- The labels are Buffy's, so the same choice reads the same in both addons.
local GROUP_CHOICES = {
    { "always", "Prefer the group buff" },
    { "min",    "Group buff at a set minimum" },
    { "never",  "Single buffs only" },
}
local SIDE_CHOICES = {
    { "auto",  "Automatic: wherever there is room" },
    { "left",  "Always on the left" },
    { "right", "Always on the right" },
}

local function MarkDef()
    for _, def in ipairs(DRUID.defs) do if def.id == "mark" then return def end end
end

local function CastingRows(col, list, Relayout)
    local mark = MarkDef()
    local single, group = mark.sngl, mark.grp
    O.Section(col, "Left-click in a group")
    local box = O.Group(col)
    -- The group form learned without the single: LibGroupBuffs' ClickSpells and
    -- LeftForm have no single form to swap in, so any click that casts uses the
    -- group form, whatever the choice (#99). Read at each layout.
    local function OnlyGroup() return mark.hasGroup and not mark.hasSingle end
    O.Desc(box, function()
        if OnlyGroup() then
            return "For the " .. single .. " row. You haven't learned " .. single .. ", so any click "
                .. "that casts uses " .. group .. ", for a reagent: left or right, and solo too."
        end
        return "For the " .. single .. " row. Solo, or before you learn " .. group
            .. ", the left click casts " .. single .. ". The right click is for " .. single .. " too."
    end)
    list[#list + 1] = O.Dropdown(box, "groupMode", "Left click", GROUP_CHOICES, {
        width = 220, onChange = Relayout,
        tooltip = "Prefer the group buff: " .. group .. ", one reagent per cast.\n"
            .. "Group buff at a set minimum: " .. group .. " when enough members need it, "
            .. "otherwise " .. single .. " on one member. A member needs it when they're missing "
            .. "it, or have under 10 minutes of it left. Only members in range of " .. single
            .. ", whose buffs can be read, count.\n"
            .. "Single buffs only: " .. single .. ", so no reagent is spent.\n"
            .. "If you haven't learned " .. single .. ", any click that casts uses " .. group
            .. ", for a reagent, whatever you choose here.",
    })
    list[#list + 1] = O.Slider(box, "groupMinCount", "Members who must need it", {
        min = 1, max = 40, steps = 39, default = CASTING.groupMinCount.default,
        format = function(v) return tostring(math.floor(v + 0.5)) end,
        shown = function() return host.Get("groupMode") == "min" end,
    })
    list[#list + 1] = O.Check(box, "buffDuration", "Skip unnecessary group recasts", {
        -- Wherever a left click can cast the group form, so it can be turned off there.
        shown = function() return host.Get("groupMode") ~= "never" or OnlyGroup() end,
        tooltip = "For a left click that casts " .. group .. ".\n"
            .. "On: it casts only when someone is missing the buff or has under 10 minutes of it "
            .. "left; otherwise there's nothing to cast.\n"
            .. "Off: it recasts " .. group .. " whenever you click, for a reagent each time.\n"
            .. "With none of the reagent in your bags, the left click casts " .. single
            .. " if you've learned it, even when nobody needs it.\n"
            .. "This setting covers only the row's own left click. A left click on a member in the "
            .. "popover doesn't use it, so it can spend a reagent even when nobody needs the buff.",
    })
    O.Desc(box, "In combat, a change here reaches the buttons after the fight: the game keeps the "
        .. "spell a button held when combat started.")
end

local function RestockRows(col, list, Relayout)
    local restock, mark = DRUID.restock, MarkDef()
    O.Section(col, "Vendor restocking")
    local box = O.Group(col)
    O.Desc(box, "While Buffy is loaded, Wildly buys nothing: restocking is Buffy's, even if it's off there.")
    list[#list + 1] = O.Check(box, restock.enabledKey, restock.label, {
        onChange = Relayout,
        tooltip = "When you open a vendor that sells it, buys the reagent for the rank of " .. mark.grp
            .. " you know, up to the target, as your gold and bag space allow. Only while "
            .. mark.sngl .. " is tracked.\n"
            .. "While Buffy is loaded, Wildly buys nothing, even if restocking is off in Buffy. "
            .. "This setting is kept for when Buffy isn't loaded.",
    })
    list[#list + 1] = O.Slider(box, restock.targetKey, restock.targetLabel, {
        min = 1, max = 200, steps = 199, default = RESTOCK.giftTarget.default,
        format = function(v) return tostring(math.floor(v + 0.5)) end,
        shown = function() return host.Get(restock.enabledKey) == true end,
    })
end

local function WindowRows(col, list)
    O.Section(col, "Window")
    local box = O.Group(col)
    list[#list + 1] = O.Check(box, "showSolo", "Show when solo", {
        tooltip = "Keeps the window open without a party or raid. /wildly hide closes it." })
    list[#list + 1] = O.Check(box, "lockFrame", "Lock frame position", {
        tooltip = "Stops the window being dragged by its header. /wildly reset still recentres it, "
            .. "so a locked window can always be recovered." })
    list[#list + 1] = O.Check(box, "showClickHints", "Show click hints on mouseover", {
        tooltip = "Hovering a row explains what each mouse button will cast, and on whom." })
    list[#list + 1] = O.Slider(box, "frameAlpha", "Opacity", {
        min = 0.20, max = 1.00, steps = 16, default = DEFAULTS.frameAlpha,
        format = function(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end,
    })
    list[#list + 1] = O.Dropdown(box, "popoverSide", "Popover side", SIDE_CHOICES, {
        width = 220,
        tooltip = "Which side of the window the list of members opens on. Automatic follows the "
            .. "window: on the left of your screen, the list opens to the right.",
    })
end

-- ─── The page, and the way in ───────────────────────────────────────────────

local page, category

-- Retail's Settings framework only. InterfaceOptions_AddCategory belongs to
-- the UI this client replaced. The page's frame is made here, so another class
-- gets none; its controls are built when it is first shown.
local function RegisterPanel()
    if page then return end
    page = O.NewPage(ADDON_NAME, function(self, content)
        local function Relayout() self.Relayout() end
        return ns.family.ClassSheet(O, host, DRUID, {
            extra = function(col, list)
                CastingRows(col, list, Relayout)
                RestockRows(col, list, Relayout)
                WindowRows(col, list)
            end,
        })(self, content)
    end, {
        title = "|cffff7c0aWildly|r",
        sub = host.scope .. " Wildly " .. API.AddonVersion(ADDON_NAME) .. ".",
    })
    if Settings and Settings.RegisterCanvasLayoutCategory then
        category = Settings.RegisterCanvasLayoutCategory(page, ADDON_NAME)
        Settings.RegisterAddOnCategory(category)
    end
end

-- Wildly is class-specific. On anyone else it registers no options page,
-- creates no saved table and says nothing in chat: the settings notice
-- belongs to an addon that is doing something on this character. The
-- accessors above all cope with WildlyDB being nil. Asked at the event, not at
-- file scope, where the class is not guaranteed to be known yet.
local function IsDruid()
    local _, class = UnitClass("player")
    return class == "DRUID"
end

local cfgFrame = CreateFrame("Frame", "WildlyConfigEvents")
Wildly.RegisterEvents(cfgFrame, "PLAYER_LOGIN")
cfgFrame:SetScript("OnEvent", function(self, event, isInitialLogin, isReloadingUi)
    if not IsDruid() then return end
    if event == "PLAYER_LOGIN" then
        -- Registered only now, so another class never gets it (#108). The
        -- login's own PLAYER_ENTERING_WORLD comes after PLAYER_LOGIN.
        Wildly.RegisterEvents(self, "PLAYER_ENTERING_WORLD")
        Wildly_EnsureDefaults()
        RegisterPanel()
    elseif event == "PLAYER_ENTERING_WORLD" then
        Wildly_HandleEnteringWorld(isInitialLogin, isReloadingUi)
    end
end)

function Wildly_OpenConfig()
    if Settings and Settings.OpenToCategory and category then
        Settings.OpenToCategory(category:GetID())
    elseif DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(
            "|cffff7c0a[Wildly]|r Options are in Game Menu > Options > AddOns > Wildly.")
    end
end

-- ─── Test seam ───────────────────────────────────────────────────────────────

Wildly._testConfig = {
    DEFAULTS           = DEFAULTS,
    CASTING            = CASTING,
    RESTOCK            = RESTOCK,
    STORED             = STORED,
    THORNS_MODES       = THORNS_MODES,
    DurationStore      = DurationStore,
    ClientInterface    = ClientInterface,
    IsDruid            = IsDruid,
    eventFrame         = function() return cfgFrame end,
    options            = O,
    host               = host,
    page               = function() return page end,
    category           = function() return category end,
}
