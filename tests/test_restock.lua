------------------------------------------------------------
-- test_restock.lua - buying the Gift reagent when a vendor opens (#50).
--
-- What to buy is Buffy's planner (Family/Family.lua, F.PlanRestock), tested
-- there. This checks Wildly's half: when it asks, the facts it hands over, the
-- calls it makes, the record that stops a second purchase, what it says, and
-- that Buffy being loaded stops it. The purchase cases are ported from Buffy's
-- tests/test_merchant.lua and test_merchant_classes.lua (776093e); a Druid wants
-- one reagent at a time, so the two-item ones stay there.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_restock.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC, API = H.loadAddon()

local BERRIES, THORNROOT = 17021, 17026

-- Gift of the Wild's two ranks, each its own spell. A druid with rank 2 still
-- knows rank 1 (measured, Buffy's Family/Druid.lua).
local GIFT_1, GIFT_2 = H.SPELL.MARK_GROUP, 21850
local RANK_2 = { { GIFT_1, "Rank 1" }, { GIFT_2, "Rank 2" } }

-- What was bought, in all calls, and each call's size.
local function Total()
    local n = 0
    for _, p in ipairs(WoW.purchases) do n = n + p.quantity end
    return n
end
local function Calls()
    local q = {}
    for _, p in ipairs(WoW.purchases) do q[#q + 1] = p.quantity end
    return table.concat(q, ",")
end
local function Said(text)
    for _, m in ipairs(WoW.messages) do if m:find(text, 1, true) then return true end end
    return false
end
local function shop(itemID, price, stock, pack)
    WoW.merchantItems = { { itemID = itemID, price = price or 100, numAvailable = stock or -1,
        stackCount = pack or 1, isPurchasable = true } }
end
local function visit() WoW.dispatch("MERCHANT_SHOW") end
local function bags() WoW.dispatch("BAG_UPDATE_DELAYED") end

-- A druid who knows Gift at `rank` (the rank 1 spell's text, a list of { spell,
-- text } in spellbook order, or false: not learned), has 20 berries, plenty of
-- gold, and a vendor selling berries. Restocking is on unless `off`.
local function druid(rank, off, class)
    WoW.flushTimers()        -- settle what the last case left pending
    WoW.reset()
    WildlyDB, WildlySVCheck = nil, nil
    H.TeachSpells({ "MARK_SINGLE", "THORNS" })
    if rank ~= false then
        for _, e in ipairs(type(rank) == "table" and rank or { { GIFT_1, rank or "Rank 1" } }) do
            WoW.Know(e[1], H.NAME.MARK_GROUP, e[2])
        end
    end
    WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = class or "DRUID" })
    WoW.dispatch("PLAYER_LOGIN")
    WoW.dispatch("PLAYER_ENTERING_WORLD", true, false)
    if not off then Wildly_SetConfig("autoBuyGift", true) end
    shop(BERRIES)
    WoW.money = 100000
    WoW.itemCounts[BERRIES] = 20
    WoW.purchases, WoW.messages = {}, {}
end

------------------------------------------------------------
-- The settings: the recipe's keys, its defaults, off, and repaired
------------------------------------------------------------

local R = T.druid.restock
H.check(TC.RESTOCK[R.enabledKey] and TC.RESTOCK[R.targetKey], "Wildly saves the keys the recipe names")
for key, rule in pairs(TC.RESTOCK) do
    H.eq(rule.default, T.druid.defaults[key], key .. " defaults to the recipe's")
