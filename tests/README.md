# Wildly tests

Unit tests that run under **Lua 5.1** (the interpreter WoW uses) with no game client. Plain
scripts on [WowTestKit](https://github.com/Spotnick2/WowTestKit), the shared scaffolding (its README
is the reference), at the commit and client build `tests/kit.pin` names. Same shape as Priestly's.

## Running

All tests:

```powershell
pwsh tests/run.ps1
```

A single test, from the repo root so the relative paths resolve:

```powershell
& 'C:\Program Files (x86)\Lua\5.1\lua.exe' tests\test_bridge.lua
```

Use the Lua **5.1** interpreter, not a newer Lua that may be first on `PATH`. `run.ps1` defaults to
`C:\Program Files (x86)\Lua\5.1\lua.exe` (override with `-Lua <path>`) and runs `luac -p` over the
files `Wildly.toc` loads and LibGroupBuffs' first. That check is required: `run.ps1` fails if it
cannot find `luac.exe` next to `lua.exe`, where the kit's runner looks for it (there is no `-Luac`).

`run.ps1` fetches the pinned kit into `%LOCALAPPDATA%\WowTestKit\<sha>` (once; it works offline
after) and hands off to the kit's runner. `-KitDev` uses the `../WowTestKit` working copy instead,
to try a kit change. A single test run by hand finds the kit through `WOWTESTKIT` or that cache, so
run `run.ps1` once first. `kit.lua`, `kit.ps1` and `fetch_kit.sh` are the kit's bootstrap copies:
never edit them here.

**The tests need both embedded libraries checked out next to this repository**:
`../LibGroupBuffs` and `../LibGlass`. `run.ps1` takes `-Library <path>` and `-LibGlass <path>`
instead (or `LIBGROUPBUFFS` and `LIBGLASS` from the environment), prints which checkout and revision it used, and warns
when one is not at its `.pkgmeta` pin. A single test run by hand reads the `LIBGROUPBUFFS` and
`LIBGLASS` environment variables, or the sibling checkouts. There is no vendored copy to fall back
to, on purpose.

To test exactly what a release ships, whatever branch the sibling checkouts are on, clone both
pins into a fresh folder (it must not exist yet) and point the run there:

```bash
bash tests/fetch_external.sh Libs/LibGroupBuffs-1.0 "$TMP/LibGroupBuffs"   # needs lua5.1, or $LUA
bash tests/fetch_external.sh Libs/LibGlass-1.0 "$TMP/LibGlass"
pwsh tests/run.ps1 -Library "$TMP/LibGroupBuffs" -LibGlass "$TMP/LibGlass"
```

## How it works

- **`wow_stubs.lua`** — Wildly's thin layer over the **shared** stub in
  `../LibGroupBuffs/tests/wow_stubs.lua`. The client surface lives there, one
  copy for Priestly, Wildly and Magely, so every absence and refusal measured
  on this client is measured once. What stays local is this addon's own: its
  default class and the globals it owns. **Add a new global here; look for an
  API's stub in the library.** The shared stub gives you
  frames that record secure attributes and refuse protected calls in combat, a `C_Timer` that
  collects callbacks, `C_UnitAuras` with a secrecy switch, known spells, and units with GUIDs and
  surnames. Drive it through the global `WoW` table. `dofile("tests/wow_stubs.lua")` **first** in
  every test.
