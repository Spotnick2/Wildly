------------------------------------------------------------
-- test_options.lua - build the options page and use every control on it.
--
-- The page is built lazily on its first show, so without this none of it would
-- run under test: not the shared sheet with Wildly's host (Family/, #93), not
-- Wildly's own rows. That would put the whole options UI outside the
-- strict-global net in wow_stubs.lua, which is the one thing protecting
-- against an API that quietly went away.
--
-- The hooks Wildly.lua defines for the config - Wildly_ForceRebuild and
-- friends - are replaced here by spies, and put back at the end. That tests
-- what the page asks for, which is the page's whole job; what the host then
-- does with it is test_frames' and test_visibility's, and what the left click
-- casts is test_casting's.
--
--   & 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_options.lua
------------------------------------------------------------

dofile("tests/wow_stubs.lua")
local H = dofile("tests/harness.lua")
local T, TC = H.loadAddon()

WoW.reset()
WildlyDB = nil
H.TeachSpells({ "MARK_SINGLE", "MARK_GROUP", "THORNS" })

-- Before login there is no page yet; the command says where the options are.
local before = #WoW.messages
H.check(pcall(Wildly_OpenConfig), "Wildly_OpenConfig runs before the page is registered")
H.check(#WoW.messages > before and WoW.messages[#WoW.messages]:find("AddOns", 1, true) ~= nil,
    "and says where to find the options rather than doing nothing")
H.eq(TC.page(), nil, "no page before login")

WoW.SetUnit("player", { name = "Karuzo Elegia", guid = "P0", class = "DRUID" })
WoW.dispatch("PLAYER_LOGIN")
WoW.flushTimers()

