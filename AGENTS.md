# Wildly Agent Instructions

Trust these instructions. Search the codebase only when information here is incomplete, stale, or
appears incorrect.

## Review policy

Use `$wow-addon-review` as the shared source of truth for review routing, committed-diff scope,
client/API evidence handling, validation, finding format, and merge-readiness verdicts.

Repository-specific additions:

- Post every pull-request review and follow-up review on the PR, then link the posted review in the
  final response.
- Reviews run from `C:\Projects\WoW\Wildly`. PR numbers overlap with Priestly and LibGroupBuffs, so name
  the repository explicitly when reviewing from elsewhere (`gh pr diff 3 -R Spotnick2/Wildly`).
- Wildly keeps **no build constant** (#68). Check API names against the newest
  `C:/Projects/WoW/References/Forever/api/forever-api-<version>.<build>.md`. A new build with the same Interface is
  a diff checked centrally; only an Interface bump is a full re-check (SavedVariables, "At an
  Interface bump"). Runtime measurements for this client
  live in `C:\Projects\WoW\Priestly\docs\FOREVER-PROBE.md` (and Wildly's own `docs/` once it has
  measured something Druid-specific); addon-agnostic Forever findings live in
  `C:/Projects/WoW/References/Docs/PORTING-TBC-TO-FOREVER.md`.

## What This Repository Is

Wildly Forever is a World of Warcraft addon for **WoW: Forever 1.60.1** (Interface `16001`). It is
PallyPower-style Druid buff management for **Mark of the Wild / Gift of the Wild** and **Thorns**
across party and raid members.

Out of scope: general Druid utility (Innervate, Rebirth, cures, forms, HoTs). Keep it a buff
maintenance tool.

**TBC Classic Anniversary is no longer supported.** The last TBC code is the history before the
Forever port (Interface 20505). Do not add flavor branching for it.

Forever is *Vanilla content running on Blizzard's Retail (Mainline) codebase*: content assumptions
are Vanilla, API assumptions are Retail. Read `C:\Projects\WoW\References\Docs\PORTING-TBC-TO-FOREVER.md`
before touching an unfamiliar API.

Wildly is one of three thin hosts on **[LibGroupBuffs-1.0](https://github.com/Spotnick2/LibGroupBuffs)**
(with Priestly and Magely), in a family that Buffy leads. **Who owns what is decided in Buffy's
[`docs/FAMILY.md`](https://github.com/Spotnick2/Buffy/blob/main/docs/FAMILY.md)**: see
Architecture, "Who owns what". A Druid rule starts in Buffy, not in a sibling standalone.

There is no build system, compiler or package manager. CurseForge's packager handles releases.

## Port status

The port lands in slices, one issue and PR each:

1. **Foundation** — TOC, `WildlyCompat.lua`, `.pkgmeta` externals, tests, deploy, CI, this file.
2. **Config** — `WildlyConfig.lua` on the library's Settings write path, Priestly's panel shape.
3. **Host** — `Wildly.lua` becomes DEFS + engine + window + footer + events; the hand-built TBC
   window is deleted, not ported.
4. **Thorns** — the `membersFor` filter for its five modes.
5. **In-game pass and release.**

Slices 1 to 4 are done and **v1.0.0 is the first Forever release** (slice 5). The in-game pass
had no Druid available, so it was handed to players and testers, and the release notes say so:
**no Wildly build has been verified in game yet.** The checks since are solo, out-of-combat smoke
checks on 70959 and 71346 (`docs/IN-GAME.md`). The unmeasured items below and the rest of the in-game
checklist under Validation are the open work. Record what is measured in `docs/`, and delete this
section once a pass has been done.

`H.NOT_YET_PORTED` in `tests/harness.lua` is empty. It stays, with the check in `test_bridge`, until
this section is deleted. Update this section as slices land, and delete it when the port is done.

## Repository Layout

- `Wildly.toc` — addon manifest: interface version, saved variables, load order.
- `WildlyCompat.lua` — the bridge to the shared library: asks it for Wildly's instance
  (`pcall(lib.New, lib, { owner, report, needs = NEEDS_MINOR })`, since r26) and exposes it as
  `Wildly.GB`, with `Wildly.API = GB.API` and `Wildly.RegisterEvents`. It holds Wildly's one
  reporter for everything the library says (rejected events, the settings checks), and words a
  refusal for the player by `lib:Refusal`'s code (r28), never by the error's text. No API code
  lives here.
- `Family/Family.lua`, `Family/Druid.lua` — **Buffy's** Druid recipe, a byte-for-byte copy at the
  Buffy commit `family.pin` names (#75): `DEFS`, who each row covers (the Thorns modes, tanks,
  pets), the Gift reagent footer, the spec icon and colours, what a valid Thorns mode is and when
  a buff is on. **Never edit them here**; see "Who owns what".
- `Family/Settings.lua`, `Family/ClassSheet.lua` — Buffy's too (#93): the options widgets, and the
  class sheet built from the recipe's data. Same rule.
- `family.pin` — that Buffy commit and the files copied, written by Buffy's export script. Not
  packaged.
- `WildlyFamily.lua` — the adapter: builds the host the recipe and the options page read and write
  settings through (`WildlyDB`, live; `ns.familyHost`) and calls the recipe once, into the addon's
  private table (`ns.druid`), never a global.
- `WildlyConfig.lua` — `WildlyDB`'s defaults and every write to it, the repairs at login, exported
  config helpers, and the options page: the shared sheet, then Wildly's own rows.
- `Wildly.lua` — the engine and the window built from the recipe, the title and chat text, event
  handling, slash commands and the test seam. Everything else is LibGroupBuffs
  (one runtime file since r26, `LibGroupBuffs.lua`): the buff logic (aura cache, roster, stats,
  targeting, click mapping, `UNIT_AURA` filtering) and the window (rows, popover, secure
  buttons, dragging, ticker, what combat defers), drawn with LibGlass-1.0's glass. A change to
  how buffs are read, targeted or drawn belongs in the library, not here.
- `tests/` — Lua 5.1 unit tests, no game client. See `tests/README.md`.
- `Tools/deploy.ps1` — deploy to the local Forever AddOns folder: Wildly's files as the TOC lists
  them, `Family/` included (a file the TOC names but the repository lacks stops it before anything
  is copied, and a file it no longer names is removed), and both libraries (LibGlass by its own
  `Tools/deploy.ps1`, first), each at its `.pkgmeta` pin by default.
- `.github/workflows/package-check.yml` — tests against the pinned libraries, `Family/` checked
  against Buffy at `family.pin`, a dry-run package, and Buffy's validator on the zip: exactly the
  addon (its TOC and files the commit's) and both libraries at their pins. On a tag it then
  publishes that zip as a GitHub Release and on Wago Addons (see Releasing).
- `tests/release_files.sh` — the tag's release notes and `release.json`, for those two jobs.
- `tests/check_package.py` — Buffy's package validator, copied unchanged from Buffy (Buffy #88,
  #82): is a zip (or folder) exactly the addon at a ref plus its pinned libraries? CI runs it on
  the BigWigs zip, and Releasing step 4 on CurseForge's. Never edit it here; a fix goes to Buffy
  and is copied again. `tests/package.txt` lists what Wildly ships beyond its TOC's files: nothing.
- `.pkgmeta`, `README.md`, `CHANGELOG.md`, `LICENSE` — packaging and user-facing material.

**Two embedded libraries, side by side: LibGlass-1.0 and LibGroupBuffs-1.0.** LibGroupBuffs draws
its window with LibGlass's glass but does not embed it (the packager does not fetch an external's
own externals), so Wildly declares both. Neither is ever committed here — `Libs/` is git-ignored:

- **Release:** `.pkgmeta` `externals` embeds them at `Libs/LibGlass-1.0` and
  `Libs/LibGroupBuffs-1.0`, each **pinned to a tag** (`r<MINOR>`), so a release cannot change
  underneath its own source. A `commit:` pin (a full SHA) is accepted while piloting an untagged
  library release, and goes back to a tag before Wildly releases. **No comment on a value line**:
  the packager's YAML reader keeps it as part of the ref.
- **Development:** check both out **next to this repository**, as `../LibGlass` and
  `../LibGroupBuffs`. `tests/run.ps1` reads them from there (or from `-LibGlass` /
  `$env:LIBGLASS` and `-Library` / `$env:LIBGROUPBUFFS`), warns when a checkout is not at its
  `.pkgmeta` pin (`tests/pins.ps1`), and fails loudly if one is missing. There is no vendored
  fallback.
- **Deploy:** `Tools/deploy.ps1` takes each library **at its `.pkgmeta` pin** by default, a clean
  cached copy from the shared `Use-LibAt.ps1`, never the sibling checkout, which another session
  may have left on any branch (#74). A `$env:LIBGLASS` / `$env:LIBGROUPBUFFS` already set wins
  (`Use-LibAt.ps1 -Lib LibGlass -PR <n> -Deploy`), and so do `-LibGlass` / `-Library`. If a pin
  can't be resolved, nothing is deployed. `-SiblingLibs` deploys the sibling checkouts (or those
  variables), for trying library work in game; a checkout off its pin is then a warning.
- **CI** fetches each at its pin with `tests/fetch_external.sh`, not the libraries' `main`.

Every reader of a pin asks for it **by path**, through `tests/pkgmeta.lua`: with two externals the
first `tag:` in the file is LibGlass's. `NEEDS_MINOR` in `WildlyCompat.lua` must equal
LibGroupBuffs' pin; `tests/test_manifest.lua` checks the TOC paths, the externals keys, the pins,
the floor and both ignore lists agree.

**Bump a pin only in a release made anyway.** At an older pin Wildly keeps working, because the
newest copy any addon loads serves the older surface too; a pin bump is not a reason to release.

### A gap in a library seam

The seams were designed from Priestly alone, so Wildly will find gaps (r11's `popDivider`
appearance key was the first). **Never fork or patch the library from here.** Fix it in
`C:\Projects\WoW\LibGroupBuffs`, following that repository's `AGENTS.md`: issue, branch, PR, `MINOR`
raised in every runtime file, the previous tag's files added as test fixtures, Priestly's suite run
against the working copy, merge, tag `r<MINOR>`. Then bump the pin here: `tag:` in `.pkgmeta` and
`NEEDS_MINOR` in `WildlyCompat.lua`, in a Wildly PR. A need found in LibGlass goes on its issue
tracker the same way; never edit `C:\Projects\WoW\LibGroupBuffs` or `C:\Projects\WoW\LibGlass` from a
Wildly session.

## Architecture

### Who owns what (Buffy's `docs/FAMILY.md`)

The ownership decision for Buffy, Priestly, Magely, Wildly and LibGroupBuffs is Buffy's
[`docs/FAMILY.md`](https://github.com/Spotnick2/Buffy/blob/main/docs/FAMILY.md) (Spotnick2/Buffy#85,
merged in Spotnick2/Buffy#90). In short:

- **LibGroupBuffs** owns the engine and the window: aura reads, targeting mechanics, secure clicks,
  popovers, visibility, the settings write mechanics. Nothing class-specific.
- **Buffy** owns the class rules, in its `Family/` folder: for Druid, `DEFS`, the defaults, the
  Thorns modes and tank list, the pet rules, the Gift reagents and the spec appearance.
- **Wildly** owns its product: the TOC, its identity, `/wildly`, `WildlyDB` (per character) and
  every write to it, its migrations, the options panel and every line of chat text.

So a Druid rule is changed in Buffy first, and a fix found here is filed on Buffy or made there
first. Wildly picks it up through its own pin, in its own PR.

**Since #75, `Family/` is Buffy's** (since #93, the options page's shared half too). Its files are a
byte-for-byte copy of Buffy's at the commit `family.pin` names. CI's `tests/verify_family.sh`
(Buffy's checker, exported with them) fails on a missing, extra or edited file, or a commit that
isn't on Buffy's `main`. `.gitattributes` stores them with LF, because the check compares git
blobs. **Never edit `Family/` here.** To take a newer recipe:
1. From Buffy's checkout: `bash Tools/family/export.sh ../Wildly DRUID --settings`. It rewrites
   `Family/`, `family.pin` and `tests/verify_family.sh`, and commits nothing. Without `--settings`
   it removes `Settings.lua` and `ClassSheet.lua`, and Wildly doesn't start.
2. Run the suite. `tests/test_family.lua` holds Wildly to what its players see: its defaults
   equal to the recipe's for the keys `WildlyDB` stores, and a scripted session over five
   `WildlyDB` fixtures giving exactly `tests/family_parity_5ab01d3.txt`, recorded on Wildly
   before #75. A difference there is a change players will see: check it, and record the new
   text only with the reason in the PR.
3. One Wildly PR: the pin bump and whatever the adapter needs.
4. Say so on the Buffy issue the family manifest names for each shared behaviour the new pin adopts
   or changes.

**The family manifest is Buffy's** (#106): its `Tools/family/manifest.json` records which shared
behaviours Wildly has adopted, the exceptions (`n/a`, `excluded`) and the in-game checks. Buffy's
Family drift report compares `family.pin` with it. A merged adoption or an exception is recorded
there by a Buffy PR, never in this repository. The procedure is in Buffy's `docs/FAMILY.md`, "The
family manifest".

The adapter, `WildlyFamily.lua`, gives the recipe a host: `Get` reads `WildlyDB` live (nil before
it exists, and the recipe applies its own fallbacks), `IsBuffEnabled` is `Wildly_IsBuffEnabled`,
and `API` is `Wildly.API`. For the options page it adds `SetConfig` (the whole write: the saved value,
then what the window needs for that key, `ns.ApplySetting`), `Stores` (Wildly's written-out list of
the keys it saves, `STORED`: a key not in it gets no control), and the page's title, scope and icon.
A new setting goes into `STORED` and into `DEFAULTS`, `CASTING` or `RESTOCK`; `tests/test_options.lua` holds
them together. It refuses a recipe interface (`ns.family.API`) other than the one it
was written for, or a missing settings file, restock planner, aura rule or `F.ReagentFree`, says so once in chat, and
`WildlyConfig.lua` and `Wildly.lua` then stop at their first line, as they do for a missing library.
`ns.auraAction` is Buffy's `F.AuraAction` for this host (#104): on `UNIT_AURA`, `Wildly.lua` asks the
engine first, then refreshes only on `"refresh"`. The Druid recipe has no aura reopen, so `"latch"`
and `"reopen"` can't come back; one that gains it needs both handled (Buffy's `docs/FAMILY.md`, "Host
events"). The recipe has more defaults than Wildly (Buffy's
`growDirection`, `showReagents`, `frameScale`). `WildlyDB` stores
none of them, and `DEFAULTS` stays Wildly's own list.

**Vendor restocking (#50)** is split as Buffy's `docs/FAMILY.md` says. The recipe's `C.restock` names
the reagent for the Gift rank known and the two settings' keys, `F.PlanRestock` decides how many and in
which calls, and LibGroupBuffs r49 reads the facts (unknown gold or bag room is nil, and buys
nothing). It buys only for a confirmed rank: the spellbook's text gives a number, and the highest
Gift rank known by spell ID is the same. The footer keeps the library's answer, since it spends
nothing. `Wildly.lua` ("A vendor visit") asks on `MERCHANT_SHOW`, makes the calls, and keeps one
record per item until it has arrived or 10 s have passed: that record is what stops a second visit
buying twice. It is a copy of Buffy's buyer, so a fix to either goes to both. **While Buffy is
loaded, Wildly buys nothing, even with Buffy's restocking off** (owner, Buffy#130):
`Wildly.BuffyLoaded()`, asked at the vendor because either addon can load first. Only an exact
`false` from the client buys; an error, nil or anything else counts as loaded.

Load order from `Wildly.toc`:

1. `Libs\LibGlass-1.0\LibGlass-1.0.xml` — LibStub, then LibGlass. First, because `lib:New`
   refuses while LibGlass is missing or half-loaded.
2. `Libs\LibGroupBuffs-1.0\LibGroupBuffs-1.0.xml` — LibStub, then `LibGroupBuffs.lua`.
3. `WildlyCompat.lua` — asks `lib:New` for Wildly's instance, and on a refusal says in chat what
   the player can do about it, by `lib:Refusal`'s code: another addon's copy that did not finish
   loading (how to see which, with `/console scriptErrors 1`, not a reinstall that would change
   nothing), LibGlass missing (reinstall Wildly) or half-loaded (as the first), or a copy below the
   floor (both versions named, since nothing crashed). Anything else `New` throws, and a code this
   build does not know, is "failed to load completely". `New`'s own text goes only into the
   developers' `error()`, as `lib:New said: …`. `WildlyFamily.lua`, `WildlyConfig.lua` and
   `Wildly.lua` return early when `Wildly.API` is nil, so a broken library is one message, not a
   cascade.
4. `Family/Family.lua` — Buffy's: creates `ns.family` (the recipe interface, `API = 1`) in the
   private table the client gives each of Wildly's files.
5. `Family/Druid.lua` — Buffy's: registers the Druid recipe there, as a factory.
6. `Family/Settings.lua`, `Family/ClassSheet.lua` — Buffy's: `F.Settings` and `F.ClassSheet`, the
   options widgets and the class sheet, as factories too.
7. `WildlyFamily.lua` — calls the recipe with Wildly's host, into `ns.druid`.
8. `WildlyConfig.lua` — `WildlyDB` defaults, the settings object, the options page and the
   `Wildly_*` config helpers.
9. `Wildly.lua` — the host.

The TOC gives the `Family/` paths with `/`: the client reads either, and the tests, the deploy and
CI's package check take the TOC's paths as they are.

Constructors go through the instance and are dot-called: `Wildly.GB.Engine(host)`,
`Wildly.GB.UI(host)`, `Wildly.GB.Visibility(spec)`, `Wildly.GB.Settings(spec)`, with `owner` and
`report` filled in by the instance; pass neither. What the library says arrives at one reporter in
`WildlyCompat.lua`. Rejected events (`kind == "events"`) are recorded in `Wildly.eventFailures`
before anything is printed, so the record exists with no chat frame. Each other kind's rewording
lives with the file that owns it, in `Wildly.reportFilters` (`settingsLoaded`, in
`WildlyConfig.lua`); a filter returns the text to print, or nil to stay quiet. There is no
`newBuild` filter: LibGroupBuffs r40 never sends that kind, and Wildly says nothing about the build.

**The class gate (#108):** `PLAYER_LOGIN` is the only event registered at file load, on `WildlyEvents`
and `WildlyConfigEvents`. A druid's login registers the rest (`RegisterGameplayEvents`, the refusal
frame's included, and `PLAYER_ENTERING_WORLD` for the settings), so another class is never called
for an aura, a cast or a bag change. Never register one at file scope. `tests/test_class_gate.lua`
names every event: a new one goes in its list.

`Wildly.lua` exposes, for the config: `Wildly_ScheduleRefresh`, `Wildly_ForceRebuild` (does
nothing in combat; the library rebuilds a visible window at combat end), `Wildly_OnSoloToggle`,
It no longer decides **when** the window opens. That is `lib.Visibility` (LibGroupBuffs r24):
Wildly builds one `vis` with its class, solo setting and saved `visible`, and its events report what
happened — `vis:Login()`, `ReadyCheck()`, `GroupJoined()`, `RosterChanged()`, `SoloToggled(on)`,
`ContentChanged()`. **Do not add a window-policy branch to `Wildly.lua`.** This used to live here, in
Priestly and in the third addon as three copies, and every defect they produced was one found in a
single addon and left standing in the other two (LibGroupBuffs#22 lists them). `ContentChanged` is
one method for every source — a setting, a spell learned, a tank appearing, zoning — because
splitting it is what grew the copies.

What stays Wildly's is whether a notification is worth making at all: the class it is for, and invalidating its
own caches before it reports — `ForgetTanks()` runs before `vis:RosterChanged()` and before the
role change is reported, because the library reads the roster to decide. The Gift rank and spec
icon are read from the spellbook when spells change, never per rebuild. Its test seam is
`Wildly._test`.

`WildlyConfig.lua` exposes: `Wildly_EnsureDefaults`, `Wildly_ShowSolo`, `Wildly_TrackPets`,
`Wildly_IsBuffEnabled` (`"thorns"` is false in the `disabled` mode), `Wildly_GetThornsMode`,
`Wildly_GetFrameAlpha`, `Wildly_FrameLocked`, `Wildly_ShowClickHints`, `Wildly_PopoverSide`,
`Wildly_BuffDuration` and `Wildly_GroupMin` (the window's `buffDuration` and `groupMin`),
`Wildly_LearnDuration` / `Wildly_GetLearnedDuration` (for the engine's duration seams),
`Wildly_OpenConfig`, the write path `Wildly_SetConfig(key, value)` and its hook
`Wildly_OnConfigChanged(key)` (empty today; the one place a migration or the SavedVariables fix
lands), and `Wildly_HandleEnteringWorld`, which its own event frame calls. It calls, guarded, the hooks `Wildly.lua` defines: `Wildly_ForceRebuild`,
`Wildly_OnSoloToggle`, `Wildly_ApplyAlpha`, `Wildly_ScheduleRefresh`. On any class but Druid its event frame does nothing:
no options page, no `WildlyDB`, no chat notices; the accessors all cope with `WildlyDB` being nil.
`EnsureDefaults` reports every key it seeds or repairs through `settings:Changed`, and reading a
learned duration never writes (another Interface's table is replaced only by the next learn).

Current `WildlyDB` keys: `trackMark`, `thornsMode`, `showSolo`, `trackPets`, `frameAlpha`,
`popoverSide`, `lockFrame`, `showClickHints` (all in `DEFAULTS`), `buffDuration`, `groupMode`,
`groupMinCount` (in `CASTING`, each repaired at login: settings of the library's window, so not among
the recipe's defaults; stored as Buffy stores them), `learnedDurations` (keyed by
**spell name**, in a table stamped with the client's **Interface**, `GetBuildInfo()`'s 4th value:
kept across builds, reset at an Interface bump, #68), `visible` and `pos` (the window's own state,
never defaulted), and `svLoadCheck` (never in `DEFAULTS`). `WildlySVCheck` holds only its own
`svLoadCheck`; the `seenBuild` v1.1.2's development copy wrote there is removed by
`EnsureDefaults`. A `learnedDurations` from v1.1.2 or earlier is stamped `build` instead, so it
answers nothing and the first learn replaces it, once. There is no TBC migration: this is a
separate install with its own `WTF` folder, so a TBC `WildlyDB` never reaches this client.

### Buff definitions

`DEFS` are ID-based, the library's format: `id`, `snglID`, optional `grpID`, enUS `sngl` / `grp`
fallbacks, `fallbackIcon`, a `duration` seed. Names are resolved from IDs at runtime by
`engine:RefreshSpells()`, never the reverse.

| id | snglID | grpID | Notes |
|---|---|---|---|
| `mark` | 1126 Mark of the Wild | 21849 Gift of the Wild | Left-click Gift when known, else Mark. |
| `thorns` | 467 Thorns | — | No group form, so both clicks cast Thorns. |

The TBC flags `always`, `needsKnown`, `optional` and `leftUsesSingle` are **gone**. Availability is
the engine's (a row exists only for a spell the Druid knows), and a def with no `grpID` casts the
single spell on both clicks, which is what `leftUsesSingle` did.

### Thorns and `membersFor`

Thorns is why the library has `membersFor(def, members)`. It returns the members one buff's row
covers; the UI calls it **once per row** and uses that list for the stats, target, popover and
clicks, so they cannot disagree. An empty list means no row. Modes, from `WildlyDB.thornsMode`:

| Mode | Members |
|---|---|
| `default` | the group's tanks; yourself if it has none (or you are solo) |
| `tanks` | tanks only |
| `self` | yourself only |
| `everyone` | every player, plus pets when Track pets is enabled |
| `disabled` | no row: `isBuffEnabled("thorns")` is false |

`MembersFor` excludes hunter/warlock pets from Mark, retaining other pet types. A tank is
`UnitGroupRolesAssigned(unit) == "TANK"` or the raid's `MAINTANK`, collected once into a set of
unit tokens and forgotten on roster and role events (`PLAYER_ROLES_ASSIGNED`,
`ROLE_CHANGED_INFORM`). Whether the group "has tanks" is decided over the whole group, not per
subgroup. Pets are recognised by the engine's own tag - a member `class` of `PET` or `PET_<class>` -
and covered only in everyone mode with Track pets enabled.

Two traps the TBC code fell into, which the filter must not repeat:

- **"Is this me?" is `UnitIsUnit(m.unit, "player")`, never `m.unit == "player"`.** In a raid the
  roster names you `raidN`.
- **Never match a raid member by name.** Forever characters have surnames, and `UnitName` returns
  only the first name for anyone but the player. The main-tank role comes from
  `GetRaidRosterInfo(i)` and belongs to the unit `"raid"..i` — match by index.

Not measured yet. Wildly has shipped with these since v1.0.0, so they don't hold up a release.
Restocking, which came later, buys nothing on a Gift rank it can't confirm:

- Whether the spec-icon spells resolve (Moonkin Form 24858, Swiftmend 18562, Leader of the Pack
  17007), and whether the spellbook's rank subtext for Gift of the Wild reads `Rank 1` / `Rank 2`,
  which is what picks the reagent (`API.GetSpellRank`).
- Whether `GetNumGroupMembers()` already counts the group at `PLAYER_LOGIN`. `Wildly.lua` treats a
  0-to-n roster change within `ROSTER_SETTLE_SECONDS` (5) of login as the roster arriving, not a
  join, so it cannot undo a close; the number is a guess until measured.
- Whether `UnitGroupRolesAssigned` returns anything but `"NONE"` on this client (there is no LFG).
  If not, a party has no tanks and `default` covers only you there. Also which of
  `PLAYER_ROLES_ASSIGNED` / `ROLE_CHANGED_INFORM` fires on a role change.
- `GetRaidRosterInfo`'s return shape. It is only in the dump's undocumented globals; the stub
  models the Retail tuple (role 10th). `UnitIsUnit` and `UnitGroupRolesAssigned` are declared in
  the dump.

### Reagents

`footerItems()` shows the Gift of the Wild reagent for the rank the Druid knows, read with
`API.GetSpellRank`: rank 1 **Wild Berries** (17021), rank 2 **Wild Thornroot** (17026). Wild
Quillvine (22148) is TBC's rank 3 at level 70 and cannot exist at Forever's cap of 60; it is
deliberately not listed, and an unrecognised rank shows no reagent rather than a guess.

**None left (#116):** the recipe's `groupReagentCount` goes to the window as it is. Exactly 0 makes
the left click cast Mark; `nil` (a rank that isn't confirmed the way restocking confirms it, no Gift,
or Reagent Economy) changes nothing. `BAG_UPDATE` must call `ui:RefreshFooter()` directly, so a pull
right after the last reagent inherits Mark, and so must `PLAYER_REGEN_ENABLED` right after
`ui:OnCombatEnd()`, whose rebuild comes 0.2 s later: a second pull may come first.
The recipe picks which reagent to count in `C.refresh` (`SPELLS_CHANGED`), never while the window
rebuilds: finding the Gift rank walks the spellbook.

### Appearance

Wildly's orange border, header line, popover border and divider (`#ff7c0a` family) and its spec
icon go through the UI's `appearance()` host callback. Never fork the library's window code for a
colour: if a colour has no key, that is a library gap (see above). The glass itself is LibGlass's,
and any colour handed to a glass bar's `SetStatusBarColor` must be **plain** numbers, never a value
read from the client that may be secret.

The talent-tab scan is gone on this client (`GetNumTalentTabs` / `GetTalentTabInfo` do not exist),
so the spec icon comes from known spells, by ID: Moonkin Form (24858) → Balance, Swiftmend
(18562) → Restoration, Leader of the Pack (17007) → Feral, else the Druid class icon. Tree of Life
and Mangle are TBC spells.

## SavedVariables

`WildlyDB` is **per character**; `WildlySVCheck` is account-wide and holds only the library's
`svLoadCheck` marker, so the addon can tell when account-wide storage is fixed. Same as Priestly.

**SavedVariables load back on 1.60.1.70009, the installed build — and did not on 69913 or
69977.** Through 69977 nothing loaded back, per-character included (Priestly's `AGENTS.md` and
`docs/FOREVER-PROBE.md` section 11). 70009 fixed it, measured by two addons on two accounts across a
full exit (shared notes, `PORTING-TBC-TO-FOREVER.md` section 0). CVars have not been re-measured on
70009. The last check in game was on 71346 (2026-12-10, `docs/IN-GAME.md`), on Buffy's Druid
recipe with Buffy loaded beside it: Wildly loaded with no error, read Mark and Thorns live, and
moved its duration cache from the old build stamp to the Interface, with no `seenBuild` (the cache's reuse on a later build is unit-tested only). Before it, the owner's Druid
smoke check on 70959 (2026-11-18, #57) saw the Mark row cast, solo and out of combat. Combat,
groups, the Thorns modes in game and persistence across a full exit were checked in neither. The last full re-measure (`/pprobe` in a fight, the full-exit
SavedVariables check) was 70009, and Wildly itself has not been re-probed. So treat persistence as
working but keep the addon survivable if a later patch breaks it again: the library's
`svLoadCheck` marker is what catches a regression. The shared stub at r55 still models 70338, so
`CLIENT` in `tests/test_config_seam.lua` stays 70338 until the pin moves to a library release
that models a newer client.

**No build is recorded or announced (#68, the root CLAUDE.md's rule).** Blizzard ships a build
twice a week or more, all on Interface 16001. A new build with the same Interface is dumped and
diffed centrally, and Wildly gets an issue only if it uses a name the diff removed or changed.
There is no build constant to bump, no login notice, and nothing about the build in
SavedVariables (the load-check marker's build is how the library proves a restart, not a record
of a check).

**At an Interface bump** (a new `## Interface:` for the TOC), the full re-check:
1. The API dump for the new Interface, against the last one Wildly was checked on: every name in
   `Wildly.lua`, `WildlyConfig.lua` and `WildlyCompat.lua`, and the library's own check of its names.
2. `## Interface:` in `Wildly.toc`, `tests/test_manifest.lua`, and `tests/kit.pin`'s `build=`
   moved to a kit build with that Interface's data.
3. In game on a Druid: the smoke check in `docs/IN-GAME.md` (load, the window reads Mark and
   Thorns, a row casts), then in combat and in a group, which 70959's check didn't cover.
4. Persistence across a **full exit**: `pos` (it defaults to nil) survives a relaunch.
5. The learned durations relearn once (the table is stamped with the old Interface); nothing to do.
Record what was measured in `docs/IN-GAME.md` with its build.

- **Never verify persistence by reading the SV file or diffing it against `.bak`.** It always
  looks populated because `EnsureDefaults` rewrites every default each session. Count launches
  inside the addon, or check a key that defaults to nil (`pos`).
- **Never with `/reload` alone.** `/reload` keeps the client process alive and can only prove
  something is broken. Confirm with a **full exit and relaunch**.
- **Every write to `WildlyDB` or `WildlySVCheck` goes through the settings write path**
  (`Wildly_SetConfig`, built on the library's `Settings.New`), except inside
  `-- config-owner: begin/end` regions in `WildlyConfig.lua` (three: the saved-table accessors,
  `EnsureDefaults`, the learned-duration cache). `tests/test_config_seam.lua` scans every ported
  file with the library's `tests/config_scan.lua` and pins the region count. Owner code that
  writes through a local alias reports it with `settings:Changed(key)`: the scan cannot see an
  alias.
- **`svLoadCheck` must never be in `DEFAULTS`**: it detects Blizzard's fix by being written every
  session and never defaulted.

## WoW API And Lua Rules

- Target the **Retail/Mainline** API. `WOW_PROJECT_ID == WOW_PROJECT_MAINLINE` here.
- Keep `## Interface: 16001`. The format is `%d%02d%02d`, so 1.60.1 → 16001. `11601` is a
  transposed-digit bug you will see in the wild.
- **Never call a moved API directly.** Add it to LibGroupBuffs' `Compat.lua` and reach it through
  `Wildly.API`.
- **Never copy a library function into a local** (`local F = API.F`). `API` is shared with every
  addon that embeds the library and a newer copy upgrades it in place; a copy keeps the old
  version. Call through `API`, or wrap: `local function F(...) return API.F(...) end`. Call engine
  and ui methods (`engine:GroupStat(...)`), never a copy of them.
- Register events only through **`Wildly.RegisterEvents`**, never the library's
  `API.RegisterEvents*` or a bare `frame:RegisterEvent`. `RegisterEvent` throws on an unknown
  event name and may return `false`; the wrapper reports both in chat.
- **`C_Spell.GetSpellInfo(name)` only resolves spells the player KNOWS.** By ID it always works.
- **`UnitName(unit)` is a trap**: first name only for anyone but the player, with the surname where
  the realm used to be. Display with `API.UnitDisplayName`; key caches on `API.UnitKey` (GUID).
- **`GetInstanceInfo()` returns the continent outdoors** — gate on `instanceType ~= "none"`.
- **Auras are unreadable in combat for every unit**, and a secret value throws when compared or
  truth-tested. Never read an aura outside the engine (`API.ReadBuff`).
- `ReloadUI()` is protected — use `/reload`.
- Errors are off by default (`/console scriptErrors 1`) and stop being delivered after 100 in a
  session.
- Slash-command arguments can contain a two-word name: `^(%S+)%s+(.+)$`, never two `%S+`.
- Lua 5.1. `0` is truthy — `x or default` does not guard a numeric that can be 0.

## Content Rules (Vanilla, mid-beta)

- **Level cap is 60**, and the live beta is capped far lower. Never hardcode a cap.
- **Gift of the Wild may not be learnable yet.** Every row must work single-target only; the
  engine's `ClickSpells` falls back so the primary click is never dead.
- **Spell text and reach can differ from Vanilla.** Forever's Prayers buff the whole raid, not one
  party; whether Gift of the Wild does the same is **not yet measured**. Read the client's tooltip.
- **Durations are learned, not assumed.** `DEFS[].duration` is a seed; the engine learns the real
  value from live auras, keyed by spell name.

## Secure UI Rules

The window is LibGroupBuffs' `UI.lua`, which owns these rules; do not reimplement them here.

- **In combat the window touches nothing.** Both frames parent secure buttons, so the client
  silently refuses to hide, move, re-anchor or stop a drag on them. `ui:Close()` returns false and
  the host says the window closes when combat ends (`onCloseDeferred(ui, manual)`);
  `ui:OnCombatEnd()` on `PLAYER_REGEN_ENABLED` does what was asked. Since r27 the window's own
  closes reach `onCloseDeferred` too, with `manual` false. **Wildly speaks for both, in different
  words**, as Magely does (LibGroupBuffs#55): "The window closes when you leave combat." for the
  player's close, "Nothing to show here now: the window closes itself when you leave combat." for
  an automatic one. One line for both would print twice when the player clicks X after an
  automatic close in the same fight.
- Buttons register **both mouse edges** (`API.ClickEdges`), and **never set `typerelease`** — that
  would cast twice and burn two reagents.
- No `SecureHandler*`, `_onstate-*` or state drivers: `loadstring_untainted` is missing on this
  client.
- **Known limitation, do not try to fix it:** a roster change mid-combat can hand a wired `raid3`
  token to a different player until `PLAYER_REGEN_ENABLED`.

## Validation

Offline, on every change:

```powershell
pwsh tests\run.ps1        # luac -p + all unit tests; needs ../LibGlass, ../LibGroupBuffs, Lua 5.1's luac
```

The test scaffolding is WowTestKit (`C:\Projects\WoW\WowTestKit`; its README is the reference)
at the commit and client build `tests\kit.pin` names. `tests\run.ps1` puts that commit in
`%LOCALAPPDATA%\WowTestKit\<sha>` and hands off to the kit's runner; CI fetches it with
`tests\fetch_kit.sh`. `tests\kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap
copies: never edit them here. A kit need is an issue on the kit, worked around in
`tests\wow_stubs.lua` with a `-- WowTestKit #N:` comment meanwhile. `tests\run.ps1 -KitDev`
runs against the `..\WowTestKit` working copy instead of the pin. The kit is loaded by
LibGroupBuffs' shared stub (since r35), which reads **this** repository's `tests/kit.pin`, so
Wildly picks its own kit commit and build. `check` / `eq` / `done` are the kit's globals
(`H.check` / `H.eq` / `H.done` call them), and the kit's `print` goes to `WoW.chat`, so a test
never reports through `print`. `tests/test_methods.lua` checks every widget method the addon calls
exists in the pinned build (`Kit.checkMethods`); its floor keeps the exercise from shrinking.

The first lines name each library checkout and revision the tests ran against, and warn when one
is not at its `.pkgmeta` pin. That is normal while working on a library; it must not be so before
a release.

**Do not trust a sibling checkout to be at the pin.** Another session may have it on a branch (the
r28 work found `../LibGroupBuffs` at `r27-4`, whose stub models a different client build). To test
exactly what ships, clone both pins into a temporary folder and point the run there:

```bash
bash tests/fetch_external.sh Libs/LibGroupBuffs-1.0 "$TMP/LibGroupBuffs"   # needs lua5.1, or $LUA
bash tests/fetch_external.sh Libs/LibGlass-1.0 "$TMP/LibGlass"
pwsh tests/run.ps1 -Library "$TMP/LibGroupBuffs" -LibGlass "$TMP/LibGlass"
```

Or let the shared tool use cached copies at the pins (it sets `LIBGLASS` and `LIBGROUPBUFFS`
for the child run):

```powershell
pwsh -NoProfile -File C:\Projects\WoW\References\Tools\Use-LibAt.ps1 -Repo . -Pin -Run 'pwsh -NoProfile -File tests/run.ps1'
```

A kit pin bump is compared the same way, old pin against new: put `-Run 'pwsh -NoProfile -File
tests/kit.ps1 -Compare HEAD'` (WowTestKit's README, "Comparing two pins").

**The stub is shared.** The client surface lives in `../LibGroupBuffs/tests/wow_stubs.lua`, one
copy for Priestly, Wildly and Magely (LibGroupBuffs#21) — it was a copy here until the glass
material needed mask, slice and status-bar methods in all three at once, which is the drift a copy
was always going to cause. `tests/wow_stubs.lua` is now a thin layer holding only what is this
addon's: its default class and its own globals. A new *API* stub goes in the library, where all
three get it; a new *global* goes in the layer. Anything the source reads guarded
(`if Wildly_OpenConfig then`) must be allowed as nil, or the guard throws inside the stub instead
of exercising the branch it protects — `tests/test_bridge.lua` checks the guards against the list.

The stub is an **allowlist**: reading any global it does not define fails the run. Before stubbing a new global, confirm it exists in the
newest `C:/Projects/WoW/References/Forever/api/forever-api-<build>.md` and stub it with the client's exact
signature; never add one because a test failed. Strict globals do not cover **what a method
does**: `test_methods` proves a method exists on its widget type, not that it behaves. For anything
built on a widget method, execute it and assert what it produced.

In game — **nothing ships without this pass**:

```powershell
pwsh Tools\deploy.ps1
```
```
/console scriptErrors 1
/reload
```

`/reload` is enough, new files included (porting guide, section 5). If a new file gives "Error
loading", `/reload` again: the first one may have started before the deploy finished. Restart the
game only if that fails too (#101).

- AddOn list: enabled **and not flagged out of date**.
- `/wildly help | config | show | hide | reset | pos`; drag the frame.
- Rows appear for what the Druid actually knows; no Gift wiring when Gift is not known.
- Left and right click cast, out of combat and in combat, on yourself and a party member.
- Thorns: each mode, solo, party and raid; in a raid, "self" finds you as `raidN`; a main tank with
  a surname is found. Record what `UnitGroupRolesAssigned` and `GetRaidRosterInfo` actually return.
- Enter combat: timers count from the cache; a member never seen shows `?`, not `MISS`.
  Cast on someone while buffs are hidden: a grey timer, replaced by the first live reading. In Lower
  Blackrock Spire after Mor Grayhoof, buffs stay hidden between fights too (LibGroupBuffs#155).
- On another class: no window, no chat line, no options page, and `/wildly` answers in one line.
- Roster churn: invite/leave, reshuffle subgroups, pets — state follows the player, not the slot.
- Footer: the right reagent for the known Gift rank, and its count.
- No reagent left, in a group: the Mark row's left click casts Mark and its tooltip says why; buying
  some brings Gift back; a pull right after the last one is spent leaves Mark on the button. With the
  Reagent Economy perk (1225503) and no reagent, it still casts Gift: that the perk reads as a known
  spell isn't measured.
- A low-level member (#118): Mark and Thorns go out at a rank they can take, up to 10 levels above
  theirs (the classic rule, not measured to the level), and the left click casts Mark when only they
  miss it and one is in range. All of them out of range: Gift, for a reagent, or nothing with Skip on.
  Whether Gift lands on somebody too low for its rank isn't measured.
- Somebody dies and is revived in a fight (#118): grey number and `DEAD`, then the row's right click
  buffs them, up to twice, and goes back to its target from before the fight.
- Vendor restocking: a shortfall above the vendor's limit per purchase (20) arrives in full and is
  said once ("Restock: N more ... in your bags."), and the gold spent is the listed price of what was
  asked (auto-repair off, or it spends too); a second visit buys nothing; with Buffy loaded, Wildly
  buys nothing.
- Options panel: every control.

## Workflow

1. **Open an issue first**, with enough context to review against.
2. **Branch** off `main`. Never commit to `main` directly.
3. **Open a PR** referencing the issue (`Closes #N`). CI runs the syntax check, the unit tests and a
   dry-run package build.
4. **Review before merge** using `$wow-addon-review`; post the result on the PR.
5. Squash-merge, then delete the branch.

## Releasing

CurseForge (project **1542496**) builds from a repository webhook when it sees a tag, and
publishes `CHANGELOG.md` as the release notes. The same tag's `package-check` run then publishes
the zip it built and checked as a GitHub Release (with `release.json`) and on
[Wago Addons](https://addons.wago.io/addons/wildly) (project `aN0alQ6j`), with the tag's
`CHANGELOG.md` section as the notes on both (#39). A tag therefore reaches three places: watch its
run, not just CurseForge. The shared guide is `C:\Projects\WoW\References\Docs\RELEASING.md`.

**Never let the packager publish from CI.** It only ever runs with `-d`. On a tag without it, it
would publish a second time alongside the webhook (see Priestly's `AGENTS.md`, Packaging, for the
history), and send the whole `CHANGELOG.md` to GitHub and Wago. `package-check.yml` has three jobs:
- **`check`**, on every pull request, push to `main` and tag: the syntax check, the unit tests, the
  `-d` dry-run package, the zip's exact contents, and `tests/release_files.sh` (the tag's notes and
  `release.json`, read from the packaged TOC). It keeps the zip and those two files as artifacts,
  and has read-only permissions.
- **`release`**, on a tag once `check` passed: a GitHub Release with **that** zip, `release.json`
  (so addon managers such as WowUp pick the Forever zip) and the tag's section as the notes.
  Alpha/beta tags are pre-releases. It's the only job with `contents: write`.
- **`wago`**, on a tag once `check` passed: the same zip to Wago's upload API, to the project named
  by the packaged TOC's `## X-Wago-ID:`, with `alpha`/`beta`/`stable` from the tag and
  `supported_forever_patches` from the interface (16001 → `1.60.1`). It fails if Wago doesn't list
  that patch for Forever yet (a new client build). Only this job sees the `WAGO_API_TOKEN` secret.

**To publish a tag again** where one target failed (Wago didn't list the patch yet, a network
error): Actions → Package check → Run workflow **from `main`**, with the tag and `github` or `wago`.
`check` rebuilds the **tag's** tree, notes included; a fixed changelog on `main` doesn't change
them. It skips the tests (the tag's push ran them), so its first step requires that the tag's own
push run of this workflow has a passing `check` job; a tag whose tests failed, or one older than
GitHub's run retention, is refused (make a new tag). The package validator still runs, from
`main`'s copy. If another tag points at the same commit (an alpha promoted without a code change), `check`
drops it from its checkout so the zip carries the requested tag's version. A second `github` run
completes a release an earlier run left unfinished: the release stays a draft until the zip and
`release.json` are both up, and a retry reuses it and deletes unfinished assets. It keeps a zip
already uploaded only if it is the package `check` built, and a `release.json` only if it is this
run's. On a draft it replaces either; on a **published** release a mismatch stops the run for a
repair by hand, so a failed upload can never leave a live release without the file WowUp reads.
Then it publishes (the template's step, RELEASING.md §2, §3 and §5). One run per tag publishes at a
time (the job's `concurrency` group). The release's title is the packaged TOC's Title, colour codes stripped: "Wildly Forever 1.2.0".

1. **Every tag needs a `CHANGELOG.md` entry, committed before the tag is pushed**, written for
   players.
   A release tag (`vX.Y.Z`, not an alpha or beta) also updates **both READMEs** in its prep PR:
   `README.md` and `README.curseforge.md` describe what this release does, and
   nothing it no longer does. Say in the PR whether `README.curseforge.md` changed: the owner pastes
   it into CurseForge and Wago after the release (RELEASING.md §3, §4; #53).
2. The release type comes from the **tag name**: `alpha` → Alpha, `beta` → Beta, else Release.
   CurseForge offers only Release to most users; tag `beta` only to hold a build back.
3. **Merge only on green CI, and push the tag only after the release-notes commit's `main` run is
   green**, so the zip check and the tag cover the same content.
4. **Check the published zip carries both libraries, and nothing else.** CI proves the BigWigs
   packager embeds them, but releases are built by CurseForge's own packager from the tag webhook,
   which CI cannot run, and **the two do not behave the same**. The owner downloads the published
   file from the Files tab; check it with Buffy's validator, the one CI runs on the BigWigs zip
   (`tests/check_package.py`, copied unchanged, #82), with both libraries at **the tag's** pins:
   ```
   $env:LIBGROUPBUFFS = <LibGroupBuffs at the tag's pin>; $env:LIBGLASS = <LibGlass at the tag's pin>
   python tests/check_package.py <Wildly-vX.Y.Z.zip> --ref vX.Y.Z --version vX.Y.Z --extras tests/package.txt
   ```
   (`Use-LibAt.ps1`'s cache holds each pin as a clean copy.) It fails, listing every difference,
   unless the zip is exactly the tag's `Wildly.toc` with only the version filled in, every file the
   TOC loads outside `Libs/` equal to its blob at the tag (`Family/` included), the extras in
   `tests/package.txt` (none), and both libraries' shipped files plus `LICENSE`, equal to the
   pinned checkouts. Text is compared with CRLF read as LF. v1.1.2's GitHub release zip passes it
   (46 files). `--extras` is for a tag from before `tests/package.txt`.

   A zip without them is an addon that does not start for everyone who updates.

   **CurseForge does not apply an external's own `.pkgmeta`.** Measured on Priestly's v2.0.6
   download: the library's `tests/`, `AGENTS.md`, `CLAUDE.md` and `README.md` all shipped, 46 files
   instead of 7. The entries under `Libs/LibGroupBuffs-1.0/` and `Libs/LibGlass-1.0/` in *this*
   `.pkgmeta` are the guarantee, and `tests/test_manifest.lua` mirrors them from each library's own
   list.
5. Keep `@project-version@` in the TOC; `Tools/deploy.ps1` rewrites it to `dev` in the deployed
   copy only. Nowhere else: a Lua file that needs the token builds it from pieces, and
   `tests/test_manifest.lua` fails on a whole one in any shipped Lua file.
6. **Check the tag's `package-check` run**: `release` and `wago` green, the GitHub Release holding
   the zip and `release.json`, and the Wago version listed for 1.60.1 (RELEASING.md §4). If `check`
   failed, neither published, but CurseForge's webhook build has already happened.
