------------------------------------------------------------
-- family_parity.lua - one scripted session over existing WildlyDB fixtures,
-- written as text, for tests/test_family.lua (#75).
--
-- It uses only what Wildly had before it adopted Buffy's recipe (the Wildly_*
-- hooks and the _test seam's RefreshSpellData, MembersFor, FooterItems and
-- Appearance), so the same session runs on the code before #75 and after it.
-- test_family.lua holds the text it gave on 5ab01d3, the last commit before
-- #75, and checks the adopted code gives the same, byte for byte: the same
-- reads from the same saved data, and the same WildlyDB written back. Saved
-- data that comes out identical is what a rollback (reverting #75) reads.
--
--   local run = dofile("tests/family_parity.lua")
--   local text = run(T, H)        -- T, H: the _test seam and the harness
------------------------------------------------------------

-- Every value in a stable order: keys sorted, numbers with %.17g.
local function serialize(v, indent)
    indent = indent or ""
    local t = type(v)
    if t == "table" then
        local keys = {}
        for k in pairs(v) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        if #keys == 0 then return "{}" end
        local out = { "{" }
        for _, k in ipairs(keys) do
            out[#out + 1] = indent .. "  " .. tostring(k) .. " = " .. serialize(v[k], indent .. "  ")
        end
        out[#out + 1] = indent .. "}"
        return table.concat(out, "\n")
    elseif t == "number" then
        return string.format("%.17g", v)
    elseif t == "string" then
        return string.format("%q", v)
    end
    return tostring(v)
end

-- Settings newer than the record (#93, #50). Every login seeds them, so they are
-- left out of what the session says it reported and saved; anything else new
-- still shows as a difference.
local ADDED = { buffDuration = true, groupMode = true, groupMinCount = true,
    autoBuyGift = true, giftTarget = true }

local function withoutAdded(db)
    local out = {}
    for k, v in pairs(db) do if not ADDED[k] then out[k] = v end end
    return out
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

-- The fixtures: what a player's WildlyDB holds before the update.
local FIXTURES = {
    -- Shaped like a real v1.1.2 character file (2026-12-09): every default
    -- key, durations stamped with the build they were learned on, the load
    -- check's marker, the window visible and never moved. Values made up.
    { name = "v1.1.2 character", db = {
        frameAlpha = 0.96, lockFrame = false, popoverSide = "auto", showClickHints = true,
        showSolo = true, thornsMode = "default", trackMark = true, trackPets = true,
        visible = true,
        learnedDurations = { build = "70959", ["Mark of the Wild"] = 3600.003, Thorns = 600 },
        svLoadCheck = { build = "70959", loads = true, stamp = "2026-11-19 12:35:44" },
    } },
    -- Every setting away from its default, a moved window, and durations
    -- stamped with the Interface (#68).
    { name = "changed settings", db = {
        frameAlpha = 0.55, lockFrame = true, popoverSide = "left", showClickHints = false,
        showSolo = false, thornsMode = "tanks", trackMark = false, trackPets = false,
        visible = false,
        pos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 412.5, y = -233 },
        learnedDurations = { interface = 16001, ["Mark of the Wild"] = 1800, Thorns = 600 },
    } },
    -- A Thorns mode no release wrote (a typo, or a later version's), and a
    -- key missing: repaired and seeded at login.
    { name = "unknown Thorns mode", db = {
        thornsMode = "raid", trackMark = true, showSolo = false,
    } },
    -- Thorns off: the row is gone, Mark stays.
    { name = "Thorns disabled", db = { thornsMode = "disabled", trackPets = true } },
    -- The first login: no WildlyDB at all.
    { name = "first login", db = nil },
}

-- What the window reads, for a party with a tank, a mage and two pets.
local function party(H)
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "DRUID" })
    WoW.SetUnit("party1", { name = "Sten Thornbeard", guid = "P1", class = "WARRIOR", role = "TANK" })
    WoW.SetUnit("party2", { name = "Mirel Dawnsong", guid = "P2", class = "MAGE" })
    WoW.SetUnit("partypet2", { name = "Water Elemental", guid = "PET2" })
    WoW.SetUnit("pet", { name = "Wolf", guid = "PET0" })
    WoW.groupMembers = 3
    return {
        { unit = "player", name = "Karuzo Elegia", class = "DRUID" },
        { unit = "party1", name = "Sten Thornbeard", class = "WARRIOR" },
        { unit = "party2", name = "Mirel Dawnsong", class = "MAGE" },
        { unit = "partypet2", name = "Water Elemental", class = "PET_MAGE" },
        { unit = "pet", name = "Wolf", class = "PET_HUNTER" },
    }
end

local function units(list)
    local out = {}
    for _, m in ipairs(list or {}) do out[#out + 1] = m.unit end
    table.sort(out)
    return table.concat(out, ",")
end

local function reads(T, members)
    local defs = {}
    for _, d in ipairs(T.DEFS) do defs[d.id] = d end
    T.ForgetTanks()
    local footer = {}
    for _, item in ipairs(T.FooterItems()) do footer[#footer + 1] = tostring(item.itemID) end
    local look = T.Appearance()
    return {
        thornsMode   = Wildly_GetThornsMode(),
        markEnabled  = Wildly_IsBuffEnabled("mark"),
        thornsEnabled = Wildly_IsBuffEnabled("thorns"),
        trackPets    = Wildly_TrackPets(),
        showSolo     = Wildly_ShowSolo(),
        alpha        = Wildly_GetFrameAlpha(),
        locked       = Wildly_FrameLocked(),
        clickHints   = Wildly_ShowClickHints(),
        popoverSide  = Wildly_PopoverSide(),
        effectiveMode = T.EffectiveMode(),
        markCovers   = units(T.MembersFor(defs.mark, members)),
        thornsCovers = units(T.MembersFor(defs.thorns, members)),
        footer       = table.concat(footer, ","),
        icon         = look.icon,
        border       = table.concat({ look.border[1], look.border[2], look.border[3], look.border[4] }, ","),
        markDuration = Wildly_GetLearnedDuration("Mark of the Wild"),
    }
end

return function(T, H)
    local out = {}
    for _, fixture in ipairs(FIXTURES) do
        WoW.reset()
        WildlyDB = copy(fixture.db)
        WildlySVCheck = nil
        local reported = {}
        local realHook = Wildly_OnConfigChanged
        Wildly_OnConfigChanged = function(key)
            if not ADDED[key] then reported[#reported + 1] = key end
        end

        Wildly_EnsureDefaults()
        H.TeachSpells({ "MARK_SINGLE", "MARK_GROUP", "THORNS" }, { MARK_GROUP = "Rank 2" })
        WoW.Know(18562, "Swiftmend")
        T.RefreshSpellData()
        local members = party(H)
        table.sort(reported)
        local atLogin = { reported = table.concat(reported, ","), reads = reads(T, members) }

        -- A session: the player changes Thorns twice, turns Mark back on,
        -- and a Mark lands, teaching its duration.
        Wildly_SetConfig("thornsMode", "everyone")
        local everyone = reads(T, members)
        Wildly_SetConfig("thornsMode", "self")
        Wildly_SetConfig("trackMark", true)
        Wildly_LearnDuration("Mark of the Wild", 1800)
        local after = reads(T, members)

        Wildly_OnConfigChanged = realHook
        out[#out + 1] = "== " .. fixture.name .. "\n" .. serialize({
            atLogin = atLogin, everyone = everyone, after = after, saved = withoutAdded(WildlyDB),
        })
    end
    return table.concat(out, "\n") .. "\n"
end