local calls = {}
local HOOKS = { "Wildly_ForceRebuild", "Wildly_OnSoloToggle", "Wildly_ApplyAlpha", "Wildly_ScheduleRefresh" }
local realHooks = {}
for _, name in ipairs(HOOKS) do
    realHooks[name] = rawget(_G, name)
    H.check(realHooks[name] ~= nil, "Wildly.lua defines " .. name)
    _G[name] = function(...) calls[#calls + 1] = { name = name, args = { ... } } end
end
-- The hooks called since the last look, in order, as "A,B".
local function asked()
    local names = {}
    for i, call in ipairs(calls) do names[i] = call.name:gsub("^Wildly_", "") end
    calls = {}
    return table.concat(names, ",")
end

-- Every change goes through the one write path.
local changed = {}
local realHook = Wildly_OnConfigChanged
Wildly_OnConfigChanged = function(key) changed[#changed + 1] = key end
local function written()
    local keys = table.concat(changed, ",")
    changed = {}
    return keys
end

------------------------------------------------------------
-- The page: registered at login, built when it is first shown
------------------------------------------------------------

local page, O = TC.page(), TC.options
H.check(page ~= nil and TC.category() ~= nil, "a Druid's login registers the page")
H.eq(page:IsShown(), false, "hidden until the game shows it, or its first visit is blank")
H.eq(page.built, nil, "and not built yet")
H.eq(next(O.controls), nil, "so no control exists")
local shown, err = pcall(page.Show, page)
WoW.flushTimers()
H.check(shown and page.built, "it builds on first show: " .. tostring(err))
H.eq(page:GetName(), nil, "with no global frame name, so Buffy's page can't meet it")
H.check(page.header.title:GetText():find("Wildly", 1, true) ~= nil, "titled Wildly")
H.check(page.header.sub:GetText():find("Settings for this character.", 1, true) ~= nil,
    "saying whose settings they are: " .. page.header.sub:GetText())
H.eq(written(), "", "building it writes nothing")
H.eq(asked(), "", "and asks the window for nothing")

-- Exactly the settings Wildly saves have a control: none for a setting the
-- recipe has and Wildly doesn't, and nothing saved left without one.
local controls = {}
for key in pairs(O.controls) do controls[#controls + 1] = key end
table.sort(controls)
local stored = {}
for key in pairs(TC.STORED) do stored[#stored + 1] = key end
table.sort(stored)
H.eq(table.concat(controls, ","), table.concat(stored, ","), "a control for each setting Wildly saves")
local saves = {}
for key in pairs(TC.DEFAULTS) do saves[key] = true end
for key in pairs(TC.CASTING) do saves[key] = true end
for key in pairs(TC.RESTOCK) do saves[key] = true end
for key in pairs(saves) do H.eq(TC.host.Stores(key), true, "the host says it stores " .. key) end
for key in pairs(TC.STORED) do H.check(saves[key], key .. " has a default") end
WildlyDB.frameScale = 1
H.eq(TC.host.Stores("frameScale"), false, "a key left in an old file isn't one Wildly stores")
WildlyDB.frameScale = nil

local c, sheet = O.controls, page.sheet

------------------------------------------------------------
-- Checkboxes
--
-- The client toggles a checkbox before OnClick fires, so the test does too.
------------------------------------------------------------

local function tick(key, state)
    c[key]:SetChecked(state)
    local ok, why = pcall(c[key]:GetScript("OnClick"), c[key])
    H.check(ok, key .. "'s click ran: " .. tostring(why))
end

for key, effect in pairs({
    trackMark = "ForceRebuild", trackPets = "ForceRebuild",
    lockFrame = "ForceRebuild", showClickHints = "ForceRebuild",
    showSolo = "OnSoloToggle,ForceRebuild", buffDuration = "ScheduleRefresh",
    autoBuyGift = "",
}) do
    local now = WildlyDB[key]
    H.eq(c[key]:GetChecked(), now, key .. "'s box shows the saved value")
    for _, state in ipairs({ not now, now }) do
        tick(key, state)
        H.eq(WildlyDB[key], state, key .. " follows its box to " .. tostring(state))
        H.eq(written(), key, "through Wildly_SetConfig, and nothing else is written")
        H.eq(asked(), effect, key .. " asks the window for what it needs")
    end
end
tick("showSolo", true)
H.eq(calls[1].args[1], true, "ticking solo tells the window to show")
asked() written()

------------------------------------------------------------
-- Dropdowns
------------------------------------------------------------

local function choose(key, text, value, effect)
    H.check(WoW.pick(c[key], text), key .. " offers: " .. text)
    H.eq(WildlyDB[key], value, "which saves " .. value)
    local _, selected = WoW.choices(c[key])
    H.eq(selected, text, "and shows as the one chosen")
    H.eq(asked(), effect, "and asks the window for what it needs")
end

local _, first = WoW.choices(c.thornsMode)
H.eq(first, "Automatic: tanks when assigned, otherwise yourself", "Thorns shows the saved mode")
H.eq(#WoW.choices(c.thornsMode), 5, "of the recipe's five")
choose("thornsMode", "Tanks only", "tanks", "ForceRebuild")
choose("thornsMode", "Yourself", "self", "ForceRebuild")
choose("thornsMode", "Everyone", "everyone", "ForceRebuild")
choose("thornsMode", "Disabled", "disabled", "ForceRebuild")
H.eq(Wildly_IsBuffEnabled("thorns"), false, "'Disabled' drops the Thorns row")
choose("thornsMode", first, "default", "ForceRebuild")

H.eq(#WoW.choices(c.popoverSide), 3, "three popover sides")
choose("popoverSide", "Always on the left", "left", "ForceRebuild")
choose("popoverSide", "Always on the right", "right", "ForceRebuild")
choose("popoverSide", "Automatic: wherever there is room", "auto", "ForceRebuild")

-- The left click: the count shows only where it is used, and the recast box
-- not where no group buff is cast.
local function visible(control) return control:GetParent():IsShown() end
H.eq(#WoW.choices(c.groupMode), 3, "three ways to use the group buff")
H.eq(visible(c.groupMinCount), false, "no count while the group buff is preferred")
H.eq(visible(c.buffDuration), true, "with the recast box")
choose("groupMode", "Group buff at a set minimum", "min", "ScheduleRefresh")
H.eq(visible(c.groupMinCount), true, "the minimum shows its count")
H.eq(visible(c.buffDuration), true, "and the recast box")
choose("groupMode", "Single buffs only", "never", "ScheduleRefresh")
H.eq(visible(c.groupMinCount), false, "single buffs only: no count")
H.eq(visible(c.buffDuration), false, "and nothing to recast")
choose("groupMode", "Prefer the group buff", "always", "ScheduleRefresh")
written()

------------------------------------------------------------
-- Sliders
------------------------------------------------------------

c.frameAlpha.Slider:SetValue(0.5)
H.eq(WildlyDB.frameAlpha, 0.5, "the opacity slider saves")
H.eq(written(), "frameAlpha", "through Wildly_SetConfig")
H.eq(asked(), "ApplyAlpha", "and applies to the window, with no rebuild")
c.frameAlpha.Slider:SetValue(0.73)
H.eq(string.format("%.4f", WildlyDB.frameAlpha), "0.7500", "an in-between value is snapped to the 5% step")
c.frameAlpha.Slider:SetValue(1.0)
H.eq(WildlyDB.frameAlpha, 1.0, "up to full opacity")
c.groupMinCount.Slider:SetValue(7.2)
H.eq(WildlyDB.groupMinCount, 7, "the minimum saves whole members")
H.check(TC.CASTING.groupMinCount.valid(WildlyDB.groupMinCount), "which login keeps")
c.groupMinCount.Slider:SetValue(40)
H.eq(WildlyDB.groupMinCount, 40, "up to a full raid")
asked() written()

-- Showing the page again re-reads what is saved and writes nothing, the
-- default opacity (0.96, between two steps) included.
page:Hide()
WildlyDB.frameAlpha, WildlyDB.trackMark, WildlyDB.groupMode = 0.96, false, "min"
page:Show()
WoW.flushTimers()
H.eq(c.trackMark:GetChecked(), false, "shown again: the box follows the saved value")
H.eq(visible(c.groupMinCount), true, "and so do the rows")
H.eq(WildlyDB.frameAlpha, 0.96, "a saved opacity between two steps isn't rounded")
H.eq(written(), "", "and nothing is written")
WildlyDB.trackMark, WildlyDB.groupMode = true, "always"

------------------------------------------------------------
-- What the page says
------------------------------------------------------------

H.eq(sheet.rows.mark.name:GetText(), "Mark of the Wild", "the sheet names Mark")
H.eq(sheet.rows.mark.sub:GetText(), "Gift of the Wild", "and its group form")
H.check(sheet.petNote:GetText():find("Mark of the Wild", 1, true) ~= nil,
    "and says which pets Mark skips: " .. sheet.petNote:GetText())

------------------------------------------------------------
-- Without Wildly.lua's hooks at all
--
-- The config must not depend on the host having loaded: if Wildly.lua failed,
-- each hook is looked up guarded, so a missing one is skipped, not an error.
------------------------------------------------------------

for _, name in ipairs(HOOKS) do _G[name] = nil end
for key in pairs({ trackMark = 1, showSolo = 1, buffDuration = 1 }) do tick(key, true) end
H.check(pcall(WoW.pick, c.thornsMode, "Tanks only"), "the dropdowns run with no host loaded")
H.check(pcall(c.frameAlpha.Slider.SetValue, c.frameAlpha.Slider, 0.6), "and the slider")
H.eq(WildlyDB.thornsMode, "tanks", "and settings still save")
for name, fn in pairs(realHooks) do _G[name] = fn end

------------------------------------------------------------
-- Opening it, and before any text has been measured
------------------------------------------------------------

H.check(pcall(Wildly_OpenConfig), "Wildly_OpenConfig runs")
H.eq(WoW.settingsOpenedTo, 42, "and opens the registered category")

page:Hide()
WoW.zeroHeights = true
H.check(pcall(page.Show, page), "the page lays out when no text has been measured yet")
WoW.zeroHeights = false

Wildly_OnConfigChanged = realHook

H.done("test_options")
