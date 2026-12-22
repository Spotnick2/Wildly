-- Unknown range and localized buff state: distinguish the two '?' indicators without claiming a live BG repro.
dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T = H.loadAddon()

for _, locale in ipairs({ "enUS", "deDE" }) do
    for _, instanceType in ipairs({ "none", "pvp" }) do
        WoW.reset()
        WildlyDB = nil
        Wildly_EnsureDefaults()
        WoW.locale = locale
        WoW.instanceType = instanceType
        WoW.instanceName = instanceType == "pvp" and "Warsong Gulch" or "Elwynn Forest"
        local single = locale == "deDE" and "Mal der Wildnis" or "Mark of the Wild"
        local prayer = locale == "deDE" and "Gabe der Wildnis" or "Gift of the Wild"
        WoW.Know(1126, single)
        WoW.DefineSpell(21849, prayer) -- known by the client, not learned by this caster
        T.RefreshSpellData()
        WoW.groupMembers = 2
        WoW.SetUnit("player", { name = "Priest", guid = "P", class = "DRUID" })
        WoW.SetUnit("party1", { name = "Friend", guid = "F", class = "WARRIOR" })
        WoW.SetAura("party1", prayer, 3600, 3000)
        WoW.range.party1 = true
        T.UpdateUI()
        local row
        for _, r in ipairs(T.rows()) do
            if r._active and r._def.id == "mark" then row = r; break end
        end
        H.check(row ~= nil, "Mark of the Wild row exists in " .. locale .. "/" .. instanceType)
        T.UpdatePopover(row, row._members, row._def)
        local pop
        for _, pr in ipairs(T.popRows()) do
            if pr._active and pr._unit == "party1" then pop = pr; break end
        end
        H.check(pop ~= nil, "friend appears in popover")
        H.eq(pop:GetAttribute("spell1"), single, "secure click uses resolved localized name")
        H.eq(select(3, T.engine:BuffRem("party1", row._def)), T.states.HAS,
            "localized unlearned group buff aura is recognized")
        H.eq(pop.rangeTxt:GetText(), "R", "localized spell range resolves")
        H.check(pop.timeTxt:GetText() ~= "?" and pop.timeTxt:GetText() ~= "MISS",
            "readable localized aura produces a timer")

        WoW.range.party1 = nil
        T.ui:ApplyPopRowVisuals(pop)
        H.eq(pop.rangeTxt:GetText(), "?", "unknown range has its own indicator")
        H.check(pop.timeTxt:GetText() ~= "?", "unknown range does not hide a readable buff")

        -- Model blocked reads separately from locale and instance type. These
        -- flags simulate a possible client response, not measured BG policy.
        WoW.range.party1 = true
        WoW.secret = true
        WoW.auraReadsThrow = true
        T.ui:ApplyPopRowVisuals(pop)
        H.check(pop.timeTxt:GetText() ~= "?", "cached localized buff survives blocked reads")
        WoW.units.party1.guid = "NEW-FRIEND-" .. locale .. "-" .. instanceType
        T.ui:ApplyPopRowVisuals(pop)
        H.eq(pop.timeTxt:GetText(), "?", "new member with blocked reads has no cached state")
        H.eq(pop.rangeTxt:GetText(), "R", "blocked aura does not imply unknown range")
        WoW.secret = false
        WoW.auraReadsThrow = false
        T.ui:ApplyPopRowVisuals(pop)
        H.check(pop.timeTxt:GetText() ~= "?" and pop.timeTxt:GetText() ~= "MISS",
            "live localized aura recovers when reads resume")
    end
end

-- A failed lookup retains a previously resolved name, then recovers by ID.
local def = T.DEFS[1]
local single, group = def.sngl, def.grp
local spellName = Wildly.API.SpellName
Wildly.API.SpellName = function(id)
    if id == def.snglID or id == def.grpID then return nil end
    return spellName(id)
