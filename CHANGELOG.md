# Wildly Changelog

## v1.4.0 - 2026-12-27

This release has passed offline tests, but Wildly itself hasn't been checked in game with it. Its
engine, with the ranks for low-level players, was tried in game with Buffy, in groups of 2 and 5. Not
checked in game with either: the right click on a player revived in combat, the left click once you're
out of the reagent, a grey timer against the real one, the exact level limit, and Gift of the Wild cast
on somebody too low for it.

### Added
- **Out of Wild Berries or Wild Thornroot, the left click casts Mark of the Wild** instead of a Gift
  of the Wild the game refuses. The row's tooltip says why. That click casts even when nobody needs
  the buff, with *Skip unnecessary group recasts* on too, and Gift is back as soon as you have the
  reagent again. In combat the game keeps the spell the button held when the fight began, so running
  out then changes nothing until it ends. Wildly keeps Gift when it can't tell which reagent your
  rank uses, when you haven't learned Mark, or with the Reagent Economy perk. *Not checked in
  game yet.*
- **Low-level players get a rank they can take.** Wildly used to cast your highest rank on everyone,
  and the game refused it with "Target is too low level". Now Mark of the Wild and Thorns are cast at
  the highest rank you know that lands on that player: Mark rank 4 on a level 21. If the game doesn't
  tell their level, it's your highest rank, as before, and Gift of the Wild always is. When only players
  too low for Gift of the Wild are missing the buff, the left click casts Mark on one within range,
  without a reagent; if that's so when a fight starts, it stays on that player until the fight ends.
  With all of them out of range, it can still cast Gift and spend a reagent, even though everyone else
  has the buff, unless *Skip unnecessary group recasts* is on. If you know Gift of the Wild but
  not Mark, a player too low for Gift shows `LOW` and isn't counted as missing. The limit Wildly uses
  is the classic one, a rank up to 10 levels above the player.
- **Rebuff someone revived in combat with a right click.** When a player in a row's group dies and
  comes back during the fight, the row's right click casts Mark of the Wild or Thorns on them, up to
  two clicks per revival in case the first doesn't land. With several players revived, each gets a
  first click before anyone gets a second. The row's tooltip names who is next. After that, the right
  click goes back to the player set before the fight. Hunters are left out, since Feign Death could
  look like a death, and so are pets. *Not checked in game yet.*

### Changed
- **See who is dead and who needs a buff.** The number beside a row's icon is now split by colour:
  red for alive and missing the buff, muted red when Wildly only remembers it from before, grey for
  dead, white for offline. A row where everybody is dead says `DEAD`. In combat, the row's tooltip
  says who is dead and who was revived.
- **A grey timer instead of `?` after your own cast.** While the game hides buffs, a buff you cast
  shows a grey time estimated from your cast, until the first real reading replaces it. A dispel can
  end it sooner. A single buff cast on a pet gives it no grey timer: Thorns on a pet Wildly has never
  read leaves it on `?`.
  In Lower Blackrock Spire, Mor Grayhoof keeps buffs hidden between fights too, until the group
  leaves.
- Out of combat with buffs still hidden, a row click that casts a single buff no longer stays on the
  player you've just buffed. It picks someone in range with no timer before someone with only a grey
  one, though a shorter timer Wildly has really read still goes first. In combat a row keeps the
  target it had when the fight began, and a pet on `?` can still be picked again.
- A member Wildly sees die while buffs are hidden counts as missing the buff.
- Uses LibGroupBuffs-1.0 r55 (was r49).

## v1.3.0 - 2026-12-20

This release has passed offline tests. The new left-click choices, the options page and vendor
restocking haven't been checked in game yet.

### Added
- **When the left click spends a reagent** is now yours to choose, on the options page: prefer Gift
  of the Wild, use it only when a set number of members need it, or cast single buffs only. If you
  know Gift but not Mark of the Wild, any click that casts on that row uses Gift, for a reagent,
  whatever you choose.
- **Skip unnecessary group recasts**: the left click casts Gift only when someone is missing the
  buff or has under 10 minutes of it left. Off by default. It covers only the row's own left click: a
  left click on a member in the popover can still spend a reagent.
- **Vendor restocking**: when you open a vendor that sells it, Wildly can buy the reagent for the
  Gift of the Wild rank you know, up to a target you set (80 to start with). Off by default. It buys
  nothing if it can't confirm your rank. While Buffy is loaded, Wildly buys nothing, even if
  restocking is off in Buffy.