end
druid(nil, true)
H.eq(WildlyDB.autoBuyGift, false, "off for a new character")
H.eq(WildlyDB.giftTarget, 80, "with a target of 80")
visit()
H.eq(#WoW.purchases, 0, "off: buys nothing")
for _, bad in ipairs({ 0, 201, 12.5, "80", false }) do
    WildlyDB.giftTarget, WildlyDB.autoBuyGift = bad, "yes"
    Wildly_EnsureDefaults()
    H.eq(WildlyDB.giftTarget, 80, "a target of " .. tostring(bad) .. " is repaired")
    H.eq(WildlyDB.autoBuyGift, false, "and a switch that isn't yes or no is off")
end
WildlyDB.giftTarget, WildlyDB.autoBuyGift = 200, true
Wildly_EnsureDefaults()
H.check(WildlyDB.giftTarget == 200 and WildlyDB.autoBuyGift == true, "what the player chose is kept")
WildlyDB = nil
H.check(pcall(visit), "no saved table: no error")
H.eq(#WoW.purchases, 0, "and nothing bought")

------------------------------------------------------------
-- Which reagent: the one for the Gift rank known, or none
------------------------------------------------------------

druid()
visit()
H.eq(Total(), 60, "rank 1 buys Wild Berries, to the target only")
WoW.itemCounts[BERRIES] = 80
bags()
H.check(Said("Restock: 60 more Wild Berries in your bags."), "and says so once they arrive")
visit()
H.eq(Total(), 60, "at the target, another visit buys nothing")
druid(RANK_2)
visit()
H.eq(Total(), 0, "rank 2 buys no Berries")
shop(THORNROOT, 100, 7)
visit()
H.eq(Calls(), "7", "but Wild Thornroot, within the vendor's stock")
WoW.itemCounts[THORNROOT] = 7
bags()
H.check(Said("Restock: 7 more Wild Thornroot in your bags."), "by its name")
-- An unconfirmed rank buys neither reagent: the text has to give a rank, and the
-- highest rank known by spell ID has to be the same (Codex on #103 and Buffy#146).
for _, case in ipairs({
    { "Rank 3", "a rank without a reagent" },
    { "Unknown rank", "a text without a number" },
    { "", "an empty text" },
    { { { GIFT_1, "" }, { GIFT_2, "" } }, "both texts empty" },
    { { { GIFT_1, "Rank 1" }, { GIFT_2, "" } }, "Rank 1, then an empty rank 2" },
    { { { GIFT_2, "" }, { GIFT_1, "Rank 1" } }, "an empty rank 2, then Rank 1" },
    { "Rank 2", "the text says 2, only rank 1 known" },
}) do
    druid(case[1])
    visit()
    shop(THORNROOT)
    visit()
    H.eq(#WoW.purchases, 0, case[2] .. ": no guess")
end
druid(false)
visit()
H.eq(#WoW.purchases, 0, "Gift not learned: nothing")
druid()
Wildly_SetConfig("trackMark", false)
visit()
H.eq(#WoW.purchases, 0, "Mark not tracked: nothing")
druid(nil, nil, "PRIEST")
visit()
H.eq(#WoW.purchases, 0, "not a druid: nothing")

------------------------------------------------------------
-- How many: the target, gold, stock, packs, room; and what it won't buy
------------------------------------------------------------

druid()
Wildly_SetConfig("giftTarget", 25)
visit()
H.eq(Calls(), "5", "the saved target is the one used")
druid()
WoW.money = 550
visit()
H.eq(Calls(), "5", "as many as the gold allows")
druid()
WoW.money = 0
visit()
H.eq(#WoW.purchases, 0, "no gold, nothing")
druid()
shop(BERRIES, 100, 0)
visit()
H.eq(#WoW.purchases, 0, "sold out, nothing")
druid()
WoW.bagFree[0] = 0
visit()
H.eq(#WoW.purchases, 0, "full bags, nothing")
druid()
WoW.bagFree[0] = 1
visit()
H.eq(Calls(), "20", "one empty slot: one stack")
druid()
WoW.itemCounts[BERRIES] = 72
shop(BERRIES, 200, 15, 5)
visit()
H.eq(Calls(), "5", "packs of 5: stays under the target")
druid()
WoW.merchantItems[1].hasExtendedCost = true
visit()
H.eq(#WoW.purchases, 0, "a price that isn't only gold: nothing")
druid()
shop(17056)
visit()
H.eq(#WoW.purchases, 0, "a vendor without it: nothing")
-- What the client hides is unknown, never zero or plenty (LibGroupBuffs r49).
for _, name in ipairs({ "Money", "BagRoom" }) do
    druid()
    local real = API[name]
    API[name] = function() return nil end
    visit()
    API[name] = real
    H.eq(#WoW.purchases, 0, name .. " unknown: nothing")
end

------------------------------------------------------------
-- The calls: one over the vendor's limit buys nothing (Buffy run #892), several
-- of up to it all deliver (run #895)
------------------------------------------------------------

druid()
visit()
H.eq(Calls(), "20,20,20", "60 in calls of the vendor's 20")
druid()
WoW.merchantItems[1].maxStack = 30
visit()
H.eq(Calls(), "30,30", "of its 30")
druid()
WoW.merchantItems[1].maxStack = false
visit()
H.eq(Calls(), "20,20,20", "an unreadable limit: the item's stack size")
druid()
shop(BERRIES, 500, -1, 5)
WoW.merchantItems[1].maxStack = 4
visit()
H.eq(#WoW.purchases, 0, "a limit below one pack: nothing")

druid()
local realBuy, asked = BuyMerchantItem, 0
BuyMerchantItem = function(index, quantity)
    asked = asked + 1
    if asked == 2 then error("refused") end
    return realBuy(index, quantity)
end
visit()
BuyMerchantItem = realBuy
H.eq(asked, 2, "an error ends the purchase")
H.eq(Calls(), "20", "after the call before it")
WoW.itemCounts[BERRIES] = 40
bags()
H.check(Said("Restock: 20 more Wild Berries in your bags."), "which is the one reported")

------------------------------------------------------------
-- The record: no second purchase while one is on its way, one report of it
------------------------------------------------------------

druid()
visit()
visit()
H.eq(Total(), 60, "a second visit doesn't buy the same shortfall again")
bags()
H.check(not Said("Restock:"), "a bag update before they arrive says nothing")
visit()
H.eq(Total(), 60, "nor does it allow a second purchase")
WoW.itemCounts[BERRIES] = 60
bags()
H.check(not Said("Restock:"), "40 of 60 arrived: not yet")
WoW.itemCounts[BERRIES] = 80
bags()
bags()
WoW.flushTimers()
local reports = 0
for _, m in ipairs(WoW.messages) do if m:find("Restock:", 1, true) then reports = reports + 1 end end
H.check(Said("Restock: 60 more Wild Berries in your bags.") and reports == 1, "all arrived: said once")

druid()
visit()
WoW.itemCounts[BERRIES] = 50
bags()
WoW.flushTimers()
H.check(Said("Restock: 30 more Wild Berries in your bags."), "at the timeout: what did arrive")
druid()
visit()
WoW.flushTimers()
H.check(not Said("Restock:"), "nothing arrived: nothing said")
visit()
H.eq(Total(), 120, "and the next visit may buy again")

druid()
visit()
WoW.itemCounts[BERRIES] = 85
bags()
H.check(Said("Restock: 65 more Wild Berries in your bags.") and not Said("Bought"),
    "5 bought by hand meanwhile: the bags' gain, never \"Bought\"")

-- 40 of the 60 arrived and 20 bought by hand: the client doesn't say which is
-- which, so the report doesn't claim them (Codex on Magely#114).
druid()
visit()
WoW.itemCounts[BERRIES] = 20 + 40 + 20
bags()
H.check(Said("Restock: 60 more Wild Berries in your bags."), "40 bought and 20 by hand: 60 more in the bags")
H.check(not Said("Bought"), "never \"Bought\"")

-- An older purchase's timer leaves a newer record alone.
druid()
visit()
WoW.itemCounts[BERRIES] = 80
bags()
WoW.flushTimers(3)
WoW.itemCounts[BERRIES] = 40
WoW.messages, WoW.purchases = {}, {}
visit()
H.eq(Total(), 40, "a second purchase, 3 s later")
WoW.flushTimers(7.5)          -- past the first one's 10 s, not the second's
visit()
H.eq(Total(), 40, "the first one's timer left the second's record")
WoW.itemCounts[BERRIES] = 80
bags()
H.check(Said("Restock: 40 more Wild Berries in your bags."), "which is reported when it arrives")

------------------------------------------------------------
-- Buffy always (the owner's rule, Buffy#130): while it's loaded, Wildly buys
-- nothing, whatever Buffy's own setting is. Asked at the vendor.
------------------------------------------------------------

druid()
WoW.loadedAddons.Buffy = true
visit()
H.eq(#WoW.purchases, 0, "Buffy loaded: nothing")
H.eq(WildlyDB.autoBuyGift, true, "and the setting is kept")
WoW.loadedAddons.Buffy = nil
visit()
H.eq(Total(), 60, "for when it isn't")
druid()
-- Only an exact false buys: anything else could be a Buffy that buys too.
local realLoaded = C_AddOns.IsAddOnLoaded
for _, case in ipairs({
    { "an error", function() error("no answer") end },
    { "a missing function", nil },
    { "nil", function() return nil end },
    { "nothing at all", function() end },
    { "a number, 1", function() return 1 end },
    { "a number, 0", function() return 0 end },
    { "true", function() return true end },
}) do
    druid()
    C_AddOns.IsAddOnLoaded = case[2]
    H.check(pcall(visit), "IsAddOnLoaded gives " .. case[1] .. ": no error")
    H.eq(#WoW.purchases, 0, "and nothing is bought")
end
druid()
C_AddOns.IsAddOnLoaded = function() return false end
visit()
H.eq(Total(), 60, "an exact false buys")
C_AddOns.IsAddOnLoaded = realLoaded
druid()
WoW.loadedAddons.Priestly = true
visit()
H.eq(Total(), 60, "another addon doesn't matter")

------------------------------------------------------------
-- The options page and /wildly help
------------------------------------------------------------

druid(nil, true)
TC.page():Show()
WoW.flushTimers()
local c = TC.options.controls
local function shown(control) return control:GetParent():IsShown() end
H.eq(c.autoBuyGift:GetChecked(), false, "the box shows it off")
H.eq(shown(c.giftTarget), false, "with no target to set")
c.autoBuyGift:SetChecked(true)
c.autoBuyGift:GetScript("OnClick")(c.autoBuyGift)
H.eq(shown(c.giftTarget), true, "ticked, the target shows")
c.giftTarget.Slider:SetValue(30)
H.eq(WildlyDB.giftTarget, 30, "and saves")
visit()
H.eq(Calls(), "10", "both reach the next vendor")
c.autoBuyGift:GetScript("OnEnter")(c.autoBuyGift)
H.check(WoW.tooltipText():find("While Buffy is loaded, Wildly buys nothing, even if restocking is off in Buffy.", 1, true) ~= nil,
    "the tooltip says what Buffy does to it")
c.autoBuyGift:GetScript("OnLeave")(c.autoBuyGift)

local function help()
    local from = #WoW.messages
    SlashCmdList["WILDLY"]("help")
    return table.concat(WoW.messages, "\n", from + 1)
end
local BUFFY = "Wildly buys nothing, even if restocking is off in Buffy"
local text = help()
H.check(text:find("Vendor restocking: on", 1, true) and text:find("up to 30", 1, true), "help: on, and the target")
H.check(text:find("While Buffy is loaded, " .. BUFFY, 1, true) ~= nil, "and the rule")
WoW.loadedAddons.Buffy = true
H.check(help():find("While Buffy is loaded (it is now), " .. BUFFY, 1, true) ~= nil, "saying when it applies")
Wildly_SetConfig("autoBuyGift", false)
text = help()
H.check(text:find("Vendor restocking: off", 1, true) and not text:find("up to 30", 1, true), "help: off")

H.done("test_restock")
