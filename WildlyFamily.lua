-- ============================================================================
-- WildlyFamily.lua  –  Wildly's host for Buffy's Druid recipe (#75)
--
-- Family/Family.lua and Family/Druid.lua are Buffy's, copied byte for byte at
-- the commit family.pin names (Buffy docs/FAMILY.md): never edit them here,
-- re-export instead. The recipe owns the Druid rules: the buffs, who the
-- Thorns row covers, the spec icon, the colours, the Gift reagent, and what a
-- valid Thorns mode is. Wildly keeps its product: WildlyDB (per character),
-- every write to it, its defaults, its window, its words.
--
-- This file builds the host the recipe reads settings through and calls the
-- recipe once. WildlyConfig.lua and Wildly.lua find the result in the addon's
-- private table (ns.druid), never in a global, so Buffy's copy of the recipe
-- and this one never meet even when both addons are loaded.
-- ============================================================================

local _, ns = ...

-- WildlyCompat.lua has already said in chat why Wildly cannot start if the
-- shared library is missing. Stop here, as the other files do.
if not Wildly.API then return end

-- The recipe interface this file was written against. Family/Family.lua
-- raises its F.API only when that interface breaks, so a mismatch means a
-- Family/ file is missing or from another revision: a packaging fault, said
-- once in chat, and Wildly does not start rather than run half a recipe.
local FAMILY_API = 1
local F = ns.family
if not F or F.API ~= FAMILY_API or type(F.recipes) ~= "table"
    or type(F.recipes.DRUID) ~= "function"
then
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff7c0a[Wildly]|r |cffff6666cannot start:|r its Druid "
            .. "rules (Family/) are missing or from another version (recipe interface "
            .. tostring(F and F.API) .. ", expected " .. FAMILY_API .. "). Reinstall Wildly.")
    end
    return
end

-- What the recipe reads, looked up when it asks:
--   Get            a setting as WildlyDB stores it, nil before the defaults
--                  exist. The recipe applies its own fallbacks (an unknown
--                  Thorns mode reads as "default", trackPets is on unless false).
--   IsBuffEnabled  Wildly's own rule (WildlyConfig.lua), which defers to the
--                  recipe's: late-bound, because WildlyConfig loads after this.
--   API            LibGroupBuffs' compat table; the recipe looks its methods
--                  up at call time, so a newer library copy upgrades them.
local host = {
    Get = function(key)
        local db = WildlyDB
        if type(db) ~= "table" then return nil end
        return db[key]
    end,
    IsBuffEnabled = function(id) return Wildly_IsBuffEnabled(id) end,
    API = Wildly.API,
}

ns.druid = F.recipes.DRUID(host)