### Changed
- In a group, left-click on the Mark of the Wild row casts Gift of the Wild even when everyone has
  it, as PallyPower does, for a reagent each time. Solo, it casts Mark of the Wild if you know it,
  which lasts as long and costs no reagent.
- Whenever the left click casts Mark of the Wild, it now skips a member the game just refused it on
  ("A more powerful spell is already active"), as the right click does.
- The options page has a new layout: the one Buffy shows for a druid, with Wildly's own settings
  under it. Your settings are kept.
- In combat, a member last seen without the buff is shown in a muted color, and as `?` once you have
  cast it on them, until their buffs can be read again. Before, they stayed marked as missing until
  the fight ended.
- On other classes, Wildly no longer listens to the game's events after login. It already did nothing
  with them.
- Uses LibGroupBuffs-1.0 r49 (was r42). LibGlass is still r13.

### Fixed
- Once you knew Gift of the Wild, the popover showed `?` beside every member's class icon, because
  the game gives no range for group buffs. Members within Mark of the Wild's range now show as in
  range. Past that, the `?` stays: Gift may still reach them.

## v1.2.0 - 2026-12-10

### Changed
- Wildly keeps the buff durations it has learned until the game's Interface version changes.
  Before, it relearned them at every client build, and the game updates twice a week. The
  first time you play this version, it relearns them once.
- Uses LibGroupBuffs-1.0 r42 (was r39). LibGlass is still r13.
- Wildly's Druid rules (which buffs it tracks, who Thorns covers, the Gift reagent) now come from
  the code Buffy shares with it, so a fix to them reaches both addons. Nothing changes in game,
  and your settings are kept as they are. Checked in game with Buffy loaded beside it.
- A development copy no longer announces a new client build or saves the last one it saw, and a
  saved one is removed at the next login. A released copy hasn't done either since v1.0.4.

## v1.1.2 - 2026-11-25

### Fixed
- When the game refuses Mark of the Wild or Thorns with "A more powerful spell is already
  active" out of combat, because something stronger is already on that member, the row's
  single-target click now skips them instead of trying them again. For Mark that's both clicks
  until you know Gift of the Wild, then the right click (the Gift click is unchanged); Thorns has
  only the single-target form. The refused cast teaches this whether it came from the window, an
  action bar or a macro, as long as it was the rank the row casts (your highest); a macro casting
  a lower rank that gets refused doesn't. The skip lasts up to 30 seconds; entering combat, or a
  buff being removed or updated on them, can end it sooner. If everyone left has been refused, the
  click casts nothing. You can still pick a skipped member yourself from the popover. It applies
  to players only: a refusal on a pet (Thorns in *Everyone* mode with pets tracked) isn't
  remembered, because a pet's name doesn't identify it. This has passed offline tests and was
  checked in game with Buffy's Fortitude on the same library; it hasn't been checked in game for
  Mark of the Wild or Thorns yet.

