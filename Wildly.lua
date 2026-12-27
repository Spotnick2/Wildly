-- ============================================================================
-- Wildly Forever  –  Pally Power–style Druid buff manager
-- World of Warcraft: Forever 1.60.1  ·  /wildly [show|hide|help]
--
-- Every removed/moved API goes through Wildly.API (WildlyCompat.lua). The
-- buff engine and the window are LibGroupBuffs-1.0's, and the Druid rules
-- (DEFS, who Thorns covers, the reagent footer, the spec icon and colours) are
-- Buffy's recipe in Family/ (#75). This file is Wildly's own: its events, its
-- slash commands, its words, and when the window opens.
--
-- Main frame rows (per group, per buff):
--   [Icon] [██████████████  2  27:54]   ← left-click = Gift of the Wild, or
--                                          the single buff when Gift is not known
--                                        ← right-click = single on 1st missing
--                                        ← mouseover = popover
--
-- Thorns has no group form, so both clicks cast Thorns.
-- ============================================================================

local addonName, ns = ...

-- ─── Compat layer (WildlyCompat.lua, loaded first) ───────────────────────────
local API = Wildly.API

-- WildlyCompat.lua has already said in chat why Wildly cannot start if the
-- shared library is missing, and WildlyFamily.lua if its Druid rules are.
-- Stop here rather than building half an addon and failing further down, far
-- from the cause.
if not API or not ns.druid then return end

-- Buffy's Druid recipe (Family/Druid.lua, built for Wildly by
-- WildlyFamily.lua, #75): the buffs, who the Thorns row covers, the spec icon,
-- the colours and the Gift reagent. Wildly keeps its window, its events, its
-- words and its saved data.
local DRUID = ns.druid

local VERSION = API.AddonVersion(addonName)

-- ─── Sizes ───────────────────────────────────────────────────────────────────
-- The window is LibGroupBuffs' UI.lua; it sizes its own pools from the worst
-- roster the engine can produce. Wildly decides one number: how many members a
-- popover lists, which is also how many pets share a pet row.
local MAX_MEMBERS = 8

-- The druid class icon: the spec icon when no spec spell is known, and a
-- popover member whose class the client does not report.
local DRUID_ICON = DRUID.icon

-- ─── Buff definitions ────────────────────────────────────────────────────────
--
-- The recipe's, built fresh for Wildly: the engine writes into them (names,
-- ranks, hasGroup) when spells refresh. Spell IDs are the source of truth,
-- names resolved from them at runtime with the enUS literals as the fallback;
-- `duration` is only a seed for the timer gradient, the real value learned
-- from live auras (WildlyConfig.lua, per client Interface).
local DEFS = DRUID.defs

-- The Mark of the Wild def, which the help text asks about.
local MARK = DEFS[1]

