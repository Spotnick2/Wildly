# In-game checks

What has been checked in the real client, by build. The full in-game checklist is in `AGENTS.md`
(Validation). Until a pass covers all of it, record each partial check here, including what it does
**not** cover.

## 71346: `main` after #80 and #81, Druid check with Buffy loaded (2026-12-10)

The first check of Wildly on Buffy's Druid recipe (#75, PR #81) and of #68 (PR #80: no build
notice, durations kept per Interface, LibGroupBuffs r40), run with Buffy loaded in the same
client (Spotnick2/Buffy#86's coexistence check).

- **Client:** 1.60.1.71346 (Interface 16001), enUS.
- **Character:** Drucida-Komakino (SPOTNICK3).
- **Addon:** `main` at `b53b5b7`, deployed with `Tools/deploy.ps1` as `dev`, libraries at the
  pins: LibGroupBuffs r40 and LibGlass r13. `Family/` is Buffy 177fe34. Buffy was loaded beside
  it, with its own window.

| Check | Result | Evidence |
|---|---|---|
| Loads, no errors, alongside Buffy | ✅ | The owner: "works fine". Bugsy, both accounts, last 3 sessions (newest saved 10:19): nothing under `AddOns/Wildly/` or `AddOns/Buffy/`. |
| The window reads live buffs from the recipe | ✅ (owner-reported) | Wildly's and Buffy's windows showed the same rows and timers, each with its own title: Mark of the Wild 59:54, Thorns 9:56. |
| The duration cache moves to an Interface stamp (#68) | ✅ | The cache keyed by `build = "70959"` was replaced: `WildlyDB.learnedDurations`, saved at 10:20:47, is stamped `interface = 16001` and holds both durations, relearned: Mark of the Wild 3600, Thorns 600. This is the migration path only. |
| No build recorded (#68) | ✅ | `WildlySVCheck` holds only `svLoadCheck` (build 71346, `loads = true`, 10:19:57): no `seenBuild`. |
| No saved-data change from the recipe (#81) | ✅ | `WildlyDB` holds the same keys as before: none of Buffy's extra Druid defaults (`growDirection`, `autoBuyGift`, ...) were seeded. |

**Not covered:** each Thorns mode switched in game, Gift of the Wild and its reagent counter, a
group, combat, and persistence across a full exit. Nor the cache's reuse on a later build with the
same Interface: this run replaced an old cache, so it can't show an `interface = 16001` cache kept
(the unit tests cover that, #80). The login chat wasn't recorded line by line, so
"no build line" rests on the owner's "works fine" and the code (#80's tests), not on a read of the
chat.

## 70959: `main` before the release, Druid smoke check (2026-11-18, evening)

The same check on the code the next release ships, after LibGlass r13 (#63) and LibGroupBuffs r36
with the WowTestKit move (#61).

- **Client:** 1.60.1.70959, enUS.
- **Character:** Drucida-Komakino (SPOTNICK3), as below. "Show when solo" is on.
- **Addon:** `main` at `0d07196`, deployed with `Tools/deploy.ps1` as `dev`, from clean clones of
  the pins: LibGroupBuffs r36 and LibGlass r13 (38 files). Script errors on
  (`/console scriptErrors 1`).

| Check | Result | Evidence |
|---|---|---|
| Loads, no errors | ✅ | The owner reported no error, with script errors on. `taint.log` unchanged since 12:30 that day, so the session added no blocked-action entry. |
| `/wildly help` and the spell report | ✅ | `locale enUS, game build 70959, Wildly dev, library r36`: the deployed library is the one running, and no other addon loaded a newer copy. Mark of the Wild and Thorns resolve; Gift of the Wild is "not learned". |
| Settings written on 70959 | ✅ (written only) | Both save files rewritten at 18:07:25, `svLoadCheck.build = "70959"`. Written only, for the reason given in the check below. |
| Window reads a live buff, Mark row casts | ✅ (owner-reported) | The owner opened Wildly's window, left-clicked the Mark row and reloaded. The save can't confirm the read this time: `learnedDurations` still holds 3600 and 600 from the afternoon, and Wildly rewrites a duration only when it changes. |

**Not covered:** everything listed under the check below. The window's font under r36 wasn't
looked at specifically. On an enUS client it's meant to be the same Arial Narrow as before, which
Buffy#46 confirmed on the same library.

## 70959: Druid smoke check (2026-11-18)

The in-game half of the 70959 bump (#57, PR #59), which the Codex review on #59 asked for.

- **Client:** 1.60.1.70959, enUS.
- **Character:** Drucida-Komakino (SPOTNICK3), a Druid with Mark of the Wild and Thorns, no Gift of
  the Wild.
- **Addon:** the released Wildly v1.1.0, LibGroupBuffs r34, LibGlass r11. Buffy was loaded too, on
  the same r34.

| Check | Result | Evidence |
|---|---|---|
| Loads as a Druid | ✅ | Login line "Loaded. Auto-opens when you join a group." Script errors weren't checked: BugSack was loaded without BugGrabber. |
| `/wildly help` and the spell report | ✅ | `locale enUS, game build 70959, Wildly v1.1.0, library r34`. Mark of the Wild and Thorns resolve. Gift of the Wild is "not learned", correct for this Druid. |
| Settings written on 70959 | ✅ (written only) | After `/reload`, both save files carry `svLoadCheck.build = "70959"`, per-character and account-wide. That proves Wildly **wrote** them on this build, nothing more. Under `AGENTS.md`'s SavedVariables rules, a `/reload` and a read of the file can't show settings load back. And in r34 `loads = true` is a latch carried forward from earlier sessions, so it isn't new evidence. **Persistence across a full exit was not checked on 70959.** |
| Window reads a live buff | ✅ | `learnedDurations = { build = "70959", ["Mark of the Wild"] = 3600, ["Thorns"] = 600 }`, written by Wildly's own engine. |
| Mark row casts | ✅ | The owner left-clicked the Mark row, solo, out of combat, on themselves. |

**One trap found along the way:** the first attempt cast Mark through Buffy while Wildly's window
was closed. Solo with "Show when solo" off, Wildly never reads auras, so it learned nothing. The
`learnedDurations` above came after `/wildly show` and a click on Wildly's own row. To check
Wildly's buff read, open **its** window first.

**Not covered:** SavedVariables persistence across a full exit and relaunch, combat (aura secrecy, the cached timers), party and raid, right-click, the
popover, the Thorns modes, Gift of the Wild and its reagent, the options panel, and the first
`PLAYER_LOGIN` roster count. The full checklist in `AGENTS.md` is still open.