### Changed
- Updated the embedded LibGroupBuffs to r39 (was r36), which adds this refusal memory (#97).
  LibGlass is still r13.

## v1.1.1 - 2026-11-18

### Changed
- **Checked on game build 1.60.1.70959**, the current WoW: Forever client. Nothing Wildly relies on
  changed in this build, so there is nothing to do after updating.
- The buff window's text now uses a font for your client's language. On a Korean or Chinese
  client, names that used to show as empty boxes now show as text. English and other clients look
  the same as before. A Korean or Chinese name on an English client still shows boxes: the English
  client has no font for it.
- Updated the embedded libraries to LibGlass r13 and LibGroupBuffs r36.

## v1.1.0 - 2026-11-04

### Added
- `/wildly help` now ends with a spell report: your locale, game build, Wildly and library
  versions, and the name of every spell Wildly matches buffs against, as your client gave it.
  A name Wildly could not read from the client is flagged and counted, and so is a Gift of the
  Wild rank it could not read. Please include these lines when reporting a problem, especially on
  a non-English client.

### Changed
- Updated the embedded LibGroupBuffs library to r34. LibGlass stays at r11.

## v1.0.6 - 2026-10-22

### Added
- Releases are also available on GitHub (with addon-manager metadata) and Wago Addons.
- Header controls to minimize the window and restore it without closing it.
  Requests in combat apply when combat ends. Minimized state is session-only.

### Changed
- The buff window and popup now sit below normal UI panels, including bags.
- Updated the embedded libraries to LibGroupBuffs r31 and LibGlass r11.

### Fixed
- Help distinguishes unknown spell range (`?` beside the class icon) from unreadable
  buff state (`?` instead of a timer).
- Hunter and Warlock pets no longer count as missing Mark of the Wild or appear
  as targets for that buff. Other pet types retain their existing eligibility.
- Thorns in Everyone mode includes pets when Track pets is enabled. Self and tank modes are unchanged.

## v1.0.5 - 2026-10-11

### Changed
- **Checked on game build 1.60.1.70338**, the current WoW: Forever client. Nothing Wildly relies on
  changed in this build, so there is nothing to do after updating.
- Updated the shared libraries it ships with: needs LibGroupBuffs r28 and LibGlass r5 (was
  LibGlass r1), both included in the download. Nothing changes on screen.

## v1.0.4 - 2026-10-04

### Fixed
- **The "new client build … re-measure" message no longer appears for players.** v1.0.3 meant to
  show it only in development copies, but the way a release is packaged made every copy count as
  one, so it could still show once after a game update. It is a note for the addon's developer
  and never meant anything for your game; nothing else is affected.

### Changed
- **The buff window's glass now comes from LibGlass**, a small library shared by the Glass addons
  and included in the download - nothing extra to install. The window's rim is a little softer;
  nothing else changes on screen.
- **Clearer messages if Wildly can't start.** When a shared library is missing or another addon's
  copy of it failed to load, the chat message now says which, and what to do about it - reinstall
  Wildly, or turn on `/console scriptErrors 1` to see which addon's copy broke - instead of a
  developer's error text.
- **Closing the window in combat is explained either way.** If the window closes itself during a
  fight - say you untick "show when solo" - Wildly now says it will close when you leave combat,
  in words of its own, so it no longer looks like it ignored you.
- Needs LibGroupBuffs r28 and LibGlass r1, both included in the download.

## v1.0.3 - 2026-10-04

### Fixed
- **No more "this version was tested on game build …" message at login.** It appeared every time
  the game client updated, even though Wildly kept working fine. It was a reminder meant for the
  addon's developer, not for players, and now only shows in development copies. If something
  does misbehave after a game update, please still report it.

## v1.0.2 - 2026-09-29

### Fixed
- **The window comes back when it has something to show again.** If it had closed itself because
  there was nothing to display — no tank in the group for Thorns, every buff untracked, or the
  spells not learned yet — then a tank appearing, or learning a spell, or respeccing, left it
  shut until something else woke it.
- **Being invited reopens a window you had closed** — but a roster arriving in the moments after
  you log in no longer counts as an invitation. That was decided on a five-second timer from
  login, which could be wrong in both directions: a roster update can arrive before the timer is
  even set, and a slow world load can push a perfectly ordinary catch-up past five seconds. It
  asks whether it has seen the roster yet instead.

### Under the hood
- **Wildly now shares one copy of the rules for when the window opens** with Priestly and Magely,
  instead of each addon carrying its own. Both fixes above are cases where those copies had
  drifted apart: found in one addon, fixed there, and left standing in the other two.
- **Much less work per refresh in a raid.** Checking whether somebody is missing a buff means
  reading their auras, and that was happening once per buff per person. Each person is now read
  once and every buff answered from that. Nothing looks different; there is simply less of it
  happening forty times a minute.
- Needs LibGroupBuffs r25, included in the download.

## v1.0.1 - 2026-09-27

### Changed
- **A new look.** The window is drawn in glass: a translucent, softly lit panel with rounded
  corners instead of the flat Blizzard dialog box, and every buff bar filled the same way.
- **It is easier to read at a glance.** The rows are taller and the spell icons bigger, each one
  in a rounded tile of its own, and the text is a cleaner typeface with a shadow behind it so it
  stays legible wherever the window sits. Group separators are centred across the window rather
  than tucked against one edge, and the close button matches the rest of it instead of being
  Blizzard's gold disc.
- **The window is a little wider and taller** because of that. If you keep it tucked against
  something, you may want to nudge it once; where you put it is remembered as always.
- **Tooltips no longer land on top of the window** they are describing, and are drawn slightly
  smaller so they suit it.

  Nothing about how it *works* has changed: same rows, same clicks, same colours telling you who
  is missing what.

### Under the hood
- **Wildly now asks the shared LibGroupBuffs library whether it loaded properly,** instead of
  checking the library's internals itself, and needs version r19 of it (included in the download).
  Nothing should look different to you. If Wildly ever says in chat that it *cannot start*,
  reinstalling Wildly still fixes it.

### Fixed
- **No more "tested on another game build" notice at every login.** Wildly had been checked
  against an older build number than the one you are playing on; it has now been checked against
  1.60.1.70009, the current one, so the notice is quiet again.
- **No false "your saved settings came back"** after returning from character select.
- **Saved settings work on game build 70009,** which fixed the client bug that reset every addon's
  settings. Wildly tells you so once, after the first full restart on the new build, and no longer
  claims a fix after only a relog to character select.

## v1.0.0 - 2026-09-24

**Wildly now runs on World of Warcraft: Forever.** This is the first release for the Forever client
(1.60.1). Playing TBC Classic Anniversary? Stay on **v0.1.1**, the last release for that client; it
remains available on CurseForge.

### Known issues
- **Your settings reset every time you reload.** This is a client bug that affects every addon:
  Forever saves addon settings and never reads them back. It has been reported to Blizzard, and
  Wildly says so in chat once a game update fixes it.
- **Not yet played on a druid by its author.** Everything is covered by automated tests, and the
  same engine and window run Priestly in game today, but this build has not been through a
  hands-on pass. If something looks wrong, please report it, and type `/console scriptErrors 1` to
  see errors the client otherwise hides.

### Changed
- **Built on the same engine and window as Priestly** (the LibGroupBuffs library), so fixes found in
  either addon reach both. The window looks and works like Priestly's, in Wildly's orange.
- **Left-click works before you know Gift of the Wild.** It buffs whoever needs Mark of the Wild,
  and switches to Gift on its own once you learn it. Nothing is ever wired to a spell you do not
  have.
- **Thorns follows its setting properly in raids.** "Yourself only" now finds you in a raid, and the
  main tank is found even when two raiders share a first name (Forever characters have surnames).
- **The default Thorns mode puts Thorns on you when your group has no tank.** Forever has no dungeon
  finder, so tank roles may never be set in a party; before, that left no Thorns row at all. "Tanks
  only" still covers tanks and nobody else.
- **Pets never get Thorns,** in any mode. They still get Mark of the Wild.
- **Reagents:** the footer shows Wild Berries or Wild Thornroot for the Gift of the Wild rank you
  know. Wild Quillvine is gone: it belongs to a rank above Forever's level cap.

### Added
- **During a fight, hovering a row lists who still needs the buff,** and says how current that is,
  because the game hides buffs in combat.
- **Buff state that cannot be read shows as `?`** instead of a false "missing".
- **Options:** lock the window's position, turn the click hints off, and choose which side the
  per-member popover opens on.
- **`/wildly pos`** explains where the window is and why.

### Fixed
- **Clicks work whether your client acts on key down or key up.** A setting in some interface
  addons used to make every row do nothing.
- **Closing the window in a fight** now says it closes when combat ends, and does, instead of
  failing silently.
- **Wildly stays out of the way on other classes:** no window, no options page, no chat messages.

## v0.1.0

Initial Wildly release (Druid fork based on Priestly architecture).

### Added

- Druid-only class gate (addon exits for non-Druid characters).
- Mark of the Wild / Gift of the Wild tracker row.
- Thorns tracker row with configurable eligibility modes:
  - Default (tanks in group/raid, self while solo)
  - Tanks only
  - Self only
  - Everyone
  - Disabled
- Group/single secure click-cast behavior adapted for Druid buffs.
- Popover target list behavior adapted for Druid buff maintenance.
- Gift reagent rank detection and footer reagent count display:
  - Wild Berries
  - Wild Thornroot
  - Wild Quillvine
- Druid-focused options panel:
  - Track Mark/Gift toggle
  - Thorns mode selector
  - Solo visibility, pet tracking, and frame opacity settings
- Druid accent styling (`#FF7C0A`) for core UI elements.
- Druid spec icon logic for Feral Bear, Feral Cat, Balance, and Restoration.

### Removed

- Priest-specific buff logic and Shadow Protection instance mode configuration.
- Priest-specific reagent handling (candles/feather) and related UI copy.