end
T.RefreshSpellData()
Wildly.API.SpellName = spellName
H.eq(def.sngl, single, "localized single name survives lookup failure")
H.eq(def.grp, group, "localized group name survives lookup failure")
H.eq(def.snglFrom, "remembered", "lookup failure has remembered provenance")
T.RefreshSpellData()
H.eq(def.snglFrom, "resolved", "single lookup recovers")
H.eq(def.grpFrom, "resolved", "unlearned group lookup recovers")
WoW.dispatch("PLAYER_LOGIN")
SlashCmdList.WILDLY("help")
local help = table.concat(WoW.messages, " ")
H.check(help:find("? beside the class icon = spell range unknown", 1, true), "help distinguishes range")
H.check(help:find("? instead of a timer = can't be read now, with nothing to count from", 1, true),
    "help distinguishes aura state")
H.check(help:find("Grey timer = estimated from your own cast", 1, true), "help explains the grey timer")
H.eq(help:find("you cast it since", 1, true), nil, "and no longer says a cast leaves a ?")

-- The player's own cast while auras can't be read: a grey estimate (r51, #114),
-- through the events Wildly forwards.
do
    WoW.reset()
    WildlyDB = nil
    H.TeachSpells({ "MARK_SINGLE" })
    WoW.SetUnit("player", { name = "Druid", guid = "P0", class = "DRUID" })
    WoW.SetUnit("party1", { name = "Friend", guid = "P1", class = "WARRIOR" })
    WoW.SetUnit("party2", { name = "Other", guid = "P2", class = "PRIEST" })
    WoW.groupMembers = 3
    WoW.now = 1000
    WoW.SetAura("player", H.NAME.MARK_SINGLE, 3600, 3000, H.SPELL.MARK_SINGLE)
    WoW.dispatch("PLAYER_LOGIN")
    T.UpdateUI()
    local row
    for _, r in ipairs(T.rows()) do
        if r._active and r._def.id == "mark" then row = r end
    end
    T.UpdatePopover(row, row._members, row._def)
    local function draw(unit)
        for _, pr in ipairs(T.popRows()) do
            if pr._active and pr._unit == unit then
                T.ui:ApplyPopRowVisuals(pr)
                return pr.timeTxt:GetText(), { pr.timeTxt:GetTextColor() }
            end
        end
    end
    local function grey(colour)
        return colour[1] == colour[2] and colour[2] == colour[3]
    end
    H.eq((draw("party1")), "MISS", "read before the fight without the buff")
    WoW.units.party2.guid = "P3"      -- someone never read
    WoW.secret, WoW.auraReadsThrow = true, true
    H.eq((draw("party1")), "MISS", "and still remembered so once auras are hidden")
    WoW.dispatch("UNIT_SPELLCAST_SENT", "player", "Friend", "Cast-1", H.SPELL.MARK_SINGLE)
    WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", H.SPELL.MARK_SINGLE)
    WoW.now = 1060
    local text, colour = draw("party1")
    H.check(text:find("59", 1, true) ~= nil, "counted from the cast: " .. tostring(text))
    H.check(grey(colour), "in grey")
    H.eq((draw("party2")), "?", "a member never read and not cast on stays ?")
    text, colour = draw("player")
    H.check(text:find("^%d") ~= nil and not grey(colour), "a remembered timer keeps its own colour: " .. text)
    -- The first live reading replaces it.
    WoW.secret, WoW.auraReadsThrow = false, false
    H.eq((draw("party1")), "MISS", "a live reading without the buff ends the estimate")
end

-- Nobody ever read and auras hidden: the row's single click goes to everyone
-- still on ? before anyone just buffed (r52, LibGroupBuffs#163).
do
    local NAMES = { player = "Druid", party1 = "Friend", party2 = "Other" }
    local run = 0
    local function aims(first)
        run = run + 1            -- new GUIDs: the engine remembers the last run's
        local id = "Aim-" .. run .. "-"
        WoW.reset()
        WildlyDB = nil
        H.TeachSpells({ "MARK_SINGLE" })
        WoW.SetUnit("player", { name = "Druid", guid = id .. "P0", class = "DRUID" })
        WoW.SetUnit("party1", { name = "Friend", guid = id .. "P1", class = "WARRIOR" })
        WoW.SetUnit("party2", { name = "Other", guid = id .. "P2", class = "PRIEST" })
        WoW.groupMembers = 3
        WoW.now = 1000
        WoW.range.player, WoW.range.party1, WoW.range.party2 = true, true, true
        WoW.secret, WoW.auraReadsThrow = true, true
        WoW.dispatch("PLAYER_LOGIN")
        T.UpdateUI()
        local row
        for _, r in ipairs(T.rows()) do
            if r._active and r._def.id == "mark" then row = r end
        end
        local n = 0
        local function cast(unit)
            n = n + 1
            local guid = id .. n
            WoW.dispatch("UNIT_SPELLCAST_SENT", "player", NAMES[unit], guid, H.SPELL.MARK_SINGLE)
            WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", guid, H.SPELL.MARK_SINGLE)
            WoW.now = WoW.now + 2
            T.UpdateUI()
        end
        if first then cast(first) end
        local seen = {}
        for i = 1, 4 do
            seen[i] = row:GetAttribute("unit1")
            cast(seen[i])
        end
        return table.concat(seen, " ")
    end
    H.eq(aims(nil), "player party1 party2 player", "each member once, then the first to run out")
    H.eq(aims("player"), "party1 party2 player party1", "after a cast on the player")
    H.eq(aims("party1"), "player party2 party1 player", "after a cast on party1")
    H.eq(aims("party2"), "player party1 party2 player", "after a cast on party2")
end

-- A single cast on a pet gives no estimate, since its name isn't unique. A Gift
-- does: it credits everyone the Mark row lists. README and changelog say so.
do
    WoW.reset()
    WildlyDB = nil
    H.TeachSpells({ "THORNS" })
    WoW.SetUnit("player", { name = "Druid", guid = "Pet-0", class = "DRUID" })
    WoW.SetUnit("party1", { name = "Friend", guid = "Pet-1", class = "HUNTER" })
    WoW.SetUnit("partypet1", { name = "Wolf", guid = "Pet-2", class = "WARRIOR", isPlayer = false })
    WoW.groupMembers = 2
    WoW.now = 1000
    WoW.secret, WoW.auraReadsThrow = true, true
    WoW.dispatch("PLAYER_LOGIN")
    T.UpdateUI()
    local thorns
    for _, d in ipairs(T.DEFS) do if d.id == "thorns" then thorns = d end end
    local function cast(name, guid)
        WoW.dispatch("UNIT_SPELLCAST_SENT", "player", name, guid, H.SPELL.THORNS)
        WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", guid, H.SPELL.THORNS)
    end
    cast("Friend", "Thorns-1")
    cast("Wolf", "Thorns-2")
    H.check((T.engine:BuffRem("party1", thorns)) > 0, "Thorns on a player starts an estimate")
    local rem, _, state = T.engine:BuffRem("partypet1", thorns)
    H.check(state == T.states.UNKNOWN and rem == 0, "Thorns on a pet leaves it on ?")

    WoW.reset()
    WildlyDB = nil
    H.TeachSpells({ "MARK_SINGLE", "MARK_GROUP" })
    WoW.SetUnit("player", { name = "Druid", guid = "Gift-0", class = "DRUID" })
    WoW.SetUnit("party1", { name = "Friend", guid = "Gift-1", class = "MAGE" })
    WoW.SetUnit("partypet1", { name = "Elemental", guid = "Gift-2", class = "WARRIOR", isPlayer = false })
    WoW.groupMembers = 2
    WoW.now = 1000
    WoW.secret, WoW.auraReadsThrow = true, true
    WoW.dispatch("PLAYER_LOGIN")
    Wildly_SetConfig("trackPets", true)
    T.UpdateUI()
    local mark = T.DEFS[1]
    local listed = false
    for _, r in ipairs(T.rows()) do
        if r._active and r._def.id == "mark" then
            for _, m in ipairs(r._members) do listed = listed or m.unit == "partypet1" end
        end
    end
    H.check(listed, "a mage's pet is tracked for Mark")
    H.eq((T.engine:BuffRem("partypet1", mark)), 0, "never read, so no time before the Gift")
    WoW.dispatch("UNIT_SPELLCAST_SUCCEEDED", "player", "Gift-cast", H.SPELL.MARK_GROUP)
    rem, _, state = T.engine:BuffRem("partypet1", mark)
    H.check(state == T.states.UNKNOWN and rem > 0, "Gift starts an estimate on the pet too")
end
H.done("test_unknown_states")