- **`harness.lua`** — `H.check` / `H.eq` / `H.done` (the kit's global `check` / `eq` / `done`;
  the kit's `print` goes to `WoW.chat`, so a test never reports through `print`), `readFile`, `tocFiles()`, `libraryRoot()` /
  `libGlassRoot()`, `libraryScripts()`, `loadLibrary()` (LibGlass, then LibGroupBuffs, each through
  its own XML, every file called with `("Wildly", ns)` as the client does) and `loadAddon()` (the
  libraries, then Wildly's files in TOC order, skipping `H.NOT_YET_PORTED` - the files still on TBC
  code).
- **`libfiles.lua`** — the one reader of the libraries' XML, shared by the harness, `run.ps1`,
  `Tools/deploy.ps1` and CI. `L.resolve(root, nil, glassRoot)` also requires every texture
  LibGroupBuffs draws to exist in LibGlass's `Media/`; `L.glass(root)` (`--glass` as a script)
  lists LibGlass's shipped files.
- **`pkgmeta.lua`** — the one reader of `.pkgmeta`'s externals, **by path**, the way the packager
  reads them (an inline comment stays in the value). Used by `test_manifest.lua`, `run.ps1`,
  `deploy.ps1` and CI.
- **`fetch_external.sh <path> <dest>`** — clones one external at its pin, `tag:` or `commit:`,
  and proves the checkout is that commit. CI runs it once per library.
- **`pins.ps1`** — "is this checkout at its pin?", dot-sourced by `run.ps1` and `deploy.ps1`.
- **`test_deploy.ps1`** — runs `Tools/deploy.ps1` into temporary folders, through an absolute path,
  a relative one, one holding `..`, one ending in a slash and a drive root (a `subst` letter,
  removed after): each deploy must hold exactly the
  files the TOC lists, with stale ones purged (#94). `run.ps1` runs it last. CI doesn't: it runs
  on Linux.

## Test files

| File | What it pins down |
|---|---|
| `test_manifest.lua` | The TOC: the kit's `Kit.checkToc` (interface 16001, the version token, every listed `.lua` file exists and is listed once), then per-character `WildlyDB` plus the account-wide `WildlySVCheck`, load order (LibGlass, LibGroupBuffs, `WildlyCompat.lua`, Buffy's `Family/Family.lua` and `Family/Druid.lua`, the adapter `WildlyFamily.lua`, then the config and the host), `family.pin` naming exactly the two `Family/` files the TOC loads, and that the TOC paths, both `.pkgmeta` externals read by path, their pins (a tag, or a full commit whose MINOR is read with `git show`), `NEEDS_MINOR` (r28 or newer) and `.gitignore` agree; both libraries' ignore lists mirrored here; no shipped Lua file holding a whole packager keyword. |
| `test_bridge.lua` | `Wildly.GB` is the instance `lib:New` made, asked with the floor, and `Wildly.API` its API; no r25-style copies are left. The one reporter: rejected events recorded even with no chat frame, their label red by the line's shape, `settingsLoaded` green, an unknown kind still said, a nil report silent. `New` against the **real** library put into each state - ok, unfinished, LibGlass missing or half-loaded, both at once, a crash, a host mistake, below the floor, a refusal code Wildly does not know, a `Refusal` that throws, and no `Refusal` at all - checking what the player is told, and that `New`'s own text reaches only developers. The real load order: r25's six files and r27's one, loaded first by another addon, are upgraded and accepted without a word. Also scans every ported file: each `API.*` it uses exists, no library function is copied into a local, and events go only through `Wildly.RegisterEvents`. |
| `test_availability.lua` | Wildly's DEFS on the engine: which buffs get a row for what the druid knows, what each click casts (Gift when known, Thorns on both buttons), the config toggles layered over availability, localized names. |
| `test_family.lua` | Buffy's Druid recipe in Wildly (#75): built once from the private table, no globals, `WildlyDB` read live through the host (and nothing erroring before it exists); Wildly's eight defaults equal to the recipe's and none of Buffy's other keys seeded; the recipe's five Thorns modes; parity, where `family_parity.lua` runs one session (login repair, every read the window makes, writes, a learned duration) over five `WildlyDB` fixtures and must give exactly `family_parity_5ab01d3.txt`, recorded on Wildly before #75, so existing data reads as before and what is written back is what a rollback reads; and without its recipe (no `Family/`, another interface, no Druid) one line in chat, no frames, every file returning. `Family/` being Buffy's bytes is `verify_family.sh`'s job, in CI. |
| `test_low_level.lua` | Ranks and revivals (LibGroupBuffs r54 and r55, #118) through Wildly's own rows: Mark and Thorns on a level 21 go out at the rank that lands, the left click is Mark when only they miss it, `LOW` with Gift known and Mark not, and in combat the right click goes to a revived member twice, then back to its target. |
| `test_refusal.lua` | Refusal memory (LibGroupBuffs r39, #97): the client's SENT, FAILED and `SPELL_FAILED_AURA_BOUNCED` error, dispatched through Wildly's own forwarding frame, teach the library, and the next single-target Mark click (left without Gift, right with it) aims past the refused member; counts unchanged, combat clears it, `UNIT_PET` prunes the engine. |
| `test_clicks.lua` | The secure attributes after a rebuild: Mark vs Gift, Thorns on both buttons, targets following who is missing it (a Gift counts), clearing rather than casting on a corpse, PreClick re-aiming, popover rows, both mouse edges, no `typerelease`, and hints that say what a click does. |
| `test_frames.lua` | Executes every handler, event and slash command the host installs, and checks what they produce where it matters: login, hover poll, drag and lock, closing in combat (and being told, in other words for the window's own automatic close), `/wildly help` describing the live mapping, `reset` while locked, `pos`, and the reagent tooltip. |
| `test_host.lua` | What the window shows from the Druid recipe (Buffy's `Family/Druid.lua` since #75, checked as before): the Gift reagent by rank (Wild Berries, Wild Thornroot, nothing for an unknown rank), its count colours, the spec icon, and the orange colours reaching the drawn window. |
| `test_spell_report.lua` | `/wildly help` ends with the spell report (#46, #51): locale, build, Wildly version and live library MINOR, then every form Wildly matches auras against, with an English fallback flagged `UNRESOLVED` and counted, a name built by an older library counted apart as of unknown origin (r34), and a Gift rank the client words without a number reported with its words. Help in combat writes nothing to the protected window (`WoW.combatTouches`). |
| `test_thorns.lua` | The Thorns member filter, mode by mode: self found as `raidN` in a raid, tanks by role or the raid's main tank matched by roster index (two raiders sharing a first name), pets never, `default` switching between tanks and self; and the row, its target and its popover all following the filtered list, with Mark untouched. |
| `test_class_gate.lua` | Which events the client is asked for (#108): loading the files and a Mage's login register `PLAYER_LOGIN` alone; a druid's login registers every other one, the refusal frame's and the settings' `PLAYER_ENTERING_WORLD` included, and nothing the file doesn't name. |
| `test_visibility.lua` | When the window opens itself: at login in a group or solo mode, never on another class, a deliberate close surviving reloads, roster churn and ready checks, joining a group reopening it, a combat-time show honoured at combat end, the solo checkbox, and the toggle. An aura change refreshes a shown window only, by Buffy's `F.AuraAction` (#104), and the Druid recipe still has no aura reopen. |
| `test_config.lua` | `WildlyDB` defaults, the five Thorns modes (an unknown one is repaired), buff toggles (`disabled` Thorns drops the row), learned durations per spell name and client Interface (a new build keeps them), and the window's settings accessors. |
| `test_config_seam.lua` | The one write path: `Wildly_SetConfig` reports through the hook, the library's `config_scan.lua` finds no direct `WildlyDB` write in any ported file, the owner regions are pinned, the SavedVariables-fix check fires (or stays quiet) on the right logins, no login says anything about the build in a dev copy or a release, v1.1.2's `seenBuild` is removed once, and the duration cache is kept across builds and reset at an Interface bump (#68). |
| `test_options.lua` | The options page: registered at login and built on its first show, with a control for exactly the settings Wildly saves. Uses each one, with spies in place of the hooks `Wildly.lua` defines: it saves through the setter, and asks the window only for what that key needs. The rows that depend on another choice; a second show re-reads and writes nothing; it runs with no hooks, lays out when no text has been measured, and opens from `Wildly_OpenConfig`. |
| `test_casting.lua` | What the Mark row's left click may spend (#93): the three settings' defaults and repair, what the window is told, a change on the page reaching the click and the wired aim, with the range to Gift reading nil as the client answers (LibGroupBuffs#138), and `/wildly help` describing the live click. |
| `test_restock.lua` | Buying the Gift reagent at a vendor (#50), ported from Buffy's merchant tests: the two settings' defaults and repair, the reagent by Gift rank and the cases that buy nothing, the facts handed to Buffy's planner, calls of at most the vendor's limit, the one record per item (no second purchase, the 10 s timeout, what is said), nothing bought while Buffy is loaded, and the options rows and help. |
| `test_libfiles.lua` | Both libraries' file lists, read from their XML: LibGroupBuffs is LibStub plus one runtime file and ships no textures; LibGlass ships its LICENSE and textures; a texture LibGroupBuffs draws that the LibGlass checkout lacks is an error. And that `libfiles.lua` does not mistake a test for its own script mode. |
| `test_methods.lua` | Every widget method the addon calls, after a wide exercise (window, popover, clicks, drag, minimize, close, combat, the reagent footer, the options panel, every slash command), exists on that widget type in the pinned build (`Kit.checkMethods`), with a floor on how many were recorded. |
| `test_stub.lua` | The stub entries Wildly added (`strsplit`, `UnitIsUnit`, `GetRaidRosterInfo`, `UnitGroupRolesAssigned`) keep the client's shape. |

## The stub is an allowlist, and it must model absences

The shared stub fails the run on the read of any global it does not define, so it is the list of
APIs verified present on this client. This addon's own globals are added on top with
`WoW.allowGlobal`, in the local layer.

Anything the addon reads **guarded** — `if Wildly_OpenConfig then`, which exists because
`WildlyConfig.lua` can fail to load while `Wildly.lua` carries on — has to be allowed as nil there,
or the guard throws inside the stub and the branch it protects can never be tested.
`tests/test_bridge.lua` scans the source for those guards and checks them against the list, so the
two cannot drift. Never add a global because a test failed: confirm it in the
build-matched API dump (`C:/Projects/WoW/References/Forever/api/forever-api-<build>.md`) and stub it with the
client's exact signature, or list it as known-absent and make the addon cope.