-- ─── Who each row covers ────────────────────────────────────────────────────
--
-- The recipe's: Mark and Gift skip hunter and warlock pets (Forever refuses
-- stat buffs on them), and the Thorns row covers only the members its mode
-- names - tanks (role TANK, or a raid's MAINTANK by roster index), yourself
-- (UnitIsUnit, never a name), or everyone, pets included when tracked. The
-- engine calls it once per row and uses the result for the stats, the
-- targets, the popover and the clicks alike, so they cannot disagree; an empty
-- list means no row. "default" is tanks when the group has any, else yourself.
-- The tank set is cached until the roster or a role changes (ForgetTanks).
local MembersFor  = DRUID.membersFor
local ForgetTanks = DRUID.forgetRoster

-- ─── The buff engine (LibGroupBuffs-1.0's Engine.lua) ─────────────────────
--
-- Aura reads and the combat-secrecy cache, durations, the roster, group stats,
-- target picking, click mapping and UNIT_AURA filtering are shared with
-- Priestly and Magely. The config accessors are looked up when called, so
-- WildlyConfig.lua can replace them and tests can install their own.
local engine = Wildly.GB.Engine({
    defs       = DEFS,
    bucketSize = MAX_MEMBERS,           -- pets are split into popover-sized buckets
    showSolo      = function() return Wildly_ShowSolo() end,
    trackPets     = function() return Wildly_TrackPets() end,
    isBuffEnabled = function(defId) return Wildly_IsBuffEnabled(defId) end,
    membersFor      = MembersFor,
    learnDuration   = function(spell, secs) Wildly_LearnDuration(spell, secs) end,
    learnedDuration = function(spell) return Wildly_GetLearnedDuration(spell) end,
})

local ST_HAS     = Wildly.GB.STATES.HAS
local ST_MISSING = Wildly.GB.STATES.MISSING
local ST_UNKNOWN = Wildly.GB.STATES.UNKNOWN

-- Resolve localized names and what this druid knows, then what the recipe
-- derives from them (the spec icon, the Gift rank), kept until this next
-- runs: the window asks for both on every rebuild, and in a raid that is every
-- aura burst, while both only change when spells do. Rerun on SPELLS_CHANGED
-- and talent changes: what a druid knows changes as they level.
local function RefreshSpellData()
    engine:RefreshSpells()
    DRUID.refresh()
end

local function ClickSpells(def) return engine:ClickSpells(def) end
local function ActiveDefs(groups, ord) return engine:ActiveDefs(groups, ord) end
local function PickTarget(...) return engine:PickTarget(...) end
local function AuraEventIsRelevant(unit, updateInfo)
    return engine:AuraEventIsRelevant(unit, updateInfo)
end

-- ─── State ───────────────────────────────────────────────────────────────────
local g_IsDruid = false
-- Settings writes go through WildlyConfig's single write path. Guarded: if
-- WildlyConfig failed to load, a bare call would throw from a drag or a
-- refresh instead of quietly doing nothing.
local function SetConfig(key, value)
    if Wildly_SetConfig then Wildly_SetConfig(key, value) end
end

-- ─── Spec icon, colours and the reagent footer ─────────────────────────────
--
-- The recipe's:
--   * the spec icon, from a spell only that tree's 31-point talent teaches
--     (Moonkin Form, Swiftmend, Leader of the Pack), else the class icon;
--   * Wildly's orange, #ff7c0a, on the library's default look;
--   * Gift of the Wild's reagent for the rank the spellbook names (Wild Berries,
--     Wild Thornroot), coloured by how many are left; none with the Mark row
--     off, and none for a rank it doesn't know or can't read (LibGroupBuffs#64)
--     rather than a guess.
-- The title on the header is Wildly's, below.
local Appearance  = DRUID.appearance
local FooterItems = DRUID.footerItems

-- ─── The window (LibGroupBuffs-1.0's UI.lua) ─────────────────────────────────
--
-- Rows, popover, clicks, dragging, the ticker and what combat defers are shared
-- with Priestly and Magely. Wildly supplies its title, colours, spec icon,
-- reagents and config. WHEN the window opens is the library's too, through
-- the policy object built below; the events and
-- slash commands below call the ui's methods.
local ui = Wildly.GB.UI({
    engine  = engine,                   -- owner is the instance's: GB.UI fills it in
    title   = "|cffff7c0aWildly|r",
    version = VERSION,
    minimizable = true,
    appearance = Appearance,
    unknownClassIcon = DRUID_ICON,
    footerItems = FooterItems,
    alpha       = function() return Wildly_GetFrameAlpha and Wildly_GetFrameAlpha() or 0.96 end,
    -- `Wildly_FrameLocked and` is not decoration: if WildlyConfig fails to
    -- load, calling a nil global would throw - silently, errors are off by
    -- default here - and kill the drag. Short-circuiting leaves the window
    -- draggable, which is the safe way to be wrong.
    locked      = function() return Wildly_FrameLocked and Wildly_FrameLocked() or false end,
    popoverSide = function() return Wildly_PopoverSide and Wildly_PopoverSide() or "auto" end,
    showClickHints = function() return not Wildly_ShowClickHints or Wildly_ShowClickHints() end,
    -- What the Mark row's left click spends (LibGroupBuffs r44 and r45, #93).
    -- Without the config file: at will, the library's default.
    buffDuration = function() return Wildly_BuffDuration and Wildly_BuffDuration() or false end,
    groupMin = function()
        if Wildly_GroupMin then return Wildly_GroupMin() end
        return nil
    end,
    -- With none of the Gift reagent left, that click casts Mark (LibGroupBuffs
    -- r52, #116). The library reads it on RefreshFooter, from BAG_UPDATE below.
    groupReagentCount = DRUID.groupReagentCount,
    getPos = function()
        if not WildlyDB then return nil, "WildlyDB was nil" end
        if not WildlyDB.pos then return nil, "WildlyDB.pos was nil" end
        return WildlyDB.pos
    end,
    setPos     = function(pos) SetConfig("pos", pos) end,
    setVisible = function(visible) SetConfig("visible", visible) end,
    onMinimizeDeferred = function(_, minimized)
        DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[Wildly]|r The window "
            .. (minimized and "minimizes" or "restores") .. " when you leave combat.")
    end,
    -- The window parents secure buttons, so in combat the client refuses to
    -- hide it. Every way of closing - the X button, /wildly hide, the toggle -
    -- lands here, so none of them looks ignored. Since r27 the window's own
    -- closes do too (the group emptied, "show when solo" unticked), with
    -- `manual` false. The two are worded apart on purpose, as Magely does:
    -- after an automatic close the player's X is answered again in the same
    -- fight, and the same line twice would read as a glitch (LibGroupBuffs#45).
    onCloseDeferred = function(_, manual)
        if manual then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[Wildly]|r The window closes when you leave combat.")
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[Wildly]|r Nothing to show here now:"
                .. " the window closes itself when you leave combat.")
        end
    end,
})

-- When the window opens itself, and when it must not. Wildly still owns its
-- events, its slash commands and its class; this decides what each of them
-- means for the window. It lived here, in Priestly and in the third addon as
-- three near-identical copies, and the copies produced six defects - each
-- found in one, fixed there, and left standing in the others
-- (LibGroupBuffs#22).
local vis = Wildly.GB.Visibility({
    ui            = ui,
    isMyClass     = function() return g_IsDruid end,
    showSolo      = function() return Wildly_ShowSolo() end,
    getPreference = function()
        if not WildlyDB then return nil end
        return WildlyDB.visible
    end,
    setPreference = function(v) SetConfig("visible", v) end,
})

-- Refusal memory (LibGroupBuffs r39, #97). When the client refuses a buff cast
-- out of combat with "A more powerful spell is already active" (something
-- stronger already on that member), whether from the window, an action bar or
-- a macro, the row's click-time target skips that member for a while. Players
-- only: a refusal on a pet (Thorns on Everyone, pets tracked) isn't recorded. The
-- library learns it from these events, so each one goes to it whole, from a
-- frame of its own: the main handler below passes on only two arguments.
-- The same events carry the player's own casts, which the grey timers count
-- from while auras can't be read (r51, #114).
-- It gets its events at a druid's login (RegisterGameplayEvents).
local refusalFrame = CreateFrame("Frame")
refusalFrame:SetScript("OnEvent", function(_, event, ...) ui:RefusalEvent(event, ...) end)

-- ─── Global hooks for WildlyConfig.lua ──────────────────────────────────────

function Wildly_ScheduleRefresh()
    ui:ScheduleRefresh()
end

-- Force a full rebuild (used when config changes affect layout). Only of a
-- window that is open: ui:Open shows the window and records it as visible, so
-- rebuilding a closed one would undo the player's close for a settings change.
-- In combat the rows cannot change; the library rebuilds a visible window at
-- combat end.
--
-- A window that closed ITSELF because a setting left it no rows - Thorns on
-- tanks in a tankless group with Mark untracked, say - is not a close the
-- player asked for, so the next setting that could give it rows reopens it.
--
-- In combat: an open window is left to the library, which rebuilds it at
-- combat end. A closed one that would open has nothing recorded for combat
-- end to act on, so it asks ui:Open, which remembers a show made under
-- lockdown and carries it out when the fight ends.
-- Something may have given the window rows, or taken them away: a setting, a
-- spell learned, a tank appearing, an aura landing. The library decides what
-- that means for a window that is open, one the player closed, and one that
-- closed itself for want of rows.
function Wildly_ForceRebuild()
    vis:ContentChanged()
end

-- Called when the solo checkbox is toggled in config. Not refused in combat:
-- ui:Open and ui:Close both remember what was asked and carry it out when the
-- fight ends, so ticking the box mid-fight is honoured rather than lost.
function Wildly_OnSoloToggle(enabled)
    vis:SoloToggled(enabled)
end

function Wildly_ApplyAlpha()
    ui:ApplyAppearance()
end

-- ─── A vendor visit ──────────────────────────────────────────────────────────
--
-- Buying the Gift reagent when a vendor opens (#50), off by default. Copied from
-- Buffy's buyer ("A vendor visit (#130)" in Buffy.lua, at family.pin's commit):
-- the recipe names the reagent for the Gift rank known (none when Mark is off,
-- Gift isn't learned or its rank can't be read), LibGroupBuffs reads the facts,
-- Family/'s PlanRestock decides how many and in which calls, and Wildly makes
-- the calls, keeps one pending record per item and says what arrived.
--
-- While Buffy is loaded, Wildly buys nothing, even with Buffy's restocking off
-- (the owner's rule, Buffy#130).

local function Say(text) DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[Wildly]|r " .. text) end

local RESTOCK = DRUID.restock
local GetSetting = ns.familyHost.Get
local PlanRestock = ns.family.PlanRestock

-- [itemID] = { before, requested }: what was asked for and hasn't settled. It is
-- also what stops a second visit buying the same shortfall twice.
local pendingRestock = {}
-- How long a purchase may take to reach the bags, in seconds.
local RESTOCK_TIMEOUT = 10

-- A record settles once everything requested has arrived, or at its timeout with
-- whatever did arrive. Until then a bag update (any bag, any reason) leaves it
-- be. The report says what the bags gained since the purchase, not what Wildly
-- bought: the client doesn't say which purchase an item came from, so 40 of
-- Wildly's 60 plus 20 bought by hand would otherwise read as "Bought 60" (Codex on
-- Magely#114, the family's wording).
local function SettleRestock(itemID, record, timedOut)
    local gained = API.CountItem(itemID) - record.before
    if gained < record.requested and not timedOut then return end
    pendingRestock[itemID] = nil
    if gained > 0 then
        Say("Restock: " .. gained .. " more " .. (RESTOCK.names[itemID] or "reagents") .. " in your bags.")
    end
end

local function ReportRestock()
    for itemID, record in pairs(pendingRestock) do SettleRestock(itemID, record, false) end
end

local function RestockReagents()
    if GetSetting(RESTOCK.enabledKey) ~= true or Wildly.BuffyLoaded() then return end
    local wanted = {}
    for _, itemID in ipairs(RESTOCK.items()) do wanted[itemID] = true end
    local offers = {}
    for index = 1, API.MerchantItemCount() do
        local itemID, info = API.MerchantItem(index)
        if itemID and wanted[itemID] and not pendingRestock[itemID] then
            local partial, empty, stackSize = API.BagRoom(itemID)
            offers[#offers + 1] = { index = index, itemID = itemID, info = info,
                count = API.CountItem(itemID), partial = partial, empty = empty, stackSize = stackSize,
                maxPerCall = API.MerchantItemMaxStack(index) }
        end
    end
    if #offers == 0 then return end
    local plan = PlanRestock({ target = GetSetting(RESTOCK.targetKey), money = API.Money(), offers = offers })
    for _, item in ipairs(plan) do
        local itemID, before, bought = item.itemID, API.CountItem(item.itemID), 0
        -- A call that raises a Lua error ends this item's purchase. A refusal the
        -- client reports afterwards (a UI error) doesn't stop the later calls: the
        -- record then settles on what arrives.
        for _, n in ipairs(item.calls) do
            if not API.BuyMerchantItem(item.index, n) then break end
            bought = bought + n
        end
        if bought > 0 then
            local record = { before = before, requested = bought }
            pendingRestock[itemID] = record
            -- This purchase's own timeout: a timer whose record was settled or
            -- replaced by a newer purchase does nothing.
            C_Timer.After(RESTOCK_TIMEOUT, function()
                if pendingRestock[itemID] == record then SettleRestock(itemID, record, true) end
            end)
        end
    end
end

-- ─── Events ──────────────────────────────────────────────────────────────────

-- RegisterEvent throws on an unknown event name on this client, so every
-- registration goes through the bridge, which reports what it skipped rather
-- than leaving a handler silently dead.
local evtFrame = CreateFrame("Frame", "WildlyEvents")
Wildly.RegisterEvents(evtFrame, "PLAYER_LOGIN")

-- Everything else waits until login has read a druid (#108), so another class
-- is never called for an aura, a cast or a bag change. A new event goes here,
-- never at file scope.
local function RegisterGameplayEvents()
    Wildly.RegisterEvents(evtFrame,
        "READY_CHECK",
        "UNIT_AURA",
        "UNIT_PET",
        "RAID_ROSTER_UPDATE",
        "GROUP_ROSTER_UPDATE",
        -- The client saying you JOINED, rather than us inferring it from the
        -- roster changing. It fires: Blizzard's own UI for this build registers
        -- and acts on it (Blizzard_DamageMeter/DamageMeter.lua:78,
        -- Blizzard_QuickJoin/QuickJoin.lua:19, in C:/Projects/WoW/wow-ui-source).
        -- The roster heuristic stays as the fallback anyway - it costs nothing
        -- and covers every join we can see for ourselves.
        "GROUP_JOINED",
        "PLAYER_TALENT_UPDATE",
        "ACTIVE_TALENT_GROUP_CHANGED",
        "PLAYER_REGEN_ENABLED",
        "BAG_UPDATE",
        "SPELLS_CHANGED",
        -- Who is a tank decides the Thorns row. Both declared in the 69977 dump;
        -- which one this client actually fires on a role change is unmeasured.
        "PLAYER_ROLES_ASSIGNED",
        "ROLE_CHANGED_INFORM",
        -- Buying the Gift reagent, and what of it has arrived (#50).
        "MERCHANT_SHOW",
        "BAG_UPDATE_DELAYED")
    Wildly.RegisterEvents(refusalFrame, unpack(ui:RefusalEvents()))
end

evtFrame:SetScript("OnEvent", function(self, event, arg1, arg2)
    if event == "PLAYER_LOGIN" then
        local _, cls = UnitClass("player")
        g_IsDruid = (cls == "DRUID")
        -- Class-specific: on anyone else Wildly builds nothing and says nothing.
        if not g_IsDruid then return end
        RegisterGameplayEvents()

        Wildly_EnsureDefaults()
        ForgetTanks()
        if WildlyDB.visible == nil then SetConfig("visible", true) end

        -- Resolve localized spell names and what this druid knows before
        -- anything reads DEFS. Init applies the colours and opacity.
        RefreshSpellData()
        ui:Init()

        -- Auto-open in a group (or solo mode) - unless the window was
        -- deliberately closed, which is a preference that should survive a
        -- reload.
        -- A new session: whatever we saw before this login is not something
        -- we have seen in it. Said out loud rather than left to the file being
        -- re-executed, because that is what makes the rule true rather than
        -- incidentally true.
        -- A new session, and the auto-open decision with it: in a group or
        -- solo mode, and never over a window the player closed.
        vis:Login()

        DEFAULT_CHAT_FRAME:AddMessage(
            "|cffff7c0a[Wildly]|r Loaded. Auto-opens when you join a group. " ..
            "Type |cffffffff/wildly help|r for commands. " ..
            "Type |cffffffff/wildly config|r for options.")
        return
    end

    if not g_IsDruid then return end

    if event == "READY_CHECK" then
        vis:ReadyCheck()

    elseif event == "UNIT_AURA" then
        -- The engine first, whatever the window does: it also clears remembered
        -- cast refusals. Then Buffy's shared rule (#104, docs/FAMILY.md there).
        if AuraEventIsRelevant(arg1, arg2)
            and ns.auraAction(arg1, ui:IsVisible(), InCombatLockdown()) == "refresh"
        then
            ui:ScheduleRefresh()
        end

    elseif event == "UNIT_PET" then
        -- Pet summoned or dismissed: rebuild to add/remove pet rows. Prune
        -- the engine first, routine upkeep LibGroupBuffs AGENTS.md asks of
        -- r39 hosts. r39 records no refusal for a pet: a pet's name isn't
        -- unique, so a refused cast can't be pinned on it.
        engine:PruneCache()
        ui:ScheduleRefresh()

    elseif event == "PLAYER_ROLES_ASSIGNED" or event == "ROLE_CHANGED_INFORM" then
        -- A tank appearing can give a closed-for-want-of-rows window its row,
        -- so this is a content change and not just a refresh. Tanks first: the
        -- decision is made against what the window would draw now.
        ForgetTanks()
        vis:ContentChanged()

    elseif event == "GROUP_JOINED" then
        vis:GroupJoined()

    elseif event == "RAID_ROSTER_UPDATE" or event == "GROUP_ROSTER_UPDATE" then
        -- Unit tokens are reassigned, and the main tank may have changed.
        ForgetTanks()
        engine:PruneCache()
        -- The host's own caches first, then the decision: the library
        -- reads the roster to make it, so anything that must be
        -- invalidated has to be invalidated before the call.
        vis:RosterChanged()

    elseif event == "PLAYER_TALENT_UPDATE" or event == "SPELLS_CHANGED"
        or event == "ACTIVE_TALENT_GROUP_CHANGED"
    then
        -- Newly learned spells change which rows exist, how they cast, the
        -- spec icon and the reagent. In combat only the counts can move; the
        -- rebuild follows the fight.
        -- A window that is not open may have closed itself for want of a
        -- known spell - the spellbook can arrive after PLAYER_LOGIN - so it
        -- opens now if it would have opened then.
        RefreshSpellData()
        ui:ApplyAppearance()
        -- A rebuild: what a respec or a new spell changes is which rows
        -- exist, and the library decides whether a closed window should come
        -- back for them. In combat an open window can only move its counts,
        -- and the rebuild follows the fight.
        if ui:IsVisible() and InCombatLockdown() then
            ui:RefreshFooter()
        else
            vis:ContentChanged()
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        -- What combat deferred - a close, a drag, a rebuild, a show.
        ui:OnCombatEnd()
        -- A reagent spent or looted in the fight moves the left click now, not
        -- in the rebuild queued above: a second pull may come first (#116).
        if ui:IsVisible() then ui:RefreshFooter() end

    elseif event == "BAG_UPDATE" then
        -- Here and now, not from a delayed callback: a fight that starts right
        -- after the last reagent is spent inherits what this wires (#116).
        if ui:IsVisible() then ui:RefreshFooter() end

    elseif event == "MERCHANT_SHOW" then
        RestockReagents()

    elseif event == "BAG_UPDATE_DELAYED" then
        ReportRestock()
    end
end)

-- ─── Slash commands ──────────────────────────────────────────────────────────

-- ─── Spell report ────────────────────────────────────────────────────────────
-- The names Wildly matches auras against, as this client gave them, printed
-- at the end of /wildly help. It is the one diagnostic that settles a
-- non-English "nothing works" report (#46, #51): a name still on its English
-- fallback reads as missing on everyone. The library answers with data
-- (Engine:SpellReport); the wording is Wildly's, after Priestly's.
--
-- The Gift rank needs no read first, unlike Priestly's Prayer rank:
-- the recipe's refresh (RefreshSpellData) reads it whenever spells change,
-- window open or not, and that read is what records an unreadable rank for
-- the report.
local FROM_NOTE = {
    resolved   = "",
    remembered = " (remembered)",
    fallback   = " |cffff6666(UNRESOLVED - English name)|r",
    unknown    = " (provenance unknown)",
}

local function LiveLibraryMinor()
    local lib, live = LibStub("LibGroupBuffs-1.0", true)
    if not live then return "?" end
    if lib.ready ~= live then
        return tostring(live) .. " (incomplete; r" .. tostring(lib.ready) .. " complete)"
    end
    return live
end

local function PrintSpellReport()
    if not DEFAULT_CHAT_FRAME then return end
    local report = engine:SpellReport()
    Say("Spell names, as this client gave them:")
    DEFAULT_CHAT_FRAME:AddMessage(string.format("  locale %s, game build %s, Wildly %s, library r%s",
        tostring(report.locale), tostring(API.ClientBuild and API.ClientBuild() or "?"),
        tostring(VERSION), tostring(LiveLibraryMinor())))
    for _, entry in ipairs(report) do
        for _, form in ipairs(entry.forms) do
            DEFAULT_CHAT_FRAME:AddMessage(string.format("  %-7s %-6s %s%s%s",
                entry.id, form.role, tostring(form.name),
                FROM_NOTE[form.from] or "", form.known and "" or " - not learned"))
        end
    end
    if report.ranks then
        for _, r in ipairs(report.ranks) do
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "  |cffff6666rank unreadable|r  %s  - the client says \"%s\", "
                .. "which carries no number Wildly can read",
                tostring(r.name), tostring(r.subtext)))
        end
        DEFAULT_CHAT_FRAME:AddMessage("  Rank decides which reagent Gift of the Wild "
            .. "uses, so the reagent counter stays hidden rather than count "
            .. "the wrong one. Please report this with the line above.")
    end
    if (report.unresolved or 0) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  |cffff6666" .. report.unresolved
            .. " name(s) could not be read from the client.|r Buffs Wildly cannot name are "
            .. "read as missing on everyone. Please report this with the lines above.")
    end
    -- r34: forms built by an older copy of the library, whose names may be
    -- either. Counted apart so they are said rather than hidden in a zero.
    if (report.unknown or 0) > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("  " .. report.unknown .. " name(s) of unknown origin "
            .. "(built by an older copy of the library, so English or this client's).")
    end
end

SLASH_WILDLY1 = "/wildly"
SlashCmdList["WILDLY"] = function(msg)
    local cmd = strtrim(msg or ""):lower()

    -- Class-specific: on anyone else there is no window to show and nothing
    -- to save, so say that once rather than building frames for nothing.
    if not g_IsDruid then
        Say("Wildly manages Druid buffs; it does nothing on this character.")
        return
    end

    if cmd == "help" then
        Say("Commands:")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly|r            toggle window")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly show|r       force open")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly hide|r       close")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly config|r     open options panel")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly reset|r      reset window position")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly pos|r        why the window is where it is")
        DEFAULT_CHAT_FRAME:AddMessage("  |cffffffff/wildly help|r       this message")
        -- Describe the mapping that is actually live: what the Mark row's
        -- left click casts depends on knowing Gift of the Wild and on the
        -- option that says when to use it. Solo it is the single buff.
        Say("Main frame rows:")
        local groupMin = Wildly_GroupMin and Wildly_GroupMin()
        -- Gift without Mark: the library has no single form to cast (#99).
        local onlyGroup = MARK.hasGroup and not MARK.hasSingle
        if onlyGroup then
            DEFAULT_CHAT_FRAME:AddMessage("  Left-click   Mark row: Gift of the Wild, for a reagent"
                .. " (Mark of the Wild isn't learned)")
            DEFAULT_CHAT_FRAME:AddMessage("  Right-click  same; on the Thorns row, Thorns")
        elseif MARK.hasGroup and groupMin ~= 0 then
            DEFAULT_CHAT_FRAME:AddMessage("  Left-click   Mark row: Gift of the Wild in a group"
                .. (groupMin and (" when " .. groupMin .. " or more need it") or "")
                .. ", otherwise the single buff")
            DEFAULT_CHAT_FRAME:AddMessage("               Out of its reagent: the single buff, even when nobody needs it")
            DEFAULT_CHAT_FRAME:AddMessage("  Right-click  single buff: someone missing it first")
        else
            DEFAULT_CHAT_FRAME:AddMessage("  Left-click   single buff: someone missing it first")
            DEFAULT_CHAT_FRAME:AddMessage("  Right-click  same ("
                .. (MARK.hasGroup and "Single buffs only is on" or "no Gift of the Wild known yet") .. ")")
        end
        DEFAULT_CHAT_FRAME:AddMessage("               In combat: the single buff on somebody revived in the fight,"
            .. " up to two clicks each (not checked in game yet)")
        DEFAULT_CHAT_FRAME:AddMessage("  Low-level players get the highest rank they can take")
        DEFAULT_CHAT_FRAME:AddMessage("  Number = without the buff: red alive (muted: remembered) / grey dead / white offline")
        DEFAULT_CHAT_FRAME:AddMessage("  Mouseover    open per-member popover")
        DEFAULT_CHAT_FRAME:AddMessage("  Header -/+   minimize/restore (this session; waits for combat to end)")
        Say("Popover:")
        DEFAULT_CHAT_FRAME:AddMessage("  Left-click   the row's left-click spell, aimed at that person")
        DEFAULT_CHAT_FRAME:AddMessage("  Right-click  the "
            .. (onlyGroup and "row's right-click spell, aimed at" or "single buff on") .. " that person")
        -- The duration check is the row's alone (LibGroupBuffs' RaidPick).
        if MARK.hasGroup and (onlyGroup or groupMin ~= 0) and Wildly_BuffDuration and Wildly_BuffDuration() then
            DEFAULT_CHAT_FRAME:AddMessage("  Skip unnecessary group recasts covers only the row: a left"
                .. " click here can spend a reagent even when nobody needs the buff")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  R = green (in range) / yellow (out of range) / grey (offline)")
        DEFAULT_CHAT_FRAME:AddMessage("  Timer = green >50% / yellow 10-50% / red <10%")
        DEFAULT_CHAT_FRAME:AddMessage("  ? beside the class icon = spell range unknown")
        DEFAULT_CHAT_FRAME:AddMessage("  ? instead of a timer = can't be read now, with nothing to count from")
        DEFAULT_CHAT_FRAME:AddMessage("  Grey timer = estimated from your own cast while buffs can't be read;"
            .. " a dispel can end it sooner. A single buff cast on a pet gives it none")
        local buying = GetSetting(RESTOCK.enabledKey) == true
        Say("Vendor restocking: " .. (buying and "on" or "off"))
        if buying then
            DEFAULT_CHAT_FRAME:AddMessage("  Buys the reagent for your Gift of the Wild rank at a vendor,"
                .. " up to " .. tostring(GetSetting(RESTOCK.targetKey)))
        end
        DEFAULT_CHAT_FRAME:AddMessage("  While Buffy is loaded" .. (Wildly.BuffyLoaded() and " (it is now)" or "")
            .. ", Wildly buys nothing, even if restocking is off in Buffy")
        PrintSpellReport()

    elseif cmd == "config" or cmd == "options" or cmd == "settings" or cmd == "opt" then
        if Wildly_OpenConfig then Wildly_OpenConfig() end

    elseif cmd == "reset" then
        if ui:ResetPosition() then
            Say("Window position reset.")
        else
            -- Re-anchoring the window is blocked in combat: it parents secure
            -- buttons, so the move waits.
            Say("Window position reset - it moves when combat ends.")
        end
        -- Reset deliberately ignores the lock, so a locked window dragged
        -- somewhere unreachable can always be recovered. The trap is what
        -- comes next: centred AND still locked reads exactly like "the
        -- position is not saved".
        if Wildly_FrameLocked and Wildly_FrameLocked() then
            Say("|cffffcc00The window is locked|r - untick " ..
                "|cffffffffLock frame position|r in |cffffffff/wildly config|r to move it.")
        end

    elseif cmd == "pos" then
        -- Diagnostic for "the window does not remember where I put it".
        local p = WildlyDB and WildlyDB.pos
        Say("position diagnostic:")
        DEFAULT_CHAT_FRAME:AddMessage("  saved: " .. (p and string.format(
            "%s/%s  %.1f, %.1f", tostring(p.point), tostring(p.relPoint),
            tonumber(p.x) or 0/0, tonumber(p.y) or 0/0) or "|cffff6666nothing saved|r"))
        local restore = ui:RestoreInfo()
        DEFAULT_CHAT_FRAME:AddMessage("  last restore: " .. tostring(restore.log))
        if restore.skips > 0 then
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "    (%d refresh%s since, which leave the position alone)",
                restore.skips, restore.skips == 1 and "" or "es"))
        end
        local main = ui:MainFrame()
        if main then
            local pt, rel, relPt, x, y = main:GetPoint()
            DEFAULT_CHAT_FRAME:AddMessage(string.format(
                "  frame now: %s/%s  %.1f, %.1f  (relativeTo %s)",
                tostring(pt), tostring(relPt), tonumber(x) or 0/0, tonumber(y) or 0/0,
                rel and (rel.GetName and rel:GetName() or "unnamed") or "nil"))
        else
            DEFAULT_CHAT_FRAME:AddMessage("  frame now: |cffff6666not built|r")
        end
        DEFAULT_CHAT_FRAME:AddMessage("  locked: " ..
            tostring(Wildly_FrameLocked and Wildly_FrameLocked() or false))

    elseif cmd == "hide" or cmd == "close" then
        ui:Close(true)      -- onCloseDeferred says so if combat refuses it

    elseif cmd == "show" then
        SetConfig("visible", true)
        ui:Update()

    else
        if ui:IsVisible() then
            ui:Close(true)
        else
            SetConfig("visible", true)
            ui:Update()
        end
    end
end

-- ─── Test seam ───────────────────────────────────────────────────────────────
-- Harmless in game; tests/ reaches the file-locals through this.

Wildly._test = {
    DEFS             = DEFS,
    RefreshSpellData = RefreshSpellData,
    ClickSpells      = ClickSpells,
    ActiveDefs       = ActiveDefs,
    PickTarget       = PickTarget,
    MembersFor       = function(def, members) return engine:MembersFor(def, members) end,
    IsTank           = DRUID.isTank,
    ForgetTanks      = ForgetTanks,
    EffectiveMode    = function() return DRUID.effectiveMode() end,
    AuraEventIsRelevant = AuraEventIsRelevant,
    GetSpecIcon      = function() return Appearance().icon end,
    FooterItems      = FooterItems,
    Appearance       = Appearance,
    DRUID_ICON       = DRUID_ICON,
    druid            = DRUID,
    states           = { HAS = ST_HAS, MISSING = ST_MISSING, UNKNOWN = ST_UNKNOWN },
    engine           = engine,
    ui               = ui,
    isDruid          = function() return g_IsDruid end,
    UpdateUI         = function() return ui:Update() end,
    UpdatePopover    = function(...) return ui:UpdatePopover(...) end,
    PopoverSide      = function(row) return ui:PopoverSide(row) end,
    ShowClickHint    = function(row) return ui:ShowClickHint(row) end,
    rows             = function() return ui.rows end,
    popRows          = function() return ui.popRows end,
    mainFrame        = function() return ui.main end,
    popFrame         = function() return ui.pop end,
    eventFrame       = function() return evtFrame end,
    refusalFrame     = function() return refusalFrame end,
    CloseUI          = function(...) return ui:Close(...) end,
    RefreshTimers    = function() return ui:RefreshTimers() end,
    RefreshFooter    = function() return ui:RefreshFooter() end,
    -- The footer's buttons are anonymous; find one by the item it shows.
    footerButton     = function(itemID)
        for _, btn in ipairs(ui.footerBtns) do
            if btn._itemID == itemID and btn:IsShown() then return btn end
        end
    end,
}
